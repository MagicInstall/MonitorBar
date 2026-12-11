//
//  UpdateInstaller.swift
//  MonitorBar
//
//  就地替换正在运行的 App 并重启。
//
//  要点:
//  1. 绝不在运行时移动自己的 bundle —— 进程仍在映射旧 inode, 移动会让
//     代码签名校验与动态链接的状态变得不可靠。改为退出后由独立脚本交换。
//  2. 新版本先解到目标 App 的同一个目录, 最后的 mv 才是原子重命名;
//     跨卷移动(如从 /tmp 到 /Applications)不是原子操作, 中途失败会留下半个 App。
//  3. 旧版本先改名保留, 新版本就位后再删; 新版本放不进去时把旧版本改回来。
//

import Foundation

enum UpdateInstaller {

    enum InstallError: LocalizedError {
        case notReplaceable(String)
        case badArchive
        case bundleNotFound
        case identityMismatch(String)
        case versionNotNewer(String)
        case signatureInvalid(String)
        case stagingFailed(String)

        var errorDescription: String? {
            switch self {
            case .notReplaceable(let reason): return reason
            case .badArchive: return "更新包已损坏"
            case .bundleNotFound: return "更新包里没有 App"
            case .identityMismatch(let id): return "应用标识不符(\(id))"
            case .versionNotNewer(let version): return "更新包版本不高于当前版本(\(version))"
            case .signatureInvalid(let reason): return "更新包签名校验失败(\(reason))"
            case .stagingFailed(let reason): return "无法写入安装位置(\(reason))"
            }
        }
    }

    /// 当前 App 所在位置是否允许被替换。
    ///
    /// 不能覆盖的情况: 从只读磁盘映像运行、上级目录不可写(属主是 root 且当前用户
    /// 不在写权限组里)、以及 App 在一个临时构建目录里(如 Xcode 的 DerivedData)。
    static func replacementBlocker() -> String? {
        let bundle = Bundle.main.bundleURL
        let path = bundle.path

        if path.hasPrefix("/Volumes/") {
            return "正在从磁盘映像运行, 请先拖进应用程序"
        }
        if path.contains("/DerivedData/") {
            return "正在从 Xcode 构建目录运行"
        }

        let parent = bundle.deletingLastPathComponent()
        guard FileManager.default.isWritableFile(atPath: parent.path) else {
            return "没有写入「\(parent.lastPathComponent)」的权限"
        }
        return nil
    }

    static var canReplaceCurrentApp: Bool {
        replacementBlocker() == nil
    }

    /// 清理上次遗留的暂存目录与安装脚本。
    ///
    /// 暂存目录必须和目标 App 同卷才能原子重命名, 因此它位于 App 旁边;
    /// 用户点「稍后」后没再安装就会留下隐藏目录, 启动时顺手扫掉。
    /// 进程内的安装状态不落盘, 所以启动时看到的暂存目录一定是过期的。
    static func cleanStaleStaging() {
        let parent = Bundle.main.bundleURL.deletingLastPathComponent()
        guard let items = try? FileManager.default.contentsOfDirectory(at: parent,
                                                                      includingPropertiesForKeys: nil) else { return }
        for item in items {
            let name = item.lastPathComponent
            guard name.hasPrefix(".MonitorBar-update-") || name.hasPrefix(".monitorbar-update-") else { continue }
            try? FileManager.default.removeItem(at: item)
        }
    }

    // MARK: 解包与校验

