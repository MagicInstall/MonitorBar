//
//  Formatting.swift
//  MonitorBar
//

import Foundation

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

    static func percent(_ fraction: Double, decimals: Int = 0) -> String {
        guard fraction.isFinite else { return "—" }
        return String(format: "%.\(decimals)f%%", max(0, min(1, fraction)) * 100)
    }

    /// 不带百分号的数值(用于菜单栏)。
    static func percentNumber(_ fraction: Double, decimals: Int = 0) -> String {
        guard fraction.isFinite else { return "—" }
        return String(format: "%.\(decimals)f", max(0, min(1, fraction)) * 100)
    }

    static func temperature(_ celsius: Double) -> String {
        guard celsius.isFinite else { return "—" }
        return String(format: "%.1f°C", celsius)
    }

    static func temperatureShort(_ celsius: Double) -> String {
        guard celsius.isFinite else { return "—" }
        return String(format: "%.0f°", celsius)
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
        if days > 0 { return "\(days) 天 \(hours % 24) 小时" }
        if hours > 0 { return "\(hours) 小时 \(minutes % 60) 分钟" }
        return "\(minutes) 分钟"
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
