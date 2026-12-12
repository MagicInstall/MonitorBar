//
//  DashboardView.swift
//  MonitorBar
//
//  点击菜单栏图标后弹出的监控面板(纯 SwiftUI)。
//

import SwiftUI

struct DashboardView: View {

    @EnvironmentObject private var monitor: SystemMonitor
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var updater: UpdateChecker

    /// 是否是独立窗口里的仪表板(而不是菜单栏弹出的面板)。
    var isDetached: Bool = false

    /// 面板的实际高度变化时回调, 让承载它的 NSPopover 跟着缩放。
    var onHeightChange: ((CGFloat) -> Void)?

    /// 点击右上角图钉: 面板 <-> 独立窗口。
    var onToggleDetach: (() -> Void)?

    /// 卡片区内容的自然高度(含 10pt 内边距), 由 `cards` 里的 GeometryReader 量出。
    @State private var contentHeight: CGFloat = 0

    /// 鼠标是否停在更新提示上(只影响底色深浅)。
    @State private var bannerHovering = false

    /// 面板宽度, 弹窗容器与视图共用。
    static let panelWidth: CGFloat = 348

    /// 卡片区最高高度: 超过它就改为滚动, 面板不再继续长高。
    /// 上限沿用旧版 760pt 面板的高度; 屏幕较矮时再给菜单栏和屏幕边缘留出余量。
    private var maxContentHeight: CGFloat {
        let screenHeight = NSScreen.main?.visibleFrame.height ?? 900
        return max(200, min(660, screenHeight - 120))
    }

    var body: some View {
        VStack(spacing: 0) {
            // 独立窗口有自己的系统标题栏, 不再显示仪表板自带的标题行。
            if !isDetached {
                header
                Divider()
            }
            ScrollView(.vertical, showsIndicators: true) {
                cards
            }
            .frame(height: scrollHeight)
            updateBanner
            Divider()
            footer
        }
        .frame(width: Self.panelWidth)
        .background(.ultraThinMaterial)
        .background(
            // 整块面板的自然高度: 头部 + 卡片区 + 底栏, 交给 NSPopover 当内容尺寸。
            //
            // 尺寸只有布局阶段才确定, 所以用 onAppear / onChange 直接上报,
            // 不走 PreferenceKey —— NSHostingController 放进 NSPopover 时,
            // 布局阶段算出的偏好值不会被重新投递回 onPreferenceChange。
            GeometryReader { proxy in
                Color.clear
                    .onAppear { onHeightChange?(proxy.size.height) }
                    .onChange(of: proxy.size.height) { _, height in
                        onHeightChange?(height)
                    }
                    // 每次弹出前强制按当前布局再报一次, 不用等尺寸"变化"。
                    .onChange(of: settings.dashboardRefreshToken) { _, _ in
                        onHeightChange?(proxy.size.height)
                    }
            }
        )
    }

    /// 卡片区实际显示高度。
    ///
    /// 首次布局时 `contentHeight` 还是 0, 不能直接把 ScrollView 压成 0 高:
    /// 那样里面的内容不会被排布, 也就量不出高度, 会永远停在 0。
    /// 所以先给一个占位高度, 等量到真实内容高度后再替换。
    private var scrollHeight: CGFloat {
        contentHeight > 0 ? min(contentHeight, maxContentHeight) : min(420, maxContentHeight)
    }

    /// 记下卡片区内容的自然高度, 用来给 ScrollView 定高(首次为 0, 见 `scrollHeight`)。
    private func reportContentHeight(_ height: CGFloat) {
        guard height > 0, abs(height - contentHeight) > 0.5 else { return }
        contentHeight = height
    }

    /// 卡片列表。
    ///
    /// ScrollView 在纵向上不限制内容高度, 所以这里先按自然高度排布、量出总高,
    /// 再由外层决定实际显示多高; 只有超过 `maxContentHeight` 时才出现滚动。
    @ViewBuilder
    private var cards: some View {
        Group {
            if visibleCards.isEmpty {
                emptyState
                    .padding(10)
            } else {
                VStack(spacing: 8) {
                    ForEach(cardBlocks, id: \.self) { block in
                        cardBlock(block)
                    }
                }
                .padding(10)
            }
        }
        .background(
            GeometryReader { proxy in
                Color.clear
                    .onAppear { reportContentHeight(proxy.size.height) }
                    .onChange(of: proxy.size.height) { _, height in
                        reportContentHeight(height)
                    }
                    .onChange(of: settings.dashboardRefreshToken) { _, _ in
                        reportContentHeight(proxy.size.height)
                    }
            }
        )
    }

    // MARK: 卡片排布

    /// 面板里实际显示的卡片: 已勾选, 且本机具备对应硬件。
    private var visibleCards: [PanelCard] {
        settings.orderedPanelCards.filter { card in
            settings.isPanelCardEnabled(card) && isAvailable(card)
        }
    }

