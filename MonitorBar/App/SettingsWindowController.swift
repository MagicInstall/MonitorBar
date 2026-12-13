//
//  SettingsWindowController.swift
//  MonitorBar
//
//  用 NSWindow + NSToolbar(.preference 样式)承载 SwiftUI 设置页面,
//  外观与「访达 › 设置」一致: 图标在上、文字在下, 居中显示;
//  切换页面时窗口尺寸跟随该页内容自动调整。
//

import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController, NSToolbarDelegate {

    /// 设置页
    enum Page: String, CaseIterable {
        case general
        case menuBar
        case dashboard
        case sensors
        case about

        var title: String {
            switch self {
            case .general: return L.t("settings.page.general")
            case .menuBar: return L.t("settings.page.menuBar")
            case .dashboard: return L.t("settings.page.dashboard")
            case .sensors: return L.t("settings.page.sensors")
            case .about: return L.t("settings.page.about")
            }
        }

        var symbolName: String {
            switch self {
            case .general: return "gearshape"
            case .menuBar: return "menubar.rectangle"
            case .dashboard: return "square.grid.2x2"
            case .sensors: return "thermometer.medium"
            case .about: return "info.circle"
            }
        }

        var identifier: NSToolbarItem.Identifier {
            NSToolbarItem.Identifier(rawValue)
        }

        /// 每页内容尺寸
        var contentSize: NSSize {
            switch self {
            case .general: return NSSize(width: 380, height: 420)
            case .menuBar: return NSSize(width: 380, height: 530)
            case .dashboard: return NSSize(width: 380, height: 570)
            case .sensors: return NSSize(width: 380, height: 520)
            case .about: return NSSize(width: 380, height: 272)
            }
        }

        @MainActor
        func makeView() -> AnyView {
            switch self {
            case .general:
                return AnyView(GeneralSettingsView())
            case .menuBar:
                return AnyView(MenuBarSettingsView())
            case .dashboard:
                return AnyView(PanelSettingsView())
            case .sensors:
                return AnyView(SensorSettingsView())
            case .about:
                return AnyView(AboutView())
            }
        }
    }

    static let shared = SettingsWindowController()

    private var hostingController: NSHostingController<AnyView>?

    private init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 380, height: 430),
                              styleMask: [.titled, .closable],
                              backing: .buffered,
                              defer: false)
        window.title = L.t("settings.window.title")
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .preference

        super.init(window: window)

        setUpToolbar()
        let initial = ProcessInfo.processInfo.environment["MB_SETTINGS_PAGE"]
            .flatMap { Page(rawValue: $0) } ?? .general
        show(initial, animated: false)
        window.center()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) 未实现")
    }

    // MARK: - 工具栏

    private func setUpToolbar() {
        let toolbar = NSToolbar(identifier: "MonitorBarSettingsToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
        toolbar.selectedItemIdentifier = Page.general.identifier

        window?.toolbar = toolbar
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        Page.allCases.map(\.identifier)
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(_ toolbar: NSToolbar,
                 itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        guard let page = Page(rawValue: itemIdentifier.rawValue) else { return nil }

        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        item.label = page.title
        item.paletteLabel = page.title
        item.toolTip = page.title
        item.image = NSImage(systemSymbolName: page.symbolName, accessibilityDescription: page.title)
        item.target = self
        item.action = #selector(toolbarItemClicked(_:))
        return item
    }

    @objc private func toolbarItemClicked(_ sender: NSToolbarItem) {
        guard let page = Page(rawValue: sender.itemIdentifier.rawValue) else { return }
        show(page, animated: true)
    }

    // MARK: - 页面切换

    private func show(_ page: Page, animated: Bool) {
        guard let window else { return }

        // 以「顶部 + 水平中心」为锚点计算新位置, 避免累积漂移
        let anchor = CGPoint(x: window.frame.midX, y: window.frame.maxY)

        let root = AnyView(page.makeView()
            .environmentObject(AppSettings.shared)
            .environmentObject(SystemMonitor.shared)
            .environmentObject(UpdateChecker.shared))

        let hosting = NSHostingController(rootView: root)
        hostingController = hosting

        // 用普通 NSView 做容器, 避免 SwiftUI 的 Auto Layout 约束限制窗口尺寸
        let container = NSView(frame: NSRect(origin: .zero, size: page.contentSize))
        hosting.view.frame = container.bounds
        hosting.view.autoresizingMask = [.width, .height]
        container.addSubview(hosting.view)

        window.contentView = container
        window.contentMinSize = NSSize(width: 100, height: 100)
        window.contentMaxSize = NSSize(width: 2000, height: 2000)
        window.toolbar?.selectedItemIdentifier = page.identifier

        var frame = window.frameRect(forContentRect: NSRect(origin: .zero, size: page.contentSize))
        frame.origin.x = anchor.x - frame.width / 2
        frame.origin.y = anchor.y - frame.height
        window.setFrame(frame, display: true, animate: animated)
    }

    func present() {
        NSApp.activate(ignoringOtherApps: true)
        if let window {
            if !window.isVisible { window.center() }
            window.makeKeyAndOrderFront(nil)
        }
    }

    /// 调试: 直接打开某一页
    func present(page: Page) {
        show(page, animated: false)
        present()
    }
}
