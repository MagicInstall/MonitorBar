//
//  SettingsView.swift
//  MonitorBar
//
//  偏好设置(纯 SwiftUI, 取代原来的 Preferences.xib + NSToolbar)。
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - 通用

struct GeneralSettingsView: View {

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var monitor: SystemMonitor

    @State private var loginEnabled = LoginItem.isEnabled
    @State private var loginStatus = LoginItem.statusDescription
    @State private var loginError: String?
    @State private var requiresApproval = LoginItem.requiresApproval

    var body: some View {
        Form {
            Section {
                HStack(spacing: 10) {
                    Text(L.t("settings.general.refreshInterval"))
                        .layoutPriority(1)
                    Slider(value: Binding(get: { settings.refreshInterval },
                                          set: { newValue in
                                              settings.refreshInterval = newValue
                                              monitor.updateInterval(newValue)
                                          }),
                           in: 0.5...10,
                           step: 0.5)
                        .frame(maxWidth: .infinity)
                    Text(L.f("settings.general.secondsFormat", settings.refreshInterval))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .frame(width: 44, alignment: .trailing)
                }
                .frame(maxWidth: .infinity)
            } header: {
                Text(L.t("settings.general.sampling"))
            }

            Section {
                Picker(L.t("settings.general.temperatureUnit"),
                       selection: $settings.temperatureUnit) {
                    ForEach(TemperatureUnit.allCases) { unit in
                        Text(unit.symbol).tag(unit)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text(L.t("settings.general.units"))
            }

            Section {
                Toggle(L.t("settings.general.launchAtLogin"),
                       isOn: Binding(get: { loginEnabled },
                                     set: { setLaunchAtLogin($0) }))

                HStack(spacing: 6) {
                    Text(L.t("settings.general.status"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Text(loginStatus)
                        .font(.system(size: 11))
                        .foregroundStyle(loginEnabled ? .green : .secondary)

                    Spacer()

                    if requiresApproval || loginError != nil {
                        Button(L.t("settings.general.openLoginItems")) {
                            LoginItem.openSystemSettings()
                        }
                        .controlSize(.small)
                    }
                }

                if let loginError {
                    Text(loginError)
                        .font(.system(size: 10))
                        .foregroundStyle(.red)
                }

                Text(L.t("settings.general.loginHelp"))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text(L.t("settings.general.startup"))
            }

        }
        .formStyle(.grouped)
        .safeAreaInset(edge: .bottom) {
            Text(deviceSummary)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, 14)
                .padding(.bottom, 10)
        }
        .frame(width: 380, height: 420)
        .onAppear(perform: refreshLoginState)
    }

    /// 芯片 / 核心数 / 内存 / SMC / 传感器数量, 统一放在页面底部一行小字
    private var deviceSummary: String {
        var parts: [String] = []
        if let chip = chipName { parts.append(chip) }
        parts.append(L.f("settings.general.coresFormat", monitor.snapshot.cpu.cores.count))
        let memory = Format.byteString(Double(monitor.snapshot.memory.total))
        if memory != "—" { parts.append(L.f("settings.general.memoryFormat", memory)) }
        parts.append(L.t(monitor.smcAvailable ? "settings.general.smcConnected" : "settings.general.smcUnavailable"))
        parts.append(L.f("settings.general.sensorCountFormat", monitor.snapshot.thermals.count))
        return parts.joined(separator: " · ")
    }

    private var chipName: String? {
        var size = 0
        guard sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("machdep.cpu.brand_string", &buffer, &size, nil, 0) == 0 else { return nil }
        let value = String(cString: buffer)
        return value.isEmpty ? nil : value
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        loginError = LoginItem.setEnabled(enabled)
        refreshLoginState()
    }

    private func refreshLoginState() {
        loginEnabled = LoginItem.isEnabled
        requiresApproval = LoginItem.requiresApproval
        loginStatus = LoginItem.statusDescription
    }
}

// MARK: - 菜单栏

struct MenuBarSettingsView: View {

    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        VStack(spacing: 0) {
            List {
                Section {
                    ForEach(Array(settings.orderedItems.enumerated()), id: \.element) { entry in
                        MenuBarItemRow(item: entry.element,
                                       isFirstHidden: entry.offset == settings.barItems.count
                                           && settings.barItems.count < settings.orderedItems.count,
                                       isFirstEnabled: settings.barItems.first == entry.element,
                                       isLastRow: entry.offset == settings.orderedItems.count - 1)
                            .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                    }
                    .onMove { source, destination in
                        settings.move(from: source, to: destination)
                    }
                } header: {
                    Text(L.t("settings.menuBar.dragToReorder"))
                }
            }
            .listStyle(.inset)

            // 说明文本固定在页面底部, 不参与上方列表的滚动。
            Divider()
                .padding(.horizontal, 14)
            VStack(alignment: .leading, spacing: 3) {
                Text(L.t("settings.menuBar.spaceWarning"))
                Text(L.t("settings.menuBar.optionHint"))
                Text(L.t("settings.menuBar.firstItemHint"))
            }
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .frame(width: 380, height: 530)
    }
}

/// 菜单栏设置里的一行: 勾选 + 名称 + 隔空/图标/图表(成对项为左右两根)/数值(以及内存的饼图)开关 + 拖动把手。
struct MenuBarItemRow: View {

    let item: BarItem
    var isFirstHidden: Bool = false
    /// 该项是否就是菜单栏最左边的第一个指标。
    var isFirstEnabled: Bool = false
    /// 该项是否是列表最后一行(最后一行不画底部分隔线)。
    var isLastRow: Bool = false

    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        let options = settings.display(for: item)
        let chartNames = item.chartPairNames
        // 磁盘容量是已用/可用的比例关系, 两根图表开关用饼图图标更直观。
        let chartSymbol = item == .diskCapacity ? "chart.pie.fill" : "chart.bar.xaxis"

        VStack(alignment: .leading, spacing: 4) {
            if isFirstHidden {
                // 已勾选 / 未勾选的分界
                VStack(alignment: .leading, spacing: 3) {
                    DashedLine()
                    Text(L.t("settings.menuBar.hidden"))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)
                .padding(.bottom, 2)
            }

            HStack(spacing: 5) {
                Toggle("", isOn: Binding(get: { settings.isEnabled(item) },
                                         set: { settings.setEnabled(item, $0) }))
                    .labelsHidden()
                    .toggleStyle(.checkbox)

                Image(systemName: item.symbolName)
                    .frame(width: 16)
                    .foregroundStyle(.secondary)

                Text(item.title)

                Spacer(minLength: 8)

                // 隔空开关和内容开关放在一起, 顺序与菜单栏里的排布一致:
                // 隔空 → 图标 → 图表(成对项为左/右两根) → (饼图) → 数值。
                // 最顶项没有左侧相邻项, 隔空开关无意义; 隐藏它, 但保留等宽占位,
                // 这样其它开关仍与下面各行对齐。
                if isFirstEnabled {
                    Color.clear
                        .frame(width: 18, height: 20)
                } else {
                    optionButton(help: L.t("settings.menuBar.gapHelp"),
                                 symbol: "arrow.left.and.right",
                                 isOn: options.leadingGap) {
                        settings.toggle(\.leadingGap, for: item)
                    }
                }

                optionButton(help: L.t("settings.menuBar.iconHelp"), symbol: item.symbolName, isOn: options.icon) {
                    settings.toggle(\.icon, for: item)
                }
                optionButton(help: item.hasSecondaryChart
                             ? L.f("settings.menuBar.chartHelpFormat", chartNames.0)
                             : L.t("settings.menuBar.chartHelp"),
                             symbol: chartSymbol,
                             isOn: options.chart) {
                    settings.toggle(\.chart, for: item)
                }
                if item.hasSecondaryChart {
                                 optionButton(help: L.f("settings.menuBar.chartHelpFormat", chartNames.1),
                                 symbol: chartSymbol,
                                 isOn: options.secondaryChart) {
                        settings.toggle(\.secondaryChart, for: item)
                    }
                }
                if item.supportsPie {
                    optionButton(help: L.t("settings.menuBar.pieHelp"), symbol: "chart.pie.fill", isOn: options.pie) {
                        settings.toggle(\.pie, for: item)
                    }
                }
                optionButton(help: L.t("settings.menuBar.valueHelp"), symbol: "textformat.123", isOn: options.value) {
                    settings.toggle(\.value, for: item)
                }

                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
                    // 让整组开关往左收, 和拖动手柄之间留出明显的距离。
                    .padding(.leading, 12)
                    .help(L.t("settings.menuBar.dragHelp"))
            }
            .padding(.vertical, 1)
        }
        // 所有拖动行共用同一条浅色实线分隔, 不复用 List 的原生分隔线,
        // 避免「未显示」头所在行把某一条原生线拉长。
        .overlay(alignment: .bottom) {
            if !isLastRow {
                MenuBarRowSeparator()
                    .offset(y: 4)
            }
        }
        .listRowSeparator(.hidden)
    }

    private func optionButton(help: String,
                              symbol: String,
                              isOn: Bool,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isOn ? Color.accentColor : Color.secondary.opacity(0.45))
                .frame(width: 18, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isOn ? Color.accentColor.opacity(0.14) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}

/// 虚线分隔线
struct DashedLine: View {
    var body: some View {
        GeometryReader { geometry in
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0.5))
                path.addLine(to: CGPoint(x: geometry.size.width, y: 0.5))
            }
            .stroke(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            .foregroundStyle(.secondary.opacity(0.55))
        }
        .frame(height: 1)
    }
}

/// 拖动行之间统一的浅色实线分隔。
///
/// 不用 List 的原生分隔线: 带「未显示」头的行会把原生线拉长; 这里所有行
/// 共用同一个视图、同一缩进和同一粗细, 保证每条线完全一致。
struct MenuBarRowSeparator: View {
    var body: some View {
        Rectangle()
            .fill(Color(nsColor: .separatorColor))
            .frame(height: 1)
            .padding(.leading, 40)
    }
}

// MARK: - 仪表板

/// 仪表板页拖动格子的临时状态。
///
/// 拖动过程中直接写回设置, 外层的格子才能实时让位; 同时记下拖动前的顺序,
/// 如果最后没有真正落下(拖到窗口外、按 Esc 等), 把顺序恢复回去。
@MainActor
private final class PanelDragState: ObservableObject {

