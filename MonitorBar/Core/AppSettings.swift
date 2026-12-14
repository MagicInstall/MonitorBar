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

    // 成对的两行数值块: 同一项里放两个相关读数, 复用网络/磁盘的两行样式。
    case cpuGpuTemperature
    case cpuCoreUsage
    case diskCapacity
    case cpuUsageTemperature
    case cpuTemperatureFan
    case powerFan

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cpuPercent: return L.t("item.cpuUsage")
        case .memoryPercent: return L.t("item.memoryUsage")
        case .networkSpeed: return L.t("item.network")
        case .diskActivity: return L.t("item.diskIO")
        case .cpuTemperature: return L.t("item.cpuTemperature")
        case .gpuTemperature: return L.t("item.gpuTemperature")
        case .fanSpeed: return L.t("item.fan")
        case .cpuGpuTemperature: return L.t("item.cpuGpuTemperature")
        case .cpuCoreUsage: return L.t("item.cpuCoreUsage")
        case .diskCapacity: return L.t("item.diskCapacity")
        case .cpuUsageTemperature: return L.t("item.cpuUsageTemperature")
        case .cpuTemperatureFan: return L.t("item.cpuTemperatureFan")
        case .powerFan: return L.t("item.powerFan")
        }
    }

    var symbolName: String {
        switch self {
        case .cpuPercent: return "cpu"
        case .memoryPercent: return "memorychip"
        case .networkSpeed: return "network"
        case .diskActivity: return "internaldrive"
        case .cpuTemperature: return "thermometer.medium"
        case .gpuTemperature: return "thermometer.medium"
        case .fanSpeed: return "fan"
        case .cpuGpuTemperature: return "thermometer.medium"
        case .cpuCoreUsage: return "cpu"
        case .diskCapacity: return "internaldrive"
        case .cpuUsageTemperature: return "cpu"
        case .cpuTemperatureFan: return "thermometer.medium"
        case .powerFan: return "bolt"
        }
    }

    /// 是否支持「方形饼图」这种图表形式(目前只有内存)。
    var supportsPie: Bool { self == .memoryPercent }

    /// 设置页和隐藏列表使用的固定类型顺序。
    ///
    /// CPU → 内存 → 网络 → 磁盘 → 温度 → 风扇 → 功耗;
    /// 同类型内先基础项, 再细分/组合项。未显示项永远按这个顺序排列,
    /// 某个已显示项被取消勾选或拖到下方后会回到这里对应的固定位置。
    static let typeOrder: [BarItem] = [
        .cpuPercent,
        .cpuCoreUsage,
        .cpuUsageTemperature,
        .memoryPercent,
        .networkSpeed,
        .diskActivity,
        .diskCapacity,
        .cpuTemperature,
        .gpuTemperature,
        .cpuGpuTemperature,
        .cpuTemperatureFan,
        .fanSpeed,
        .powerFan,
    ]

    /// 成对指标是否显示第二根柱状图(右图)。
    var hasSecondaryChart: Bool {
        switch self {
        case .cpuGpuTemperature, .cpuCoreUsage,
             .cpuUsageTemperature, .cpuTemperatureFan, .powerFan:
            return true
        default:
            return false
        }
    }

    /// 两根柱状图在设置页里的名称, 顺序与标题一致: 左图、右图。
    var chartPairNames: (String, String) {
        switch self {
        case .cpuGpuTemperature:
            return ("CPU", "GPU")
        case .cpuCoreUsage:
            return (L.t("core.performance"), L.t("core.efficiency"))
        case .diskCapacity:
            return (L.t("menuBar.usedLong"), L.t("menuBar.freeLong"))
        case .cpuUsageTemperature:
            return (L.t("menuBar.cpuUsageLong"), L.t("item.cpuTemperature"))
        case .cpuTemperatureFan:
            return (L.t("item.cpuTemperature"), L.t("item.fan"))
        case .powerFan:
            return (L.t("item.power"), L.t("item.fan"))
        default:
            return (title, "")
        }
    }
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
    case cpuProcesses
    case memoryProcesses

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cpu: return "CPU"
        case .memory: return L.t("item.memory")
        case .network: return L.t("item.network")
        case .disk: return L.t("item.disk")
        case .thermal: return L.t("item.thermal")
        case .fan: return L.t("item.fan")
        case .power: return L.t("item.power")
        case .cpuProcesses: return L.t("dashboard.topCPUProcesses")
        case .memoryProcesses: return L.t("dashboard.topMemoryProcesses")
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
        case .cpuProcesses: return "cpu"
        case .memoryProcesses: return "memorychip"
        }
    }

    /// 风扇和功耗固定为半宽卡片, 不提供「整宽」选项。
    var isHalfWidthOnly: Bool {
        self == .fan || self == .power
    }
}

