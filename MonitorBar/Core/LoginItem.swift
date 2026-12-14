//
//  LoginItem.swift
//  MonitorBar
//
//  开机自启动。
//
//  旧代码使用 SMLoginItemSetEnabled + 一个 helper app(MagicInstall.MonitorBarHelper),
//  这是 macOS 10.13 之前的做法。从 macOS 13 起 Apple 官方推荐使用
//  ServiceManagement 框架的 SMAppService: 主 App 直接注册自身即可,
//  不再需要 helper、也不需要在 App 内部维护启动项 plist。
//

import Foundation
import ServiceManagement

enum LoginItem {

    /// 当前是否已经作为登录项启用。
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// 状态描述, 用于设置界面。
    static var statusDescription: String {
        switch SMAppService.mainApp.status {
        case .enabled:
            return L.t("login.enabled")
        case .requiresApproval:
            return L.t("login.requiresApproval")
        case .notRegistered:
            return L.t("login.disabled")
        case .notFound:
            return L.t("login.notFound")
        @unknown default:
            return L.t("login.unknown")
        }
    }

    /// 是否需要用户到系统设置中手动批准。
    static var requiresApproval: Bool {
        SMAppService.mainApp.status == .requiresApproval
    }

    /// 启用/停用开机自启。
    /// - Returns: 失败时返回错误信息, 成功返回 nil。
    @discardableResult
    static func setEnabled(_ enabled: Bool) -> String? {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status != .notRegistered {
                    try SMAppService.mainApp.unregister()
                }
            }
            return nil
        } catch {
            NSLog("[LoginItem] 设置失败: \(error.localizedDescription)")
            return error.localizedDescription
        }
    }

    // MARK: - 新装默认开启

    /// 是否已经处理过「新装默认开启」这件事(无论最终是否注册成功)。
    private static let defaultAppliedKey = "LoginItem.DefaultApplied"
    /// 新装但还没注册成功(例如首次从磁盘映像启动), 下次启动继续尝试。
    private static let defaultPendingKey = "LoginItem.DefaultPending"

    /// 全新安装的首次启动静默注册登录项, 由 macOS 弹出「登录项已添加」提示。
    ///
    /// 必须在启动流程最前面调用: 此时全新安装的偏好域还是空的。只要里面已经有
    /// 任何 MonitorBar 自己的键, 就说明这台机器以前运行过, 不再替用户打开。
    /// 只在 App 位于 `/Applications` 时注册; 首次从磁盘映像 / 下载目录启动时
    /// 只记下待应用, 等移进 /Applications 后的首次启动再注册, 避免登录项指向
    /// 会被删除的路径。放在其它位置时不做自动注册, 交给 Apple 的登录项规则
    /// 和设置页开关处理。
    static func applyNewInstallDefaultIfNeeded() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: defaultAppliedKey) else { return }

        if !defaults.bool(forKey: defaultPendingKey) {
            let domain = Bundle.main.bundleIdentifier
                .flatMap { defaults.persistentDomain(forName: $0) } ?? [:]
            let isNewInstall = domain.keys.allSatisfy { $0.hasPrefix("LoginItem.") }
            guard isNewInstall else {
                markDefaultApplied()
                return
            }
            defaults.set(true, forKey: defaultPendingKey)
        }

        guard isInApplicationsFolder else { return }

        switch SMAppService.mainApp.status {
        case .enabled, .requiresApproval:
            markDefaultApplied()
        case .notRegistered, .notFound:
            do {
                try SMAppService.mainApp.register()
                markDefaultApplied()
            } catch {
                // 保留 pending: 用户把 App 挪进 /Applications 后下次启动会再试。
                NSLog("[LoginItem] 新装默认开机自启注册失败: \(error.localizedDescription)")
            }
        @unknown default:
            markDefaultApplied()
        }
    }

    private static func markDefaultApplied() {
        let defaults = UserDefaults.standard
        defaults.set(true, forKey: defaultAppliedKey)
        defaults.removeObject(forKey: defaultPendingKey)
    }

    private static var isInApplicationsFolder: Bool {
        return [Bundle.main.bundleURL.path,
                Bundle.main.bundleURL.resolvingSymlinksInPath().path]
            .contains { $0.hasPrefix("/Applications/") }
    }

    /// 打开系统设置的「登录项」页面。
    static func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
