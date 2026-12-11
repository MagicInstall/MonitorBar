//
//  AppSettings.swift
//  MonitorBar
//
//  以 UserDefaults 为后端的设置对象。
//

import Foundation
import Combine

/// 菜单栏上可以显示的组件。
enum BarItem: String, CaseIterable, Identifiable {
    case cpuPercent
    case memoryPercent
    case networkSpeed
    case diskActivity
    case cpuTemperature
    case gpuTemperature
    case fanSpeed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cpuPercent: return "CPU"
        case .memoryPercent: return "内存"
        case .networkSpeed: return "网络"
        case .diskActivity: return "磁盘"
        case .cpuTemperature: return "CPU 温度"
        case .gpuTemperature: return "GPU 温度"
        case .fanSpeed: return "风扇"
        }
    }

    var symbolName: String {
        switch self {
        case .cpuPercent: return "cpu"
        case .memoryPercent: return "memorychip"
        case .networkSpeed: return "network"
        case .diskActivity: return "internaldrive"
        case .cpuTemperature: return "thermometer.high"
        case .gpuTemperature: return "cpu.fill"
        case .fanSpeed: return "fan"
        }
    }

    /// 是否支持「方形饼图」这种图表形式(目前只有内存)。
    var supportsPie: Bool { self == .memoryPercent }
}

/// 左键面板里可以显示的卡片。
///
/// 面板卡的顺序与开关独立于菜单栏指标: 用户可以把 CPU 卡片放到最上面,
/// 也可以只留温度卡片, 都不会影响菜单栏上显示什么。
enum PanelCard: String, CaseIterable, Identifiable, Hashable {
    case cpu
    case memory
    case network
    case disk
    case thermal
    case fan
    case power

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cpu: return "CPU"
        case .memory: return "内存"
        case .network: return "网络"
        case .disk: return "磁盘"
        case .thermal: return "温度"
        case .fan: return "风扇"
        case .power: return "功耗"
        }
    }

    var symbolName: String {
        switch self {
        case .cpu: return "cpu"
        case .memory: return "memorychip"
        case .network: return "network"
        case .disk: return "internaldrive"
        case .thermal: return "thermometer.medium"
        case .fan: return "fan"
        case .power: return "bolt"
        }
    }
}

/// 单个菜单栏组件的显示方式。
struct BarItemDisplay: Codable, Equatable {
    /// 是否显示 SF Symbol 图标
    var icon: Bool = true
    /// 是否显示走势图(饼图)
    var chart: Bool = true
    /// 是否显示数值文字
    var value: Bool = true
    /// 内存专用: 用方形饼图代替走势图
    var pie: Bool = false
    /// 在菜单栏里显示时, 是否在整项最左侧额外留出 3pt 隔空
    var leadingGap: Bool = false

    init(icon: Bool = true,
         chart: Bool = true,
         value: Bool = true,
         pie: Bool = false,
         leadingGap: Bool = false) {
        self.icon = icon
        self.chart = chart
        self.value = value
        self.pie = pie
        self.leadingGap = leadingGap
    }

    private enum CodingKeys: String, CodingKey {
        case icon, chart, value, pie, leadingGap
    }

    /// 手写解码, 让新加的 `leadingGap` 对旧版本保存的 JSON 保持兼容:
    /// 旧数据里没有这个键, 按 false 处理, 不能因为缺键就把整份显示设置丢掉。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        icon = try container.decodeIfPresent(Bool.self, forKey: .icon) ?? true
        chart = try container.decodeIfPresent(Bool.self, forKey: .chart) ?? true
        value = try container.decodeIfPresent(Bool.self, forKey: .value) ?? true
        pie = try container.decodeIfPresent(Bool.self, forKey: .pie) ?? false
        leadingGap = try container.decodeIfPresent(Bool.self, forKey: .leadingGap) ?? false
    }
}

@MainActor
final class AppSettings: ObservableObject {

    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    private enum Key: String {
        case refreshInterval = "RefreshInterval"
        case barItems = "BarItems"
        case hiddenBarItems = "HiddenBarItems"
        case displays = "BarItemDisplays"
        case pinnedSensors = "PinnedSensors"
        case panelCards = "PanelCards"
        case hiddenPanelCards = "HiddenPanelCards"
        case halfWidthPanelCards = "HalfWidthPanelCards"
    }

    /// 刷新间隔(秒)
    @Published var refreshInterval: Double {
        didSet { defaults.set(refreshInterval, forKey: Key.refreshInterval.rawValue) }
    }

    /// 菜单栏上显示的组件, 顺序即显示顺序
    @Published private(set) var barItems: [BarItem] {
        didSet { defaults.set(barItems.map(\.rawValue), forKey: Key.barItems.rawValue) }
    }