    /// 把 zip 解到与目标 App 同级的临时目录, 校验后返回新 App 的 URL。
    ///
    /// 返回的 App 已就位在目标目录里(名字带随机后缀), 真正的交换在重启脚本里完成。
    static func stage(zip: URL) throws -> URL {
        let target = Bundle.main.bundleURL

        if let blocker = replacementBlocker() {
            throw InstallError.notReplaceable(blocker)
        }

        let parent = target.deletingLastPathComponent()
        let stagingName = ".\(target.deletingPathExtension().lastPathComponent)-update-\(UUID().uuidString.prefix(8))"
        let staging = parent.appendingPathComponent(String(stagingName))

        do {
            try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        } catch {
            throw InstallError.stagingFailed(error.localizedDescription)
        }

        // 解包失败要清理掉暂存目录, 不留垃圾
        do {
            try run("/usr/bin/ditto", ["-x", "-k", zip.path, staging.path])
        } catch {
            try? FileManager.default.removeItem(at: staging)
            throw InstallError.badArchive
        }

        guard let bundle = try? FileManager.default.contentsOfDirectory(at: staging,
                                                                       includingPropertiesForKeys: nil)
            .first(where: { $0.pathExtension == "app" }) else {
            try? FileManager.default.removeItem(at: staging)
            throw InstallError.bundleNotFound
        }

        do {
            try validate(bundle: bundle)
        } catch {
            try? FileManager.default.removeItem(at: staging)
            throw error
        }

        return bundle
    }

    /// 确认解出来的东西确实是「我们」的新版本。
    ///
    /// 自动替换本机 App 等于执行远端代码, 因此逐项检查: 应用标识一致、版本更高、
    /// 签名结构完整。注意当前工程是 ad-hoc 签名, 没有 Team ID 可比对,
    /// 这一层强度弱于 Sparkle 的 EdDSA 签名, 换 Developer ID 后可以进一步加强。
    private static func validate(bundle: URL) throws {
        let info = bundle.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: info),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            throw InstallError.badArchive
        }

        let identifier = plist["CFBundleIdentifier"] as? String ?? ""
        guard identifier == Bundle.main.bundleIdentifier else {
            throw InstallError.identityMismatch(identifier)
        }

        let version = plist["CFBundleShortVersionString"] as? String ?? ""
        guard VersionNumber.isNewer(version, than: AppVersion.short) else {
            throw InstallError.versionNotNewer(version)
        }

        do {
            try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", bundle.path])
        } catch {
            throw InstallError.signatureInvalid("codesign --verify 未通过")
        }
    }

    // MARK: 重启脚本

    /// 写一个独立脚本: 等当前进程退出 → 换掉 bundle(失败则回滚) → 重新打开。
    ///
    /// 用独立进程而不是在当前进程里做, 是因为交换时必须没有进程占用目标目录;
    /// 脚本在父进程退出后会继续运行。
    static func scheduleRelaunch(stagedBundle: URL) throws {
        let target = Bundle.main.bundleURL
        let parent = target.deletingLastPathComponent()
        let script = parent.appendingPathComponent(".monitorbar-update-\(UUID().uuidString.prefix(8)).sh")

        let body = """
        #!/bin/sh
        TARGET="$1"
        NEW="$2"
        PID="$3"
        i=0
        while kill -0 "$PID" 2>/dev/null; do
            sleep 0.2
            i=$((i+1))
            if [ "$i" -gt 300 ]; then exit 1; fi
        done
        rm -rf "$TARGET.old"
        if ! mv "$TARGET" "$TARGET.old"; then exit 1; fi
        if mv "$NEW" "$TARGET"; then
            rm -rf "$TARGET.old"
            rm -rf "$(dirname "$NEW")"
        else
            mv "$TARGET.old" "$TARGET"
            rm -f "$0"
            exit 1
        fi
        rm -f "$0"
        open "$TARGET"
        """

        do {
            try body.write(to: script, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)
        } catch {
            throw InstallError.stagingFailed(error.localizedDescription)
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = [script.path, target.path, stagedBundle.path, String(ProcessInfo.processInfo.processIdentifier)]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            try? FileManager.default.removeItem(at: script)
            throw InstallError.stagingFailed(error.localizedDescription)
        }
    }

    // MARK: 工具

    private static func run(_ launchPath: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw InstallError.stagingFailed("\(launchPath) 退出码 \(process.terminationStatus)")
        }
    }
}
