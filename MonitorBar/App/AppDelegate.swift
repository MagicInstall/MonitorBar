//
//  AppDelegate.swift
//  MonitorBar
//

import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItemController: StatusItemController?
    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 菜单栏 App: 不出现在 Dock, 不占用 Cmd+Tab
        NSApp.setActivationPolicy(.accessory)

        let settings = AppSettings.shared
        SystemMonitor.shared.start(interval: settings.refreshInterval)

        let controller = StatusItemController()
        controller.setUp()
        statusItemController = controller

        registerSleepWake()
        UpdateInstaller.cleanStaleStaging()
        // 启动时安静地看一眼有没有新版本(节流, 失败不打扰), 供仪表板提示条使用
        Task { await UpdateChecker.shared.checkIfStale() }
        handleDebugArguments(controller)
    }

    func applicationWillTerminate(_ notification: Notification) {
        SystemMonitor.shared.shutdown()
        if let sleepObserver { NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver) }
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: - 休眠 / 唤醒

    private func registerSleepWake() {
        let center = NSWorkspace.shared.notificationCenter

        sleepObserver = center.addObserver(forName: NSWorkspace.willSleepNotification,
                                           object: nil,
                                           queue: .main) { _ in
            Task { @MainActor in SystemMonitor.shared.stop() }
        }

        wakeObserver = center.addObserver(forName: NSWorkspace.didWakeNotification,
                                          object: nil,
                                          queue: .main) { _ in
            Task { @MainActor in
                // 唤醒后重新连接 SMC: 设备可能已经重新枚举。
                SMCConnection.shared.close()
                _ = SMCConnection.shared.open()
                SystemMonitor.shared.start(interval: AppSettings.shared.refreshInterval)
            }
        }
    }

    // MARK: - 调试参数

    private func handleDebugArguments(_ controller: StatusItemController) {
        let arguments = CommandLine.arguments

        if arguments.contains("--debug-popover") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                controller.debugOpenPopover()
            }
        }
        if arguments.contains("--debug-settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                SettingsWindowController.shared.present()
            }
        }
        if arguments.contains("--debug-update-check") {
            Task { @MainActor in
                await UpdateChecker.shared.check()
                print("UPDATE-STATE: \(UpdateChecker.shared.debugSummary)")
                fflush(stdout)
                exit(0)
            }
        }
    }
}