    private func isAvailable(_ card: PanelCard) -> Bool {
        switch card {
        case .fan: return !monitor.snapshot.fans.isEmpty
        case .power: return monitor.snapshot.power.systemWatts != nil
        default: return true
        }
    }

    /// 仪表板排布: 半宽卡片分左右两列各自向上贴紧; 整宽卡片独占一行。
    ///
    /// 这样矮卡片下面不会留出一整块空白, 也不需要把卡片拉高来对齐;
    /// 左右两列按原顺序交替放入(第 1、3、5… 张在左, 第 2、4、6… 张在右),
    /// 与设置页里一行两张的阅读顺序保持一致。
    private enum CardBlock: Hashable {
        case columns(left: [PanelCard], right: [PanelCard])
        case full(PanelCard)
    }

    private var cardBlocks: [CardBlock] {
        var blocks: [CardBlock] = []
        var left: [PanelCard] = []
        var right: [PanelCard] = []
        var nextIsLeft = true

        func flushColumns() {
            guard !left.isEmpty || !right.isEmpty else { return }
            blocks.append(.columns(left: left, right: right))
            left = []
            right = []
            nextIsLeft = true
        }

        for card in visibleCards {
            if settings.isPanelCardHalfWidth(card) {
                if nextIsLeft {
                    left.append(card)
                } else {
                    right.append(card)
                }
                nextIsLeft.toggle()
            } else {
                // 整宽卡片要占满两列, 先把当前两列收尾。
                flushColumns()
                blocks.append(.full(card))
            }
        }
        flushColumns()
        return blocks
    }

    @ViewBuilder
    private func cardBlock(_ block: CardBlock) -> some View {
        switch block {
        case .columns(let left, let right):
            HStack(alignment: .top, spacing: 8) {
                cardColumn(left)
                cardColumn(right)
            }
        case .full(let card):
            cardView(for: card, compact: false)
        }
    }

