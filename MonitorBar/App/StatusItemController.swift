//
//  StatusItemController.swift
//  MonitorBar
//
//  菜单栏按钮、弹出面板与右键菜单的控制器。
//
//  为什么用 NSStatusItem 而不是 SwiftUI 的 MenuBarExtra?
//    * MenuBarExtra 无法区分左键/右键, 而本 App 需要在右键菜单里显示每个核心的使用率;
//    * 菜单栏内容(图标 + 数值 + 迷你走势图)用 SwiftUI 视图通过 ImageRenderer
//      离屏渲染成 NSImage, 既能继续用 SwiftUI 绘制, 又保留 NSStatusItem 的完整控制力。
//

import AppKit
import SwiftUI
import Combine

@MainActor
final class StatusItemController: NSObject {

    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let monitor = SystemMonitor.shared
    private let settings = AppSettings.shared

    private var cancellables = Set<AnyCancellable>()
    private var appearanceObservation: NSKeyValueObservation?

    /// 右键菜单里每个核心对应的菜单项
    private var coreRows: [(item: NSMenuItem, index: Int)] = []
    private var coreHeaderItem: NSMenuItem?

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
    }

    // MARK: - 初始化

    func setUp() {
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageOnly
            button.toolTip = "MonitorBar"
        }

        let root = DashboardView()
            .environmentObject(settings)
            .environmentObject(monitor)
        let controller = NSHostingController(rootView: root)
        controller.view.frame = NSRect(x: 0, y: 0, width: 348, height: 760)
        popover.contentViewController = controller
        popover.contentSize = NSSize(width: 348, height: 760)
        popover.behavior = .transient
        popover.animates = true

        observeModel()

        // 外观(浅色/深色、壁纸变化)改变时需要重新渲染, 否则菜单栏文字颜色会不对。
        appearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.renderStatusItem() }
        }

        renderStatusItem()
    }

    private func observeModel() {
        // @Published 的变更本身就在主线程发出, 这里用 assumeIsolated 同步处理,
        // 不能经过 Task / DispatchQueue: 菜单打开时主队列不会被调度。
        monitor.$snapshot
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                MainActor.assumeIsolated { self?.renderStatusItem() }
            }
            .store(in: &cancellables)

        settings.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                MainActor.assumeIsolated { self?.renderStatusItem() }
            }
            .store(in: &cancellables)
    }

    // MARK: - 菜单栏渲染

    private func renderStatusItem() {
        guard let button = statusItem.button else { return }

        let items = settings.barItems
        guard !items.isEmpty else {
            // 所有项目都被关闭时, 至少留一个图标, 否则状态栏按钮会变得无法点击。
            let fallback = Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 13, weight: .medium))
                .frame(width: 24, height: 22)
                .environment(\.colorScheme, menuBarColorScheme())
            if let image = renderToImage(fallback) {
                image.isTemplate = false
                button.image = image
            }
            return
        }

        let histories: [BarItem: [Double]] = [
            .cpuPercent: monitor.cpuHistory.values,
            .memoryPercent: monitor.memoryHistory.values,
            .networkSpeed: monitor.downloadHistory.values,
            .diskActivity: monitor.diskWriteHistory.values,
            .cpuTemperature: monitor.cpuTemperatureHistory.values,
            .gpuTemperature: monitor.gpuTemperatureHistory.values,
            .fanSpeed: monitor.fanHistory.values,
        ]

        // 每项最新采样的「全局序号」, 交给走势图画会移动的时间刻度。
        // totalAppended 是只增不减的累计采样数, 减 1 就是末尾采样的绝对序号。
        let historyAnchors: [BarItem: Int] = [
            .cpuPercent: monitor.cpuHistory.totalAppended - 1,
            .memoryPercent: monitor.memoryHistory.totalAppended - 1,
            .networkSpeed: monitor.downloadHistory.totalAppended - 1,
            .diskActivity: monitor.diskWriteHistory.totalAppended - 1,
            .cpuTemperature: monitor.cpuTemperatureHistory.totalAppended - 1,
            .gpuTemperature: monitor.gpuTemperatureHistory.totalAppended - 1,
            .fanSpeed: monitor.fanHistory.totalAppended - 1,
        ]

        var displayMap: [BarItem: BarItemDisplay] = [:]
        for item in BarItem.allCases {
            displayMap[item] = settings.display(for: item)
        }

        let content = MenuBarContentView(items: items,
                                         snapshot: monitor.snapshot,
                                         histories: histories,
                                         historyAnchors: historyAnchors,
                                         displays: displayMap,
                                         colorScheme: menuBarColorScheme())

        guard let image = renderToImage(content) else { return }
        image.isTemplate = false
        button.image = image
    }

    private func menuBarColorScheme() -> ColorScheme {
        guard let button = statusItem.button else { return .dark }
        let match = button.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua])
        return match == .darkAqua ? .dark : .light
    }

    /// 用 SwiftUI 的 ImageRenderer 把视图渲染成 NSImage。
    ///
    /// 用 `.fixedSize()` 让视图按“理想尺寸”渲染: 既不需要额外的 NSHostingView 量算,
    /// 也不会因为宽度被压窄而出现 "…" 截断。
    private func renderToImage<V: View>(_ view: V) -> NSImage? {
        let scale = statusItem.button?.window?.backingScaleFactor ?? 2
        let renderer = ImageRenderer(content: view.fixedSize())
        renderer.scale = scale

        guard let image = renderer.nsImage, let representation = image.representations.first else {
            return nil
        }

        // nsImage 的 size 有时是像素尺寸, 这里统一换算回点。
        let divisor = representation.pixelsWide > 0 ? CGFloat(representation.pixelsWide) / max(1, image.size.width) : 1
        if divisor > 1.5 {
            image.size = NSSize(width: CGFloat(representation.pixelsWide) / scale,
                                height: CGFloat(representation.pixelsHigh) / scale)
        }
        return image
    }

    // MARK: - 点击

    @objc private func statusItemClicked(_ sender: Any?) {
        let event = NSApp.currentEvent
        let isRightClick = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true

        if isRightClick && settings.showPerCoreMenu {
            showCoreMenu()
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(nil)
            return
        }

        monitor.refresh()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - 右键菜单: 每个核心的使用率

    private func showCoreMenu() {
        guard let button = statusItem.button else { return }

        monitor.refresh()

        let menu = NSMenu()
        menu.autoenablesItems = false

        let header = NSMenuItem(title: headerTitle(), action: nil, keyEquivalent: "")
        menu.addItem(header)
        coreHeaderItem = header

        coreRows = []
        for (index, core) in monitor.snapshot.cpu.cores.enumerated() {
            let item = NSMenuItem(title: "", action: nil, keyEquivalent: "")
            item.attributedTitle = rowTitle(for: core)
            menu.addItem(item)
            coreRows.append((item, index))
        }

        menu.addItem(.separator())
        menu.addItem(makeItem(title: "打开监控面板", action: #selector(openDashboard), symbol: "rectangle.topthird.inset"))
        menu.addItem(makeItem(title: "偏好设置…", action: #selector(openSettings), symbol: "gearshape", key: ","))
        menu.addItem(makeItem(title: "活动监视器", action: #selector(openActivityMonitor), symbol: "waveform.path.ecg"))
        menu.addItem(.separator())
        menu.addItem(makeItem(title: "关于 MonitorBar", action: #selector(openAbout), symbol: "info.circle"))
        menu.addItem(makeItem(title: "退出 MonitorBar", action: #selector(quit), symbol: "power", key: "q"))

        // 菜单打开期间处于 eventTracking 模式, 用一个定时器持续刷新每一行的数值。
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshMenuRows() }
        }
        RunLoop.main.add(timer, forMode: .common)
        RunLoop.main.add(timer, forMode: .eventTracking)

        menu.popUp(positioning: nil,
                   at: NSPoint(x: 0, y: button.bounds.height + 4),
                   in: button)

        timer.invalidate()
        coreRows = []
        coreHeaderItem = nil
    }

    private func refreshMenuRows() {
        monitor.refresh()

        let cores = monitor.snapshot.cpu.cores
        for row in coreRows where row.index < cores.count {
            row.item.attributedTitle = rowTitle(for: cores[row.index])
        }
        coreHeaderItem?.title = headerTitle()
    }

    private func headerTitle() -> String {
        let total = monitor.snapshot.cpu.total
        let count = monitor.snapshot.cpu.cores.count
        return "CPU 核心使用率 · \(count) 核 · 总计 \(Format.percent(total))"
    }

    private func rowTitle(for core: CPUCore) -> NSAttributedString {
        let label = "\(core.kind.shortName)\(core.indexInKind)"
        let filled = max(0, min(10, Int((core.usage * 10).rounded())))
        let bar = String(repeating: "█", count: filled) + String(repeating: "░", count: 10 - filled)
        let percent = String(format: "%3.0f%%", core.usage * 100)

        let font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        let color: NSColor
        switch core.usage {
        case ..<0.6: color = .systemGreen
        case ..<0.85: color = .systemOrange
        default: color = .systemRed
        }

        let result = NSMutableAttributedString()
        result.append(NSAttributedString(string: label + "  ",
                                         attributes: [.font: font,
                                                      .foregroundColor: NSColor.secondaryLabelColor]))
        result.append(NSAttributedString(string: bar,
                                         attributes: [.font: font,
                                                      .foregroundColor: color]))
        result.append(NSAttributedString(string: " " + percent,
                                         attributes: [.font: font,
                                                      .foregroundColor: NSColor.labelColor]))
        return result
    }

    private func makeItem(title: String, action: Selector, symbol: String?, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        if let symbol {
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        }
        return item
    }

    // MARK: - 菜单动作

    @objc private func openDashboard() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if !self.popover.isShown { self.togglePopover() }
        }
    }

    @objc private func openSettings() {
        DispatchQueue.main.async {
            SettingsWindowController.shared.present()
        }
    }

    @objc private func openActivityMonitor() {
        let url = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        DispatchQueue.main.async {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func openAbout() {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            NSApp.orderFrontStandardAboutPanel(nil)
        }
    }

    @objc private func quit() {
        DispatchQueue.main.async {
            NSApp.terminate(nil)
        }
    }

    // MARK: - 调试

    func debugOpenPopover() {
        togglePopover()
    }

    func debugOpenCoreMenu() {
        showCoreMenu()
    }
}
