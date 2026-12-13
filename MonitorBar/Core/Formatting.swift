//
//  Formatting.swift
//  MonitorBar
//

import Foundation

/// 温度显示单位。
///
/// 传感器采样、历史曲线与高温告警阈值始终使用摄氏; 这里只负责把摄氏值
/// 换算成界面显示单位, 避免数据层出现两种单位。
enum TemperatureUnit: String, CaseIterable, Identifiable {
    case celsius
    case fahrenheit

    var id: String { rawValue }

    /// 仪表板 / 设置页里的单位符号。
    var symbol: String { self == .celsius ? "°C" : "°F" }

    func value(fromCelsius celsius: Double) -> Double {
        switch self {
        case .celsius: return celsius
        case .fahrenheit: return celsius * 9 / 5 + 32
        }
    }
}

enum Format {

    /// 1.23 GB/s 这种带单位的速度字符串。
    static func bytesPerSecond(_ value: Double) -> String {
        guard value.isFinite else { return "—" }
        return byteString(value) + "/s"
    }

    /// 1.23 GB 这种容量字符串。
    static func byteString(_ value: Double) -> String {
        guard value.isFinite, value >= 0 else { return "—" }
        let units = ["B", "KB", "MB", "GB", "TB", "PB"]
        var number = value
        var index = 0
        while number >= 1000, index < units.count - 1 {
            number /= 1000
            index += 1
        }
        let digits: Int
        if index == 0 {
            digits = 0
        } else if number >= 100 {
            digits = 0
        } else if number >= 10 {
            digits = 1
        } else {
            digits = 2
        }
        return String(format: "%.\(digits)f %@", number, units[index])
    }

    /// 进程内存占用: 最小单位固定为 KB, 不出现 B。
    ///
    /// 进程的 phys_footprint 可能只有几百字节, 按通用 byteString 会显示成
    /// 「512 B」; 进程卡片统一从 KB 起算, 更大的值仍沿用 MB / GB。
    static func processMemory(_ bytes: UInt64) -> String {
        let value = Double(bytes)
        if value < 1_000_000 {
            let kb = value / 1000
            if kb >= 100 {
                return String(format: "%.0f KB", kb)
            }
            return String(format: "%.1f KB", kb)
        }
        return byteString(value)
    }

    static func percent(_ fraction: Double, decimals: Int = 0) -> String {
        guard fraction.isFinite else { return "—" }
        return String(format: "%.\(decimals)f%%", max(0, min(1, fraction)) * 100)
    }

    /// 不带百分号的数值(用于菜单栏)。
    static func percentNumber(_ fraction: Double, decimals: Int = 0) -> String {
        guard fraction.isFinite else { return "—" }
        return String(format: "%.\(decimals)f", max(0, min(1, fraction)) * 100)
    }

    /// 进程 CPU 占用: 不封顶到 100%, 多线程进程可以超过 100%。
    static func cpuPercent(_ fraction: Double) -> String {
        guard fraction.isFinite else { return "—" }
        let percent = max(0, fraction) * 100
        if percent < 10 {
            return String(format: "%.1f%%", percent)
        }
        return String(format: "%.0f%%", percent)
    }

    static func temperature(_ celsius: Double, unit: TemperatureUnit) -> String {
        guard celsius.isFinite else { return "—" }
        return String(format: "%.1f\(unit.symbol)", unit.value(fromCelsius: celsius))
    }

    /// 菜单栏槽位宽度固定, 短格式只保留度符号; 具体单位在设置页与仪表板中显示。
    static func temperatureShort(_ celsius: Double, unit: TemperatureUnit) -> String {
        guard celsius.isFinite else { return "—" }
        return String(format: "%.0f°", unit.value(fromCelsius: celsius))
    }

    static func rpm(_ value: Double) -> String {
        guard value.isFinite else { return "—" }
        return String(format: "%.0f rpm", value)
    }

    static func watts(_ value: Double) -> String {
        guard value.isFinite else { return "—" }
        return String(format: "%.1f W", value)
    }

    static func load(_ values: [Double]) -> String {
        guard values.count >= 3 else { return "—" }
        return String(format: "%.2f %.2f %.2f", values[0], values[1], values[2])
    }

    static func uptime(_ interval: TimeInterval) -> String {
        let minutes = Int(interval) / 60
        let hours = minutes / 60
        let days = hours / 24
        if days > 0 { return L.f("uptime.daysHours", days, hours % 24) }
        if hours > 0 { return L.f("uptime.hoursMinutes", hours, minutes % 60) }
        return L.f("uptime.minutes", minutes)
    }
}

extension Format {
    /// 紧凑的字节数(不带空格), 用于菜单栏: 1.2M / 635K。
    static func compactBytes(_ value: Double) -> String {
        guard value.isFinite, value >= 0 else { return "—" }
        let units = ["B", "K", "M", "G", "T"]
        var number = value
        var index = 0
        while number >= 1000, index < units.count - 1 {
            number /= 1000
            index += 1
        }
        if index == 0 {
            return String(format: "%.0f%@", number, units[index])
        }
        if number >= 100 {
            return String(format: "%.0f%@", number, units[index])
        }
        return String(format: "%.1f%@", number, units[index])
    }
}