    /// 未显示的组件, 顺序即设置页里的排列
    @Published private(set) var hiddenBarItems: [BarItem] {
        didSet { defaults.set(hiddenBarItems.map(\.rawValue), forKey: Key.hiddenBarItems.rawValue) }
    }

    /// 每个组件各自的显示方式
    @Published private(set) var displays: [String: BarItemDisplay] {
        didSet { persistDisplays() }
    }

    /// 用户固定在面板中的 SMC 传感器 key
    @Published var pinnedSensors: [String] {
        didSet { defaults.set(pinnedSensors, forKey: Key.pinnedSensors.rawValue) }
    }

    /// 左键面板上显示的卡片, 顺序即显示顺序
    @Published private(set) var panelCards: [PanelCard] {
        didSet { defaults.set(panelCards.map(\.rawValue), forKey: Key.panelCards.rawValue) }
    }

    /// 未显示的面板卡片, 顺序即设置页里的排列
    @Published private(set) var hiddenPanelCards: [PanelCard] {
        didSet { defaults.set(hiddenPanelCards.map(\.rawValue), forKey: Key.hiddenPanelCards.rawValue) }
    }

    /// 仪表板每次弹出时自增, 用于让 DashboardView 按最新设置重新上报尺寸。
    /// 只用于界面刷新, 不持久化。
    @Published private(set) var dashboardRefreshToken = 0

    /// 以半宽显示的仪表板卡片; 两个半宽卡片会在仪表板里并排。
    @Published private(set) var halfWidthPanelCards: Set<PanelCard> {
        didSet { defaults.set(halfWidthPanelCards.map(\.rawValue), forKey: Key.halfWidthPanelCards.rawValue) }
    }

    private init() {
        let defaults = UserDefaults.standard

        defaults.register(defaults: [
            Key.refreshInterval.rawValue: 2.0,
            Key.pinnedSensors.rawValue: ["Tp09", "Tg0f"],
        ])

        refreshInterval = min(10, max(0.5, defaults.double(forKey: Key.refreshInterval.rawValue)))
        pinnedSensors = defaults.stringArray(forKey: Key.pinnedSensors.rawValue) ?? []

        // 显示的组件
        var enabled = (defaults.stringArray(forKey: Key.barItems.rawValue) ?? [])
            .compactMap { BarItem(rawValue: $0) }
        if enabled.isEmpty {
            enabled = [.cpuPercent, .memoryPercent, .networkSpeed]
        }
        barItems = enabled

        // 未显示的组件: 没有存过就按固定顺序补齐
        let storedHidden = (defaults.stringArray(forKey: Key.hiddenBarItems.rawValue) ?? [])
            .compactMap { BarItem(rawValue: $0) }
        let hidden = storedHidden.isEmpty
            ? BarItem.allCases.filter { !enabled.contains($0) }
            : storedHidden.filter { !enabled.contains($0) }
        hiddenBarItems = hidden

        // 左键面板的卡片: 没存过就全部显示, 存过空数组则尊重「全部关闭」。
        let panel: [PanelCard]
        if defaults.object(forKey: Key.panelCards.rawValue) == nil {
            panel = PanelCard.allCases
        } else {
            panel = (defaults.stringArray(forKey: Key.panelCards.rawValue) ?? [])
                .compactMap { PanelCard(rawValue: $0) }
        }
        panelCards = panel
        hiddenPanelCards = (defaults.stringArray(forKey: Key.hiddenPanelCards.rawValue) ?? [])
            .compactMap { PanelCard(rawValue: $0) }
            .filter { !panel.contains($0) }
        halfWidthPanelCards = Set(
            (defaults.stringArray(forKey: Key.halfWidthPanelCards.rawValue) ?? [])
                .compactMap { PanelCard(rawValue: $0) }
        )

        // 每个组件的显示方式
        if let data = defaults.data(forKey: Key.displays.rawValue),
           let decoded = try? JSONDecoder().decode([String: BarItemDisplay].self, from: data) {
            displays = decoded
        } else {
            displays = [:]
        }
    }

    // MARK: - 顺序与开关

    /// 设置页里的完整顺序: 已显示在前, 未显示在后。
    var orderedItems: [BarItem] {
        barItems + hiddenBarItems
    }

    func isEnabled(_ item: BarItem) -> Bool {
        barItems.contains(item)
    }

    func setEnabled(_ item: BarItem, _ enabled: Bool) {
        if enabled {
            guard !barItems.contains(item) else { return }
            hiddenBarItems.removeAll { $0 == item }
            barItems.append(item)
        } else {
            guard barItems.contains(item) else { return }
            barItems.removeAll { $0 == item }
            if !hiddenBarItems.contains(item) {
                hiddenBarItems.insert(item, at: 0)
            }
        }
    }

