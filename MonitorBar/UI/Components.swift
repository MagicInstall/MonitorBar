//
//  Components.swift
//  MonitorBar
//
//  界面通用组件: 迷你折线图、进度条、卡片、数值标签。
//

import SwiftUI

// MARK: - 颜色

enum MeterColor {
    static func forUsage(_ fraction: Double) -> Color {
        if fraction < 0.6 { return .green }
        if fraction < 0.85 { return .orange }
        return .red
    }
}

// MARK: - 迷你折线图

struct Sparkline: View {
    var values: [Double]
    var maxValue: Double? = nil
    var color: Color = .accentColor
    var lineWidth: CGFloat = 1.4
    var showsFill: Bool = false

    /// 曲线下方的「实心」填充不透明度(nil = 不填充)。
    ///
    /// 与 `showsFill` 的渐变填充二选一: 菜单栏用纯色实心, 面板大图继续用渐变。
    /// 填充画在时间刻度下面、折线上面, 所以刻度不会被填色盖住。
    var solidFillOpacity: Double? = nil

    /// 时间刻度: 每隔 `tickInterval` 个采样画一条竖线。
    ///
    /// 竖线的位置锚定在「全局采样序号」`newestIndex` 上, 而不是 `values` 的
    /// 数组下标。这样每追加一个采样, 所有竖线都会真的向左移动一格:
    /// 即使数据是一条完全水平的直线(左右平移后像素一模一样), 也能从
    /// 刻度的移动看出时间在前进。
    var newestIndex: Int = -1
    var tickInterval: Int = 0

    var body: some View {
        GeometryReader { geometry in
            let points = normalizedPoints(in: geometry.size)

            ZStack {
                if let solidFillOpacity, points.count > 1 {
                    areaPath(in: geometry.size, points: points)
                        .fill(color.opacity(solidFillOpacity))
                } else if showsFill, points.count > 1 {
                    areaPath(in: geometry.size, points: points)
                        .fill(
                            LinearGradient(colors: [color.opacity(0.35), color.opacity(0.02)],
                                           startPoint: .top,
                                           endPoint: .bottom)
                        )
                }

                if tickInterval > 0, points.count > 1 {
                    tickGrid(in: geometry.size)
                        .stroke(color.opacity(0.30),
                                style: StrokeStyle(lineWidth: 0.5, lineCap: .butt))
                }

                Path { path in
                    guard points.count > 1 else { return }
                    path.move(to: points[0])
                    for point in points.dropFirst() { path.addLine(to: point) }
                }
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            }
        }
        .drawingGroup()
    }

    private func normalizedPoints(in size: CGSize) -> [CGPoint] {
        guard values.count > 1, size.width > 0, size.height > 0 else { return [] }

        let upper: Double
        if let maxValue, maxValue > 0 {
            upper = maxValue
        } else {
            upper = max(values.max() ?? 1, 0.0001)
        }

        let step = size.width / CGFloat(values.count - 1)
        return values.enumerated().map { index, value in
            let ratio = max(0, min(1, value / upper))
            return CGPoint(x: CGFloat(index) * step,
                           y: size.height - CGFloat(ratio) * size.height)
        }
    }

    /// 折线下方的面积闭合路径: 折线 + 底边, 用于实心/渐变填充。
    private func areaPath(in size: CGSize, points: [CGPoint]) -> Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: size.height))
            for point in points { path.addLine(to: point) }
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.closeSubpath()
        }
    }

    /// 时间刻度线: 每隔 `tickInterval` 个真实采样画一根竖线。
    ///
    /// 关键是用「全局采样序号」判断, 而不是当前数组下标:
    /// 对每个下标 index, 它在时间轴上的绝对序号是
    ///   newestIndex - (values.count - 1 - index)
    /// 只有绝对序号能被 tickInterval 整除时才画。窗口左移一格后,
    /// 同一根刻度的 x 坐标就少了一格 —— 刻度跟着时间往左走。
    private func tickGrid(in size: CGSize) -> Path {
        var path = Path()
        guard tickInterval > 0, newestIndex >= 0, values.count > 1 else { return path }

        let step = size.width / CGFloat(values.count - 1)
        for index in values.indices {
            let absoluteIndex = newestIndex - (values.count - 1 - index)
            guard absoluteIndex >= 0, absoluteIndex % tickInterval == 0 else { continue }
            let x = CGFloat(index) * step
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: size.height))
        }
        return path
    }
}

// MARK: - 进度条

struct LevelBar: View {
    var fraction: Double
    var color: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(color.opacity(0.18))
                Capsule()
                    .fill(color)
                    .frame(width: max(0, min(1, fraction)) * geometry.size.width)
            }
        }
        .frame(height: height)
    }
}

// MARK: - 卡片

struct MetricCard<Content: View>: View {
    var title: String
    var symbol: String
    var subtitle: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }
            content()
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.55))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }
}

// MARK: - 数值

/// 大号数值 + 单位
struct MetricValue: View {
    var value: String
    var unit: String? = nil
    var color: Color = .primary
    var size: CGFloat = 22

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(value)
                .font(.system(size: size, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(color)
            if let unit {
                Text(unit)
                    .font(.system(size: size * 0.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// 键值行
struct DetailRow: View {
    var label: String
    var value: String
    var valueColor: Color = .primary

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(valueColor)
        }
    }
}

// MARK: - 内存方形饼图

/// 内存构成饼图: 应用 / 联动 / 压缩 / 交换 / 空闲, 按比例分片。
struct MemoryPie: View {

    var app: Double
    var wired: Double
    var compressed: Double
    var swap: Double
    var free: Double

    private var segments: [(value: Double, color: Color)] {
        let raw: [(Double, Color)] = [
            (max(0, app), .blue),
            (max(0, wired), .orange),
            (max(0, compressed), .purple),
            (max(0, swap), .red),
            (max(0, free), Color.primary.opacity(0.15)),
        ]
        let total = raw.reduce(0) { $0 + $1.0 }
        guard total > 0 else { return [] }
        return raw.map { (value: $0.0 / total, color: $0.1) }
    }

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let rect = CGRect(x: (geometry.size.width - side) / 2,
                              y: (geometry.size.height - side) / 2,
                              width: side,
                              height: side)
            let slices = segments

            if slices.count <= 1 {
                Circle()
                    .fill(slices.first?.color ?? Color.primary.opacity(0.15))
                    .padding(side * 0.02)
            } else {
                ZStack {
                    ForEach(Array(slices.enumerated()), id: \.offset) { entry in
                        piePath(start: startFraction(of: entry.offset, in: slices),
                                end: startFraction(of: entry.offset, in: slices) + entry.element.value,
                                in: rect)
                            .fill(entry.element.color)
                    }
                }
            }
        }
    }

    private func startFraction(of index: Int, in slices: [(value: Double, color: Color)]) -> Double {
        slices.prefix(index).reduce(0) { $0 + $1.value }
    }

    private func piePath(start: Double, end: Double, in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2

        var path = Path()
        path.move(to: center)
        path.addArc(center: center,
                    radius: radius,
                    startAngle: .degrees(-90 + start * 360),
                    endAngle: .degrees(-90 + end * 360),
                    clockwise: false)
        path.closeSubpath()
        return path
    }
}