    @Published private(set) var card: PanelCard?

    private let settings = AppSettings.shared
    private var snapshot: (enabled: [PanelCard], hidden: [PanelCard])?
    private var didDrop = false
    private var mouseReleased = false
    private var releaseTimer: Timer?
    private var startPoint: CGPoint?
    private var lastHover: (target: PanelCard, after: Bool)?

    func begin(_ card: PanelCard) {
        self.card = card
        snapshot = (settings.panelCards, settings.hiddenPanelCards)
        didDrop = false
        mouseReleased = false
        startPoint = NSEvent.mouseLocation
        lastHover = nil

        startReleaseWatcher()
    }

    /// 拖到目标格子上: 立即重排, 让目标及其后面的格子让出位置。
    func hover(_ target: PanelCard, point: CGPoint, frame: CGRect) {
        guard let card, card != target else { return }
        if isNearStart() {
            restoreOriginalOrder()
            return
        }
        let after = resolvePlacement(card: card, target: target, point: point, frame: frame)
        applyMove(card, target: target, after: after)
    }

    func drop(on target: PanelCard, point: CGPoint, frame: CGRect) {
        guard let card else { return }
        didDrop = true
        if isNearStart() {
            restoreOriginalOrder()
        } else {
            let after = resolvePlacement(card: card, target: target, point: point, frame: frame)
            applyMove(card, target: target, after: after)
        }
        self.card = nil
        snapshot = nil
        startPoint = nil
        lastHover = nil
        stopReleaseWatcher()
    }

