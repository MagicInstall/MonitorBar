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
//
//  ┏━━━━━━━━━━━━━━━━━━━━━━━ 排版结构(从左到右) ━━━━━━━━━━━━━━━━━━━━━━━┓
//  ┃                                                                  ┃
//  ┃  整张图片(NSStatusItem 的图像, 高度固定 22)                        ┃
//  ┃  ┌────────────────────────────────────────────────────────────┐  ┃
//  ┃  │ pad 3 │ slot(CPU) │ sp 7 │ slot(内存) │ sp 7 │ slot(网络) │pad 3│  ┃
//  ┃  └────────────────────────────────────────────────────────────┘  ┃
//  ┃                                                                  ┃
//  ┃  单个 slot 内部(以 CPU 为例, 宽度固定, 由 slotWidth(for:) 算出):     ┃
//  ┃  ┌──────────────────────────────────────────────────────────┐    ┃
//  ┃  │ [icon 13] sp2 [chart 20] sp2 [value 22 ……………………]        │    ┃
//  ┃  └──────────────────────────────────────────────────────────┘    ┃
//  ┃        ↑             ↑              ↑                            ┃
//  ┃     图标列宽      图表列宽        数值列宽(右对齐)                  ┃
//  ┃                                                                  ┃
//  ┃  两行数值块(网络/磁盘共用, 槽位宽 49, 整串右对齐):                    ┃
//  ┃  ┌──────────────────────────────────────────┐                    ┃
//  ┃  │                              ↑45KB/s     │                    ┃
//  ┃  │                             ↓2.0MB/s     │                    ┃
//  ┃  └──────────────────────────────────────────┘                    ┃
//  ┃                                                                  ┃
//  ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
//
//  想调间距/尺寸时, 直接搜下面的标记:
//    【间距-1】指标之间的间距      【间距-2】图片左右留白
//    【间距-3】单项内部间距        【间距-4】两行之间的行距
//    【尺寸-1】图标列宽            【尺寸-2】图表边长
//    【尺寸-3】数值列宽            【尺寸-4】两行块的槽位宽度(整串右对齐)
//    【对齐-1】数值在槽位内右对齐  【对齐-2】两行块的三列对齐方式
//

import SwiftUI

struct MenuBarContentView: View {

    var items: [BarItem]
    var snapshot: Snapshot
    var histories: [BarItem: [Double]]
    /// 每项历史里「最新一个采样」的全局序号(即 `History.totalAppended - 1`)。
    /// 走势图用它锚定时间刻度, 让刻度随采样真的向左移动。
    var historyAnchors: [BarItem: Int] = [:]
    var displays: [BarItem: BarItemDisplay]
    var colorScheme: ColorScheme

    // MARK: - 整体排布

    var body: some View {
        // 【间距-1】各个指标之间的水平间距(CPU ↔ 内存 ↔ 网络 …)。
        // 调大 → 整条更松、更占地方; 调小 → 更紧凑。每个指标自身的宽度不受影响。
        // 目前与单项内部间距(【间距-3】= 2)保持一致。
        HStack(spacing: 2) {
            ForEach(items, id: \.self) { item in
                itemView(for: item)
                    // 每个指标占用一个「固定宽度」的槽位:
                    //   宽 = slotWidth(for:), 高 = 22(菜单栏可用高度)。
                    // 高度写死 22 是为了和系统菜单栏对齐; NSStatusBar.system.thickness 就是 22,
                    // 超过 22 会被系统裁掉或等比缩小。
                    .frame(width: slotWidth(for: item), height: 22, alignment: .leading)
            }
        }
        // 整个菜单栏的基础字号(SF Compact, 比 SF Pro 略窄)。
        // 单行数值另有 11pt 字号, 两行数值另有 10pt 字号(见下文)。
        .font(.custom("SFCompactText-Medium", size: 10.5))
        .foregroundStyle(.primary)
        // 图片总高度, 与上面的槽位高度保持一致。
        .frame(height: 22)
        // 菜单栏是浅色还是深色由壁纸决定, 这里把颜色方案注入进去,
        // 让 .primary 在离屏渲染时也能取到正确的黑/白。
        .environment(\.colorScheme, colorScheme)
    }

    // MARK: - 固定宽度的槽位

    // 【尺寸-1】每一项左侧 SF Symbol 图标的列宽。
    // - 图标本身的字号在 itemView 里(10pt);
    // - 这里的宽度只决定"给图标留多宽的位置", 调大 = 图标与图表之间更空。
    private let iconWidth: CGFloat = 13

    // 【尺寸-2】图表(走势图 / 内存饼图)的边长, 单位 pt。
    // 正方形: 同时决定列宽和高度。20 是在 22pt 高的菜单栏里能放下的最大值(上下各留 1pt)。
    // 改为 18 会更小巧; 超过 22 会被裁切。
    private let chartSize: CGFloat = 20

