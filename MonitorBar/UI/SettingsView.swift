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
                    Text("刷新间隔")
                        .layoutPriority(1)
                    Slider(value: Binding(get: { settings.refreshInterval },
                                          set: { newValue in
                                              settings.refreshInterval = newValue
                                              monitor.updateInterval(newValue)
                                          }),
                           in: 0.5...10,
                           step: 0.5)
                        .frame(maxWidth: .infinity)
                    Text(String(format: "%.1f 秒", settings.refreshInterval))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .frame(width: 44, alignment: .trailing)
                }
                .frame(maxWidth: .infinity)
            } header: {
                Text("采样")
            }

            Section {
                Toggle("开机时自动启动", isOn: Binding(get: { loginEnabled },
                                                 set: { setLaunchAtLogin($0) }))

                HStack(spacing: 6) {
                    Text("状态:")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Text(loginStatus)
                        .font(.system(size: 11))
                        .foregroundStyle(loginEnabled ? .green : .secondary)

                    Spacer()

                    if requiresApproval || loginError != nil {
                        Button("打开登录项设置") {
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

                Text("使用 macOS 13 起官方推荐的 SMAppService 注册登录项, 不再需要 Helper App。若未生效, 请把 MonitorBar 放入「应用程序」文件夹后重试。")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("启动")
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
        .frame(width: 380, height: 350)
        .onAppear(perform: refreshLoginState)
    }

    /// 芯片 / 核心数 / 内存 / SMC / 传感器数量, 统一放在页面底部一行小字
    private var deviceSummary: String {
        var parts: [String] = []
        if let chip = chipName { parts.append(chip) }
        parts.append("\(monitor.snapshot.cpu.cores.count) 核")
        let memory = Format.byteString(Double(monitor.snapshot.memory.total))
        if memory != "—" { parts.append("内存 " + memory) }
        parts.append(monitor.smcAvailable ? "SMC 已连接" : "SMC 不可用")
        parts.append("温度传感器 \(monitor.snapshot.thermals.count) 个")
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
        List {
            Section {
                ForEach(Array(settings.orderedItems.enumerated()), id: \.element) { entry in
                    MenuBarItemRow(item: entry.element,
                                   isFirstHidden: entry.offset == settings.barItems.count
                                       && settings.barItems.count < settings.orderedItems.count,
                                   isFirstEnabled: settings.barItems.first == entry.element)
                        .listRowInsets(EdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8))
                }
                .onMove { source, destination in
                    settings.move(from: source, to: destination)
                }
            } header: {
                Text("拖动调整显示顺序")
            }

            Section {
                Text("菜单栏空间不足时, 系统会自动隐藏部分图标, 建议同时显示不超过 4 项。")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } footer: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("每行右侧可单独设置 3pt 隔空、图标 / 图表 / 数值。")
                    Text("最顶项没有左邻项, 隔空开关会隐藏。")
                }
                .font(.system(size: 10))
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .listStyle(.inset)
        .frame(width: 340, height: 500)
    }
}

/// 菜单栏设置里的一行: 勾选 + 名称 + 隔空/图标/图表/数值(以及内存的饼图)开关 + 拖动把手。
struct MenuBarItemRow: View {

    let item: BarItem
    var isFirstHidden: Bool = false
    /// 该项是否就是菜单栏最左边的第一个指标。
    var isFirstEnabled: Bool = false

    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        let options = settings.display(for: item)

        VStack(alignment: .leading, spacing: 4) {
            if isFirstHidden {
                // 已勾选 / 未勾选的分界
                VStack(alignment: .leading, spacing: 3) {
                    DashedLine()
                    Text("未显示 · 拖到上方即启用")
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
                // 隔空 → 图标 → 图表 → (饼图) → 数值。
                // 最顶项没有左侧相邻项, 隔空开关无意义; 隐藏它, 但保留等宽占位,
                // 这样其它开关仍与下面各行对齐。
                if isFirstEnabled {
                    Color.clear
                        .frame(width: 18, height: 20)
                } else {
                    optionButton(help: "在菜单栏中该项最前面留出 3pt 隔空",
                                 symbol: "arrow.left.and.right",
                                 isOn: options.leadingGap) {
                        settings.toggle(\.leadingGap, for: item)
                    }
                }

                optionButton(help: "显示图标", symbol: item.symbolName, isOn: options.icon) {
                    settings.toggle(\.icon, for: item)
                }
                optionButton(help: "显示图表", symbol: "chart.bar.xaxis", isOn: options.chart) {
                    settings.toggle(\.chart, for: item)
                }
                if item.supportsPie {
                    optionButton(help: "用方形饼图显示内存构成", symbol: "chart.pie.fill", isOn: options.pie) {
                        settings.toggle(\.pie, for: item)
                    }
                }
                optionButton(help: "显示数值", symbol: "textformat.123", isOn: options.value) {
                    settings.toggle(\.value, for: item)
                }

                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.tertiary)
                    // 让整组开关往左收, 和拖动手柄之间留出明显的距离。
                    .padding(.leading, 12)
                    .help("拖动调整顺序")
            }
            .padding(.vertical, 1)
        }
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

// MARK: - 仪表板

/// 左键仪表板的内容设置。
///
/// 像系统小组件一样用格子展示所有卡片: 点格子开关, 格子里的「整宽 / 半宽」控制宽度,
/// 拖动格子调整顺序。
struct PanelSettingsView: View {

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var monitor: SystemMonitor

    @State private var dragging: PanelCard?

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 10) {
                    // 已显示部分与仪表板的排布完全一致:
                    // 整宽卡片独占一行, 两个半宽卡片并排。
                    ForEach(enabledRows, id: \.self) { row in
                        cardRow(row)
                    }

                    if !settings.hiddenPanelCards.isEmpty {
                        VStack(alignment: .leading, spacing: 3) {
                            DashedLine()
                            Text("未显示 · 拖到上方即启用")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 4)

                        ForEach(hiddenRows, id: \.self) { row in
                            cardRow(row)
                        }
                    }
                }
                .padding(12)
            }

            Divider()

            Text("点格子开关卡片; 格子里的「整宽 / 半宽」控制宽度; 拖动格子调整顺序。")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
        }
        .frame(width: 340, height: 460)
    }

    /// 已显示 / 未显示的卡片各自按仪表板的规则分行。
    private var enabledRows: [[PanelCard]] { rows(for: settings.panelCards) }
    private var hiddenRows: [[PanelCard]] { rows(for: settings.hiddenPanelCards) }

    /// 与仪表板相同的分行逻辑: 整宽独占一行, 相邻两个半宽并排。
    private func rows(for cards: [PanelCard]) -> [[PanelCard]] {
        var rows: [[PanelCard]] = []
        var pendingHalf: PanelCard?

        for card in cards {
            if settings.isPanelCardHalfWidth(card) {
                if let first = pendingHalf {
                    rows.append([first, card])
                    pendingHalf = nil
                } else {
                    pendingHalf = card
                }
            } else {
                if let first = pendingHalf {
                    rows.append([first])
                    pendingHalf = nil
                }
                rows.append([card])
            }
        }
        if let pendingHalf { rows.append([pendingHalf]) }
        return rows
    }

    @ViewBuilder
    private func cardRow(_ row: [PanelCard]) -> some View {
        if row.count == 2 {
            HStack(alignment: .top, spacing: 10) {
                ForEach(row) { card in
                    tile(for: card)
                        .frame(maxWidth: .infinity)
                }
            }
        } else if let card = row.first {
            if settings.isPanelCardHalfWidth(card) {
                // 与仪表板一致: 落单的半宽卡片保留半宽, 右侧留空。
                HStack(alignment: .top, spacing: 10) {
                    tile(for: card)
                        .frame(maxWidth: .infinity)
                    Color.clear
                        .frame(maxWidth: .infinity)
                }
            } else {
                tile(for: card)
            }
        }
    }

    @ViewBuilder
    private func tile(for card: PanelCard) -> some View {
        PanelCardTile(card: card, availability: availability(for: card))
            .onDrag {
                dragging = card
                return NSItemProvider(object: card.rawValue as NSString)
            }
            .onDrop(of: [.text],
                    delegate: PanelCardDropDelegate(target: card,
                                                    dragging: $dragging,
                                                    settings: settings))
    }

    /// 本机不具备对应硬件时, 在格子里给出提示; 卡片本身仍保留。
    private func availability(for card: PanelCard) -> String? {
        switch card {
        case .fan where monitor.snapshot.fans.isEmpty:
            return "本机无风扇"
        case .power where monitor.snapshot.power.systemWatts == nil:
            return "本机不可用"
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

            HStack(spacing: 4) {
                sizeButton("整宽", selected: !isHalfWidth)
                sizeButton("半宽", selected: isHalfWidth)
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
        .help(isEnabled ? "点击标题可隐藏这张卡片" : "点击标题可显示这张卡片")
    }

    /// 格子里的宽度档位。
    private func sizeButton(_ title: String, selected: Bool) -> some View {
        Button {
            settings.setPanelCardHalfWidth(card, title == "半宽")
        } label: {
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
        .buttonStyle(.plain)
    }

    /// 没有硬件提示时显示的简介。
    private var caption: String {
        switch card {
        case .cpu: return "总占用 · 每核负载"
        case .memory: return "占用 · 压力 · 明细"
        case .network: return "上下行速率 · 走势"
        case .disk: return "读写速率 · 容量"
        case .thermal: return "CPU / GPU / 电池"
        case .fan: return "风扇转速"
        case .power: return "整机功耗"
        }
    }
}

/// 拖动格子时, 把卡片放到目标格子之前。
private struct PanelCardDropDelegate: DropDelegate {

    let target: PanelCard
    @Binding var dragging: PanelCard?
    let settings: AppSettings

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        defer { dragging = nil }
        guard let card = dragging, card != target else { return false }
        settings.movePanelCard(card, before: target)
        return true
    }
}

// MARK: - 传感器

struct SensorSettingsView: View {

    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var monitor: SystemMonitor

    @State private var query = ""

    private var filtered: [ThermalReading] {
        let readings = monitor.snapshot.thermals
        let sorted = readings.sorted { lhs, rhs in
            if lhs.role != rhs.role {
                return roleOrder(lhs.role) < roleOrder(rhs.role)
            }
            return lhs.key < rhs.key
        }
        guard !query.isEmpty else { return sorted }
        let lowered = query.lowercased()
        return sorted.filter {
            $0.key.lowercased().contains(lowered) || $0.name.lowercased().contains(lowered)
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜索 key 或名称", text: $query)
                    .textFieldStyle(.plain)

                Text("已固定 \(settings.pinnedSensors.count)")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)

            List {
                Section("勾选后显示在仪表板中") {
                    ForEach(filtered) { reading in
                        Toggle(isOn: Binding(get: { settings.pinnedSensors.contains(reading.key) },
                                             set: { pinned in
                                                 if pinned {
                                                     if !settings.pinnedSensors.contains(reading.key) {
                                                         settings.pinnedSensors.append(reading.key)
                                                     }
                                                 } else {
                                                     settings.pinnedSensors.removeAll { $0 == reading.key }
                                                 }
                                             })) {
                            HStack(spacing: 6) {
                                Text(reading.key)
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .frame(width: 44, alignment: .leading)
                                Text(reading.name)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(Format.temperature(reading.celsius))
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .listStyle(.inset)
        }
        .frame(width: 340, height: 520)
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
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(.tint)
                .padding(.top, 26)

            Text("MonitorBar")
                .font(.system(size: 17, weight: .semibold))

            Text("版本 \(AppVersion.display)")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Text("macOS 菜单栏硬件状态监视器 · Apple Silicon")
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
                Text("正在检查…")
            }

        case .upToDate:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("已是最新版本")
            }

        case .available(let release):
            HStack(spacing: 6) {
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundStyle(.tint)
                Text(UpdateInstaller.canReplaceCurrentApp
                     ? "新版本 \(release.version)"
                     : "新版本 \(release.version) · 需手动安装")
            }

        case .downloading:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text("正在下载…")
            }

        case .readyToInstall:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("已就绪, 重启后完成安装")
            }

        case .installing:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text("正在重启…")
            }

        case .downloaded:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("安装包已打开")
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
            Button("检查中") {}
                .controlSize(.small)
                .disabled(true)

        case .downloading:
            Button("下载中") {}
                .controlSize(.small)
                .disabled(true)

        case .available(let release):
            HStack(spacing: 6) {
                Button("说明") { updater.openReleasePage(release) }
                    .controlSize(.small)
                Button(updater.hasStagedUpdate ? "安装更新" : "下载更新") {
                    Task { await updater.download(release) }
                }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                    .focused($focusedControl, equals: .primaryAction)
            }

        case .readyToInstall:
            HStack(spacing: 6) {
                Button("稍后") { updater.dismissReadyUpdate() }
                    .controlSize(.small)
                Button("重启并安装") { updater.installNow() }
                    .controlSize(.small)
                    .buttonStyle(.borderedProminent)
                    .focused($focusedControl, equals: .primaryAction)
            }

        case .installing:
            Button("重启中") {}
                .controlSize(.small)
                .disabled(true)

        case .failed:
            Button("重试") { Task { await updater.check() } }
                .controlSize(.small)
                .focused($focusedControl, equals: .primaryAction)

        case .downloaded:
            Button("重新检查") { Task { await updater.check() } }
                .controlSize(.small)
                .focused($focusedControl, equals: .primaryAction)

        default:
            Button("检查更新") { Task { await updater.check() } }
                .controlSize(.small)
                .focused($focusedControl, equals: .primaryAction)
        }
    }
}