    /// 拖动被取消: 恢复拖动前的顺序。
    func cancel() {
        guard card != nil else { return }
        if let snapshot {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                settings.setPanelOrder(enabled: snapshot.enabled, hidden: snapshot.hidden)
            }
        }
        card = nil
        snapshot = nil
        startPoint = nil
        lastHover = nil
        stopReleaseWatcher()
    }

    private func cancelIfNeeded() {
        guard card != nil, !didDrop else { return }
        cancel()
    }

    /// 根据落点在目标格子的上半/下半决定插到前面还是后面。
    ///
    /// 同一行的两张半宽格子固定交换位置; 其它情况用落点高度判断,
    /// 这样从下方拖到最后一行的下半部分时, 会直接落到已显示区末尾。
    private func resolvePlacement(card: PanelCard,
                                  target: PanelCard,
                                  point: CGPoint,
                                  frame: CGRect) -> Bool {
        if let forced = halfWidthPairPlacement(card: card, target: target) {
            lastHover = (target, forced)
            return forced
        }

        let ratio = frame.height > 0
            ? min(max((point.y - frame.minY) / frame.height, 0), 1)
            : 0.5

        let after: Bool
        if let lastHover, lastHover.target == target {
            if ratio < 0.35 {
                after = false
            } else if ratio > 0.65 {
                after = true
            } else {
                after = lastHover.after
            }
        } else {
            after = ratio > 0.5
        }
        lastHover = (target, after)
        return after
    }

    /// 同一行左右并排的半宽格子: 左 -> 右固定插到后面, 右 -> 左固定插到前面。
    private func halfWidthPairPlacement(card: PanelCard, target: PanelCard) -> Bool? {
        guard settings.isPanelCardHalfWidth(card),
              settings.isPanelCardHalfWidth(target) else { return nil }

        for cards in [settings.panelCards, settings.hiddenPanelCards] {
            var pending: PanelCard?
            for item in cards {
                if settings.isPanelCardHalfWidth(item) {
                    if let first = pending {
                        if first == card && item == target { return true }
                        if first == target && item == card { return false }
                        pending = nil
                    } else {
                        pending = item
                    }
                } else {
                    pending = nil
                }
            }
        }
        return nil
    }

