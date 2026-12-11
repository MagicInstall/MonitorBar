//
//  CoreUsageViews.swift
//  MonitorBar
//
//  每个 CPU 核心的使用率显示, 用于仪表板的 CPU 卡片。
//

import SwiftUI
import Combine

// MARK: - 单核一行

struct CoreUsageRow: View {
    var core: CPUCore
    var compact: Bool = false

    private var label: String {
        "\(core.kind.shortName)\(core.indexInKind)"
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: compact ? 9.5 : 10.5,
                              weight: .semibold,
                              design: .rounded))
                .foregroundStyle(.secondary)
                .frame(width: compact ? 20 : 24, alignment: .leading)

            LevelBar(fraction: core.usage,
                     color: MeterColor.forUsage(core.usage),
                     height: compact ? 4 : 6)

            Text(Format.percent(core.usage))
                .font(.system(size: compact ? 9.5 : 10.5, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: compact ? 30 : 34, alignment: .trailing)
        }
    }
}

// MARK: - 面板里的核心网格

struct CoreGrid: View {
    var cores: [CPUCore]
    private let columns = [GridItem(.flexible(), spacing: 12),
                           GridItem(.flexible(), spacing: 12)]

    /// 显示顺序: 性能核(P)在前, 能效核(E)在后。
    ///
    /// 系统给出的核心顺序是 E 在前, 但面板里更关心性能核的负载;
    /// 同类核心内部保持原有顺序(P1/P2… 或 E1/E2…)。
    private var orderedCores: [CPUCore] {
        cores.filter { $0.kind == .performance } + cores.filter { $0.kind == .efficiency }
    }

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 5) {
            ForEach(orderedCores) { core in
                CoreUsageRow(core: core, compact: true)
            }
        }
    }
}