    // 【尺寸-2b】菜单栏走势图显示最近多少个采样。
    // History 本身保留 90 个(面板里的大图要用 3 分钟窗口), 但 20pt 宽的菜单栏
    // 塞 90 个点时每个采样只占 0.22pt, 一次刷新位移不到半个像素, 看起来就像
    // 停住了。这里只取最近 45 个(默认 2 秒刷新 ≈ 90 秒), 每个采样约 0.45pt,
    // 每 tick 的横向移动肉眼可见。
    private let chartWindow = 45

    // 【尺寸-2c】时间刻度间隔: 每多少个采样画一根淡色竖线。
    // 45 个采样的窗口里会有 3 根, 它们跟着窗口左移, 所以即使曲线是一条
    // 水平直线, 也能看出图表在持续前进。
    private let chartTickInterval = 15

    // 【颜色-1】折线下方实心填充的不透明度(0 = 不填充)。
    // 填充画在时间刻度下面, 所以刻度仍然透得出来。
    private let chartFillOpacity = 0.28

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
    /// ⚠️ 这里的 `+2` / `+3` 是「段与段之间」的补偿余量, 会叠加到 itemView 里
    /// 的 `spacing: 2` 上。改间距时建议两边一起看:
    ///   - 图标后: iconWidth + 2
    ///   - 图表后: chartSize + 3
    /// 如果只把槽位改窄, 内容会被 SwiftUI 压缩(文字缩小); 改宽则会多出空白。
    private func slotWidth(for item: BarItem) -> CGFloat {
        let options = display(item)
        var width: CGFloat = 0
        if options.icon { width += iconWidth + 2 }
        if showsChart(for: item) { width += chartSize + 3 }
        if options.value { width += valueWidth(for: item) }
        return max(width, 1)
    }