    private func applyMove(_ card: PanelCard, target: PanelCard, after: Bool) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            settings.movePanelCard(card, relativeTo: target, after: after)
        }
    }

    /// 拖回起点附近就恢复拖动前的顺序, 相当于把卡片放回原位。
    private func restoreOriginalOrder() {
        guard let snapshot else { return }
        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            settings.setPanelOrder(enabled: snapshot.enabled, hidden: snapshot.hidden)
        }
    }

    private func isNearStart() -> Bool {
        guard let startPoint else { return false }
        let point = NSEvent.mouseLocation
        let dx = point.x - startPoint.x
        let dy = point.y - startPoint.y
        let radius: CGFloat = 40
        return dx * dx + dy * dy <= radius * radius
    }

    /// onDrag 没有取消回调, 用鼠标按键状态兜底。
    ///
    /// 本地事件监听在 AppKit 拖拽会话里收不到 mouseUp, 所以改成轻量轮询:
    /// 松手后等两拍(约 0.2 秒), 如果 performDrop 还没发生, 就恢复原顺序。
    private func startReleaseWatcher() {
        stopReleaseWatcher()

        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.watchRelease() }
        }
        RunLoop.main.add(timer, forMode: .common)
        RunLoop.main.add(timer, forMode: .eventTracking)
        releaseTimer = timer
    }

    private func watchRelease() {
        guard card != nil else {
            stopReleaseWatcher()
            return
        }
        guard NSEvent.pressedMouseButtons & 0x1 == 0 else {
            mouseReleased = false
            return
        }
        if isNearStart() {
            restoreOriginalOrder()
        }
        if mouseReleased {
            cancelIfNeeded()
        } else {
            mouseReleased = true
        }
    }

    private func stopReleaseWatcher() {
        releaseTimer?.invalidate()
        releaseTimer = nil
    }
}

/// 记录每个格子在仪表板页坐标系里的实际位置。
///
/// 拖放热区不挂在单个格子上, 而是挂在整个网格外面:
/// 这样左右两列的格子都在同一个命中平面里, 不会出现「左边拖到右边」
/// 时右侧格子收不到拖放事件的问题。
private struct PanelTileFrameKey: PreferenceKey {
    static var defaultValue: [PanelCard: CGRect] = [:]

