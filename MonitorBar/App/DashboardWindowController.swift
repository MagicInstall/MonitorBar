//
//  DashboardWindowController.swift
//  MonitorBar
//
//  把仪表板从菜单栏面板变成独立窗口。
//
//  这只是运行时状态: 不置顶、不保存窗口位置, 重启 App 后仍然从菜单栏弹出。
//

import AppKit
import SwiftUI

@MainActor
final class DashboardWindowController: NSWindowController, NSWindowDelegate {

    /// 窗口关闭(红点或代码关闭)后的回调, 用于让 StatusItemController 释放引用。
    var onClosed: (() -> Void)?

    init() {
        // 标准窗口: 系统标题栏(三色按钮 + 窗口标题)保留, 只是内容里不再画仪表板标题行。
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0,
                                                  width: DashboardView.panelWidth,
                                                  height: 480),
                              styleMask: [.titled, .closable, .miniaturizable],
                              backing: .buffered,
                              defer: false)
        window.title = "MonitorBar"
        window.isReleasedWhenClosed = false
        window.isRestorable = false       // 不参与窗口状态恢复: 重启后还是菜单式
        window.level = .normal            // 普通窗口, 不置顶
        window.tabbingMode = .disallowed
        window.center()

        super.init(window: window)
        window.delegate = self
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) 未实现")
    }

    /// 创建内容并显示窗口。
    func present() {
        let root = DashboardView(isDetached: true,
                                 onHeightChange: { [weak self] height in
                                     MainActor.assumeIsolated { self?.resize(to: height) }
                                 })
            .environmentObject(AppSettings.shared)
            .environmentObject(SystemMonitor.shared)
            .environmentObject(UpdateChecker.shared)

        window?.contentViewController = NSHostingController(rootView: root)

        // 先给一个初始尺寸, 真正的高度由 DashboardView 布局后回调。
        setContentHeight(460, keepTop: false)
        centerOnCurrentScreen()

        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// 窗口高度跟随仪表板内容; 改高度时保持顶边不动, 并保证窗口留在屏幕内。
    private func resize(to height: CGFloat) {
        setContentHeight(height, keepTop: true)
    }

    private func setContentHeight(_ height: CGFloat, keepTop: Bool) {
        guard let window else { return }

        let contentHeight = max(160, height.rounded(.up))
        guard abs(window.contentLayoutRect.height - contentHeight) > 0.5 else { return }

        var frame = window.frame
        let top = frame.maxY
        let newFrame = window.frameRect(forContentRect: NSRect(x: 0, y: 0,
                                                               width: DashboardView.panelWidth,
                                                               height: contentHeight))
        frame.size = newFrame.size
        if keepTop { frame.origin.y = top - frame.height }
        window.setFrame(frame, display: true)
        clampOnScreen()
    }

    /// 放到鼠标所在屏幕的中央(用户刚点完面板上的图钉)。
    private func centerOnCurrentScreen() {
        guard let window else { return }
        let visible = currentScreen().visibleFrame
        var frame = window.frame
        frame.origin.x = visible.midX - frame.width / 2
        frame.origin.y = visible.midY - frame.height / 2
        window.setFrame(frame, display: true)
        clampOnScreen()
    }

    /// 把窗口限制在当前屏幕的可视区域内。
    private func clampOnScreen() {
        guard let window else { return }
        let visible = currentScreen().visibleFrame
        var frame = window.frame
        if frame.maxY > visible.maxY { frame.origin.y = visible.maxY - frame.height }
        if frame.minY < visible.minY { frame.origin.y = visible.minY }
        if frame.minX < visible.minX { frame.origin.x = visible.minX }
        if frame.maxX > visible.maxX { frame.origin.x = visible.maxX - frame.width }
        if frame != window.frame {
            window.setFrame(frame, display: true)
        }
    }

    private func currentScreen() -> NSScreen {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
    }

    func windowWillClose(_ notification: Notification) {
        onClosed?()
    }
}
