//
//  MenuBarPreview.swift
//  MonitorBar
//
//  仅用于 Xcode 的 SwiftUI 画布预览(Release 构建不会包含)。
//  作用: 调菜单栏间距 / 字号 / 槽位宽度时, 右侧 Canvas 会实时刷新,
//  不用每次都重新运行 App。
//
//  ── 怎么用 ──────────────────────────────────────────────────────────────
//   1. 打开本文件或 MenuBarContentView.swift;
//   2. 按 ⌥⌘↩ 打开 Canvas(Editor › Canvas), 画布不刷新时按 ⌥⌘P;
//   3. 顶部下拉可切换下面两个预览("常用三项" / "全部指标");
//   4. 改 MenuBarContentView.swift 里的数值, 画布会立刻重绘。
//
//  ── 注意 ────────────────────────────────────────────────────────────────
//   * 画布渲染的是 SwiftUI 视图本身, 而真实 App 里是先用 ImageRenderer
//     渲染成 NSImage 再放到 NSStatusItem 上; 布局、间距、字号完全一致,
//     但背景/毛玻璃效果会有细微差别, 最终以 ⌘R 跑起来的真机为准;
//   * 预览固定用 .dark 配色 + 黑底, 模拟深色壁纸下的菜单栏;
//   * 这里的假数据只影响预览, 与 App 运行时无关。
//

#if DEBUG
import SwiftUI

// MARK: - 预览用假数据

extension Snapshot {

    /// 一份固定的假数据, 用来预览菜单栏排版。
    ///
    /// 各字段驱动的显示位置:
    ///   - cpu.total / cpu.cores / cpu.loadAverages → CPU 项的数值、面板里的核心与负载
    ///   - memory.app / wired / compressed / swapUsed → 内存饼图的分片;
    ///     灰色「剩余」片由 total 减去前三项推出来, 不用 memory.free
    ///   - memory.usedFraction → 内存项若选「数值」而不是饼图, 显示的就是它
    ///   - network.uploadBytesPerSecond → 网络块第一行(↑),
    ///     downloadBytesPerSecond → 第二行(↓)
    ///   - disk.writeBytesPerSecond → 磁盘块第一行(↑),
    ///     readBytesPerSecond → 第二行(↓)
    ///   - thermals(按 role) → CPU / GPU 温度项(取该角色最大值)
    ///   - fans → 风扇项; power → 只在面板里显示
    static var preview: Snapshot {
        var snapshot = Snapshot()
        snapshot.date = Date()

        var cpu = CPUSample()
        cpu.total = 0.37          // CPU 项的百分比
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
        memory.total = 17_179_869_184        // 物理内存总量
        memory.used = 11_811_069_952         // 已用内存(决定百分比)
        memory.app = 5_921_000_000           // 饼图: 实心(100%)
        memory.wired = 2_581_000_000         // 饼图: 65% 灰
        memory.compressed = 3_309_000_000    // 饼图: 45% 灰
        memory.cached = 4_900_000_000
        memory.free = 300_000_000            // 注意: 饼图透明片用的是 total-app-wired-compressed, 不是这个字段
        memory.swapUsed = 1_670_000_000      // 饼图: 85% 灰
        memory.swapTotal = 3_220_000_000
        memory.pressureLevel = 1
        snapshot.memory = memory

        var network = NetworkSample()
        network.uploadBytesPerSecond = 4_600      // 网络块第一行(↑)
        network.downloadBytesPerSecond = 42_000   // 网络块第二行(↓)
        network.totalUploaded = 1_410_000_000
        network.totalDownloaded = 4_300_000_000
        network.activeInterface = "en0"
        snapshot.network = network

        var disk = DiskSample()
        disk.readBytesPerSecond = 45_500      // 磁盘块第二行(↓)
        disk.writeBytesPerSecond = 0          // 磁盘块第一行(↑)
        disk.freeBytes = 90_300_000_000
        disk.totalBytes = 494_000_000_000
        snapshot.disk = disk

        // 风扇与温度: 只有对应角色存在, 菜单栏的 CPU/GPU 温度项才有数字
        snapshot.fans = [FanSample(id: "F0", name: "风扇", rpm: 1188, minRPM: 1199, maxRPM: 7199)]
        let cpuGroup = TemperatureMonitor.mergedKey(for: "Tp09")
        let gpuGroup = TemperatureMonitor.mergedKey(for: "Tg0f")
        snapshot.thermals = [
            ThermalReading(key: cpuGroup,
                           name: TemperatureMonitor.name(for: cpuGroup),
                           role: .cpu,
                           celsius: 85.2),
            ThermalReading(key: gpuGroup,
                           name: TemperatureMonitor.name(for: gpuGroup),
                           role: .gpu,
                           celsius: 72.4),
        ]
        snapshot.power = PowerSample(systemWatts: 16.4)
        return snapshot
    }
}

