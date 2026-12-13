//
//  StatusItemController.swift
//  MonitorBar
//
//  菜单栏按钮与仪表板(弹出面板 / 独立窗口)的控制器。
//
//  为什么用 NSStatusItem 而不是 SwiftUI 的 MenuBarExtra?
//    菜单栏内容(图标 + 数值 + 迷你走势图)用 SwiftUI 视图通过 ImageRenderer
//    离屏渲染成 NSImage, 既能继续用 SwiftUI 绘制, 又保留 NSStatusItem 的完整控制力。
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

    /// 面板高度由 DashboardView 按当前勾选的卡片量出来, 再同步给 popover。
    private var panelHeight: CGFloat = 760

    /// 面板的宿主控制器: 改尺寸时同时更新它的 preferredContentSize 和 popover.contentSize,
    /// NSPopover 才会连同内部 SwiftUI 视图一起缩放。
    private var panelController: NSViewController?

    /// 点图钉后的独立窗口仪表板(只在运行时存在, 不持久化)。
    private var dashboardWindow: DashboardWindowController?

    private var cancellables = Set<AnyCancellable>()

    override init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
    }

    // MARK: - 初始化

    func setUp() {
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: .leftMouseUp)
            button.imagePosition = .imageOnly
            button.toolTip = "MonitorBar"
        }

        let root = DashboardView(onHeightChange: { [weak self] height in
            MainActor.assumeIsolated { self?.updatePanelHeight(height) }
        }, onToggleDetach: { [weak self] in
            MainActor.assumeIsolated { self?.detachDashboard() }
        })
        .environmentObject(settings)
        .environmentObject(monitor)
        .environmentObject(UpdateChecker.shared)
        let controller = NSHostingController(rootView: root)
        controller.view.frame = NSRect(x: 0, y: 0, width: DashboardView.panelWidth, height: panelHeight)
        controller.preferredContentSize = NSSize(width: DashboardView.panelWidth, height: panelHeight)
        panelController = controller
        popover.contentViewController = controller
        popover.contentSize = NSSize(width: DashboardView.panelWidth, height: panelHeight)
        popover.behavior = .transient
        popover.animates = true

        // 先离屏布局一次, 让 popover 在第一次弹出前就拿到与当前勾选卡片匹配的高度。
        DispatchQueue.main.async { [weak self] in
            self?.popover.contentViewController?.view.layoutSubtreeIfNeeded()
        }

        observeModel()

        // 不再监听 effectiveAppearance: 交付给系统的是模板图(见 renderStatusItem),
        // 浅色/深色、非活动屏、选中高亮都在绘制时由 AppKit 上色, 与壁纸变化无关。

        renderStatusItem()
    }

    /// 把面板重新贴回状态栏项。
    ///
    /// NSPopover 在内容尺寸变化时会自己调整窗口; 某些情况下(例如改完设置、
    /// 面板开着变高时)它会以底边为基准缩放, 顶边被推出屏幕、盖住菜单栏。
    /// 这里统一在显示后 / 尺寸变化后把窗口顶边拉回状态栏项下沿, 保证箭头
    /// 一直贴着菜单栏图标。
    private func keepPopoverAttached() {
        guard popover.isShown,
              let button = statusItem.button,
              let buttonWindow = button.window,
              let popoverWindow = popover.contentViewController?.view.window else { return }

        let buttonScreen = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        var frame = popoverWindow.frame
        let desiredY = buttonScreen.minY - frame.height
        guard abs(frame.origin.y - desiredY) > 0.5 else { return }

        frame.origin.y = desiredY
        popoverWindow.setFrame(frame, display: true)
    }

    /// 把仪表板从菜单栏面板变成独立窗口; 窗口已存在就把它拿到前面。
    private func detachDashboard() {
        if let window = dashboardWindow {
            popover.performClose(nil)
            window.showWindow(nil)
            window.window?.makeKeyAndOrderFront(nil)
            return
        }

        popover.performClose(nil)

        let window = DashboardWindowController()
        dashboardWindow = window
        window.onClosed = { [weak self, weak window] in
            if self?.dashboardWindow === window {
                self?.dashboardWindow = nil
            }
        }
        window.present()
    }

    /// DashboardView 量出面板实际高度后的回调: 让 popover 跟着当前勾选的卡片缩放。
    private func updatePanelHeight(_ height: CGFloat) {
        let clamped = max(160, height.rounded(.up))
        guard abs(clamped - panelHeight) > 0.5 else { return }
        panelHeight = clamped

        let size = NSSize(width: DashboardView.panelWidth, height: clamped)
        // 两个尺寸都要改: preferredContentSize 决定 SwiftUI 视图拿到的高度,
        // contentSize 决定 popover 窗口本身; 只改一个会出现窗口和内容不同高。
        panelController?.preferredContentSize = size
        popover.contentSize = size

        if popover.isShown {
            DispatchQueue.main.async { [weak self] in self?.keepPopoverAttached() }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
                self?.keepPopoverAttached()
            }
        }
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

    /// 渲染菜单栏内容并装到按钮上。
    ///
    /// 交付给系统的是「模板图」(`isTemplate = true`): 系统只取它的 alpha 当蒙版,
    /// 颜色由 AppKit 按菜单栏当前状态临时上色 —— 浅色/深色、非活动屏(菜单栏变暗)、
    /// 选中高亮、降低透明度, 全都与系统自带项走同一套, 不需要我们计算。
    ///
    /// 因此视图固定按浅色(黑 + 透明)渲染, 不再注入 colorScheme, 也不必跟随
    /// effectiveAppearance 重绘: 换壁纸、切屏时系统会自己重染。
    ///
    /// 代价是整条菜单栏只有一种颜色, 色相信息会丢失; 内存饼图因此改用灰度深浅区分分片。
    private func renderStatusItem() {
        guard let button = statusItem.button else { return }

        let items = settings.barItems
        guard !items.isEmpty else {
            // 所有项目都被关闭时, 至少留一个图标, 否则状态栏按钮会变得无法点击。
            let fallback = Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 13, weight: .medium))
                .frame(width: 24, height: 22)
            if let image = renderToImage(fallback) {
                image.isTemplate = true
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
            .cpuGpuTemperature: monitor.cpuTemperatureHistory.values,
            .cpuCoreUsage: monitor.performanceHistory.values,
            .diskCapacity: monitor.diskUsedHistory.values,
            .cpuUsageTemperature: monitor.cpuHistory.values,
            .cpuTemperatureFan: monitor.cpuTemperatureHistory.values,
            .powerFan: monitor.powerHistory.values,
        ]

        // 每项最新采样的全局序号, 供走势图绘制时间刻度(刻度随采样左移)。
        let historyAnchors: [BarItem: Int] = [
            .cpuPercent: monitor.cpuHistory.totalAppended - 1,
            .memoryPercent: monitor.memoryHistory.totalAppended - 1,
            .networkSpeed: monitor.downloadHistory.totalAppended - 1,
            .diskActivity: monitor.diskWriteHistory.totalAppended - 1,
            .cpuTemperature: monitor.cpuTemperatureHistory.totalAppended - 1,
            .gpuTemperature: monitor.gpuTemperatureHistory.totalAppended - 1,
            .fanSpeed: monitor.fanHistory.totalAppended - 1,
            .cpuGpuTemperature: monitor.cpuTemperatureHistory.totalAppended - 1,
            .cpuCoreUsage: monitor.performanceHistory.totalAppended - 1,
            .diskCapacity: monitor.diskUsedHistory.totalAppended - 1,
            .cpuUsageTemperature: monitor.cpuHistory.totalAppended - 1,
            .cpuTemperatureFan: monitor.cpuTemperatureHistory.totalAppended - 1,
            .powerFan: monitor.powerHistory.totalAppended - 1,
        ]

        // 成对指标的第二根柱状图: 顺序与两行数值一致(左图/右图)。
        let secondaryHistories: [BarItem: [Double]] = [
            .cpuGpuTemperature: monitor.gpuTemperatureHistory.values,
            .cpuCoreUsage: monitor.efficiencyHistory.values,
            .diskCapacity: monitor.diskFreeHistory.values,
            .cpuUsageTemperature: monitor.cpuTemperatureHistory.values,
            .cpuTemperatureFan: monitor.fanHistory.values,
            .powerFan: monitor.fanHistory.values,
        ]
        let secondaryHistoryAnchors: [BarItem: Int] = [
            .cpuGpuTemperature: monitor.gpuTemperatureHistory.totalAppended - 1,
            .cpuCoreUsage: monitor.efficiencyHistory.totalAppended - 1,
            .diskCapacity: monitor.diskFreeHistory.totalAppended - 1,
            .cpuUsageTemperature: monitor.cpuTemperatureHistory.totalAppended - 1,
            .cpuTemperatureFan: monitor.fanHistory.totalAppended - 1,
            .powerFan: monitor.fanHistory.totalAppended - 1,
        ]

        var displayMap: [BarItem: BarItemDisplay] = [:]
        for item in BarItem.allCases {
            displayMap[item] = settings.display(for: item)
        }

        let content = MenuBarContentView(items: items,
                                         snapshot: monitor.snapshot,
                                         histories: histories,
                                         historyAnchors: historyAnchors,
                                         secondaryHistories: secondaryHistories,
                                         secondaryHistoryAnchors: secondaryHistoryAnchors,
                                         displays: displayMap,
                                         colorScheme: .light,
                                         temperatureUnit: settings.temperatureUnit)

        guard let image = renderToImage(content) else { return }
        image.isTemplate = true
        button.image = image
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
        // 不再响应右键 / Control + 左键。
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            return
        }

        // 窗口模式下点击菜单栏图标只把窗口拿到前面, 不再弹出菜单式仪表板。
        if let window = dashboardWindow {
            window.showWindow(nil)
            window.window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        togglePopover()
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(nil)
            return
        }

        monitor.refresh()
        // 面板关着时改过设置(勾选/半宽/排序), 旧的尺寸可能把新卡片裁掉;
        // 弹出前让仪表板按最新设置重新量一次高度。
        settings.refreshDashboard()
        popover.contentViewController?.view.layoutSubtreeIfNeeded()
        // 以整条状态栏项的中心为锚点, 不跟随鼠标点击位置。
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        DispatchQueue.main.async { [weak self] in self?.keepPopoverAttached() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.keepPopoverAttached()
        }
        popover.contentViewController?.view.window?.makeKey()
        NSApp.activate(ignoringOtherApps: true)

        // 打开面板时顺手看一眼更新(节流, 6 小时内不重复请求)
        Task { await UpdateChecker.shared.checkIfStale() }
    }

    // MARK: - 调试

    func debugOpenPopover() {
        togglePopover()
    }

}
