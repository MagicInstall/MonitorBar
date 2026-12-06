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
        TabView(selection: $tab) {
            GeneralSettingsView()
                .tag(0)
                .tabItem { Label("通用", systemImage: "gearshape") }

            MenuBarSettingsView()
                .tag(1)
                .tabItem { Label("菜单栏", systemImage: "menubar.rectangle") }

            SensorSettingsView()
                .tag(2)
                .tabItem { Label("传感器", systemImage: "thermometer.medium") }

            AboutView()
                .tag(3)
                .tabItem { Label("关于", systemImage: "info.circle") }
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
            Section("在菜单栏中显示(按勾选先后排列)") {
                ForEach(BarItem.allCases) { item in
                    Toggle(isOn: Binding(get: { settings.isBarItemEnabled(item) },
                                         set: { settings.toggleBarItem(item, enabled: $0) })) {
                        Label {
                            Text(item.title)
                        } icon: {
                            Image(systemName: item.symbolName)
                        }
                    }
                }
            }

            Section("显示选项") {
                Toggle("菜单栏显示图标", isOn: $settings.showIcons)
                Toggle("显示迷你走势图", isOn: $settings.showSparkline)
                Toggle("右键菜单显示每个核心的使用率", isOn: $settings.showPerCoreMenu)
            }

            Section {
                Text("菜单栏空间不足时, 系统会自动隐藏部分图标。")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        }
        .listStyle(.inset)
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
