//
//  UpdateChecker.swift
//  MonitorBar
//
//  用 GitHub Releases 做更新源: 拉取仓库最新的 release, 与当前版本比较,
//  有更新时把 .dmg 下载到「下载」文件夹并自动挂载, 交给用户拖进应用程序。
//
//  只用公开 API(未认证, 每小时 60 次), 一次手动检查只发一个请求。
//

import Foundation
import AppKit
import SwiftUI

// MARK: - 当前版本

enum AppVersion {

    static var short: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    static var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    /// "1.0 (1)"
    static var display: String {
        "\(short) (\(build))"
    }
}

// MARK: - 版本号比较

enum VersionNumber {

    /// 把 "v1.2.3-beta.1" 拆成 [1, 2, 3]。
    ///
    /// 忽略开头的 v/V、预发布后缀(-xxx)与构建元数据(+xxx);
    /// 非数字段按 0 处理, 这样 "1.0" 与 "1.0.0" 会被视为相等。
    static func components(_ raw: String) -> [Int] {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("v") || text.hasPrefix("V") {
            text.removeFirst()
        }
        if let cut = text.firstIndex(where: { $0 == "-" || $0 == "+" }) {
            text = String(text[text.startIndex..<cut])
        }
        return text.split(separator: ".").map { part in
            Int(part.trimmingCharacters(in: .whitespaces)) ?? 0
        }
    }

    /// remote 是否比 local 更新。
    static func isNewer(_ remote: String, than local: String) -> Bool {
        let lhs = components(remote)
        let rhs = components(local)
        let count = max(lhs.count, rhs.count)
        for index in 0..<count {
            let left = index < lhs.count ? lhs[index] : 0
            let right = index < rhs.count ? rhs[index] : 0
            if left != right { return left > right }
        }
        return false
    }
}

// MARK: - Release 模型

struct UpdateRelease: Decodable, Equatable {

    struct Asset: Decodable, Equatable {
        let name: String
        let browserDownloadURL: URL
        let size: Int

        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
            case size
        }
    }

    let tagName: String
    let name: String?
    let body: String?
    let htmlURL: URL
    let publishedAt: String?
    let assets: [Asset]

    /// 显式映射: 不能用 convertFromSnakeCase, 它会把 html_url 转成 htmlUrl,
    /// 与 htmlURL / browserDownloadURL 的大小写对不上。
    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case name
        case body
        case htmlURL = "html_url"
        case publishedAt = "published_at"
        case assets
    }

    /// 去掉前缀 v 的版本号
    var version: String {
        var text = tagName
        if text.hasPrefix("v") || text.hasPrefix("V") { text.removeFirst() }
        return text
    }

    /// 优先挑名字里带 MonitorBar 的 .dmg, 没有就取第一个 .dmg。
    var diskImage: Asset? {
        let diskImages = assets.filter { $0.name.lowercased().hasSuffix(".dmg") }
        return diskImages.first { $0.name.localizedCaseInsensitiveContains("MonitorBar") }
            ?? diskImages.first
    }

    /// 自动更新用的 zip(解包后直接替换 bundle); 没有就返回 nil。
    var archive: Asset? {
        let archives = assets.filter { $0.name.lowercased().hasSuffix(".zip") }
        return archives.first { $0.name.localizedCaseInsensitiveContains("MonitorBar") }
            ?? archives.first
    }
}

// MARK: - 检查器

@MainActor
final class UpdateChecker: ObservableObject {

    enum Phase: Equatable {
        case idle
        case checking
        case upToDate
        case available(UpdateRelease)
        /// 正在下载, 0...1
        case downloading(progress: Double)
        /// 新版本已解包并校验通过, 等用户确认重启安装
        case readyToInstall(URL)
        /// 正在交接给安装脚本
        case installing
        /// 无法自动替换(位置不可写等), 已打开磁盘映像由用户手动拖拽
        case downloaded(URL)
        case failed(String)
    }

    static let shared = UpdateChecker()

