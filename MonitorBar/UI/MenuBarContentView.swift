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
//    slot = [左侧隔空?] [图标] [图表] [数值]
//    两行数值(网络/磁盘/成对指标) = 每行一整串文字, 整串右对齐。
//
//  调参入口(搜这些标记):
//    【间距-0】单项左侧隔空  【间距-1】指标间距      【间距-3】单项内部间距   【间距-4】两行行距
//    【尺寸-1】图标占位      【尺寸-2】图表尺寸       【尺寸-3】数值宽度
//    【尺寸-4】两行块槽宽    【对齐-1】数值右对齐     【对齐-2】两行右对齐
//

import SwiftUI

struct MenuBarContentView: View {

    var items: [BarItem]
    var snapshot: Snapshot
    var histories: [BarItem: [Double]]
    /// 每项最新采样的全局序号, 用于走势图的时间刻度。
    var historyAnchors: [BarItem: Int] = [:]
    /// 成对指标第二根柱状图的数据, 顺序与两行数值一致(左图/右图)。
    var secondaryHistories: [BarItem: [Double]] = [:]
    var secondaryHistoryAnchors: [BarItem: Int] = [:]
    var displays: [BarItem: BarItemDisplay]
    var colorScheme: ColorScheme
    var temperatureUnit: TemperatureUnit

    // MARK: - 整体排布

    var body: some View {
        // 【间距-1】指标之间的水平间距。调大更松、更占地方, 调小更紧凑;
        // 不影响每个指标自身的宽度, 与单项内部间距(【间距-3】)独立。
        HStack(spacing: 2) {
            ForEach(Array(items.enumerated()), id: \.element) { entry in
                itemView(for: entry.element, isFirst: entry.offset == 0)
                    // 每个指标占一个固定宽度的槽位(宽度见 slotWidth(for:)),
                    // 高度取菜单栏可用高度(NSStatusBar.system.thickness),
                    // 超出可用高度的内容会被系统裁掉或等比缩小。
                    .frame(width: slotWidth(for: entry.element, isFirst: entry.offset == 0),
                           height: 22,
                           alignment: .leading)
            }
        }
        // 基础字体: SF Compact 比 SF Pro 略窄, 适合菜单栏这种寸土寸金的地方。
        // 单行数值与两行数值各自在下面单独指定字号。
        .font(.custom("SFCompactText-Medium", size: 10.5))
        .foregroundStyle(.primary)
        // 图片总高度, 与槽位高度保持一致。
        .frame(height: 22)
        // 颜色方案只决定 .primary 解析成黑还是白(以及 alpha):
        // 菜单栏里固定传 .light —— 装到按钮上的是模板图, 只取 alpha, 颜色由系统按状态上色;
        // 预览里传 .dark, 让画布更接近深色壁纸下的观感。
        .environment(\.colorScheme, colorScheme)
    }

    // MARK: - 固定宽度的槽位

    // 【尺寸-1】图标占位宽度: 只决定给图标留多宽的位置, 与图标自身字号无关。
    // 调大会让图标与图表之间更空, 调小则可能挤压图标。
    private let iconWidth: CGFloat = 13

    // 【间距-0】每一项自己的「左侧隔空」: 开启时在整项最前面额外留出的宽度。
    // 只把这一项的内容整体右移, 不改变项内各段的间距;
    // 槽位宽度会同步加宽, 所以不会挤压后面的指标。
    // 首个指标没有左邻项, 永远不加, 见 showsLeadingGap(for:isFirst:)。
    private let leadingGapWidth: CGFloat = 3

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

    // 【尺寸-2d】时间刻度间隔: 每多少个采样画一根竖线。
    // 20 个采样的窗口里每 5 根一条(默认 2s 刷新 ≈ 10 秒一根)。
    private let chartTickInterval = 5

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

    /// 成对指标的第二根柱状图(右图); 单项指标永远没有。
    private func showsSecondaryChart(for item: BarItem) -> Bool {
        item.hasSecondaryChart && display(item).secondaryChart
    }

    /// 该项是否真的需要左侧隔空。
    ///
    /// 最左边的槽位(首个指标)没有左邻项, 即使设置里曾经打开过隔空也不加;
    /// 这样把某项拖到最顶后, 菜单栏不会无缘无故多出 3pt。
    private func showsLeadingGap(for item: BarItem, isFirst: Bool) -> Bool {
        !isFirst && display(item).leadingGap
    }

