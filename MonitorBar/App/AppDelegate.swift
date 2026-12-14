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
    private var updateTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // 菜单栏 App: 不出现在 Dock, 不占用 Cmd+Tab
        NSApp.setActivationPolicy(.accessory)

        // 全新安装的首次启动: 静默加入登录项(由系统提示「登录项已添加」)。
        // 必须早于任何偏好写入, 否则「偏好域是否为空」的判断会失效。
        LoginItem.applyNewInstallDefaultIfNeeded()

        let settings = AppSettings.shared
        SystemMonitor.shared.start(interval: settings.refreshInterval)

        let controller = StatusItemController()
        controller.setUp()
        statusItemController = controller

        registerSleepWake()
        UpdateInstaller.cleanStaleStaging()
        // 每次启动都无条件查一次(失败不打扰), 供仪表板提示条使用;
        // 排下一次检查要等这次结束, 否则会按旧时间戳算出很短甚至为负的间隔
        Task {
            await UpdateChecker.shared.checkSilently()
            scheduleNextUpdateCheck()
        }
        handleDebugArguments(controller)
    }

    func applicationWillTerminate(_ notification: Notification) {
        SystemMonitor.shared.shutdown()
        if let sleepObserver { NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver) }
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        updateTimer?.invalidate()
        updateTimer = nil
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
                // 休眠期间定时器不会走, 醒来补一次(仍然受每日节流约束)
                await UpdateChecker.shared.checkIfStale()
            }
        }
    }

    /// 排下一次自动检查: 一次性定时器, 间隔 = 上次检查时间 + 24 小时 - 现在。
    ///
    /// 不用「每小时醒一次再自己判断」的轮询: 菜单栏 App 本来就会长期驻留,
    /// 但没必要为了一天一次的事情醒 24 次。每次检查结束后重新排下一次。
    private func scheduleNextUpdateCheck() {
        updateTimer?.invalidate()
        let delay = UpdateChecker.shared.timeUntilNextCheck
        let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                await UpdateChecker.shared.checkIfStale()
                self?.scheduleNextUpdateCheck()
            }
        }
        // .common 模式: 菜单打开、窗口拖动等事件跟踪期间也能触发
        RunLoop.main.add(timer, forMode: .common)
        updateTimer = timer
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
                // 启动时的后台检查可能正占着 isBusy, 等它落定再读结果,
                // 否则会打印出中间态 "checking"
                while case .checking = UpdateChecker.shared.phase {
                    try? await Task.sleep(nanoseconds: 200_000_000)
                }
                print("UPDATE-STATE: \(UpdateChecker.shared.debugSummary)")
                fflush(stdout)
                exit(0)
            }
        }
    }
}