    /// 更新源: 仓库的最新 release
    static let feedURL = URL(string: "https://api.github.com/repos/MagicInstall/MonitorBar/releases/latest")!

    /// 上次自动检查的时间(秒)。成功或失败都算一次, 用于按天节流;
    /// 手动检查不受它限制。
    private static let lastCheckKey = "update.lastCheckAt"

    /// 后台检查的最小间隔: 每天最多一次。
    static let staleInterval: TimeInterval = 24 * 60 * 60

    @Published private(set) var phase: Phase = .idle

    /// 已知存在的新版本。
    ///
    /// 与 `phase` 分离: phase 表示「当前进行到哪一步」(检查中/下载中/已就绪),
    /// 这个值表示「确实有一个没装的新版本」。用户真正升级前一直保留 ——
    /// 下载中、已就绪、甚至下载失败, 都不该让仪表板的更新提示消失。
    @Published private(set) var pendingUpdate: UpdateRelease?

    private let session: URLSession
    private var isBusy = false

    /// 已解包并校验通过、还没安装的新版本。
    ///
    /// 用户点「稍后」时保留它, 再次点主按钮就无需重新下载。
    /// 只存在内存里: 重启后由 `UpdateInstaller.cleanStaleStaging()` 清掉残留。
    private var stagedBundle: URL?

    /// 暂存的这个包对应的版本号
    private var stagedVersion: String?

    /// 是否已经有「当前这个版本」的安装包可以直接安装。
    ///
    /// 必须同时比对版本号: 暂存的是 1.0.4 而最新版已经变成 1.0.5 时,
    /// 不能再把旧包当成新包让用户装 —— 那会装回旧版本。
    var hasStagedUpdate: Bool {
        guard let staged = stagedBundle,
              let version = stagedVersion,
              let pending = pendingUpdate else { return false }
        return version == pending.version && FileManager.default.fileExists(atPath: staged.path)
    }

    /// 丢弃已解包的新版本(版本过期或不再需要时)
    private func discardStaged() {
        if let staged = stagedBundle {
            try? FileManager.default.removeItem(at: staged.deletingLastPathComponent())
        }
        stagedBundle = nil
        stagedVersion = nil
    }

