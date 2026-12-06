//
//  MenuBarContentView.swift
//  MonitorBar
//
//  菜单栏上显示的内容。这个视图会被 ImageRenderer 渲染成 NSImage,
//  设置到 NSStatusItem 的按钮上, 因此需要尽量精简, 并且只使用
//  在离屏渲染下也能正常工作的绘制方式(Text / Image / Path)。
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
        HStack(spacing: 9) {
            ForEach(items, id: \.self) { item in
                itemView(for: item)
            }
        }
        .font(.system(size: 11.5, weight: .medium, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(.primary)
        .padding(.horizontal, 3)
        .frame(height: 22)
        .environment(\.colorScheme, colorScheme)
    }

    @ViewBuilder
    private func itemView(for item: BarItem) -> some View {
        HStack(spacing: 3) {
            if showIcons {
                Image(systemName: item.symbolName)
                    .font(.system(size: 10.5, weight: .semibold))
            }

            if showSparkline,
               let values = histories[item],
               values.count > 2,
               supportsSparkline(item) {
                Sparkline(values: values,
                          maxValue: sparklineMaximum(for: item, values: values),
                          color: .primary.opacity(0.85),
                          lineWidth: 1)
                    .frame(width: 22, height: 9)
            }

            Text(valueText(for: item))
        }
    }

    private func supportsSparkline(_ item: BarItem) -> Bool {
        switch item {
        case .cpuPercent, .memoryPercent, .networkSpeed, .diskActivity:
            return true
        case .cpuTemperature, .gpuTemperature, .fanSpeed:
            return false
        }
    }

    private func sparklineMaximum(for item: BarItem, values: [Double]) -> Double? {
        switch item {
        case .cpuPercent, .memoryPercent:
            return 1
        default:
            return max(values.max() ?? 1, 1)
        }
    }

    private func valueText(for item: BarItem) -> String {
        switch item {
        case .cpuPercent:
            return Format.percentNumber(snapshot.cpu.total) + "%"

        case .memoryPercent:
            return Format.percentNumber(snapshot.memory.usedFraction) + "%"

        case .networkSpeed:
            let up = Format.compactBytes(snapshot.network.uploadBytesPerSecond)
            let down = Format.compactBytes(snapshot.network.downloadBytesPerSecond)
            return "↓\(down)↑\(up)"

        case .diskActivity:
            let read = Format.compactBytes(snapshot.disk.readBytesPerSecond)
            let write = Format.compactBytes(snapshot.disk.writeBytesPerSecond)
            return "R\(read) W\(write)"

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
}
