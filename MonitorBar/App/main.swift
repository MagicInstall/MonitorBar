//
//  main.swift
//  MonitorBar
//
//  纯 AppKit 的入口。
//
//  这个 App 是“菜单栏应用 + 自定义设置窗口”, 没有窗口场景,
//  因此不使用 SwiftUI 的 App/Scene 生命周期(其 Settings 场景在
//  LSUIElement 的 accessory App 里经常打不开), 直接驱动 NSApplication。
//  界面本身仍然全部是 SwiftUI, 通过 NSHostingView / NSHostingController 承载。
//

import AppKit

MainActor.assumeIsolated {
    let application = NSApplication.shared
    let delegate = AppDelegate()
    application.delegate = delegate
    application.run()
}