    private init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 60
        session = URLSession(configuration: configuration)
    }

    // MARK: 检查

    /// 手动检查: 失败时把原因显示在关于页上。
    func check() async {
        await run(silent: false)
    }

    /// 后台检查: 不看节流, 但失败保持安静。
    ///
    /// 启动时用它 —— 每次重启都想知道有没有新版本, 但启动失败(比如刚开机没网)
    /// 不应该把「检查失败」直接摆在关于页上。
    func checkSilently() async {
        await run(silent: true)
    }

    private func run(silent: Bool) async {
        guard !isBusy else { return }
        let previous = phase
        isBusy = true
        phase = .checking
        // 记一次尝试: 失败也计入, 免得网络不通时被反复触发
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.lastCheckKey)
        defer { isBusy = false }

        do {
            var request = URLRequest(url: Self.feedURL)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("MonitorBar/\(AppVersion.short) (macOS)", forHTTPHeaderField: "User-Agent")

            let (data, response) = try await session.data(for: request)
            try Self.validate(response)

            let release = try JSONDecoder().decode(UpdateRelease.self, from: data)

            applyRelease(release)
        } catch {
            if silent {
                // 回到检查前的状态: 已发现的新版本、已下载好的更新都不能被一次网络抖动抹掉
                phase = previous
            } else {
                phase = .failed(Self.describe(error))
            }
        }
    }

    /// 节流的后台检查: 打开仪表板时、每日定时器各调一次, 距上次检查不足
    /// `staleInterval`(默认一天) 就直接返回, 不发请求。
    ///
    /// 启动时不走这里 —— 每次启动都无条件检查一次(见 `checkSilently`)。
    func checkIfStale(maxAge: TimeInterval = UpdateChecker.staleInterval) async {
        guard !isBusy else { return }

        let last = UserDefaults.standard.double(forKey: Self.lastCheckKey)
        if last > 0, Date().timeIntervalSince1970 - last < maxAge { return }

        await checkSilently()
    }

    /// 用一次检查结果更新状态。
    ///
    /// 除了记录「有没有更新」, 还要管已下载的安装包: 如果新发布的版本比暂存的新,
    /// 旧包必须丢弃, 否则界面显示新版本、实际装的还是旧包。
    private func applyRelease(_ release: UpdateRelease) {
        if VersionNumber.isNewer(release.version, than: AppVersion.short) {
            if let stagedVersion, stagedVersion != release.version {
                discardStaged()
            }
            phase = .available(release)
            pendingUpdate = release
        } else {
            // 已经是最新版本: 暂存的东西没有意义了
            pendingUpdate = nil
            discardStaged()
            phase = .upToDate
        }
    }

    // MARK: 下载

    /// 下载新版本。
    ///
    /// 自动更新走 zip: 解包 → 校验 → 就绪, 等用户确认后重启安装。
    /// 当前 App 所在位置不可写时退回「下载 dmg + 打开磁盘映像」, 由用户手动拖拽。
    func download(_ release: UpdateRelease) async {
        guard !isBusy else { return }

        // 已经有这个版本的安装包, 直接用, 不重复下载
        if hasStagedUpdate, let staged = stagedBundle {
            phase = .readyToInstall(staged)
            return
        }
        // 版本对不上(或文件没了)就丢掉重下
        if stagedBundle != nil { discardStaged() }

        isBusy = true
        phase = .downloading(progress: 0)
        defer { isBusy = false }

        if UpdateInstaller.canReplaceCurrentApp, let archive = release.archive {
            do {
                let downloader = ProgressDownloader { fraction in
                    self.phase = .downloading(progress: fraction)
                }
                let (temporary, response) = try await downloader.download(from: archive.browserDownloadURL)
                try Self.validate(response)
                let staged = try UpdateInstaller.stage(zip: temporary)
                stagedBundle = staged
                stagedVersion = release.version
                phase = .readyToInstall(staged)
            } catch {
                phase = .failed(Self.describe(error))
            }
            return
        }

        // 退回到手动安装
        guard let asset = release.diskImage else {
            NSWorkspace.shared.open(release.htmlURL)
            phase = .idle
            return
        }

        do {
            let (temporary, response) = try await session.download(from: asset.browserDownloadURL)
            try Self.validate(response)

            let destination = try Self.downloadsDirectory().appendingPathComponent(asset.name)
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.moveItem(at: temporary, to: destination)

            phase = .downloaded(destination)
            NSWorkspace.shared.open(destination)
        } catch {
            phase = .failed(Self.describe(error))
        }
    }

    /// 交接给安装脚本并退出, 由脚本替换 bundle 后重新打开。
    func installNow() {
        guard case .readyToInstall(let staged) = phase else { return }
        phase = .installing
        do {
            try UpdateInstaller.scheduleRelaunch(stagedBundle: staged)
            NSApp.terminate(nil)
        } catch {
            phase = .failed(Self.describe(error))
        }
    }

    /// 打开 release 网页(查看更新说明)
    func openReleasePage(_ release: UpdateRelease) {
        NSWorkspace.shared.open(release.htmlURL)
    }

    // MARK: 辅助

    private static func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        switch http.statusCode {
        case 200...299:
            return
        case 403, 429:
            throw UpdateError.rateLimited
        case 404:
            throw UpdateError.noRelease
        default:
            throw UpdateError.http(http.statusCode)
        }
    }

    private static func downloadsDirectory() throws -> URL {
        guard let directory = FileManager.default.urls(for: .downloadsDirectory,
                                                       in: .userDomainMask).first else {
            throw UpdateError.noDownloadsDirectory
        }
        return directory
    }

    private static func describe(_ error: Error) -> String {
        if let updateError = error as? UpdateError {
            return updateError.message
        }
        if let installError = error as? UpdateInstaller.InstallError,
           let description = installError.errorDescription {
            return description
        }
        switch (error as? URLError)?.code {
        case .notConnectedToInternet:
            return L.t("update.error.offline")
        case .timedOut:
            return L.t("update.error.timeout")
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
            return L.t("update.error.github")
        case .cancelled:
            return L.t("update.error.cancelled")
        default:
            break
        }
        if error is DecodingError {
            return L.t("update.error.decoding")
        }
        return L.t("update.error.generic")
    }

    /// 距离下一次自动检查还剩多久(秒), 至少 60 秒, 避免刚查完就再次触发。
    var timeUntilNextCheck: TimeInterval {
        let last = UserDefaults.standard.double(forKey: Self.lastCheckKey)
        guard last > 0 else { return Self.staleInterval }
        return max(60, last + Self.staleInterval - Date().timeIntervalSince1970)
    }

    /// 调试用的一行摘要
    var debugSummary: String {
        switch phase {
        case .idle: return "idle"
        case .checking: return "checking"
        case .upToDate: return "upToDate current=\(AppVersion.display)"
        case .available(let release):
            return "available \(release.version) staged=\(hasStagedUpdate) dmg=\(release.diskImage?.name ?? "无")"
        case .downloading(let progress): return String(format: "downloading %.0f%%", progress * 100)
        case .readyToInstall(let url): return "readyToInstall \(url.path)"
        case .installing: return "installing"
        case .downloaded(let url): return "downloaded \(url.path)"
        case .failed(let message): return "failed \(message)"
        }
    }
}