    /// 计算一个指标的固定槽位宽度 = 各段宽度之和。
    ///
    /// 图标与图表两段在自身宽度之外还各补了一点余量, 与 itemView 里的 spacing
    /// 叠加, 一起决定段与段的视觉间距; 只改其中一边会导致内容被压缩或出现空白。
    private func slotWidth(for item: BarItem, isFirst: Bool) -> CGFloat {
        let options = display(item)
        var width: CGFloat = 0
        if showsLeadingGap(for: item, isFirst: isFirst) { width += leadingGapWidth }
        if options.icon { width += iconWidth + 2 }
        if showsChart(for: item) { width += chartSize + 3 }
        if showsSecondaryChart(for: item) { width += chartSize + 3 }
        if options.value { width += valueWidth(for: item) }
        return max(width, 1)
    }

    /// 【尺寸-3】每类指标数值区的固定宽度。
    ///
    /// 这些是**写死的宽度**而不是最小宽度: 数值位数变化时宽度不变, 只有内部
    /// 文字重新排布 —— 这是整条菜单栏不抖动的关键。
    ///
    /// 宽度按「该类指标可能出现的最大字符数」量出来即可: 百分比与温度会到三位数,
    /// 风扇是四位数转速。
    ///
    /// 网络/磁盘保持原有 47pt 不动; 成对指标按各自最长的一行单独收紧:
    /// CPU/GPU 温度 42、P/E 33、磁盘容量 40、CPU 占用/温度 25、
    /// CPU 温度/风扇 41、功耗/风扇 41(均按 10pt SF Compact 实测后向上取整)。
    /// 这样既不会出现省略号, 也不会让短组合留下多余空白。
    private func valueWidth(for item: BarItem) -> CGFloat {
        switch item {
        case .cpuPercent, .memoryPercent: return 22
        case .networkSpeed, .diskActivity: return 47
        case .cpuTemperature, .gpuTemperature: return 20
        case .fanSpeed: return 25
        case .cpuGpuTemperature: return 42
        case .cpuCoreUsage: return 33
        case .diskCapacity: return 40
        case .cpuUsageTemperature: return 25
        case .cpuTemperatureFan: return 41
        case .powerFan: return 41
        }
    }

    // MARK: - 单个组件

