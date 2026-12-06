//
//  SettingsWindowController.swift
//  MonitorBar
//
//  用 NSWindow + NSHostingController 承载 SwiftUI 的 SettingsView。
//

import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {

    static let shared = SettingsWindowController()

    private init() {
        let view = SettingsView()
            .environmentObject(AppSettings.shared)
            .environmentObject(SystemMonitor.shared)

        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = "MonitorBar 设置"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        // TabView 的拟合尺寸不可靠, 直接给定内容尺寸。
        window.setContentSize(NSSize(width: 480, height: 540))
        window.center()

        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) 未实现")
    }

    func present() {
        NSApp.activate(ignoringOtherApps: true)
        if let window {
            window.setContentSize(NSSize(width: 480, height: 540))
            if !window.isVisible { window.center() }
            window.makeKeyAndOrderFront(nil)
        }
    }
}