    static func reduce(value: inout [PanelCard: CGRect],
                       nextValue: () -> [PanelCard: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

@MainActor
private final class PanelTileFrameStore: ObservableObject {
    var frames: [PanelCard: CGRect] = [:]
}

/// 仪表板设置页的格子布局。
///
/// 不用外层按行分组的 ForEach: 那样拖动重排时整行会被当成新视图,
/// 动画会交叉淡入淡出而不是连续让位。这里让所有格子保持同一个身份,
/// 只由布局重新计算位置, 重排时每个格子都能平滑滑到新位置。
private struct PanelTileGrid: Layout {

    var cards: [PanelCard]
    var halfWidth: Set<PanelCard>
    var spacing: CGFloat

    private enum Row {
        case full(Int)
        case pair(Int, Int)
        case halfAlone(Int)
    }

    /// 与仪表板相同的分行逻辑: 整宽独占一行, 相邻两个半宽并排。
    private func rows() -> [Row] {
        var rows: [Row] = []
        var pendingHalf: Int?

        for (index, card) in cards.enumerated() {
            if halfWidth.contains(card) {
                if let first = pendingHalf {
                    rows.append(.pair(first, index))
                    pendingHalf = nil
                } else {
                    pendingHalf = index
                }
            } else {
                if let first = pendingHalf {
                    rows.append(.halfAlone(first))
                    pendingHalf = nil
                }
                rows.append(.full(index))
            }
        }
        if let pendingHalf { rows.append(.halfAlone(pendingHalf)) }
        return rows
    }

    private func size(of subview: LayoutSubview, width: CGFloat) -> CGSize {
        subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    func sizeThatFits(proposal: ProposedViewSize,
                      subviews: Subviews,
                      cache: inout ()) -> CGSize {
        let width = max(0, proposal.width ?? 0)
        guard !subviews.isEmpty else { return CGSize(width: width, height: 0) }
        let columnWidth = max(0, (width - spacing) / 2)

        var height: CGFloat = 0
        for (index, row) in rows().enumerated() {
            if index > 0 { height += spacing }
            switch row {
            case .full(let i):
                height += size(of: subviews[i], width: width).height
            case .pair(let left, let right):
                height += max(size(of: subviews[left], width: columnWidth).height,
                              size(of: subviews[right], width: columnWidth).height)
            case .halfAlone(let i):
                height += size(of: subviews[i], width: columnWidth).height
            }
        }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect,
                       proposal: ProposedViewSize,
                       subviews: Subviews,
                       cache: inout ()) {
        let columnWidth = max(0, (bounds.width - spacing) / 2)
        var y = bounds.minY

        for (index, row) in rows().enumerated() {
            if index > 0 { y += spacing }
            switch row {
            case .full(let i):
                let tileSize = size(of: subviews[i], width: bounds.width)
                subviews[i].place(at: CGPoint(x: bounds.minX, y: y),
                                  anchor: .topLeading,
                                  proposal: ProposedViewSize(width: bounds.width,
                                                             height: tileSize.height))
                y += tileSize.height

            case .pair(let left, let right):
                let leftSize = size(of: subviews[left], width: columnWidth)
                let rightSize = size(of: subviews[right], width: columnWidth)
                subviews[left].place(at: CGPoint(x: bounds.minX, y: y),
                                     anchor: .topLeading,
                                     proposal: ProposedViewSize(width: columnWidth,
                                                                height: leftSize.height))
                subviews[right].place(at: CGPoint(x: bounds.minX + columnWidth + spacing, y: y),
                                      anchor: .topLeading,
                                      proposal: ProposedViewSize(width: columnWidth,
                                                                 height: rightSize.height))
                y += max(leftSize.height, rightSize.height)

            case .halfAlone(let i):
                let tileSize = size(of: subviews[i], width: columnWidth)
                subviews[i].place(at: CGPoint(x: bounds.minX, y: y),
                                  anchor: .topLeading,
                                  proposal: ProposedViewSize(width: columnWidth,
                                                             height: tileSize.height))
                y += tileSize.height
            }
        }
    }
}

/// 左键仪表板的内容设置。
///
/// 像系统小组件一样用格子展示所有卡片: 点格子开关, 格子里的「整宽 / 半宽」控制宽度,
/// 拖动格子调整顺序。
struct PanelSettingsView: View {

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var monitor: SystemMonitor

    @StateObject private var drag = PanelDragState()
    @StateObject private var tileFrames = PanelTileFrameStore()

    var body: some View {
        VStack(spacing: 0) {
            Text(L.t("settings.menuBar.dragToReorder"))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 6)

            Divider()

            ScrollView {
                VStack(spacing: 10) {
                    // 已显示部分与仪表板的排布完全一致:
                    // 整宽卡片独占一行, 两个半宽卡片并排。
                    PanelTileGrid(cards: settings.panelCards,
                                  halfWidth: settings.halfWidthPanelCards,
                                  spacing: 10) {
                        ForEach(settings.panelCards) { card in
                            tile(for: card)
                        }
                    }

                    if !settings.hiddenPanelCards.isEmpty {
                        VStack(alignment: .leading, spacing: 3) {
                            DashedLine()
                            Text(L.t("settings.menuBar.hidden"))
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 4)

                        PanelTileGrid(cards: settings.hiddenPanelCards,
                                      halfWidth: settings.halfWidthPanelCards,
                                      spacing: 10) {
                            ForEach(settings.hiddenPanelCards) { card in
                                tile(for: card)
                            }
                        }
                    }
                }
                .padding(12)
                .coordinateSpace(name: "PanelGridSpace")
                .onDrop(of: [.text],
                        delegate: PanelGridDropDelegate(drag: drag, frames: tileFrames))
            }

            Divider()

            Text(L.t("settings.dashboard.hint"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
        }
        .frame(width: 380, height: 570)
        .onDisappear { drag.cancel() }
        .onPreferenceChange(PanelTileFrameKey.self) { tileFrames.frames = $0 }
    }

    @ViewBuilder
    private func tile(for card: PanelCard) -> some View {
        PanelCardTile(card: card, availability: availability(for: card))
            // 整个格子都是拖放热区, 不必精确拖到某个边缘。
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: PanelTileFrameKey.self,
                        value: [card: proxy.frame(in: .named("PanelGridSpace"))]
                    )
                }
            )
            .onDrag {
                drag.begin(card)
                return NSItemProvider(object: card.rawValue as NSString)
            }
            // 拖动中的格子淡化成占位: 中间的虚线框标出落点, 真正的视觉替身是系统拖拽图。
            .opacity(drag.card == card ? 0.16 : 1)
            .overlay {
                if drag.card == card {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color.accentColor.opacity(0.55),
                                      style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                }
            }
            .animation(.easeOut(duration: 0.15), value: drag.card)
    }

    /// 本机不具备对应硬件时, 在格子里给出提示; 卡片本身仍保留。
    private func availability(for card: PanelCard) -> String? {
        switch card {
        case .fan where monitor.snapshot.fans.isEmpty:
            return L.t("settings.dashboard.noFans")
        case .power where monitor.snapshot.power.systemWatts == nil:
            return L.t("settings.dashboard.unavailable")
        default:
            return nil
        }
    }
}

/// 一个小组件式的卡片格子: 图标 + 名称 + 说明 + 整宽/半宽两档。
struct PanelCardTile: View {

    let card: PanelCard
    var availability: String? = nil

    @EnvironmentObject private var settings: AppSettings

    private var isEnabled: Bool { settings.isPanelCardEnabled(card) }
    private var isHalfWidth: Bool { settings.isPanelCardHalfWidth(card) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // 点标题/说明这块开关卡片; 下面的宽度按钮是独立控件,
            // 放在点击区域之外, 免得点「半宽」时把卡片一起关掉。
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Image(systemName: card.symbolName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(isEnabled ? Color.accentColor : Color.secondary)
                    Text(card.title)
                        .font(.system(size: 12, weight: .semibold))
                    Spacer(minLength: 4)
                    Image(systemName: isEnabled ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 12))
                        .foregroundStyle(isEnabled ? Color.accentColor : Color.secondary.opacity(0.45))
                }

                Text(availability ?? caption)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { settings.setPanelCardEnabled(card, !isEnabled) }

            // 风扇 / 功耗固定半宽, 格子里不再显示任何宽度档位。
            if !card.isHalfWidthOnly {
                HStack(spacing: 4) {
                    sizeButton(L.t("settings.dashboard.full"), halfWidth: false, selected: !isHalfWidth)
                    sizeButton(L.t("settings.dashboard.half"), halfWidth: true, selected: isHalfWidth)
                }
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isEnabled
                      ? Color.accentColor.opacity(0.10)
                      : Color(nsColor: .controlBackgroundColor).opacity(0.45))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isEnabled ? Color.accentColor.opacity(0.55) : Color.primary.opacity(0.10),
                              lineWidth: 1)
        )
        .opacity(isEnabled ? 1 : 0.62)
        .help(L.t(isEnabled ? "settings.dashboard.hideHelp" : "settings.dashboard.showHelp"))
    }

    /// 宽度档位的外观。
    private func sizeLabel(_ title: String, selected: Bool) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(selected ? Color.accentColor : Color.secondary)
            .frame(width: 56)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.05))
            )
    }

    /// 格子里的宽度档位。
    private func sizeButton(_ title: String, halfWidth: Bool, selected: Bool) -> some View {
        Button {
            settings.setPanelCardHalfWidth(card, halfWidth)
        } label: {
            sizeLabel(title, selected: selected)
        }
        .buttonStyle(.plain)
        // 宽度档位只是格子里的轻量开关, 不需要系统焦点框。
        .focusEffectDisabled()
    }

    /// 没有硬件提示时显示的简介。
    private var caption: String {
        switch card {
        case .cpu: return L.t("settings.panel.cpuCaption")
        case .memory: return L.t("settings.panel.memoryCaption")
        case .network: return L.t("settings.panel.networkCaption")
        case .disk: return L.t("settings.panel.diskCaption")
        case .thermal: return L.t("settings.panel.thermalCaption")
        case .fan: return L.t("settings.panel.fanCaption")
        case .power: return L.t("settings.panel.powerCaption")
        case .cpuProcesses: return L.t("settings.panel.cpuProcessesCaption")
        case .memoryProcesses: return L.t("settings.panel.memoryProcessesCaption")
        }
    }
}

