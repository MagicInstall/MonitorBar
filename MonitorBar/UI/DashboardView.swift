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

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            ScrollView(.vertical, showsIndicators: true) {
                VStack(spacing: 8) {
                    cpuCard
                    memoryCard
                    networkCard
                    diskCard
                    thermalCard
                    if !monitor.snapshot.fans.isEmpty {
                        fanCard
                    }
                    if let watts = monitor.snapshot.power.systemWatts {
                        powerCard(watts)
                    }
                }
                .padding(10)
            }
            Divider()
            footer
        }
        .frame(width: 348, height: 700)
        .background(.ultraThinMaterial)
    }

    // MARK: 头部

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 0) {
                Text("MonitorBar")
                    .font(.system(size: 12, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if monitor.smcAvailable {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.green.opacity(0.8))
                    .help("SMC 已连接")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var subtitle: String {
        let cores = monitor.snapshot.cpu.cores.count
        let fans = monitor.snapshot.fans.count
        var parts = ["\(cores) 核"]
        if fans > 0 { parts.append("\(fans) 风扇") }
        return parts.joined(separator: " · ")
    }

    // MARK: CPU

    private var cpuCard: some View {
        MetricCard(title: "CPU",
                   symbol: "cpu",
                   subtitle: "负载 \(Format.load(monitor.snapshot.cpu.loadAverages))") {
            HStack(alignment: .bottom) {
                MetricValue(value: Format.percentNumber(monitor.snapshot.cpu.total),
                            unit: "%",
                            color: MeterColor.forUsage(monitor.snapshot.cpu.total))
                Spacer()
                Sparkline(values: monitor.cpuHistory.values,
                          maxValue: 1,
                          color: MeterColor.forUsage(monitor.snapshot.cpu.total),
                          lineWidth: 1.5,
                          showsFill: true)
                    .frame(width: 96, height: 26)
            }

            if !monitor.snapshot.cpu.cores.isEmpty {
                CoreGrid(cores: monitor.snapshot.cpu.cores)
            }

            HStack(spacing: 14) {
                legend("用户", monitor.snapshot.cpu.user)
                legend("系统", monitor.snapshot.cpu.system)
                legend("空闲", monitor.snapshot.cpu.idle)
            }
        }
    }

    private func legend(_ title: String, _ value: Double) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Text(Format.percent(value))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
        }
    }

    // MARK: 内存

    private var memoryCard: some View {
        let memory = monitor.snapshot.memory
        return MetricCard(title: "内存",
                          symbol: "memorychip",
                          subtitle: "压力 \(memory.pressureText)") {
            HStack(alignment: .bottom) {
                MetricValue(value: Format.percentNumber(memory.usedFraction),
                            unit: "%",
                            color: MeterColor.forUsage(memory.usedFraction))
                Spacer()
                Text("\(Format.byteString(Double(memory.used))) / \(Format.byteString(Double(memory.total)))")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            LevelBar(fraction: memory.usedFraction,
                     color: MeterColor.forUsage(memory.usedFraction),
                     height: 6)

            VStack(spacing: 3) {
                DetailRow(label: "应用内存", value: Format.byteString(Double(memory.app)))
                DetailRow(label: "联动内存", value: Format.byteString(Double(memory.wired)))
                DetailRow(label: "压缩内存", value: Format.byteString(Double(memory.compressed)))
                if memory.swapTotal > 0 {
                    DetailRow(label: "交换空间",
                              value: "\(Format.byteString(Double(memory.swapUsed))) / \(Format.byteString(Double(memory.swapTotal)))")
                }
            }
        }
    }

    // MARK: 网络

    private var networkCard: some View {
        let network = monitor.snapshot.network
        return MetricCard(title: "网络",
                          symbol: "network",
                          subtitle: network.activeInterface.isEmpty ? nil : network.activeInterface) {
            HStack(spacing: 16) {
                speedColumn(symbol: "arrow.down",
                            title: "下载",
                            text: Format.bytesPerSecond(network.downloadBytesPerSecond))
                speedColumn(symbol: "arrow.up",
                            title: "上传",
                            text: Format.bytesPerSecond(network.uploadBytesPerSecond))
                Spacer()
            }

            Sparkline(values: monitor.downloadHistory.values,
                      maxValue: max(monitor.downloadHistory.maximum, 1),
                      color: .blue,
                      lineWidth: 1.5,
                      showsFill: true)
                .frame(height: 26)

            DetailRow(label: "本次开机累计",
                      value: "↓ \(Format.byteString(Double(network.totalDownloaded)))  ↑ \(Format.byteString(Double(network.totalUploaded)))")
        }
    }

    private func speedColumn(symbol: String, title: String, text: String) -> some View {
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
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
    }

    // MARK: 磁盘

    private var diskCard: some View {
        let disk = monitor.snapshot.disk
        return MetricCard(title: "磁盘",
                          symbol: "internaldrive",
                          subtitle: "可用 \(Format.byteString(Double(disk.freeBytes)))") {
            HStack(spacing: 16) {
                speedColumn(symbol: "arrow.down.to.line",
                            title: "读取",
                            text: Format.bytesPerSecond(disk.readBytesPerSecond))
                speedColumn(symbol: "arrow.up.to.line",
                            title: "写入",
                            text: Format.bytesPerSecond(disk.writeBytesPerSecond))
                Spacer()
            }

            LevelBar(fraction: disk.freeFraction,
                     color: disk.freeFraction < 0.1 ? .red : .blue,
                     height: 5)

            DetailRow(label: "容量",
                      value: "\(Format.byteString(Double(disk.totalBytes - disk.freeBytes))) / \(Format.byteString(Double(disk.totalBytes)))")
        }
    }

    // MARK: 温度

    private var thermalCard: some View {
        let snapshot = monitor.snapshot
        return MetricCard(title: "温度", symbol: "thermometer.medium") {
            VStack(spacing: 3) {
                DetailRow(label: "CPU 最高",
                          value: snapshot.cpuTemperature.map(Format.temperature) ?? "不可用",
                          valueColor: temperatureColor(snapshot.cpuTemperature))
                DetailRow(label: "GPU 最高",
                          value: snapshot.gpuTemperature.map(Format.temperature) ?? "不可用",
                          valueColor: temperatureColor(snapshot.gpuTemperature))
                if let battery = snapshot.batteryTemperature {
                    DetailRow(label: "电池", value: Format.temperature(battery))
                }

                ForEach(pinnedReadings) { reading in
                    DetailRow(label: reading.name,
                              value: Format.temperature(reading.celsius),
                              valueColor: temperatureColor(reading.celsius))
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

    private var fanCard: some View {
        MetricCard(title: "风扇", symbol: "fan") {
            VStack(spacing: 6) {
                ForEach(monitor.snapshot.fans) { fan in
                    VStack(spacing: 3) {
                        HStack {
                            Text(fan.name)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(Format.rpm(fan.rpm))
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                        }
                        LevelBar(fraction: fan.fraction, color: .teal, height: 5)
                    }
                }
            }
        }
    }

    // MARK: 功耗

    private func powerCard(_ watts: Double) -> some View {
        MetricCard(title: "功耗", symbol: "bolt") {
            HStack(alignment: .bottom) {
                MetricValue(value: String(format: "%.1f", watts), unit: "W")
                Spacer()
                Text("整机(由 SMC 报告)")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: 底部

    private var footer: some View {
        HStack(spacing: 6) {
            Button {
                SettingsWindowController.shared.present()
            } label: {
                Label("设置", systemImage: "gearshape")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)

            Button {
                openActivityMonitor()
            } label: {
                Label("活动监视器", systemImage: "waveform.path.ecg")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)

            Spacer()

            Button {
                NSApp.terminate(nil)
            } label: {
                Label("退出", systemImage: "power")
                    .font(.system(size: 11))
            }
            .buttonStyle(.borderless)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func openActivityMonitor() {
        let url = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        NSWorkspace.shared.open(url)
    }
}