/// 单个菜单栏组件的显示方式。
struct BarItemDisplay: Codable, Equatable {
    /// 是否显示 SF Symbol 图标
    var icon: Bool = true
    /// 是否显示走势图(饼图)
    var chart: Bool = true
    /// 成对指标的第二根柱状图(右图); 单项指标忽略。
    /// 默认关闭, 避免升级后每项突然多出 20pt 图表把菜单栏挤到溢出。
    var secondaryChart: Bool = false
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
         leadingGap: Bool = false,
         secondaryChart: Bool = false) {
        self.icon = icon
        self.chart = chart
        self.value = value
        self.pie = pie
        self.leadingGap = leadingGap
        self.secondaryChart = secondaryChart
    }

    private enum CodingKeys: String, CodingKey {
        case icon, chart, secondaryChart, value, pie, leadingGap
    }

    /// 手写解码, 让新加的 `leadingGap` 对旧版本保存的 JSON 保持兼容:
    /// 旧数据里没有这个键, 按 false 处理, 不能因为缺键就把整份显示设置丢掉。
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        icon = try container.decodeIfPresent(Bool.self, forKey: .icon) ?? true
        chart = try container.decodeIfPresent(Bool.self, forKey: .chart) ?? true
        secondaryChart = try container.decodeIfPresent(Bool.self, forKey: .secondaryChart) ?? false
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
        case temperatureUnit = "TemperatureUnit"
    }

    /// 刷新间隔(秒)
    @Published var refreshInterval: Double {
        didSet { defaults.set(refreshInterval, forKey: Key.refreshInterval.rawValue) }
    }

    /// 温度显示单位; 新安装默认摄氏, 与界面语言无关。
    @Published var temperatureUnit: TemperatureUnit {
        didSet { defaults.set(temperatureUnit.rawValue, forKey: Key.temperatureUnit.rawValue) }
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

    // MARK: - 温度传感器

    func isSensorPinned(_ key: String) -> Bool {
        pinnedSensors.contains(key)
    }

    func setSensorPinned(_ key: String, _ pinned: Bool) {
        if pinned {
            guard !pinnedSensors.contains(key) else { return }
            pinnedSensors.append(key)
        } else {
            pinnedSensors.removeAll { $0 == key }
        }
    }

    /// 拖动排序: 落点在已固定区内(含分界线)就固定, 落到分界线以下就取消固定;
    /// 未移动的项保持原状态。
    func moveSensors(ordered: [String], enabledCount: Int, from source: IndexSet, to destination: Int) {
        let result = reorder(ordered: ordered,
                             enabledCount: enabledCount,
                             from: source,
                             to: destination)
        pinnedSensors = result.enabled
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

    // MARK: - 新安装默认配置

    /// 第一次启动(或偏好被清空)时使用的配置, 与当前发行版预设一致。
    /// 只要用户保存过对应的键, 就以用户保存的值为准, 因此升级不会覆盖老设置。
    private enum InstallDefaults {
        /// 菜单栏: CPU 走势图 + 网络数值。
        static let barItems: [BarItem] = [.cpuPercent, .networkSpeed]

        /// 仪表板卡片顺序。
        static let panelCards: [PanelCard] = [
            .cpu, .memory, .power, .fan, .disk, .thermal, .network,
            .cpuProcesses, .memoryProcesses,
        ]

        /// 以半宽显示的卡片; 风扇和功耗本来就强制半宽。
        static let halfWidthPanelCards: Set<PanelCard> = [
            .power, .cpuProcesses, .thermal, .disk, .memoryProcesses, .fan,
        ]

        /// 温度卡片默认固定的 SMC 传感器组。
        static let pinnedSensors = [
            "group.heatsink", "group.memory", "group.storage", "group.battery",
        ]

        /// 菜单栏各指标的显示方式; 没列出的指标沿用 `BarItemDisplay()` 的默认值。
        static let displays: [String: BarItemDisplay] = [
            BarItem.cpuPercent.rawValue:
                BarItemDisplay(icon: false, chart: true, value: false),
            BarItem.networkSpeed.rawValue:
                BarItemDisplay(icon: false, chart: false, value: true),
            BarItem.memoryPercent.rawValue:
                BarItemDisplay(icon: false, chart: false, value: false, pie: true),
            BarItem.diskActivity.rawValue:
                BarItemDisplay(icon: false, chart: true, value: true),
            BarItem.diskCapacity.rawValue:
                BarItemDisplay(icon: true, chart: true, value: true, secondaryChart: true),
        ]
    }

    private init() {
        let defaults = UserDefaults.standard

        defaults.register(defaults: [
            Key.refreshInterval.rawValue: 2.0,
            Key.pinnedSensors.rawValue: InstallDefaults.pinnedSensors,
        ])

        refreshInterval = min(10, max(0.5, defaults.double(forKey: Key.refreshInterval.rawValue)))
        temperatureUnit = defaults.string(forKey: Key.temperatureUnit.rawValue)
            .flatMap(TemperatureUnit.init(rawValue:)) ?? .celsius
        // 旧版本固定的是「测点」key; 多测点合并后统一迁移到代表 key, 并去重
        var pinned: [String] = []
        for key in defaults.stringArray(forKey: Key.pinnedSensors.rawValue) ?? [] {
            let merged = TemperatureMonitor.mergedKey(for: key)
            if !pinned.contains(merged) {
                pinned.append(merged)
            }
        }
        pinnedSensors = pinned

        // 显示的组件
        // 区分「从没设置过」和「用户把最后一项也关掉了」:
        // 前者用预设项, 后者保持空数组, 启动后菜单栏显示品牌兜底图标。
        let storedBarItems = defaults.stringArray(forKey: Key.barItems.rawValue)
        var enabled = (storedBarItems ?? [])
            .compactMap { BarItem(rawValue: $0) }
        if storedBarItems == nil {
            enabled = InstallDefaults.barItems
        }
        barItems = enabled

        // 未显示的组件: 没有存过就按固定顺序补齐
        let storedHidden = (defaults.stringArray(forKey: Key.hiddenBarItems.rawValue) ?? [])
            .compactMap { BarItem(rawValue: $0) }
        var hidden = storedHidden.isEmpty
            ? BarItem.allCases.filter { !enabled.contains($0) }
            : storedHidden.filter { !enabled.contains($0) }
        // 升级后新增的指标不在旧版本的隐藏列表里; 补到末尾, 否则设置页看不到它们。
        for item in BarItem.allCases where !enabled.contains(item) && !hidden.contains(item) {
            hidden.append(item)
        }
        hiddenBarItems = Self.sortedHidden(hidden)

        // 左键面板的卡片: 没存过就全部显示, 存过空数组则尊重「全部关闭」。
        var panel: [PanelCard]
        if defaults.object(forKey: Key.panelCards.rawValue) == nil {
            panel = InstallDefaults.panelCards
        } else {
            panel = (defaults.stringArray(forKey: Key.panelCards.rawValue) ?? [])
                .compactMap { PanelCard(rawValue: $0) }
        }
        var hiddenPanel = (defaults.stringArray(forKey: Key.hiddenPanelCards.rawValue) ?? [])
            .compactMap { PanelCard(rawValue: $0) }
            .filter { !panel.contains($0) }

        // 升级后新增的卡片不在旧版本的已显示/隐藏列表里; 默认接到已显示卡片末尾,
        // 否则设置页里完全看不到它们。用户把卡片全部关掉时则接到隐藏区。
        let missingCards = PanelCard.allCases.filter {
            !panel.contains($0) && !hiddenPanel.contains($0)
        }
        if !missingCards.isEmpty {
            if panel.isEmpty {
                hiddenPanel.append(contentsOf: missingCards)
            } else {
                panel.append(contentsOf: missingCards)
            }
        }

        panelCards = panel
        hiddenPanelCards = hiddenPanel
        let storedHalfWidth = defaults.stringArray(forKey: Key.halfWidthPanelCards.rawValue)
        halfWidthPanelCards = Set(
            (storedHalfWidth ?? InstallDefaults.halfWidthPanelCards.map(\.rawValue))
                .compactMap { PanelCard(rawValue: $0) }
        )

        // 每个组件的显示方式
        if let data = defaults.data(forKey: Key.displays.rawValue),
           let decoded = try? JSONDecoder().decode([String: BarItemDisplay].self, from: data) {
            displays = decoded
        } else {
            displays = InstallDefaults.displays
        }
    }

    // MARK: - 顺序与开关

    /// 设置页里的完整顺序: 已显示在前, 未显示在后。
    var orderedItems: [BarItem] {
        barItems + hiddenBarItems
    }

    /// 固定类型顺序里的位置。
    private static func typeIndex(of item: BarItem) -> Int {
        BarItem.typeOrder.firstIndex(of: item) ?? Int.max
    }

    /// 未显示项始终按固定类型顺序排列。
    private static func sortedHidden(_ items: [BarItem]) -> [BarItem] {
        items.sorted { typeIndex(of: $0) < typeIndex(of: $1) }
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
                let index = hiddenBarItems.firstIndex {
                    Self.typeIndex(of: $0) > Self.typeIndex(of: item)
                } ?? hiddenBarItems.endIndex
                hiddenBarItems.insert(item, at: index)
            }
        }
    }

    /// 拖动排序。
    ///
    /// 规则: 落点在「已显示」区内(含与「未显示」区的分界线)的项自动打勾,
    /// 落到分界线以下的自动取消打勾; 未移动的项保持原状态。
    func move(from source: IndexSet, to destination: Int) {
        let result = reorder(ordered: orderedItems,
                             enabledCount: barItems.count,
                             from: source,
                             to: destination)
        barItems = result.enabled
        hiddenBarItems = Self.sortedHidden(result.hidden)
    }

    /// 菜单栏与面板共用的拖动排序逻辑。
    private func reorder<T: Hashable>(ordered: [T],
                                      enabledCount: Int,
                                      from source: IndexSet,
                                      to destination: Int) -> (enabled: [T], hidden: [T]) {
        var reordered = ordered
        reordered.move(fromOffsets: source, toOffset: destination)

        // destination 是落点在原数组里的位置: 分界线在 enabledCount 处,
        // 落在它上面(含分界线)就归入已显示区, 落在下面则归入未显示区。
        //
        // 不能用「移动后的新索引 < 旧 enabledCount」判断: 把未显示项拖到
        // 已显示区最末尾时, 它的新索引正好等于 enabledCount, 会被误判为
        // 仍在未显示区, 导致拖到分界线下方也无法显示。
        let movesIntoEnabled = destination <= enabledCount
        var enabled = Set(ordered.prefix(enabledCount))
        for index in source where ordered.indices.contains(index) {
            let item = ordered[index]
            if movesIntoEnabled {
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
        card.isHalfWidthOnly || halfWidthPanelCards.contains(card)
    }

    /// 切换半宽显示; 两个半宽卡片会在仪表板里并排。
    func setPanelCardHalfWidth(_ card: PanelCard, _ halfWidth: Bool) {
        guard !card.isHalfWidthOnly else { return }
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

    /// 网格里拖动排序: 把卡片插到目标卡片之前或之后, 并跟随目标卡片的显示状态。
    ///
    /// `after` 用来支持「已显示区的最后一项」: 拖到最后一个已显示格子的下半部分时,
    /// 目标仍属于已显示区, 因此卡片会留在已显示区并排到它后面。
    func movePanelCard(_ card: PanelCard, relativeTo target: PanelCard, after: Bool) {
        guard card != target else { return }

        var order = orderedPanelCards
        guard let from = order.firstIndex(of: card),
              let to = order.firstIndex(of: target) else { return }

        let targetEnabled = panelCards.contains(target)
        order.remove(at: from)

        // 目标在移除拖拽项后的新位置。
        let targetIndex = from < to ? to - 1 : to
        let insertIndex = after ? targetIndex + 1 : targetIndex
        order.insert(card, at: min(max(insertIndex, 0), order.count))

        var enabled = Set(panelCards)
        if targetEnabled {
            enabled.insert(card)
        } else {
            enabled.remove(card)
        }

        let newEnabled = order.filter { enabled.contains($0) }
        let newHidden = order.filter { !enabled.contains($0) }
        guard newEnabled != panelCards || newHidden != hiddenPanelCards else { return }
        panelCards = newEnabled
        hiddenPanelCards = newHidden
    }

    /// 兼容旧调用: 插到目标之前。
    func movePanelCard(_ card: PanelCard, before target: PanelCard) {
        movePanelCard(card, relativeTo: target, after: false)
    }

    /// 直接写回面板的两段顺序(拖动取消时恢复原状用)。
    func setPanelOrder(enabled: [PanelCard], hidden: [PanelCard]) {
        guard enabled != panelCards || hidden != hiddenPanelCards else { return }
        panelCards = enabled
        hiddenPanelCards = hidden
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