// MARK: - 带进度的下载

/// 把 URLSessionDownloadDelegate 的回调桥接成 async/await, 顺带上报进度。
///
/// 用 `URLSession.download(from:)` 拿不到进度(它只在结束时返回), 所以这里自己持有
/// 一个带 delegate 的会话。
final class ProgressDownloader: NSObject, URLSessionDownloadDelegate {

    private var continuation: CheckedContinuation<(URL, URLResponse), Error>?
    private var session: URLSession?
    private let onProgress: @MainActor (Double) -> Void

    init(onProgress: @escaping @MainActor (Double) -> Void) {
        self.onProgress = onProgress
    }

    func download(from url: URL) async throws -> (URL, URLResponse) {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 30
            configuration.timeoutIntervalForResource = 300
            let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
            self.session = session
            session.downloadTask(with: url).resume()
        }
    }

    func urlSession(_ session: URLSession,
                    downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let fraction = min(max(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite), 0), 1)
        Task { @MainActor in self.onProgress(fraction) }
    }

    func urlSession(_ session: URLSession,
                    downloadTask: URLSessionDownloadTask,
                    didFinishDownloadingTo location: URL) {
        // 这个回调返回后临时文件就会被系统删掉, 必须在这里同步搬走
        let moved = FileManager.default.temporaryDirectory
            .appendingPathComponent("MonitorBar-download-" + UUID().uuidString)
        do {
            try FileManager.default.moveItem(at: location, to: moved)
            finish(.success((moved, downloadTask.response ?? URLResponse())))
        } catch {
            finish(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error { finish(.failure(error)) }
    }

    private func finish(_ result: Result<(URL, URLResponse), Error>) {
        guard let continuation else { return }
        self.continuation = nil
        session?.finishTasksAndInvalidate()
        session = nil
        continuation.resume(with: result)
    }
}

// MARK: - 错误

enum UpdateError: Error {
    case rateLimited
    case noRelease
    case http(Int)
    case noDownloadsDirectory

    var message: String {
        switch self {
        case .rateLimited: return L.t("update.error.rateLimited")
        case .noRelease: return L.t("update.error.noRelease")
        case .http(let code): return L.f("update.error.httpFormat", code)
        case .noDownloadsDirectory: return L.t("update.error.noDownloads")
        }
    }
}
