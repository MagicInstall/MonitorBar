//
//  MenuBarPreview.swift
//  MonitorBar
//
//  仅用于 Xcode 的 SwiftUI 画布预览(Release 构建不会包含)。
//  作用: 调菜单栏间距 / 字号 / 槽位宽度时, 右侧 Canvas 会实时刷新,
//  不用每次都重新运行 App。
//
//  用法: 打开 MenuBarContentView.swift 或本文件, 按 ⌥⌘↩ 打开 Canvas。
//

#if DEBUG
import SwiftUI

extension Snapshot {

    /// 一份固定的假数据, 用来预览菜单栏排版。
    static var preview: Snapshot {
        var snapshot = Snapshot()
        snapshot.date = Date()

        var cpu = CPUSample()
        cpu.total = 0.37
        cpu.user = 0.28
        cpu.system = 0.09
        cpu.nice = 0
        cpu.idle = 0.63
        cpu.cores = [0.41, 0.38, 0.33, 0.29, 0.59, 0.47, 0.31, 0.15].enumerated().map { index, usage in
            CPUCore(id: index,
                    kind: index < 4 ? .efficiency : .performance,
                    indexInKind: index % 4 + 1,
                    usage: usage)
        }
        cpu.loadAverages = [4.13, 4.01, 3.84]
        snapshot.cpu = cpu

        var memory = MemorySample()
        memory.total = 17_179_869_184
        memory.used = 11_811_069_952
        memory.app = 5_921_000_000
        memory.wired = 2_581_000_000
        memory.compressed = 3_309_000_000
        memory.cached = 4_900_000_000
        memory.free = 300_000_000
        memory.swapUsed = 1_670_000_000
        memory.swapTotal = 3_220_000_000
        memory.pressureLevel = 1
        snapshot.memory = memory

        var network = NetworkSample()
        network.uploadBytesPerSecond = 4_600
        network.downloadBytesPerSecond = 42_000
        network.totalUploaded = 1_410_000_000
        network.totalDownloaded = 4_300_000_000
        network.activeInterface = "en0"
        snapshot.network = network

        var disk = DiskSample()
        disk.readBytesPerSecond = 45_500
        disk.writeBytesPerSecond = 0
        disk.freeBytes = 90_300_000_000
        disk.totalBytes = 494_000_000_000
        snapshot.disk = disk

        snapshot.fans = [FanSample(id: "F0", name: "风扇", rpm: 1188, minRPM: 1199, maxRPM: 7199)]
        snapshot.thermals = [ThermalReading(key: "Tp09", name: "CPU Tp09", role: .cpu, celsius: 85.2)]
        snapshot.power = PowerSample(systemWatts: 16.4)
        return snapshot
    }
}

private func previewHistory(from base: Double, amplitude: Double) -> [Double] {
    (0..<30).map { index in
        base + sin(Double(index) / 4.0) * amplitude
    }
}

#Preview("菜单栏 · 常用三项") {
    MenuBarContentView(items: [.cpuPercent, .memoryPercent, .networkSpeed],
                       snapshot: .preview,
                       histories: [
                           .cpuPercent: previewHistory(from: 0.35, amplitude: 0.15),
                           .memoryPercent: previewHistory(from: 0.65, amplitude: 0.04),
                           .networkSpeed: previewHistory(from: 42_000, amplitude: 30_000),
                           .diskActivity: previewHistory(from: 45_000, amplitude: 30_000),
                       ],
                       displays: [:],
                       colorScheme: .dark)
        .padding(10)
        .background(Color.black)
}

#Preview("菜单栏 · 全部指标(内存用饼图)") {
    MenuBarContentView(items: [.cpuPercent, .memoryPercent, .networkSpeed, .diskActivity,
                               .cpuTemperature, .gpuTemperature, .fanSpeed],
                       snapshot: .preview,
                       histories: [
                           .cpuPercent: previewHistory(from: 0.35, amplitude: 0.15),
                           .memoryPercent: previewHistory(from: 0.65, amplitude: 0.04),
                           .networkSpeed: previewHistory(from: 42_000, amplitude: 30_000),
                           .diskActivity: previewHistory(from: 45_000, amplitude: 30_000),
                           .cpuTemperature: previewHistory(from: 85, amplitude: 6),
                           .gpuTemperature: previewHistory(from: 72, amplitude: 4),
                           .fanSpeed: previewHistory(from: 1200, amplitude: 120),
                       ],
                       displays: [.memoryPercent: BarItemDisplay(icon: true,
                                                                 chart: false,
                                                                 value: true,
                                                                 pie: true)],
                       colorScheme: .dark)
        .padding(10)
        .background(Color.black)
}
#endif
