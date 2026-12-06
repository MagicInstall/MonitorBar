//
//  MenuBarContentView.swift
//  MonitorBar
//
//  菜单栏上显示的内容。这个视图会被 ImageRenderer 渲染成 NSImage,
//  设置到 NSStatusItem 的按钮上, 因此需要尽量精简, 并且只使用
//  在离屏渲染下也能正常工作的绘制方式(Text / Image / Path)。
//
//  ⚠️ 宽度必须稳定: 每个指标都放在固定宽度的槽位里, 数字与单位如何变化
//  (37% → 100%、512B/s → 12.3MB/s)都不会改变整体宽度, 否则状态栏会
//  “跳动”, 非常晃眼。文本一律使用等宽字体 + minimumScaleFactor,
//  宁可缩小字号, 也不撑开布局。
//

import SwiftUI

struct MenuBarContentView: View {

    var items: [BarItem]
    var snapshot: Snapshot
    var histories: [BarItem: [Double]]
    var showIcons: Bool
    var showSparkline: Bool
    var colorScheme: ColorScheme

    var body: some View {
        HStack(spacing: 7) {
            ForEach(items, id: \.self) { item in
                itemView(for: item)
                    .frame(width: slotWidth(for: item), height: 22, alignment: .leading)
            }
        }
        .font(.custom("SFCompactText-Regular", size: 10.5))
        .foregroundStyle(.primary)
        .padding(.horizontal, 3)
        .frame(height: 22)
        .environment(\.colorScheme, colorScheme)
    }

    // MARK: - 固定宽度的槽位

    /// 图标占位宽度
    private let iconWidth: CGFloat = 13

    /// 走势图: 正方形, 高度与网络两行文字的可视高度一致
    private let sparkSize: CGFloat = 20

    private func slotWidth(for item: BarItem) -> CGFloat {
        var width: CGFloat = 0
        if showIcons { width += iconWidth + 2 }
        if showSparkline, supportsSparkline(item) { width += sparkSize + 3 }

        switch item {
        case .cpuPercent, .memoryPercent:
            width += 22
        case .networkSpeed, .diskActivity:
            width += 54
        case .cpuTemperature, .gpuTemperature:
            width += 20
        case .fanSpeed:
            width += 25
        }
        return width
    }

    @ViewBuilder
    private func itemView(for item: BarItem) -> some View {
        HStack(spacing: 2) {
            if showIcons {
                Image(systemName: item.symbolName)
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: iconWidth)
            }

            if showSparkline, supportsSparkline(item) {
                Sparkline(values: histories[item] ?? [],
                          maxValue: sparklineMaximum(for: item),
                          color: .primary.opacity(0.9),
                          lineWidth: 1)
                    .frame(width: sparkSize, height: sparkSize)
                    .background(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(Color.primary.opacity(0.10))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .stroke(Color.primary.opacity(0.35), lineWidth: 0.5)
                    )
                    .clipped()
            }

            valueView(for: item)
        }
    }

    @ViewBuilder
    private func valueView(for item: BarItem) -> some View {
        if item == .networkSpeed {
            twoLineValues(up: snapshot.network.uploadBytesPerSecond,
                          down: snapshot.network.downloadBytesPerSecond)
        } else if item == .diskActivity {
            twoLineValues(up: snapshot.disk.writeBytesPerSecond,
                          down: snapshot.disk.readBytesPerSecond)
        } else {
            Text(valueText(for: item))
                .font(.custom("SFCompactText-Medium", size: 11))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// 两行数值块(网络 / 磁盘共用)。
    ///
    /// 三列: 箭头(上下对齐) | 数字(右对齐) | 单位(左对齐)。
    /// 这样走势图离第一列只有 2–3pt, 不会被右对齐留出的空白推远。
    private func twoLineValues(up: Double, down: Double) -> some View {
        let upValue = MenuBarNumber.speed(up)
        let downValue = MenuBarNumber.speed(down)

        return HStack(alignment: .center, spacing: 0) {
            VStack(spacing: lineSpacing) {
                Text("↑")
                Text("↓")
            }
            .frame(width: 8)

            VStack(alignment: .trailing, spacing: lineSpacing) {
                Text(upValue.number)
                Text(downValue.number)
            }
            .frame(width: 22, alignment: .trailing)

            VStack(alignment: .leading, spacing: lineSpacing) {
                Text(upValue.unit)
                Text(downValue.unit)
            }
            .frame(width: 24, alignment: .leading)
        }
        .font(.custom("SFCompactText-Regular", size: 10.5))
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    // MARK: - 数值格式

    /// 网络两行的行距(负值让两行更紧凑)
    private var lineSpacing: CGFloat { -0.5 }

    private func valueText(for item: BarItem) -> String {
        switch item {
        case .cpuPercent:
            return Format.percentNumber(snapshot.cpu.total) + "%"

        case .memoryPercent:
            return Format.percentNumber(snapshot.memory.usedFraction) + "%"

        case .networkSpeed:
            // 网络走专用布局(箭头 / 数字 / 单位三列), 这里不会用到。
            return ""

        case .diskActivity:
            return "R" + MenuBarNumber.bytes(snapshot.disk.readBytesPerSecond)
                + " W" + MenuBarNumber.bytes(snapshot.disk.writeBytesPerSecond)

        case .cpuTemperature:
            guard let value = snapshot.cpuTemperature else { return "—" }
            return Format.temperatureShort(value)

        case .gpuTemperature:
            guard let value = snapshot.gpuTemperature else { return "—" }
            return Format.temperatureShort(value)

        case .fanSpeed:
            guard let fan = snapshot.fans.first else { return "—" }
            return String(format: "%.0f", fan.rpm)
        }
    }

    /// 所有指标都显示走势图。
    private func supportsSparkline(_ item: BarItem) -> Bool { true }

    private func sparklineMaximum(for item: BarItem) -> Double? {
        switch item {
        case .cpuPercent, .memoryPercent:
            return 1
        default:
            let values = histories[item] ?? []
            return max(values.max() ?? 1, 1)
        }
    }
}

// MARK: - 菜单栏专用紧凑格式

enum MenuBarNumber {

    /// 速率拆成「数字 + 单位」两部分。
    ///
    /// 数字固定为 `xy.z`(最多 4 个字符): 小于 10 时省略十位的 0(0.0、4.6),
    /// 档位不合适时靠单位变化表示量级(42.0KB/s、0.7MB/s)。
    static func speed(_ value: Double) -> (number: String, unit: String) {
        let units = ["B/s", "KB/s", "MB/s", "GB/s", "TB/s"]
        var number = (value.isFinite && value > 0) ? value : 0
        var index = 0

        while index < units.count - 1 {
            let text = String(format: "%.1f", number)
            if text.count <= 4 { break }
            number /= 1000
            index += 1
        }
        return (String(format: "%.1f", number), units[index])
    }

    /// 字节数: 635K、1.2M —— 不带空格。
    static func bytes(_ value: Double) -> String {
        guard value.isFinite, value >= 0 else { return "—" }
        return compact(value)
    }

    private static func compact(_ value: Double) -> String {
        var number = value
        var index = 0
        let units = ["", "K", "M", "G", "T"]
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
            digits = 1
        }
        return String(format: "%.\(digits)f", number) + units[index]
    }
}
