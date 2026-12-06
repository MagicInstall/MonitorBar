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
        case .cpuPercent: return "CPU 占用率"
        case .memoryPercent: return "内存占用率"
        case .networkSpeed: return "网络速率"
        case .diskActivity: return "磁盘活动"
        case .cpuTemperature: return "CPU 温度"
        case .gpuTemperature: return "GPU 温度"
        case .fanSpeed: return "风扇转速"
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
        case showPerCoreMenu = "ShowPerCoreMenu"
        case pinnedSensors = "PinnedSensors"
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

    @Published var showPerCoreMenu: Bool {
        didSet { defaults.set(showPerCoreMenu, forKey: Key.showPerCoreMenu.rawValue) }
    }

    /// 用户固定在面板中的 SMC 传感器 key
    @Published var pinnedSensors: [String] {
        didSet { defaults.set(pinnedSensors, forKey: Key.pinnedSensors.rawValue) }
    }

    private init() {
        let defaults = UserDefaults.standard

        defaults.register(defaults: [
            Key.refreshInterval.rawValue: 2.0,
            Key.showPerCoreMenu.rawValue: true,
            Key.pinnedSensors.rawValue: ["Tp09", "Tg0f"],
        ])

        refreshInterval = min(10, max(0.5, defaults.double(forKey: Key.refreshInterval.rawValue)))
        showPerCoreMenu = defaults.bool(forKey: Key.showPerCoreMenu.rawValue)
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
        let before = orderedItems
        let enabledCount = barItems.count
        var reordered = before
        reordered.move(fromOffsets: source, toOffset: destination)

        var enabled = Set(barItems)
        for index in source where before.indices.contains(index) {
            let item = before[index]
            guard let newIndex = reordered.firstIndex(of: item) else { continue }
            if newIndex < enabledCount {
                enabled.insert(item)
            } else {
                enabled.remove(item)
            }
        }

        barItems = reordered.filter { enabled.contains($0) }
        hiddenBarItems = reordered.filter { !enabled.contains($0) }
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
