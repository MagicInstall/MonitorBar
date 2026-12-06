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
}

@MainActor
final class AppSettings: ObservableObject {

    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    private enum Key: String {
        case refreshInterval = "RefreshInterval"
        case barItems = "BarItems"
        case showIcons = "ShowIcons"
        case showSparkline = "ShowSparkline"
        case showPerCoreMenu = "ShowPerCoreMenu"
        case pinnedSensors = "PinnedSensors"
    }

    /// 刷新间隔(秒)
    @Published var refreshInterval: Double {
        didSet { defaults.set(refreshInterval, forKey: Key.refreshInterval.rawValue) }
    }

    /// 菜单栏显示哪些组件, 顺序即显示顺序
    @Published var barItems: [BarItem] {
        didSet { defaults.set(barItems.map(\.rawValue), forKey: Key.barItems.rawValue) }
    }

    @Published var showIcons: Bool {
        didSet { defaults.set(showIcons, forKey: Key.showIcons.rawValue) }
    }

    @Published var showSparkline: Bool {
        didSet { defaults.set(showSparkline, forKey: Key.showSparkline.rawValue) }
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
            Key.barItems.rawValue: [BarItem.cpuPercent.rawValue,
                                    BarItem.memoryPercent.rawValue,
                                    BarItem.networkSpeed.rawValue],
            Key.showIcons.rawValue: true,
            Key.showSparkline.rawValue: true,
            Key.showPerCoreMenu.rawValue: true,
            Key.pinnedSensors.rawValue: ["Tp09", "Tg0f"],
        ])

        refreshInterval = min(10, max(0.5, defaults.double(forKey: Key.refreshInterval.rawValue)))
        showIcons = defaults.bool(forKey: Key.showIcons.rawValue)
        showSparkline = defaults.bool(forKey: Key.showSparkline.rawValue)
        showPerCoreMenu = defaults.bool(forKey: Key.showPerCoreMenu.rawValue)

        let stored = defaults.stringArray(forKey: Key.barItems.rawValue) ?? []
        var items = stored.compactMap { BarItem(rawValue: $0) }
        if items.isEmpty {
            items = [.cpuPercent, .memoryPercent, .networkSpeed]
        }
        barItems = items

        pinnedSensors = defaults.stringArray(forKey: Key.pinnedSensors.rawValue) ?? []
    }

    /// 切换菜单栏组件的显示状态。
    func toggleBarItem(_ item: BarItem, enabled: Bool) {
        if enabled {
            if !barItems.contains(item) { barItems.append(item) }
        } else {
            barItems.removeAll { $0 == item }
        }
    }

    func isBarItemEnabled(_ item: BarItem) -> Bool {
        barItems.contains(item)
    }

    /// 拖动排序
    func moveBarItem(from source: IndexSet, to destination: Int) {
        barItems.move(fromOffsets: source, toOffset: destination)
    }
}
