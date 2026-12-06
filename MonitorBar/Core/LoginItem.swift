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
            return "已启用"
        case .requiresApproval:
            return "等待在「系统设置 › 通用 › 登录项」中批准"
        case .notRegistered:
            return "未启用"
        case .notFound:
            return "尚未注册(请把 App 放到「应用程序」文件夹后重新打开再试)"
        @unknown default:
            return "未知状态"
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