    /// 一列半宽卡片, 各自按内容高度堆叠, 列与列之间互不影响。
    @ViewBuilder
    private func cardColumn(_ cards: [PanelCard]) -> some View {
        VStack(spacing: 8) {
            ForEach(cards) { card in
                cardView(for: card, compact: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func cardView(for card: PanelCard, compact: Bool) -> some View {
        switch card {
        case .cpu:
            cpuCard(compact: compact)
        case .memory:
            memoryCard(compact: compact)
        case .network:
            networkCard(compact: compact)
        case .disk:
            diskCard(compact: compact)
        case .thermal:
            thermalCard(compact: compact)
        case .fan:
            fanCard(compact: compact)
        case .power:
            if let watts = monitor.snapshot.power.systemWatts {
                powerCard(watts, compact: compact)
            }
        }
    }

    /// 所有卡片都被关掉时的占位, 给用户一个回到设置页的入口。
    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "square.grid.2x2")
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(.tertiary)

            Text("仪表板里没有可显示的卡片")
                .font(.system(size: 12, weight: .medium))

            Text("在「设置 › 仪表板」里勾选要显示的卡片。")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)

            Button("打开设置") {
                SettingsWindowController.shared.present(page: .dashboard)
            }
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: 头部

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.tint)
            Text("MonitorBar")
                .font(.system(size: 12, weight: .semibold))
            Spacer()
            Button {
                onToggleDetach?()
            } label: {
                Image(systemName: "macwindow")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .help("变为独立窗口")
            .accessibilityLabel("变为独立窗口")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    // MARK: CPU

    private func cpuCard(compact: Bool) -> some View {
        MetricCard(title: "CPU",
                   symbol: "cpu",
                   subtitle: compact ? nil : "负载 \(Format.load(monitor.snapshot.cpu.loadAverages))") {
            HStack(alignment: .bottom, spacing: 6) {
                MetricValue(value: Format.percentNumber(monitor.snapshot.cpu.total),
                            unit: "%",
                            color: MeterColor.forUsage(monitor.snapshot.cpu.total))
                Spacer(minLength: 0)
                Sparkline(values: monitor.cpuHistory.values,
                          maxValue: 1,
                          color: MeterColor.forUsage(monitor.snapshot.cpu.total),
                          lineWidth: 1.5,
                          showsFill: true)
                    .frame(width: compact ? 54 : 96, height: 26)
            }

            // 半宽时放不下 2 列核心网格, 只保留总览。
            if !compact, !monitor.snapshot.cpu.cores.isEmpty {
                CoreGrid(cores: monitor.snapshot.cpu.cores)
            }

            HStack(spacing: compact ? 6 : 14) {
                legend("用户", monitor.snapshot.cpu.user, compact: compact)
                legend("系统", monitor.snapshot.cpu.system, compact: compact)
                legend("空闲", monitor.snapshot.cpu.idle, compact: compact)
            }
        }
    }

    private func legend(_ title: String, _ value: Double, compact: Bool) -> some View {
        HStack(spacing: compact ? 3 : 4) {
            Text(title)
                .font(.system(size: compact ? 9 : 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(Format.percent(value))
                .font(.system(size: compact ? 9 : 10, weight: .medium, design: .monospaced))
                .lineLimit(1)
        }
    }

    // MARK: 内存

    private func memoryCard(compact: Bool) -> some View {
        let memory = monitor.snapshot.memory
        return MetricCard(title: "内存",
                          symbol: "memorychip",
                          subtitle: "压力 \(memory.pressureText)") {
            VStack(alignment: .leading, spacing: compact ? 11 : 6) {
                HStack(alignment: .bottom, spacing: 6) {
                    MetricValue(value: Format.percentNumber(memory.usedFraction),
                                unit: "%",
                                color: MeterColor.forUsage(memory.usedFraction))
                    Spacer(minLength: 0)
                    Text("\(Format.byteString(Double(memory.used))) / \(Format.byteString(Double(memory.total)))")
                        .font(.system(size: compact ? 9 : 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }

                LevelBar(fraction: memory.usedFraction,
                         color: MeterColor.forUsage(memory.usedFraction),
                         height: 6)
            }

            // 半宽卡片只保留总占用和进度条, 四项构成明细留给整宽显示。
            if !compact {
                VStack(spacing: 3) {
                    DetailRow(label: "应用内存",
                              value: Format.byteString(Double(memory.app)))
                    DetailRow(label: "联动内存",
                              value: Format.byteString(Double(memory.wired)))
                    DetailRow(label: "压缩内存",
                              value: Format.byteString(Double(memory.compressed)))
                    if memory.swapTotal > 0 {
                        DetailRow(label: "交换空间",
                                  value: "\(Format.byteString(Double(memory.swapUsed))) / \(Format.byteString(Double(memory.swapTotal)))")
                    }
                }
            }
        }
    }

    // MARK: 网络

    private func networkCard(compact: Bool) -> some View {
        let network = monitor.snapshot.network
        return MetricCard(title: "网络",
                          symbol: "network",
                          subtitle: network.activeInterface.isEmpty ? nil : network.activeInterface) {
            HStack(spacing: compact ? 10 : 16) {
                speedColumn(symbol: "arrow.down",
                            title: "下载",
                            text: Format.bytesPerSecond(network.downloadBytesPerSecond),
                            compact: compact)
                speedColumn(symbol: "arrow.up",
                            title: "上传",
                            text: Format.bytesPerSecond(network.uploadBytesPerSecond),
                            compact: compact)
                Spacer(minLength: 0)
            }

            Sparkline(values: monitor.downloadHistory.values,
                      maxValue: max(monitor.downloadHistory.maximum, 1),
                      color: .blue,
                      lineWidth: 1.5,
                      showsFill: true)
                .frame(height: compact ? 22 : 26)

            DetailRow(label: compact ? "累计" : "本次开机累计",
                      value: "↓ \(Format.byteString(Double(network.totalDownloaded)))  ↑ \(Format.byteString(Double(network.totalUploaded)))",
                      compact: compact)
        }
    }

    private func speedColumn(symbol: String, title: String, text: String, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            Text(text)
                .font(.system(size: compact ? 12 : 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    // MARK: 磁盘

    private func diskCard(compact: Bool) -> some View {
        let disk = monitor.snapshot.disk
        return MetricCard(title: "磁盘",
                          symbol: "internaldrive",
                          subtitle: "可用 \(Format.byteString(Double(disk.freeBytes)))") {
            HStack(spacing: compact ? 10 : 16) {
                speedColumn(symbol: "arrow.down",
                            title: "读取",
                            text: Format.bytesPerSecond(disk.readBytesPerSecond),
                            compact: compact)
                speedColumn(symbol: "arrow.up",
                            title: "写入",
                            text: Format.bytesPerSecond(disk.writeBytesPerSecond),
                            compact: compact)
                Spacer(minLength: 0)
            }

            LevelBar(fraction: disk.freeFraction,
                     color: disk.freeFraction < 0.1 ? .red : .blue,
                     height: 5)

            DetailRow(label: "容量",
                      value: "\(Format.byteString(Double(disk.totalBytes - disk.freeBytes))) / \(Format.byteString(Double(disk.totalBytes)))",
                      compact: compact)
        }
    }

    // MARK: 温度

    private func thermalCard(compact: Bool) -> some View {
        let snapshot = monitor.snapshot
        return MetricCard(title: "温度", symbol: "thermometer.medium") {
            VStack(spacing: 3) {
                DetailRow(label: "CPU 最高",
                          value: snapshot.cpuTemperature.map(Format.temperature) ?? "不可用",
                          valueColor: temperatureColor(snapshot.cpuTemperature),
                          compact: compact)
                DetailRow(label: "GPU 最高",
                          value: snapshot.gpuTemperature.map(Format.temperature) ?? "不可用",
                          valueColor: temperatureColor(snapshot.gpuTemperature),
                          compact: compact)
                if let battery = snapshot.batteryTemperature {
                    DetailRow(label: "电池",
                              value: Format.temperature(battery),
                              compact: compact)
                }

                ForEach(pinnedReadings) { reading in
                    DetailRow(label: reading.name,
                              value: Format.temperature(reading.celsius),
                              valueColor: temperatureColor(reading.celsius),
                              compact: compact)
                }
            }
        }
    }

    private var pinnedReadings: [ThermalReading] {
        let readings = monitor.snapshot.thermals
        return settings.pinnedSensors.compactMap { key in
            readings.first { $0.key == key }
        }
    }

    private func temperatureColor(_ value: Double?) -> Color {
        guard let value else { return .secondary }
        if value >= 90 { return .red }
        if value >= 75 { return .orange }
        return .primary
    }

    // MARK: 风扇

    private func fanCard(compact: Bool) -> some View {
        MetricCard(title: "风扇", symbol: "fan") {
            VStack(spacing: compact ? 5 : 6) {
                ForEach(monitor.snapshot.fans) { fan in
                    VStack(spacing: compact ? 7 : 3) {
                        HStack {
                            Text(fan.name)
                                .font(.system(size: compact ? 10 : 11))
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 4)
                            Text(Format.rpm(fan.rpm))
                                .font(.system(size: compact ? 10 : 11, weight: .medium, design: .monospaced))
                        }
                        LevelBar(fraction: fan.fraction, color: .teal, height: 5)
                    }
                }
            }
        }
    }

    // MARK: 功耗

    private func powerCard(_ watts: Double, compact: Bool) -> some View {
        MetricCard(title: "功耗", symbol: "bolt") {
            HStack(alignment: .bottom) {
                MetricValue(value: String(format: "%.1f", watts),
                            unit: "W",
                            size: compact ? 20 : 22)
                Spacer(minLength: 0)
                Text(compact ? "整机" : "整机(由 SMC 报告)")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
    }

    // MARK: 更新提示

    /// 发现新版本时, 在卡片区与底栏之间插入一条可点击的提示。
    ///
    /// 只做「告知 + 入口」, 真正的更新说明、下载与重启安装都在「设置 › 关于」,
    /// 避免在菜单栏弹窗里塞进下载进度、失败重试这些需要展开讨论的状态。
    @ViewBuilder
    private var updateBanner: some View {
        // 用「已知有更新」而不是「当前状态是 available」: 下载中、已就绪、
        // 或者用户点了「稍后」, 提示都应该继续挂着, 直到真的装上新版本
        if let release = updater.pendingUpdate {
            Button {
                SettingsWindowController.shared.present(page: .about)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.circle.fill")
                        .foregroundStyle(.tint)

                    Text("新版本 \(release.version) 可用")
                        .lineLimit(1)

                    Spacer(minLength: 6)

                    Text("查看")
                        .foregroundStyle(.secondary)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .font(.system(size: 11))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                // 整条都能点, 不只是文字
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .background(Color.accentColor.opacity(bannerHovering ? 0.15 : 0.07))
            .onHover { bannerHovering = $0 }
            .help("打开「设置 › 关于」查看并安装更新")
            .accessibilityLabel("有新版本 \(release.version), 点击打开关于页")
            .transition(.opacity)
        }
    }

    // MARK: 底部

    private var footer: some View {
        HStack(spacing: 14) {
            Button {
                SettingsWindowController.shared.present()
            } label: {
                footerLabel("设置", symbol: "gearshape")
            }
            .buttonStyle(.borderless)

            Button {
                openActivityMonitor()
            } label: {
                footerLabel("活动监视器", symbol: "waveform.path.ecg")
            }
            .buttonStyle(.borderless)

            Spacer()

            Button {
                NSApp.terminate(nil)
            } label: {
                footerLabel("退出", symbol: "power")
            }
            .buttonStyle(.borderless)
        }
        // 不要焦点框: 面板弹出时第一个按钮会被系统聚焦, 出现蓝色描边。
        .focusEffectDisabled()
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    /// 底部按钮的图标 + 文字; 用 HStack 收紧间距, 比系统 Label 的默认间隔更近一点。
    private func footerLabel(_ title: String, symbol: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol)
            Text(title)
        }
        .font(.system(size: 11))
    }

    private func openActivityMonitor() {
        let url = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        NSWorkspace.shared.open(url)
    }
}
