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
//  “跳动”, 非常晃眼。文本一律使用最小缩放, 宁可缩小字号, 也不撑开布局。
//

import SwiftUI

struct MenuBarContentView: View {

    var items: [BarItem]
    var snapshot: Snapshot
    var histories: [BarItem: [Double]]
    var displays: [BarItem: BarItemDisplay]
    var colorScheme: ColorScheme

    var body: some View {
        HStack(spacing: 7) {
            ForEach(items, id: \.self) { item in
                itemView(for: item)
                    .frame(width: slotWidth(for: item), height: 22, alignment: .leading)
            }
        }
        .font(.custom("SFCompactText-Medium", size: 10.5))
        .foregroundStyle(.primary)
        .padding(.horizontal, 3)
        .frame(height: 22)
        .environment(\.colorScheme, colorScheme)
    }

    // MARK: - 固定宽度的槽位

    private let iconWidth: CGFloat = 13
    private let chartSize: CGFloat = 20

    private func display(_ item: BarItem) -> BarItemDisplay {
        displays[item] ?? BarItemDisplay()
    }

    /// 是否显示图表位(走势图, 或内存的饼图)。
    private func showsChart(for item: BarItem) -> Bool {
        let options = display(item)
        if item.supportsPie && options.pie { return true }
        return options.chart
    }

    private func slotWidth(for item: BarItem) -> CGFloat {
        let options = display(item)
        var width: CGFloat = 0
        if options.icon { width += iconWidth + 2 }
        if showsChart(for: item) { width += chartSize + 3 }
        if options.value { width += valueWidth(for: item) }
        return max(width, 1)
    }

    private func valueWidth(for item: BarItem) -> CGFloat {
        switch item {
        case .cpuPercent, .memoryPercent: return 22
        case .networkSpeed, .diskActivity: return 54
        case .cpuTemperature, .gpuTemperature: return 20
        case .fanSpeed: return 25
        }
    }

    // MARK: - 单个组件

    @ViewBuilder
    private func itemView(for item: BarItem) -> some View {
        let options = display(item)

        HStack(spacing: 2) {
            if options.icon {
                Image(systemName: item.symbolName)
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: iconWidth)
            }

            if showsChart(for: item) {
                chartView(for: item)
            }

            if options.value {
                valueView(for: item)
            }
        }
    }

    @ViewBuilder
    private func chartView(for item: BarItem) -> some View {
        let options = display(item)

        Group {
            if item == .memoryPercent && options.pie {
                MemoryPie(app: Double(snapshot.memory.app),
                          wired: Double(snapshot.memory.wired),
                          compressed: Double(snapshot.memory.compressed),
                          swap: Double(snapshot.memory.swapUsed),
                          free: Double(max(0, snapshot.memory.total
                                           - snapshot.memory.app
                                           - snapshot.memory.wired
                                           - snapshot.memory.compressed)))
            } else {
                Sparkline(values: histories[item] ?? [],
                          maxValue: sparklineMaximum(for: item),
                          color: .primary.opacity(0.9),
                          lineWidth: 1)
            }
        }
        .frame(width: chartSize, height: chartSize)
        .background(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color.primary.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .stroke(Color.primary.opacity(0.35), lineWidth: 0.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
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

    private var lineSpacing: CGFloat { -0.5 }

    private func valueText(for item: BarItem) -> String {
        switch item {
        case .cpuPercent:
            return Format.percentNumber(snapshot.cpu.total) + "%"

        case .memoryPercent:
            return Format.percentNumber(snapshot.memory.usedFraction) + "%"

        case .networkSpeed, .diskActivity:
            return ""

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
        } else {
            digits = 1
        }
        return String(format: "%.\(digits)f", number) + units[index]
    }
}
