//
//  MenuBarContentView.swift
//  MonitorBar
//
//  菜单栏上显示的内容。这个视图会被 ImageRenderer 渲染成 NSImage,
//  设置到 NSStatusItem 的按钮上, 因此需要尽量精简, 并且只使用
//  在离屏渲染下也能正常工作的绘制方式(Text / Image / Path)。
//
//  ⚠️ 宽度必须稳定: 每个指标都放在固定宽度的槽位里, 数值位数变化时整条
//  菜单栏不能跟着伸缩, 否则状态栏会“跳动”。文字放不下时宁可缩小字号,
//  也不撑开布局。各段的宽度都定义在下面的常量与 valueWidth(for:) 里。
//
//  排版(从左到右):
//    图片 = [ slot(指标) ] [间距] [ slot(指标) ] ...
//    slot = [图标] [图表] [数值]
//    两行数值(网络/磁盘) = 每行一整串文字, 整串右对齐。
//
//  调参入口(搜这些标记):
//    【间距-1】指标间距      【间距-3】单项内部间距   【间距-4】两行行距
//    【尺寸-1】图标占位      【尺寸-2】图表尺寸       【尺寸-3】数值宽度
//    【尺寸-4】两行块槽宽    【对齐-1】数值右对齐     【对齐-2】两行右对齐
//

import SwiftUI

struct MenuBarContentView: View {

    var items: [BarItem]
    var snapshot: Snapshot
    var histories: [BarItem: [Double]]
    var displays: [BarItem: BarItemDisplay]
    var colorScheme: ColorScheme

    // MARK: - 整体排布

    var body: some View {
        // 【间距-1】指标之间的水平间距。调大更松、更占地方, 调小更紧凑;
        // 不影响每个指标自身的宽度, 与单项内部间距(【间距-3】)独立。
        HStack(spacing: 2) {
            ForEach(items, id: \.self) { item in
                itemView(for: item)
                    // 每个指标占一个固定宽度的槽位(宽度见 slotWidth(for:)),
                    // 高度取菜单栏可用高度(NSStatusBar.system.thickness),
                    // 超出可用高度的内容会被系统裁掉或等比缩小。
                    .frame(width: slotWidth(for: item), height: 22, alignment: .leading)
            }
        }
        // 基础字体: SF Compact 比 SF Pro 略窄, 适合菜单栏这种寸土寸金的地方。
        // 单行数值与两行数值各自在下面单独指定字号。
        .font(.custom("SFCompactText-Medium", size: 10.5))
        .foregroundStyle(.primary)
        // 图片总高度, 与槽位高度保持一致。
        .frame(height: 22)
        // 菜单栏深浅由壁纸决定, 把颜色方案注入进去,
        // 让 .primary 在离屏渲染时也能取到正确的黑/白。
        .environment(\.colorScheme, colorScheme)
    }

    // MARK: - 固定宽度的槽位

    // 【尺寸-1】图标占位宽度: 只决定给图标留多宽的位置, 与图标自身字号无关。
    // 调大会让图标与图表之间更空, 调小则可能挤压图标。
    private let iconWidth: CGFloat = 13

    // 【尺寸-2】图表(走势图 / 内存饼图)的边长。正方形, 同时决定列宽和高度;
    // 受菜单栏高度限制, 不能高过状态栏可用高度, 否则会被裁切。
    private let chartSize: CGFloat = 20

    // 【尺寸-2b】菜单栏走势图只取最近多少个采样点。
    // History 里存的是面板要用的长窗口, 而菜单栏区域很小, 画全部会挤成一团;
    // 20 个采样点在 20pt 宽里正好每个柱子占 1pt, 阶梯轮廓清楚。
    private let chartWindow = 20

    // 【尺寸-2c】走势图的圆角、顶部「冖」形边框的粗细, 以及竖线末端与采样点之间的缝隙。
    private let chartCornerRadius: CGFloat = 3
    private let chartBorderWidth: CGFloat = 0.5
    private let chartBorderGap: CGFloat = 2

    private func display(_ item: BarItem) -> BarItemDisplay {
        displays[item] ?? BarItemDisplay()
    }

    /// 是否显示图表位(走势图, 或内存的饼图)。
    /// 注意: 饼图和走势图互斥, 由 AppSettings 保证, 这里只要任一开启就渲染图表位。
    private func showsChart(for item: BarItem) -> Bool {
        let options = display(item)
        if item.supportsPie && options.pie { return true }
        return options.chart
    }

