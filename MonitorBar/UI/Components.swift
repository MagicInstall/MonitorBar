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

    /// 曲线下方是否用「和曲线相同的颜色」填满。
    ///
    /// 填充不透明, 与折线同色, 合起来就是一个实心面积图。
    /// 与 `showsFill` 的渐变填充二选一; 同时打开时以实心填充为准。
    var showsSolidFill: Bool = false

    /// 用柱状(阶梯)显示, 不再用折线连接采样点。
    ///
    /// 每根柱子占满一个采样槽, 相邻柱子的高度差形成竖直台阶;
    /// 柱子之间没有缝隙, 拼起来就是一块阶梯状的实心面积。
    /// 打开时忽略 `showsSolidFill` / `showsFill` 和折线。
    var showsBars: Bool = false

    /// 图表四周的圆角半径(0 = 直角)。
    ///
    /// 填充/柱体与折线都会被裁到这个圆角矩形里, 所以底部两个角也是圆的;
    /// 顶部的两个角由 `showsTopBorder` 的边框圆角负责。
    var cornerRadius: CGFloat = 0

    /// 顶部「冖」形上边框。
    ///
    /// 横线贴着图表顶部, 左右两条竖线从圆角处向下延伸, 分别停在
    /// 「最左 / 最右采样点正上方 borderGap」的位置 —— 所以两条竖线的
    /// 长度会随首尾采样值动态变化, 且不会和曲线/填充连在一起。
    var showsTopBorder: Bool = false
    var borderWidth: CGFloat = 0.5
    var borderGap: CGFloat = 1

    var body: some View {
        GeometryReader { geometry in
            // 曲线/填充与「冖」形边框同宽, 都占到图表的最左/最右边缘。
            let points = normalizedPoints(in: geometry.size)

            ZStack {
                // 面积/柱体 + 折线裁成圆角; 底部的两个圆角就来自这里。
                Group {
                    if showsBars, points.count > 1 {
                        barsPath(in: geometry.size, points: points)
                            .fill(color)
                    } else if showsSolidFill, points.count > 1 {
                        areaPath(in: geometry.size, points: points)
                            .fill(color)
                    } else if showsFill, points.count > 1 {
                        areaPath(in: geometry.size, points: points)
                            .fill(
                                LinearGradient(colors: [color.opacity(0.35), color.opacity(0.02)],
                                               startPoint: .top,
                                               endPoint: .bottom)
                            )
                    }

                    // 柱状模式下不画折线, 避免把柱子顶角又用斜线连起来。
                    if !showsBars {
                        Path { path in
                            guard points.count > 1 else { return }
                            path.move(to: points[0])
                            for point in points.dropFirst() { path.addLine(to: point) }
                        }
                        .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt, lineJoin: .round))
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))

                // 「冖」形上边框, 画在最上层, 不参与上面的圆角裁切。
                if showsTopBorder, points.count > 1 {
                    topBorderPath(in: geometry.size, points: points)
                        .stroke(color, style: StrokeStyle(lineWidth: borderWidth,
                                                          lineCap: .butt,
                                                          lineJoin: .round))
                }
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

    /// 柱状/阶梯路径: 每根柱子占满 `width / count` 的槽。
    ///
    /// 只画竖边和水平的柱顶; 相邻柱子高度不同时是一段竖直台阶,
    /// 不会出现斜线。柱子之间没有缝隙, 填充后就是一块阶梯面积。
    private func barsPath(in size: CGSize, points: [CGPoint]) -> Path {
        Path { path in
            guard !points.isEmpty else { return }

            let barWidth = size.width / CGFloat(points.count)
            path.move(to: CGPoint(x: 0, y: size.height))

            for (index, point) in points.enumerated() {
                let left = CGFloat(index) * barWidth
                let right = left + barWidth
                // 先竖直到这根柱子的高度, 再水平走完柱顶
                path.addLine(to: CGPoint(x: left, y: point.y))
                path.addLine(to: CGPoint(x: right, y: point.y))
            }

            path.addLine(to: CGPoint(x: size.width, y: size.height))
            path.closeSubpath()
        }
    }

    /// 顶部「冖」形边框: 一条带圆角的横线 + 两条随首尾采样值变长的竖线。
    private func topBorderPath(in size: CGSize, points: [CGPoint]) -> Path {
        let inset = borderWidth / 2
        let maxRadius = min((size.width - inset * 2) / 2, (size.height - inset * 2) / 2)
        let radius = max(0, min(cornerRadius, maxRadius))
        let topY = inset
        let leftX = inset
        let rightX = size.width - inset
        // 竖线至少要到圆角结束的位置, 否则会钻到圆角里面去。
        let minimumEnd = topY + radius

        // 竖线末端 = 采样点 y - 间隙; y 越小越高。首尾点太靠顶部时收在圆角处。
        let leftEnd = max(points[0].y - borderGap, minimumEnd)
        let rightEnd = max(points[points.count - 1].y - borderGap, minimumEnd)

        var path = Path()
        path.move(to: CGPoint(x: leftX, y: leftEnd))

        if radius > 0 {
            // 左上圆角
            path.addLine(to: CGPoint(x: leftX, y: topY + radius))
            path.addQuadCurve(to: CGPoint(x: leftX + radius, y: topY),
                              control: CGPoint(x: leftX, y: topY))
            // 顶部横线
            path.addLine(to: CGPoint(x: rightX - radius, y: topY))
            // 右上圆角
            path.addQuadCurve(to: CGPoint(x: rightX, y: topY + radius),
                              control: CGPoint(x: rightX, y: topY))
        } else {
            path.addLine(to: CGPoint(x: leftX, y: topY))
            path.addLine(to: CGPoint(x: rightX, y: topY))
        }

        // 右侧竖线, 停在最右采样点上方
        path.addLine(to: CGPoint(x: rightX, y: rightEnd))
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
