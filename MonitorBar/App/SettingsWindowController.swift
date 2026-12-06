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
        case sensors
        case about

        var title: String {
            switch self {
            case .general: return "通用"
            case .menuBar: return "菜单栏"
            case .sensors: return "传感器"
            case .about: return "关于"
            }
        }

        var symbolName: String {
            switch self {
            case .general: return "gearshape"
            case .menuBar: return "menubar.rectangle"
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
            case .general: return NSSize(width: 380, height: 350)
            case .menuBar: return NSSize(width: 410, height: 430)
            case .sensors: return NSSize(width: 380, height: 520)
            case .about: return NSSize(width: 380, height: 220)
            }
        }

        @MainActor
        func makeView() -> AnyView {
            switch self {
            case .general:
                return AnyView(GeneralSettingsView())
            case .menuBar:
                return AnyView(MenuBarSettingsView())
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
        window.title = "MonitorBar 设置"
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .preference

        super.init(window: window)

        setUpToolbar()
        show(.general, animated: false)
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

        let oldFrame = window.frame
        let oldContent = window.contentRect(forFrameRect: oldFrame).size

        let root = AnyView(page.makeView()
            .environmentObject(AppSettings.shared)
            .environmentObject(SystemMonitor.shared))

        let hosting = NSHostingController(rootView: root)
        hosting.view.frame = NSRect(origin: .zero, size: page.contentSize)
        hostingController = hosting
        window.contentView = hosting.view

        window.toolbar?.selectedItemIdentifier = page.identifier

        let size = page.contentSize
        var frame = oldFrame
        frame.size.width += size.width - oldContent.width
        frame.size.height += size.height - oldContent.height
        // 以「顶部 + 水平中心」为基准缩放, 而不是从左下角拉伸
        frame.origin.x = oldFrame.midX - frame.size.width / 2
        frame.origin.y = oldFrame.maxY - frame.size.height

        window.setFrame(frame, display: true, animate: animated)
    }

    // MARK: - 对外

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