/// 整个仪表板网格共用一个拖放热区。
///
/// 指针在网格内移动时按格子帧找到当前命中的卡片, 再交给 `PanelDragState` 处理。
/// 不把 `.onDrop` 挂在每个格子上, 是为了避免同一行左右两个格子各自独立的
/// 命中区域互相挡住 —— 之前左边格子拖到右边格子上时很难触发就是这个问题。
private struct PanelGridDropDelegate: DropDelegate {

    let drag: PanelDragState
    let frames: PanelTileFrameStore

    func dropEntered(info: DropInfo) {
        hover(info)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        hover(info)
        return DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        guard drag.card != nil else { return false }
        if let target = target(at: info.location) {
            drag.drop(on: target.card, point: info.location, frame: target.frame)
        } else {
            drag.cancel()
        }
        return true
    }

    private func hover(_ info: DropInfo) {
        guard drag.card != nil, let target = target(at: info.location) else { return }
        drag.hover(target.card, point: info.location, frame: target.frame)
    }

    /// 先找指针所在的格子; 落在格子之间的间隙时, 取 8pt 内最近的格子。
    private func target(at point: CGPoint) -> (card: PanelCard, frame: CGRect)? {
        let frames = frames.frames
        guard !frames.isEmpty else { return nil }

        if let exact = frames.first(where: { $0.value.contains(point) }) {
            return (exact.key, exact.value)
        }

        var nearest: (card: PanelCard, frame: CGRect, distance: CGFloat)?
        for (card, frame) in frames {
            let dx = max(max(frame.minX - point.x, 0), point.x - frame.maxX)
            let dy = max(max(frame.minY - point.y, 0), point.y - frame.maxY)
            let distance = (dx * dx + dy * dy).squareRoot()
            if nearest == nil || distance < nearest!.distance {
                nearest = (card, frame, distance)
            }
        }
        if let nearest, nearest.distance <= 8 {
            return (nearest.card, nearest.frame)
        }
        return nil
    }
}

// MARK: - 传感器