    /// 计算一个指标的固定槽位宽度 = 各段宽度之和。
    ///
    /// 图标与图表两段在自身宽度之外还各补了一点余量, 与 itemView 里的 spacing
    /// 叠加, 一起决定段与段的视觉间距; 只改其中一边会导致内容被压缩或出现空白。
    private func slotWidth(for item: BarItem) -> CGFloat {
        let options = display(item)
        var width: CGFloat = 0
        if options.icon { width += iconWidth + 2 }
        if showsChart(for: item) { width += chartSize + 3 }
        if options.value { width += valueWidth(for: item) }
        return max(width, 1)
    }

    /// 【尺寸-3】每类指标数值区的固定宽度。
    ///
    /// 这些是**写死的宽度**而不是最小宽度: 数值位数变化时宽度不变, 只有内部
    /// 文字重新排布 —— 这是整条菜单栏不抖动的关键。
    ///
    /// 宽度按「该类指标可能出现的最大字符数」量出来即可: 百分比与温度会到三位数,
    /// 风扇是四位数转速; 网络/磁盘的两行块则按最长的一整串来定, 这样两行的字号
    /// 才能固定, 不必随字符数缩放(单行数值仍保留 minimumScaleFactor 兜底)。
    private func valueWidth(for item: BarItem) -> CGFloat {
        switch item {
        case .cpuPercent, .memoryPercent: return 22
        case .networkSpeed, .diskActivity: return 49
        case .cpuTemperature, .gpuTemperature: return 20
        case .fanSpeed: return 25
        }
    }

    // MARK: - 单个组件

