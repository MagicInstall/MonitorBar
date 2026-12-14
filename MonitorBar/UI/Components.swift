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

    /// 柱状模式的固定槽位数(0 = 按当前采样数铺满)。
    ///
    /// 菜单栏传窗口大小(20): 采样不足时柱子保持固定宽度、从右侧一根根补齐,
    /// 不会把少量柱子横向拉宽。
    var barSlots: Int = 0

    /// 折线模式的固定采样槽位数(0 = 按当前采样数铺满)。
    ///
    /// 传历史容量时, 刚启动的少量采样点会贴在右侧, 随着新采样增加向左延伸;
    /// 不会把两三个点横向拉开占满整张图。
    var sampleSlots: Int = 0

    /// 图表四角圆角半径(0 = 直角)。
    ///
    /// 填充/柱体会被裁到这个圆角矩形里; 有边框时底部裁到下边线的内缘,
    /// 所以柱子的底边和固定下边线刚好接触, 不会盖住下边线。
    var cornerRadius: CGFloat = 0

    /// 图表边框。
    ///
    /// - 顶部横线 + 左右竖线: 竖线长度按首尾三根柱子中最高的那根动态伸缩;
    /// - 底部是固定的下边线 + 左右下角圆角;
    /// - 柱子底部停在下边线内缘, 与下边线接触但不覆盖。
    var showsTopBorder: Bool = false
    var borderWidth: CGFloat = 0.5
    var borderGap: CGFloat = 1

    /// 时间刻度: 每隔 `tickInterval` 个采样画一根竖线。
    ///
    /// 刻度锚定在「全局采样序号」`newestIndex` 上, 所以窗口前进时刻度会左移。
    /// 画在柱子后面, 用柱子颜色的淡半透明版本; 柱子以上的空白区能看到刻度,
    /// 柱子本身会把它盖住。
    var newestIndex: Int = -1
    var tickInterval: Int = 0
    var tickColor: Color? = nil

    var body: some View {
        GeometryReader { geometry in
            let topInset = showsTopBorder ? borderWidth : 0
            let bottomInset = showsTopBorder ? borderWidth : 0
            let baseY = geometry.size.height - bottomInset
            let points = normalizedPoints(in: geometry.size,
                                          topInset: topInset,
                                          bottomInset: bottomInset)

            ZStack {
                // 柱体/面积 + 折线, 裁到边框内缘的圆角矩形里。
                Group {
                    // 时间刻度在柱子后面, 默认和柱子同色。
                    if tickInterval > 0, newestIndex >= 0, !points.isEmpty {
                        tickPath(in: geometry.size, points: points)
                            .stroke(tickColor ?? color.opacity(0.30),
                                    style: StrokeStyle(lineWidth: 0.5, lineCap: .butt))
                    }

                    if showsBars, points.count > 1 {
                        barsPath(in: geometry.size, points: points, baseY: baseY)
                            .fill(color)
                    } else if showsSolidFill, points.count > 1 {
                        areaPath(in: geometry.size, points: points, baseY: baseY)
                            .fill(color)
                    } else if showsFill, points.count > 1 {
                        areaPath(in: geometry.size, points: points, baseY: baseY)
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
                .clipShape(fillClip(in: geometry.size))

                // 顶部/左右边框 + 固定底部边框, 画在最上层。
                if showsTopBorder, points.count > 1 {
                    topBorderPath(in: geometry.size, points: points)
                        .stroke(color, style: StrokeStyle(lineWidth: borderWidth,
                                                          lineCap: .butt,
                                                          lineJoin: .round))
                    bottomBorderPath(in: geometry.size)
                        .stroke(color, style: StrokeStyle(lineWidth: borderWidth,
                                                          lineCap: .butt,
                                                          lineJoin: .round))
                }
            }
        }
        .drawingGroup()
    }

    private func normalizedPoints(in size: CGSize, topInset: CGFloat, bottomInset: CGFloat) -> [CGPoint] {
        guard values.count > 1, size.width > 0, size.height > 0 else { return [] }

        let upper: Double
        if let maxValue, maxValue > 0 {
            upper = maxValue
        } else {
            upper = max(values.max() ?? 1, 0.0001)
        }

        // 顶部/底部都从边框内缘开始: 最高只顶到上边线, 最低只落到下边线。
        let plotHeight = max(0, size.height - topInset - bottomInset)
        // 固定槽位时按「历史容量」而不是「当前点数」算点距:
        // 最新的点贴在右缘, 采样不足时曲线从右侧向左生长。
        let slots = max(sampleSlots, values.count)
        let step = slots > 1 ? size.width / CGFloat(slots - 1) : 0
        let firstX = size.width - CGFloat(values.count - 1) * step
        return values.enumerated().map { index, value in
            let ratio = max(0, min(1, value / upper))
            return CGPoint(x: firstX + CGFloat(index) * step,
                           y: topInset + (1 - CGFloat(ratio)) * plotHeight)
        }
    }

    /// 柱体/面积的裁切路径。
    ///
    /// 有边框时底部裁到下边线的内缘, 底部两角仍是圆角;
    /// 没有边框(例如面板大图)时裁到整个图表的圆角矩形。
    private func fillClip(in size: CGSize) -> Path {
        if showsTopBorder {
            let rect = CGRect(x: 0, y: 0, width: size.width, height: size.height - borderWidth)
            return RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: rect)
        }
        return RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .path(in: CGRect(origin: .zero, size: size))
    }

    /// 时间刻度竖线: 每 `tickInterval` 个真实采样一根, 锚定全局序号。
    private func tickPath(in size: CGSize, points: [CGPoint]) -> Path {
        var path = Path()
        guard tickInterval > 0, newestIndex >= 0, !points.isEmpty else { return path }

        let slots = max(barSlots, sampleSlots, points.count)
        let firstSlot = slots - points.count
        let barWidth = size.width / CGFloat(max(slots, 1))
        let step = slots > 1 ? size.width / CGFloat(slots - 1) : 0
        let firstX = size.width - CGFloat(points.count - 1) * step

        for (index, _) in points.enumerated() {
            let absolute = newestIndex - (points.count - 1 - index)
            guard absolute >= 0, absolute % tickInterval == 0 else { continue }
            let x: CGFloat
            if showsBars {
                // 刻度落在柱子的中心
                x = (CGFloat(firstSlot + index) + 0.5) * barWidth
            } else {
                x = firstX + CGFloat(index) * step
            }
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: size.height))
        }
        return path
    }

    /// 折线下方的面积闭合路径: 折线 + 底边, 用于实心/渐变填充。
    ///
    /// 起点贴着第一根采样, 采样不足时左侧留空, 不会在空白区先铺一层底色。
    private func areaPath(in size: CGSize, points: [CGPoint], baseY: CGFloat) -> Path {
        Path { path in
            path.move(to: CGPoint(x: points[0].x, y: baseY))
            for point in points { path.addLine(to: point) }
            path.addLine(to: CGPoint(x: size.width, y: baseY))
            path.closeSubpath()
        }
    }

    /// 柱状/阶梯路径: 每根柱子占满 `width / slots` 的槽, 底边在 baseY。
    private func barsPath(in size: CGSize, points: [CGPoint], baseY: CGFloat) -> Path {
        Path { path in
            guard !points.isEmpty else { return }

            let slots = max(barSlots, points.count)
            guard slots > 0 else { return }
            let barWidth = size.width / CGFloat(slots)
            let firstSlot = slots - points.count

            path.move(to: CGPoint(x: CGFloat(firstSlot) * barWidth, y: baseY))

            for (index, point) in points.enumerated() {
                let left = CGFloat(firstSlot + index) * barWidth
                let right = left + barWidth
                // 先竖直到这根柱子的高度, 再水平走完柱顶
                path.addLine(to: CGPoint(x: left, y: point.y))
                path.addLine(to: CGPoint(x: right, y: point.y))
            }

            path.addLine(to: CGPoint(x: size.width, y: baseY))
            path.closeSubpath()
        }
    }

    /// 顶部横线 + 左右竖线。
    ///
    /// - 左边线: 还没填满、左侧没有柱子时保持最长; 填满后看最左三根, 取最高的。
    /// - 右边线: 贴着最新柱子; 不足三根时跟最后一根, 够三根后看最右三根, 取最高的。
    /// - 两边最多延伸到底部圆角上方 borderGap 处, 不会和下圆角连在一起。
    private func topBorderPath(in size: CGSize, points: [CGPoint]) -> Path {
        let inset = borderWidth / 2
        let maxRadius = min((size.width - inset * 2) / 2, (size.height - inset * 2) / 2)
        let radius = max(0, min(cornerRadius, maxRadius))
        let topY = inset
        let leftX = inset
        let rightX = size.width - inset
        // 竖线至少到顶部圆角结束处; 最长时也要在下方圆角上方留出
        // 和避开柱子一样的 borderGap, 不要和下圆角连在一起。
        let minimumEnd = topY + radius
        let bottomCornerTop = size.height - inset - radius
        let sideLowerLimit = max(minimumEnd, bottomCornerTop - borderGap)

        // 柱子靠右对齐: 还没填满时左边是空的, 左边线保持最长(到下圆角上方留缝),
        // 不要拿右边那几根柱子的高度来决定左边线。填满后(leftSlot == 0)再按最左三根伸缩。
        let slots = max(barSlots, points.count)
        let firstSlot = slots - points.count
        let hasEmptyLeftEdge = showsBars && barSlots > 0 && firstSlot > 0

        let leftEnd: CGFloat
        if hasEmptyLeftEdge {
            leftEnd = sideLowerLimit
        } else {
            let leftSampleY = points.prefix(3).map { $0.y }.min() ?? points[0].y
            leftEnd = min(max(leftSampleY - borderGap, minimumEnd), sideLowerLimit)
        }

        // 右侧永远贴着最新柱子; 不足 3 根时先跟最后一根, 够 3 根后再取最右三根最高。
        let rightSampleY: CGFloat
        if showsBars, points.count < 3 {
            rightSampleY = points[points.count - 1].y
        } else {
            rightSampleY = points.suffix(3).map { $0.y }.min() ?? points[points.count - 1].y
        }
        let rightEnd = min(max(rightSampleY - borderGap, minimumEnd), sideLowerLimit)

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

        // 右侧竖线, 停在最右三根中最高那根的上方
        path.addLine(to: CGPoint(x: rightX, y: rightEnd))
        return path
    }

    /// 固定的下边线 + 左下/右下圆角。
    private func bottomBorderPath(in size: CGSize) -> Path {
        let inset = borderWidth / 2
        let maxRadius = min((size.width - inset * 2) / 2, (size.height - inset * 2) / 2)
        let radius = max(0, min(cornerRadius, maxRadius))
        let bottomY = size.height - inset
        let leftX = inset
        let rightX = size.width - inset

        var path = Path()
        // 下边线
        path.move(to: CGPoint(x: leftX + radius, y: bottomY))
        path.addLine(to: CGPoint(x: rightX - radius, y: bottomY))
        // 左下圆角
        path.move(to: CGPoint(x: leftX + radius, y: bottomY))
        path.addQuadCurve(to: CGPoint(x: leftX, y: bottomY - radius),
                          control: CGPoint(x: leftX, y: bottomY))
        // 右下圆角
        path.move(to: CGPoint(x: rightX - radius, y: bottomY))
        path.addQuadCurve(to: CGPoint(x: rightX, y: bottomY - radius),
                          control: CGPoint(x: rightX, y: bottomY))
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
    /// 卡片底部内边距; 默认与其它方向一致(9pt)。
    var bottomPadding: CGFloat = 9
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
        .padding(.horizontal, 9)
        .padding(.top, 9)
        .padding(.bottom, bottomPadding)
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
    /// 半宽卡片里用更小的字号, 避免两列并排时挤在一起。
    var compact: Bool = false
    /// 文字前的色标方块, 用于和图表里的分片颜色对应。
    var swatch: Color? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let swatch {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(swatch)
                    .frame(width: compact ? 5 : 6, height: compact ? 5 : 6)
                    .accessibilityHidden(true)
            }
            Text(label)
                .font(.system(size: compact ? 9.5 : 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: compact ? 4 : 8)
            Text(value)
                .font(.system(size: compact ? 9.5 : 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

// MARK: - 内存方形饼图

/// 内存各分量的透明度与色标。
///
/// 菜单栏交付的是模板图, 不能用色相区分分片, 只能靠深浅;
/// 仪表板里的文字色标也沿用同一组透明度, 才能和饼图一一对应。
enum MemorySliceColor {
    static let appOpacity = 1.00
    static let wiredOpacity = 0.65
    static let compressedOpacity = 0.45
    static let swapOpacity = 0.85
    static let freeOpacity = 0.00

    static var app: Color { .primary.opacity(appOpacity) }
    static var wired: Color { .primary.opacity(wiredOpacity) }
    static var compressed: Color { .primary.opacity(compressedOpacity) }
    static var swap: Color { .primary.opacity(swapOpacity) }

    /// 仪表板色标: 比饼图分片再浅一档。
    /// 卡片底色比菜单栏更深, 联动/压缩/交换三档按原透明度会显得偏暗;
    /// 饼图本身不改, 免得菜单栏里几个分片糊在一起。
    static var swatchWired: Color { .primary.opacity(0.80) }
    static var swatchCompressed: Color { .primary.opacity(0.62) }
    static var swatchSwap: Color { .primary.opacity(0.92) }
}

/// 内存构成方形饼图: 应用 / 联动 / 压缩 / 交换 / 空闲, 按角度比例分片。
///
/// 菜单栏交付给系统的是模板图, 色相会被压成单一色调;
/// 所以这里不用色相, 也不用图案, 改用透明度(深浅)区分分片。
/// 空闲内存不填充, 直接透出菜单栏; 外框由 MenuBarContentView 画, 与走势图同粗同色。
///
/// 分片从圆心一直铺到外框, 靠外层视图的圆角矩形裁切;
/// 所以四个角也被分片填满, 不再是圆饼外面露出的背景。
struct MemoryPie: View {

    var app: Double
    var wired: Double
    var compressed: Double
    var swap: Double
    var free: Double

    /// 第一片(应用内存 / 硬盘已用)的不透明度。
    /// 默认 1.0; 硬盘容量饼图传 0.8, 让已用部分透出一点背景。
    var primaryOpacity: Double = 1.00

    /// 每一片的占比与不透明度。应用给 primaryOpacity, 交换用 85%;
    /// 空闲保持 0, 完全不填充。
    private var segments: [(value: Double, opacity: Double)] {
        let raw: [(Double, Double)] = [
            (max(0, app), primaryOpacity),
            (max(0, wired), MemorySliceColor.wiredOpacity),
            (max(0, compressed), MemorySliceColor.compressedOpacity),
            (max(0, swap), MemorySliceColor.swapOpacity),
            (max(0, free), MemorySliceColor.freeOpacity),
        ]
        let total = raw.reduce(0) { $0 + $1.0 }
        guard total > 0 else { return [] }
        return raw.map { (value: $0.0 / total, opacity: $0.1) }
    }

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let rect = CGRect(x: (geometry.size.width - side) / 2,
                              y: (geometry.size.height - side) / 2,
                              width: side,
                              height: side)
            let slices = segments

            ZStack {
                ForEach(Array(slices.enumerated()), id: \.offset) { entry in
                    piePath(start: startFraction(of: entry.offset, in: slices),
                            end: startFraction(of: entry.offset, in: slices) + entry.element.value,
                            in: rect)
                        .fill(Color.primary.opacity(entry.element.opacity))
                }
            }
        }
    }

    private func startFraction(of index: Int, in slices: [(value: Double, opacity: Double)]) -> Double {
        slices.prefix(index).reduce(0) { $0 + $1.value }
    }

    private func piePath(start: Double, end: Double, in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        // 半径取到方形对角线的一半再留一点余量, 分片才能盖住四个角;
        // 超出方形的部分由外层 MenuBarContentView 的圆角矩形裁掉。
        let radius = ((rect.width * rect.width + rect.height * rect.height).squareRoot() / 2) + 1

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

// MARK: - 品牌标记

/// 菜单栏兜底与面板标题用的单色标记。
///
/// 直接使用 `logo v2.ai` 的白色外框 + 图表 alpha（MenuBarGlyph.pdf），
/// 以 PDF 矢量保存，不随 20pt 缩放产生位图重采样；颜色交给系统模板。
struct BrandMark: View {
    var body: some View {
        Image("MenuBarGlyph")
            .resizable()
            .renderingMode(.template)
            .aspectRatio(contentMode: .fit)
            .accessibilityHidden(true)
    }
}
