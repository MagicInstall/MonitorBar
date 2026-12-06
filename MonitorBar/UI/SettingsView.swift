//
//  SettingsView.swift
//  MonitorBar
//
//  偏好设置(纯 SwiftUI, 取代原来的 Preferences.xib + NSToolbar)。
//

import SwiftUI
import AppKit

struct SettingsView: View {

    @State private var tab = 0

    var body: some View {
        VStack(spacing: 0) {
            // 自绘分页条: 不显示系统 TabView 的标签栏背景。
            Picker("", selection: $tab) {
                Text("通用").tag(0)
                Text("菜单栏").tag(1)
                Text("传感器").tag(2)
                Text("关于").tag(3)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 340)
            .padding(.top, 12)
            .padding(.bottom, 10)

            Group {
                switch tab {
                case 0: GeneralSettingsView()
                case 1: MenuBarSettingsView()
                case 2: SensorSettingsView()
                default: AboutView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 480, height: 540)
    }
}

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
                HStack {
                    Text("刷新间隔")
                    Spacer()
                    Text(String(format: "%.1f 秒", settings.refreshInterval))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Slider(value: Binding(get: { settings.refreshInterval },
                                      set: { newValue in
                                          settings.refreshInterval = newValue
                                          monitor.updateInterval(newValue)
                                      }),
                       in: 0.5...10,
                       step: 0.5)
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

            Section {
                HStack {
                    Text("SMC 连接")
                    Spacer()
                    Text(monitor.smcAvailable ? "已连接" : "不可用")
                        .foregroundStyle(monitor.smcAvailable ? .green : .red)
                }
                HStack {
                    Text("温度传感器")
                    Spacer()
                    Text("\(monitor.snapshot.thermals.count) 个")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("状态")
            }
        }
        .formStyle(.grouped)
        .onAppear(perform: refreshLoginState)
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
                                       && settings.barItems.count < settings.orderedItems.count)
                }
                .onMove { source, destination in
                    settings.move(from: source, to: destination)
                }
            } header: {
                Text("拖动调整显示顺序")
            } footer: {
                Text("勾选的项目按顺序显示在菜单栏, 未勾选的排在下方; 把某一项拖到上方会自动勾选。每一行右侧可以单独开关 图标 / 图表 / 数值。")
                    .font(.system(size: 10))
            }

            Section {
                Toggle("右键菜单显示每个核心的使用率", isOn: $settings.showPerCoreMenu)
                Text("菜单栏空间不足时, 系统会自动隐藏部分图标, 建议同时显示不超过 4 项。")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .listStyle(.inset)
    }
}

/// 菜单栏设置里的一行: 勾选 + 名称 + 图标/图表/数值(以及内存的饼图)开关 + 拖动把手。
struct MenuBarItemRow: View {

    let item: BarItem
    var isFirstHidden: Bool = false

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

            HStack(spacing: 8) {
                Toggle("", isOn: Binding(get: { settings.isEnabled(item) },
                                         set: { settings.setEnabled(item, $0) }))
                    .labelsHidden()
                    .toggleStyle(.checkbox)

                Image(systemName: item.symbolName)
                    .frame(width: 16)
                    .foregroundStyle(.secondary)

                Text(item.title)

                Spacer(minLength: 8)

                optionButton(help: "显示图标", symbol: "photo", isOn: options.icon) {
                    settings.toggle(\.icon, for: item)
                }
                optionButton(help: "显示图表", symbol: "chart.xyaxis.line", isOn: options.chart) {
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
                    .padding(.leading, 4)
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
                .frame(width: 22, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isOn ? Color.accentColor.opacity(0.14) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .help(help)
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
                Section("勾选后显示在监控面板中") {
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

    @EnvironmentObject private var monitor: SystemMonitor

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.tint)
                .padding(.top, 24)

            VStack(spacing: 2) {
                Text("MonitorBar")
                    .font(.system(size: 17, weight: .semibold))
                Text("版本 \(version)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Text("macOS 菜单栏硬件状态监视器 · Apple Silicon")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            Divider().padding(.horizontal, 60)

            VStack(spacing: 4) {
                Text("芯片: \(chipName)")
                Text("核心: \(monitor.snapshot.cpu.cores.count) 个")
                Text("SMC: \(monitor.smcAvailable ? "已连接" : "不可用")")
            }
            .font(.system(size: 10.5))
            .foregroundStyle(.secondary)

            Spacer()

            Text("Copyright © 2016–2026 Magic Install. All rights reserved.")
                .font(.system(size: 9.5))
                .foregroundStyle(.tertiary)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var chipName: String {
        var size = 0
        sysctlbyname("machdep.cpu.brand_string", nil, &size, nil, 0)
        guard size > 0 else { return "Apple Silicon" }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("machdep.cpu.brand_string", &buffer, &size, nil, 0) == 0 else {
            return "Apple Silicon"
        }
        return String(cString: buffer)
    }
}