/// 生成一段正弦曲线, 用作走势图的历史数据。
/// - base: 基准值; amplitude: 波动幅度。想看曲线的起伏/贴边效果就调大 amplitude。
private func previewHistory(from base: Double, amplitude: Double) -> [Double] {
    (0..<30).map { index in
        base + sin(Double(index) / 4.0) * amplitude
    }
}

// MARK: - 预览一: 常用三项(CPU / 内存 / 网络)

/// 对应默认配置: 三个指标, 每项都是「图标 + 走势图 + 数值」。
/// displays 传空字典即全部使用 BarItemDisplay 的默认值(图标/图表/数值全开)。
#Preview("菜单栏 · 常用三项") {
    MenuBarContentView(items: [.cpuPercent, .memoryPercent, .networkSpeed],
                       snapshot: .preview,
                       histories: [
                           // 数值范围要和指标对应: 百分比 0…1, 速率是字节/秒
                           .cpuPercent: previewHistory(from: 0.35, amplitude: 0.15),
                           .memoryPercent: previewHistory(from: 0.65, amplitude: 0.04),
                           .networkSpeed: previewHistory(from: 42_000, amplitude: 30_000),
                           .diskActivity: previewHistory(from: 45_000, amplitude: 30_000),
                       ],
                       displays: [:],
                       colorScheme: .dark,
                       temperatureUnit: .celsius)
        // 预览的外围留白, 只影响画布, 不影响菜单栏本身。
        .padding(10)
        .background(Color.black)
}

// MARK: - 预览二: 全部七个指标(内存用饼图)

/// 用来检查:
///   * 七个指标串起来的总宽度(真实菜单栏放不下时, 系统会隐藏整项);
///   * 内存饼图与走势图的切换效果(pie 与 chart 互斥);
///   * 温度/风扇这类「数字 + 图表」的搭配是否协调。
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
                       // 内存改为饼图: pie = true 且 chart = false(两者互斥)
                       displays: [.memoryPercent: BarItemDisplay(icon: true,
                                                                 chart: false,
                                                                 value: true,
                                                                 pie: true)],
                       colorScheme: .dark,
                       temperatureUnit: .celsius)
        .padding(10)
        .background(Color.black)
}

// MARK: - 预览三: 新增的成对两行项

/// 六组新指标共用网络/磁盘的两行块样式: 固定 47pt 槽位, 每行右对齐。
/// 这里主要用来检查标签长度是否都能塞进现有宽度。
#Preview("菜单栏 · 新增两行项") {
    MenuBarContentView(items: [.cpuGpuTemperature, .cpuCoreUsage, .diskCapacity,
                               .cpuUsageTemperature, .cpuTemperatureFan, .powerFan],
                       snapshot: .preview,
                       histories: [
                           .cpuGpuTemperature: previewHistory(from: 85, amplitude: 6),
                           .cpuCoreUsage: previewHistory(from: 0.42, amplitude: 0.15),
                           .diskCapacity: previewHistory(from: 0.82, amplitude: 0.01),
                           .cpuUsageTemperature: previewHistory(from: 0.35, amplitude: 0.15),
                           .cpuTemperatureFan: previewHistory(from: 85, amplitude: 6),
                           .powerFan: previewHistory(from: 16.4, amplitude: 4),
                       ],
                       secondaryHistories: [
                           .cpuGpuTemperature: previewHistory(from: 72, amplitude: 4),
                           .cpuCoreUsage: previewHistory(from: 0.35, amplitude: 0.15),
                           .diskCapacity: previewHistory(from: 0.18, amplitude: 0.01),
                           .cpuUsageTemperature: previewHistory(from: 85, amplitude: 6),
                           .cpuTemperatureFan: previewHistory(from: 1188, amplitude: 120),
                           .powerFan: previewHistory(from: 1188, amplitude: 120),
                       ],
                       displays: [
                           .cpuGpuTemperature: BarItemDisplay(secondaryChart: true),
                           .cpuCoreUsage: BarItemDisplay(secondaryChart: true),
                           .diskCapacity: BarItemDisplay(secondaryChart: true),
                           .cpuUsageTemperature: BarItemDisplay(secondaryChart: true),
                           .cpuTemperatureFan: BarItemDisplay(secondaryChart: true),
                           .powerFan: BarItemDisplay(secondaryChart: true),
                       ],
                       colorScheme: .dark,
                       temperatureUnit: .celsius)
        .padding(10)
        .background(Color.black)
}
#endif