    /// 一个指标的内部结构: 图标 | 图表 | 数值。
    /// 三段是否出现, 由「设置 › 菜单栏」里该项的显示开关决定。
    @ViewBuilder
    private func itemView(for item: BarItem) -> some View {
        let options = display(item)

        // 【间距-3】单项内部三段之间的间距; 与 slotWidth 里补的余量是叠加关系。
        HStack(spacing: 2) {
            if options.icon {
                Image(systemName: item.symbolName)
                    // 图标自身的字号; 与 iconWidth(占位宽度)是两回事。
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

    /// 图表位: 普通指标画走势图; 内存可选方形饼图。
    @ViewBuilder
    private func chartView(for item: BarItem) -> some View {
        let options = display(item)

        if item == .memoryPercent && options.pie {
            // 内存饼图: 蓝=应用、橙=联动、紫=压缩、红=交换、灰=剩余(缓存+空闲)。
            // 各片按数值比例分割, 画法见 Components.swift 的 MemoryPie;
            // 保留底色与描边是为了看清方形的边界。
            MemoryPie(app: Double(snapshot.memory.app),
                      wired: Double(snapshot.memory.wired),
                      compressed: Double(snapshot.memory.compressed),
                      swap: Double(snapshot.memory.swapUsed),
                      free: Double(max(0, snapshot.memory.total
                                       - snapshot.memory.app
                                       - snapshot.memory.wired
                                       - snapshot.memory.compressed)))
                // 图表位的实际尺寸(正方形, 见 chartSize)。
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
        } else {
            // 走势图: 柱状阶梯 + 顶部「冖」形边框。
            // 每根柱子占满一个采样槽, 相邻柱子的高度差形成竖直台阶, 不用斜线连接。
            // 两端竖线的末端跟着首/末采样点上下移动, 与采样点之间留一点缝隙;
            // 底部圆角由柱体的圆角裁切负责, 顶部圆角由边框负责。
            // 纵向缩放基准见 sparklineMaximum(for:)。
            Sparkline(values: chartValues(for: item),
                      maxValue: sparklineMaximum(for: item),
                      color: .primary,
                      lineWidth: 1,
                      showsBars: true,
                      cornerRadius: chartCornerRadius,
                      showsTopBorder: true,
                      borderWidth: chartBorderWidth,
                      borderGap: chartBorderGap)
                .frame(width: chartSize, height: chartSize)
        }
    }

    /// 数值位: 网络/磁盘走两行块, 其余走单行文本。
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
                // 单行数值字号: 比基础字号大一档, 便于扫读。
                .font(.custom("SFCompactText-Medium", size: 11))
                .lineLimit(1)
                // 放不下时按 minimumScaleFactor 缩小字号, 而不是撑开槽位。
                .minimumScaleFactor(0.7)
                // 【对齐-1】在固定宽度的槽位内右对齐: 数值变化时右边缘不动,
                // 只有左边缘随位数伸缩, 观感最稳定。
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// 两行数值块(网络 / 磁盘共用): 每行一整串文字, 整串右对齐。
    ///
    ///      ↑65KB/s
    ///      ↓4.6MB/s
    ///
    /// 【对齐-2】两行共用右边缘, 箭头紧贴数字(没有分列时的固定留白)。
    /// 宽度由调用方的槽位(valueWidth)决定, 并已按最长的一整串定宽,
    /// 因此这里的字号是固定的: 数值长短不会让两行变大变小。
    private func twoLineValues(up: Double, down: Double) -> some View {
        let upValue = MenuBarNumber.speed(up)
        let downValue = MenuBarNumber.speed(down)

        return VStack(alignment: .trailing, spacing: lineSpacing) {
            Text("↑" + upValue.number + upValue.unit)
            Text("↓" + downValue.number + downValue.unit)
        }
        // 两行字比单行数值小一点, 配合负行距才能塞进菜单栏高度。
        //
        // ⚠️ 这里不能再加 minimumScaleFactor: 槽位已按最长串留够宽度, 再缩放只会
        // 让每行按自己的字符数缩成不同字号(两行一大一小, 刷新时还会来回跳)。
        .font(.custom("SFCompactText-Regular", size: 10))
        .lineLimit(1)
        // 在固定宽度的槽位里靠右排列, 保证两行右边缘对齐。
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    // MARK: - 数值格式

    /// 【间距-4】两行之间的行距(负值 = 更紧凑)。
    /// 影响上下两行的垂直间距, 也影响箭头与数字的垂直对齐。
    /// 调大接近 0 会更松, 但文字可能超出菜单栏高度被裁掉; 调小则更挤。
    private var lineSpacing: CGFloat { -1.5 }

    /// 单行指标的文本内容(网络/磁盘不用这个, 它们走 twoLineValues)。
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

    /// 走势图只画最近若干个采样点(chartWindow), 在这里统一裁剪。
    private func chartValues(for item: BarItem) -> [Double] {
        Array((histories[item] ?? []).suffix(chartWindow))
    }

    /// 走势图的纵向缩放基准:
    /// - 百分比固定按满格算;
    /// - 其它指标(速率/温度/转速)按窗口内最大值自适应, 保证曲线有起伏。
    private func sparklineMaximum(for item: BarItem) -> Double? {
        switch item {
        case .cpuPercent, .memoryPercent:
            return 1
        default:
            // 必须和实际画出来的数据窗口一致, 否则窗口外的尖峰会压低当前曲线。
            let values = chartValues(for: item)
            return max(values.max() ?? 1, 1)
        }
    }
}

// MARK: - 菜单栏专用紧凑格式

/// 菜单栏上的数字格式。与面板里的 Format 不同: 这里追求"字符数固定"。
enum MenuBarNumber {

    /// 速率拆成「数字 + 单位」两部分。
    ///
    /// 数字保持定长(一位小数或两位整数, 规则见 format), 放不下就升一级单位,
    /// 因此数字区的宽度是恒定的; 量级完全由单位体现。
    ///
    /// 最小单位是 KB/s(不出现 B/s): 字节数先换算成 KB 再格式化,
    /// 所以很小的流量会显示成 `0.0KB/s`。
    static func speed(_ value: Double) -> (number: String, unit: String) {
        let units = ["KB/s", "MB/s", "GB/s", "TB/s"]
        var number = max(0, value.isFinite ? value : 0) / 1000
        var index = 0

        while index < units.count - 1 {
            if format(number).count <= 3 { break }
            number /= 1000
            index += 1
        }
        return (format(number), units[index])
    }

    /// 数字的格式化规则: 能保留一位小数就保留, 否则取整。
    /// 分界取略小于 10 的值, 否则接近 10 的数四舍五入后会多占一个字符。
    private static func format(_ value: Double) -> String {
        if value >= 9.95 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.1f", value)
    }

    /// 字节数简写(不带空格)。目前菜单栏没有直接调用, 保留给以后可能用到的地方。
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
