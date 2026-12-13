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

    /// 打开系统设置的「登录项」页面。
    static func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