    /// 【尺寸-3】数值列的固定宽度(单位 pt)。
    ///
    /// 这些数字不是"最小宽度", 而是**写死的宽度** —— 这是整条菜单栏不抖动的关键:
    /// 数值从 `9%` 变到 `100%`、从 `512B/s` 变到 `12.3MB/s` 时, 列宽不变,
    /// 只有里面的文字重新排布。
    ///
    /// 两行块按「最宽的字符串」定宽, 这样两行数值的字号就能写死, 不再随字符数
    /// 缩放: SF Compact 10pt 下最长串 `↑999MB/s` 约 48.1pt, 槽位 49 实际给出
    /// 49~50pt 的文字区(取决于图标/图表开关, 见 slotWidth 的 +2/+3 补偿),
    /// 正好放得下最长串, 还留 1~2pt 余量。单行数值仍保留 minimumScaleFactor 兜底。
    ///
    /// - cpuPercent / memoryPercent: 22 → 放得下 `100%`
    /// - networkSpeed / diskActivity: 49 → 两行块整串右对齐(最长串不缩放)
    /// - cpuTemperature / gpuTemperature: 20 → 放得下 `100°`
    /// - fanSpeed: 25 → 放得下 `7199`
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
    /// 三段是否出现由「设置 › 菜单栏」里每项的显示开关决定(icon / chart / value)。
    @ViewBuilder
    private func itemView(for item: BarItem) -> some View {
        let options = display(item)

        // 【间距-3】单项内部三段之间的间距(图标 ↔ 图表 ↔ 数值)。
        // 注意它和 slotWidth 里的 +2 / +3 是叠加关系。
        HStack(spacing: 2) {
            if options.icon {
                Image(systemName: item.symbolName)
                    // 图标自身的字号; 与 iconWidth(列宽)是两件事。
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

        Group {
            if item == .memoryPercent && options.pie {
                // 内存饼图: 蓝=应用、橙=联动、紫=压缩、红=交换、灰=剩余(缓存+空闲)。
                // 各片按数值比例分割, 具体画法见 Components.swift 的 MemoryPie。
                MemoryPie(app: Double(snapshot.memory.app),
                          wired: Double(snapshot.memory.wired),
                          compressed: Double(snapshot.memory.compressed),
                          swap: Double(snapshot.memory.swapUsed),
                          free: Double(max(0, snapshot.memory.total
                                           - snapshot.memory.app
                                           - snapshot.memory.wired
                                           - snapshot.memory.compressed)))
            } else {
                // 走势图: 曲线用 .primary 的 90% 不透明度, 线宽 1。
                // 缩放基准见下方 sparklineMaximum(for:)。
                //
                // newestIndex + tickInterval: 画「时间刻度」, 让刻度跟随
                // 采样左移。这样即使数值完全不变、曲线是水平直线, 也能看出
                // 图表在一直前进(纯折线左右平移在像素上无法分辨)。
                Sparkline(values: chartValues(for: item),
                          maxValue: sparklineMaximum(for: item),
                          color: .primary.opacity(0.9),
                          lineWidth: 1,
                          solidFillOpacity: chartFillOpacity,
                          newestIndex: newestIndex(for: item),
                          tickInterval: chartTickInterval)
            }
        }
        // 【尺寸-2】图表位的实际尺寸(正方形, 等于 chartSize)。
        .frame(width: chartSize, height: chartSize)
        // 底色: 10% 不透明度的主色(深色壁纸下是一层淡淡的白, 浅色下是灰)。
        .background(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Color.primary.opacity(0.10))
        )
        // 边框: 0.5pt 描边, 用于看清图表实际占用的区域。
        .overlay(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .stroke(Color.primary.opacity(0.35), lineWidth: 0.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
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
                // 单行数值字号(比基础字号 10.5 大一档, 便于扫读)。
                .font(.custom("SFCompactText-Medium", size: 11))
                .lineLimit(1)
                // 超长时最多缩到 70%, 而不是撑开槽位。
                .minimumScaleFactor(0.7)
                // 【对齐-1】在固定宽度的槽位内右对齐:
                // 数值变化时右边缘不动, 只有左边缘随位数伸缩, 观感最稳定。
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    /// 两行数值块(网络 / 磁盘共用)。
    ///
    /// 不再是「箭头列 | 数字列 | 单位列」三列, 而是每行一整串文字:
    ///
    ///      ↑65KB/s
    ///      ↓4.6MB/s
    ///
    /// 【对齐-2】整串右对齐: 两行的右边缘永远对齐;
    /// 箭头紧贴数字(不再有列的固定留白), 数字最多 3 字符(规则见 MenuBarNumber.speed)。
    ///
    /// 宽度由调用方的槽位(valueWidth = 49)决定; 槽位已按最长串(`↑999MB/s`)定宽,
    /// 所以这里的字号是固定的: 不管数值是 `0.0KB/s` 还是 `999MB/s`, 两行都同样大。
    private func twoLineValues(up: Double, down: Double) -> some View {
        let upValue = MenuBarNumber.speed(up)
        let downValue = MenuBarNumber.speed(down)

        return VStack(alignment: .trailing, spacing: lineSpacing) {
            Text("↑" + upValue.number + upValue.unit)
            Text("↓" + downValue.number + downValue.unit)
        }
        // 两行字比单行数值小一点(10 vs 11), 这样两行叠起来 + 负行距才能塞进 22pt。
        //
        // ⚠️ 这里不能再加 minimumScaleFactor: 槽位已经按最长串留够宽度, 再缩放
        // 只会让每一行按自己的字符数缩成不同字号(两行一大一小, 刷新时还会来回跳)。
        .font(.custom("SFCompactText-Regular", size: 10))
        .lineLimit(1)
        // 在固定宽度的槽位里靠右排列, 保证两行右边缘对齐。
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    // MARK: - 数值格式

    /// 【间距-4】两行之间的行距(负值 = 更紧凑)。
    /// 影响: 上下两行数字的垂直间距, 以及箭头与数字的垂直对齐。
    /// 调大(趋近 0)→ 两行更松但可能超出 22pt 高度; 调小 → 更挤。
    ///
    /// 字号固定为 10pt 后, 两行的自然高度会略超 22pt(第二行 `/` 的下缘被裁掉),
    /// 所以收在 -1.5: 既保住两行之分, 又让文字完整落在 22pt 的高度里。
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

    /// 走势图只画最近 `chartWindow` 个采样, 这里统一裁一次。
    private func chartValues(for item: BarItem) -> [Double] {
        Array((histories[item] ?? []).suffix(chartWindow))
    }

    /// 最新采样在全局时间轴上的序号。
    /// 没传 anchor 的调用(例如预览/画布)退化为按当前数组计算, 此时刻度不移动。
    private func newestIndex(for item: BarItem) -> Int {
        if let anchor = historyAnchors[item] { return anchor }
        return (histories[item]?.count ?? 0) - 1
    }

    /// 走势图的纵向缩放基准:
    /// - 百分比固定 0…1(满格 = 100%);
    /// - 其它指标(速率/温度/转速)按窗口内最大值自适应, 保证曲线有起伏。
    private func sparklineMaximum(for item: BarItem) -> Double? {
        switch item {
        case .cpuPercent, .memoryPercent:
            return 1
        default:
            // 必须和实际画出来的窗口一致, 否则更早的大尖峰会把当前曲线压扁。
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
    /// 数字**最多 3 个字符**, 单位负责换档:
    ///   - 小于 10: 保留 1 位小数, 形如 `0.0` / `9.9`(正好 3 个字符);
    ///   - 10 及以上: 不显示小数, 形如 `42` / `150`(2~3 个字符);
    ///   - 超过 3 个字符(如 `1000`)就升一级单位, 重新格式化(`1.0MB/s`)。
    ///
    /// 最小单位是 KB/s(不出现 B/s): 字节数先除以 1000 再格式化,
    /// 所以 480 B/s 显示 `0.5KB/s`, 而低于约 50 B/s 会显示 `0.0KB/s`。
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

    /// 3 字符规则的具体格式:
    /// `< 9.95` 用 1 位小数(`0.0`…`9.9`), 否则取整(`10`、`42`、`150`)。
    /// 用 9.95 而不是 10 做分界, 是因为 `9.96` 四舍五入后会变成 4 个字符的 `10.0`。
    private static func format(_ value: Double) -> String {
        if value >= 9.95 {
            return String(format: "%.0f", value)
        }
        return String(format: "%.1f", value)
    }

    /// 字节数: 635K、1.2M —— 不带空格。
    /// 目前菜单栏没有直接调用(磁盘/网络都走 speed), 保留给以后可能用到的简写。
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