    /// 拖动排序。
    ///
    /// 规则: 拖动结束后, 落在「已显示」区域内(索引小于拖动前的已显示数量)的项自动打勾,
    /// 落到其下方的自动取消打勾; 未移动的项保持原状态。
    func move(from source: IndexSet, to destination: Int) {
        let result = reorder(ordered: orderedItems,
                             enabledCount: barItems.count,
                             from: source,
                             to: destination)
        barItems = result.enabled
        hiddenBarItems = result.hidden
    }

    /// 菜单栏与面板共用的拖动排序逻辑。
    private func reorder<T: Hashable>(ordered: [T],
                                      enabledCount: Int,
                                      from source: IndexSet,
                                      to destination: Int) -> (enabled: [T], hidden: [T]) {
        var reordered = ordered
        reordered.move(fromOffsets: source, toOffset: destination)

        var enabled = Set(ordered.prefix(enabledCount))
        for index in source where ordered.indices.contains(index) {
            let item = ordered[index]
            guard let newIndex = reordered.firstIndex(of: item) else { continue }
            if newIndex < enabledCount {
                enabled.insert(item)
            } else {
                enabled.remove(item)
            }
        }

        return (reordered.filter { enabled.contains($0) },
                reordered.filter { !enabled.contains($0) })
    }

    // MARK: - 面板内容

    /// 设置页里的完整面板顺序: 已显示在前, 未显示在后。
    var orderedPanelCards: [PanelCard] {
        panelCards + hiddenPanelCards
    }

    func isPanelCardEnabled(_ card: PanelCard) -> Bool {
        panelCards.contains(card)
    }

    /// 请求仪表板重新量一次高度(弹出前调用)。
    func refreshDashboard() {
        dashboardRefreshToken &+= 1
    }

    func isPanelCardHalfWidth(_ card: PanelCard) -> Bool {
        halfWidthPanelCards.contains(card)
    }

    /// 切换半宽显示; 两个半宽卡片会在仪表板里并排。
    func setPanelCardHalfWidth(_ card: PanelCard, _ halfWidth: Bool) {
        if halfWidth {
            halfWidthPanelCards.insert(card)
        } else {
            halfWidthPanelCards.remove(card)
        }
    }

    func setPanelCardEnabled(_ card: PanelCard, _ enabled: Bool) {
        if enabled {
            guard !panelCards.contains(card) else { return }
            hiddenPanelCards.removeAll { $0 == card }
            panelCards.append(card)
        } else {
            guard panelCards.contains(card) else { return }
            panelCards.removeAll { $0 == card }
            if !hiddenPanelCards.contains(card) {
                hiddenPanelCards.insert(card, at: 0)
            }
        }
    }

    /// 网格里拖动排序: 把卡片插到目标卡片之前, 并跟随目标卡片的显示状态。
    ///
    /// 格子视图没有 List 的 onMove, 用拖放实现; 拖到已显示的格子前即显示,
    /// 拖到未显示的格子前即隐藏, 与列表里跨分界线拖动的效果一致。
    func movePanelCard(_ card: PanelCard, before target: PanelCard) {
        guard card != target else { return }

        var order = orderedPanelCards
        guard let from = order.firstIndex(of: card),
              let to = order.firstIndex(of: target) else { return }

        let targetEnabled = panelCards.contains(target)
        order.remove(at: from)
        let insertIndex = from < to ? to - 1 : to
        order.insert(card, at: insertIndex)

        var enabled = Set(panelCards)
        if targetEnabled {
            enabled.insert(card)
        } else {
            enabled.remove(card)
        }

        panelCards = order.filter { enabled.contains($0) }
        hiddenPanelCards = order.filter { !enabled.contains($0) }
    }

    /// 拖动排序, 规则与菜单栏一致。
    func movePanelCard(from source: IndexSet, to destination: Int) {
        let result = reorder(ordered: orderedPanelCards,
                             enabledCount: panelCards.count,
                             from: source,
                             to: destination)
        panelCards = result.enabled
        hiddenPanelCards = result.hidden
    }

    // MARK: - 显示方式

    func display(for item: BarItem) -> BarItemDisplay {
        displays[item.rawValue] ?? BarItemDisplay()
    }

    func setDisplay(_ display: BarItemDisplay, for item: BarItem) {
        var value = display
        if value.pie && item.supportsPie {
            // 饼图和走势图互斥
            value.chart = false
        }
        displays[item.rawValue] = value
    }

    /// 切换某一项的一个显示维度。
    func toggle(_ keyPath: WritableKeyPath<BarItemDisplay, Bool>, for item: BarItem) {
        var value = display(for: item)
        value[keyPath: keyPath].toggle()

        if keyPath == \BarItemDisplay.pie, value.pie {
            value.chart = false
        }
        if keyPath == \BarItemDisplay.chart, value.chart {
            value.pie = false
        }
        displays[item.rawValue] = value
    }

    private func persistDisplays() {
        guard let data = try? JSONEncoder().encode(displays) else { return }
        defaults.set(data, forKey: Key.displays.rawValue)
    }
}