    /// 一个指标的内部结构: 最前面可选的 3pt 隔空 + 图标 | 图表 | 数值。
    /// 各段是否出现, 由「设置 › 菜单栏」里该项的显示开关决定。
    @ViewBuilder
    private func itemView(for item: BarItem, isFirst: Bool) -> some View {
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

            if showsSecondaryChart(for: item) {
                secondaryChartView(for: item)
            }

            if options.value {
                valueView(for: item)
            }
        }
        // 【间距-0】隔空加在 HStack 外面, 值文字仍然按槽位右对齐;
        // 不能用 HStack 里的空白视图, 否则会多算一段 HStack 间距。
        // 首个指标不加, 见 showsLeadingGap(for:isFirst:)。
        .padding(.leading, showsLeadingGap(for: item, isFirst: isFirst) ? leadingGapWidth : 0)
    }

    /// 图表位: 普通指标画走势图; 内存/硬盘容量画方形饼图。
    @ViewBuilder
    private func chartView(for item: BarItem) -> some View {
        let options = display(item)

        if item == .diskCapacity {
            // 硬盘容量只用一个饼图: 已用实心, 空闲透明(和内存饼图同一套画法)。
            let total = Double(snapshot.disk.totalBytes)
            let free = Double(snapshot.disk.freeBytes)
            let used = max(0, total - free)
            MemoryPie(app: used,
                      wired: 0,
                      compressed: 0,
                      swap: 0,
                      free: free,
                      primaryOpacity: 0.50)
                .frame(width: chartSize, height: chartSize)
                .overlay(
                    RoundedRectangle(cornerRadius: chartCornerRadius, style: .continuous)
                        .strokeBorder(Color.primary, lineWidth: chartBorderWidth)
                )
                .clipShape(RoundedRectangle(cornerRadius: chartCornerRadius, style: .continuous))
        } else if item == .memoryPercent && options.pie {
            // 内存饼图: 模板图没有色相, 用灰度区分: 应用实心 / 联动 65% / 压缩 45% / 交换 85%;
            // 空闲透明, 不填充。各片按数值比例分割, 画法见 Components.swift 的 MemoryPie。
            // 外框与走势图同粗同色(primary, chartBorderWidth)。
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
                .overlay(
                    RoundedRectangle(cornerRadius: chartCornerRadius, style: .continuous)
                        .strokeBorder(Color.primary, lineWidth: chartBorderWidth)
                )
                .clipShape(RoundedRectangle(cornerRadius: chartCornerRadius, style: .continuous))
        } else {
            barChart(values: chartValues(for: item),
                     maxValue: sparklineMaximum(for: item),
                     newestIndex: newestIndex(for: item))
        }
    }

    /// 成对指标的第二根柱状图(右图)。
    @ViewBuilder
    private func secondaryChartView(for item: BarItem) -> some View {
        barChart(values: secondaryChartValues(for: item),
                 maxValue: secondarySparklineMaximum(for: item),
                 newestIndex: secondaryNewestIndex(for: item))
    }

    /// 柱状阶梯 + 顶部「冖」形边框, 两根图表共用同一套绘制参数。
    ///
    /// 每根柱子占满一个采样槽, 相邻柱子的高度差形成竖直台阶, 不用斜线连接。
    /// 两端竖线的末端跟着首/末采样点上下移动, 与采样点之间留一点缝隙;
    /// 底部圆角由柱体的圆角裁切负责, 顶部圆角由边框负责。
    private func barChart(values: [Double], maxValue: Double?, newestIndex: Int) -> some View {
        Sparkline(values: values,
                  maxValue: maxValue,
                  color: .primary,
                  lineWidth: 1,
                  showsBars: true,
                  barSlots: chartWindow,
                  cornerRadius: chartCornerRadius,
                  showsTopBorder: true,
                  borderWidth: chartBorderWidth,
                  borderGap: chartBorderGap,
                  newestIndex: newestIndex,
                  tickInterval: chartTickInterval)
            .frame(width: chartSize, height: chartSize)
    }

    /// 数值位: 成对指标走两行块, 其余走单行文本。
    @ViewBuilder
    private func valueView(for item: BarItem) -> some View {
        if let lines = twoLineText(for: item) {
            twoLineValues(lines.0, lines.1)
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

    /// 两行数值块(网络/磁盘以及所有成对指标共用): 每行一整串文字, 整串右对齐。
    ///
    ///      ↑65KB/s
    ///      ↓4.6MB/s
    ///
    /// 【对齐-2】两行共用右边缘, 箭头紧贴数字(没有分列时的固定留白)。
    /// 宽度由调用方的槽位(valueWidth)决定: 当前比最长串略窄, 但留了 10% 的
    /// 自动缩放余量, 超宽的长数值只会轻微缩小, 不会截断。
    private func twoLineValues(_ top: String, _ bottom: String) -> some View {
        VStack(alignment: .trailing, spacing: lineSpacing) {
            Text(top)
            Text(bottom)
        }
        // 两行字比单行数值小一点, 配合负行距才能塞进菜单栏高度。
        //
        // 槽位比最长串略窄, 这里留一个很克制的自动缩放兜底: 只有超出宽度的
        // 那一行才会缩, 最多 10%(`999MB/s` 只需缩一点), 既不会出省略号,
        // 也不会像之前 0.75 那样两行明显一大一小。
        .font(.custom("SFCompactText-Regular", size: 10))
        .lineLimit(1)
        .minimumScaleFactor(0.9)
        // ⚠️ 必须让两行按理想高度排版: 22pt 的槽位比两行自然高度略矮, 不加这句
        // SwiftUI 会为了塞进高度把第一行压到 0.9, 结果短数值也变小。
        .fixedSize(horizontal: false, vertical: true)
        // 在固定宽度的槽位里靠右排列, 保证两行右边缘对齐。
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    /// 需要两行显示的指标; 返回 nil 表示走单行数值。
    ///
    /// 所有两行项共用固定 47pt 的槽位与同一套字号/行距, 新增项只改文字内容,
    /// 不改变现有两行块的宽度和外观。
    private func twoLineText(for item: BarItem) -> (String, String)? {
        switch item {
        case .networkSpeed:
            let up = MenuBarNumber.speed(snapshot.network.uploadBytesPerSecond)
            let down = MenuBarNumber.speed(snapshot.network.downloadBytesPerSecond)
            return ("↑" + up.number + up.unit,
                    "↓" + down.number + down.unit)

        case .diskActivity:
            let up = MenuBarNumber.speed(snapshot.disk.writeBytesPerSecond)
            let down = MenuBarNumber.speed(snapshot.disk.readBytesPerSecond)
            return ("↑" + up.number + up.unit,
                    "↓" + down.number + down.unit)

        case .cpuGpuTemperature:
            return ("CPU " + temperatureText(snapshot.cpuTemperature),
                    "GPU " + temperatureText(snapshot.gpuTemperature))

        case .cpuCoreUsage:
            return ("P " + percentText(averageUsage(snapshot.cpu.performanceCores)),
                    "E " + percentText(averageUsage(snapshot.cpu.efficiencyCores)))

        case .diskCapacity:
            guard snapshot.disk.totalBytes > 0 else { return ("—", "—") }
            let used = snapshot.disk.totalBytes > snapshot.disk.freeBytes
                ? snapshot.disk.totalBytes - snapshot.disk.freeBytes
                : 0
            return (L.t("menuBar.diskUsedShort") + " " + MenuBarNumber.bytes(Double(used)),
                    L.t("menuBar.diskFreeShort") + " " + MenuBarNumber.bytes(Double(snapshot.disk.freeBytes)))

        case .cpuUsageTemperature:
            return (Format.percentNumber(snapshot.cpu.total) + "%",
                    temperatureText(snapshot.cpuTemperature))

        case .cpuTemperatureFan:
            return (temperatureText(snapshot.cpuTemperature),
                    fanRPMText(snapshot.fans.first))

        case .powerFan:
            return (wattsText(snapshot.power.systemWatts),
                    fanRPMText(snapshot.fans.first))

        default:
            return nil
        }
    }

    private func temperatureText(_ celsius: Double?) -> String {
        guard let celsius else { return "—" }
        return Format.temperatureShort(celsius, unit: temperatureUnit)
    }

    private func percentText(_ fraction: Double?) -> String {
        guard let fraction else { return "—" }
        return Format.percentNumber(fraction) + "%"
    }

    private func averageUsage(_ cores: [CPUCore]) -> Double? {
        guard !cores.isEmpty else { return nil }
        return cores.reduce(0) { $0 + $1.usage } / Double(cores.count)
    }

    private func fanRPMText(_ fan: FanSample?) -> String {
        guard let fan else { return "—" }
        return String(format: "%.0frpm", fan.rpm)
    }

    private func wattsText(_ watts: Double?) -> String {
        guard let watts else { return "—" }
        return String(format: "%.1fW", watts)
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

        case .networkSpeed, .diskActivity,
             .cpuGpuTemperature, .cpuCoreUsage, .diskCapacity,
             .cpuUsageTemperature, .cpuTemperatureFan, .powerFan:
            return ""

        case .cpuTemperature:
            guard let value = snapshot.cpuTemperature else { return "—" }
            return Format.temperatureShort(value, unit: temperatureUnit)

        case .gpuTemperature:
            guard let value = snapshot.gpuTemperature else { return "—" }
            return Format.temperatureShort(value, unit: temperatureUnit)

        case .fanSpeed:
            guard let fan = snapshot.fans.first else { return "—" }
            return String(format: "%.0f", fan.rpm)
        }
    }

    /// 走势图只画最近若干个采样点(chartWindow), 在这里统一裁剪。
    private func chartValues(for item: BarItem) -> [Double] {
        Array((histories[item] ?? []).suffix(chartWindow))
    }

    /// 最新采样在全局时间轴上的序号。
    private func newestIndex(for item: BarItem) -> Int {
        if let anchor = historyAnchors[item] { return anchor }
        return (histories[item]?.count ?? 0) - 1
    }

    /// 成对指标第二根柱状图的数据与时间锚点。
    private func secondaryChartValues(for item: BarItem) -> [Double] {
        Array((secondaryHistories[item] ?? []).suffix(chartWindow))
    }

    private func secondaryNewestIndex(for item: BarItem) -> Int {
        if let anchor = secondaryHistoryAnchors[item] { return anchor }
        return (secondaryHistories[item]?.count ?? 0) - 1
    }

    /// 走势图的纵向缩放基准:
    /// - 百分比固定按满格算;
    /// - 其它指标(速率/温度/转速)按窗口内最大值自适应, 保证曲线有起伏。
    private func sparklineMaximum(for item: BarItem) -> Double? {
        switch item {
        case .cpuPercent, .memoryPercent, .cpuCoreUsage, .cpuUsageTemperature, .diskCapacity:
            return 1
        default:
            // 必须和实际画出来的数据窗口一致, 否则窗口外的尖峰会压低当前曲线。
            let values = chartValues(for: item)
            return max(values.max() ?? 1, 1)
        }
    }

    private func secondarySparklineMaximum(for item: BarItem) -> Double? {
        switch item {
        case .cpuCoreUsage, .diskCapacity:
            return 1
        default:
            let values = secondaryChartValues(for: item)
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