/// 温度传感器: 与菜单栏页一样用拖动调整顺序。
/// 勾选的在前(顺序即仪表板里的显示顺序), 未勾选的排在虚线下方。
struct SensorSettingsView: View {

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var monitor: SystemMonitor

    /// 全部已发现的传感器: 未固定的按固定逻辑顺序排序。
    private var sortedReadings: [ThermalReading] {
        monitor.snapshot.thermals.sorted { lhs, rhs in
            let left = TemperatureMonitor.sortIndex(for: lhs.key)
            let right = TemperatureMonitor.sortIndex(for: rhs.key)
            if left != right { return left < right }
            if lhs.role != rhs.role {
                return roleOrder(lhs.role) < roleOrder(rhs.role)
            }
            return lhs.key < rhs.key
        }
    }

    /// 已固定在前(按用户拖动后的顺序), 未固定在后。
    private var orderedReadings: [ThermalReading] {
        let byKey = Dictionary(uniqueKeysWithValues: sortedReadings.map { ($0.key, $0) })
        var result: [ThermalReading] = []
        var seen = Set<String>()

        for key in settings.pinnedSensors {
            guard let reading = byKey[key], seen.insert(key).inserted else { continue }
            result.append(reading)
        }
        result.append(contentsOf: sortedReadings.filter { !seen.contains($0.key) })
        return result
    }

    /// 已固定且当前可见的数量, 也就是列表里「已显示 / 未显示」的分界。
    private var pinnedCount: Int {
        let pinned = Set(settings.pinnedSensors)
        return orderedReadings.prefix { pinned.contains($0.key) }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            List {
                Section {
                    ForEach(Array(orderedReadings.enumerated()), id: \.element.id) { entry in
                        SensorRow(reading: entry.element,
                                  isFirstHidden: entry.offset == pinnedCount
                                      && pinnedCount < orderedReadings.count,
                                  isLastRow: entry.offset == orderedReadings.count - 1)
                            .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                    }
                    .onMove { source, destination in
                        settings.moveSensors(ordered: orderedReadings.map(\.key),
                                             enabledCount: pinnedCount,
                                             from: source,
                                             to: destination)
                    }
                } header: {
                    Text(L.t("settings.menuBar.dragToReorder"))
                }
            }
            .listStyle(.inset)

            // 说明固定在页面底部, 不参与列表滚动。
            Divider()
                .padding(.horizontal, 14)
            Text(L.t("settings.sensors.section"))
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
        }
        .frame(width: 380, height: 520)
    }

    private func roleOrder(_ role: ThermalRole) -> Int {
        switch role {
        case .cpu: return 0
        case .gpu: return 1
        case .battery: return 2
        case .storage: return 3
        case .other: return 4
        }
    }
}

/// 传感器设置里的一行: 勾选 + 名称 + 当前温度 + 拖动把手。
private struct SensorRow: View {

    let reading: ThermalReading
    var isFirstHidden = false
    var isLastRow = false

    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if isFirstHidden {
                VStack(alignment: .leading, spacing: 3) {
                    DashedLine()
                    Text(L.t("settings.sensors.hidden"))
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)
                .padding(.bottom, 2)
            }

            HStack(spacing: 5) {
                Toggle("", isOn: Binding(get: { settings.isSensorPinned(reading.key) },
                                         set: { settings.setSensorPinned(reading.key, $0) }))
                    .labelsHidden()
                    .toggleStyle(.checkbox)

                // 只显示人类可读的名称; 原始 SMC key 仅用于内部标识
                Text(reading.name)
                    .font(.system(size: 11))
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 8)

                Text(Format.temperature(reading.celsius, unit: settings.temperatureUnit))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)

                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .padding(.leading, 12)
                    .help(L.t("settings.menuBar.dragHelp"))
            }
            .padding(.vertical, 1)
        }
        .overlay(alignment: .bottom) {
            if !isLastRow {
                MenuBarRowSeparator()
                    .offset(y: 4)
            }
        }
        .listRowSeparator(.hidden)
    }
}

// MARK: - 关于

struct AboutView: View {

    @EnvironmentObject private var updater: UpdateChecker

    /// 关于页的主操作: 焦点跟着它走
    ///
    /// 没有更新时是「检查更新」, 有更新时是「下载更新」——进页面就能直接回车执行
    /// 当前最该做的事, 不用先 Tab 过去。
    private enum FocusTarget: Hashable {
        case primaryAction
    }

    @FocusState private var focusedControl: FocusTarget?

    var body: some View {
        VStack(spacing: 8) {
            Group {
                if let icon = NSImage(named: "AboutIcon") {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 56, height: 56)
                } else if let icon = NSApp.applicationIconImage {
                    Image(nsImage: icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 56, height: 56)
                } else {
                    BrandMark()
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
            }
            .padding(.top, 14)

            Text("MonitorBar")
                .font(.system(size: 17, weight: .semibold))

            Text(L.f("settings.about.versionFormat", AppVersion.display))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Text(L.t("settings.about.summary"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.top, 2)

            Spacer(minLength: 6)

            updateRow

            Text("Copyright © 2016–2026 Magic Install. All rights reserved.")
                .font(.system(size: 9.5))
                .foregroundStyle(.tertiary)
                .padding(.top, 14)
                .padding(.bottom, 16)
        }
        .frame(width: 380, height: 272)
        .defaultFocus($focusedControl, .primaryAction)
        .onAppear { focusPrimaryAction() }
        // 检查结束、状态由「检查中」变成「有更新」时, 主操作会换成另一个按钮,
        // 需要重新把焦点给它
        .onChange(of: updater.phase) { _, _ in focusPrimaryAction() }
    }

    /// 「已下载」提示里带上版本号
    private var downloadedText: String {
        if let version = updater.pendingUpdate?.version {
            return L.f("settings.about.versionDownloadedFormat", version)
        }
        return L.t("settings.about.updateDownloaded")
    }

    /// 把焦点交给当前状态的主操作。
    ///
    /// 页面刚出现时窗口可能还不是 key window, 让一步再抢;
    /// 状态切换后按钮是新视图, 也要重新给一次。
    private func focusPrimaryAction() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            focusedControl = .primaryAction
        }
    }

    // MARK: 底部: 检查更新

    /// 状态文字在左、操作按钮在右; 闲置时没有状态文字, 按钮居中。
    private var updateRow: some View {
        VStack(spacing: 10) {
            Divider()
                .padding(.horizontal, 30)

            if updater.phase == .idle {
                // 两侧等宽 Spacer, 按钮自然落在中间
                HStack {
                    Spacer(minLength: 30)
                    actionButton
                    Spacer(minLength: 30)
                }
                .frame(maxWidth: .infinity)
            } else if case .downloading(let progress) = updater.phase {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 8) {
                        Text(L.t("settings.about.downloading"))
                        Spacer(minLength: 8)
                        Text("\(Int((progress * 100).rounded()))%")
                            .monospacedDigit()
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                }
                .padding(.horizontal, 30)
            } else {
                HStack(spacing: 8) {
                    statusLabel
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 8)

                    actionButton
                }
                .padding(.horizontal, 30)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: updater.phase)
    }

    @ViewBuilder
    private var statusLabel: some View {
        switch updater.phase {
        case .idle:
            // 闲置时不显示提示文案, 只留右侧的「检查更新」按钮
            EmptyView()

        case .checking:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text(L.t("settings.about.checking"))
            }

        case .upToDate:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(L.t("settings.about.upToDate"))
            }

        case .available(let release):
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundStyle(.tint)
                Text(UpdateInstaller.canReplaceCurrentApp
                     ? L.f("settings.about.newVersionFormat", release.version)
                     : L.f("settings.about.newVersionManualFormat", release.version))
            }

        case .downloading:
            // 下载中由 updateRow 单独渲染(带进度条), 这里不会用到
            EmptyView()

        case .readyToInstall:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(downloadedText)
            }

        case .installing:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text(L.t("settings.about.restarting"))
            }

        case .downloaded:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(L.t("settings.about.installerOpened"))
            }

        case .failed(let message):
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text(message)
            }
        }
    }

    @ViewBuilder
    private var actionButton: some View {
        switch updater.phase {
        case .checking:
            Button(L.t("settings.about.checkingButton")) {}
                .controlSize(.small)
                .disabled(true)

        case .available(let release):
            HStack(spacing: 6) {
                Button(L.t("settings.about.releaseNotes")) { updater.openReleasePage(release) }
                    .controlSize(.small)
                Button(updater.hasStagedUpdate ? L.t("settings.about.installUpdate") : L.t("settings.about.downloadUpdate")) {
                    Task { await updater.download(release) }
                }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                    .focused($focusedControl, equals: .primaryAction)
            }

        case .readyToInstall:
            Button(L.t("settings.about.restartAndInstall")) { updater.installNow() }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
                .focused($focusedControl, equals: .primaryAction)

        case .installing:
            Button(L.t("settings.about.restartingButton")) {}
                .controlSize(.small)
                .disabled(true)

        case .failed:
            Button(L.t("settings.about.retry")) { Task { await updater.check() } }
                .controlSize(.small)
                .focused($focusedControl, equals: .primaryAction)

        case .downloaded:
            Button(L.t("settings.about.recheck")) { Task { await updater.check() } }
                .controlSize(.small)
                .focused($focusedControl, equals: .primaryAction)

        default:
            Button(L.t("settings.about.checkForUpdates")) { Task { await updater.check() } }
                .controlSize(.small)
                .focused($focusedControl, equals: .primaryAction)
        }
    }
}
