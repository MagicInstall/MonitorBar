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
    /// 各字段与菜单栏上看到的内容对应关系:
    ///
    ///   cpu.total            → `CPU` 项右侧的 `37%`
    ///   cpu.cores[*].usage   → 设置页/面板里的每核占用(菜单栏不显示, 但保持数据完整)
    ///   cpu.loadAverages     → 面板里的负载(菜单栏不显示)
    ///
    ///   memory.app/wired/compressed/swapUsed
    ///                        → 内存饼图的分片(蓝/橙/紫/红);
    ///                          free 由 total - app - wired - compressed 推出来, 是灰色的"剩余"
    ///   memory.usedFraction  → 如果内存项选的是"数值"而不是饼图, 显示的 `66%` 就是它
    ///
    ///   network.uploadBytesPerSecond   → 网络块第一行(↑)的数字
    ///   network.downloadBytesPerSecond → 网络块第二行(↓)的数字
    ///
    ///   disk.writeBytesPerSecond → 磁盘块第一行(↑)
    ///   disk.readBytesPerSecond  → 磁盘块第二行(↓)
    ///
    ///   thermals(role: .cpu) → `CPU 温度` 项的数字(取该角色里的最大值)
    ///   thermals(role: .gpu) → `GPU 温度` 项的数字
    ///   fans[0].rpm           → `风扇` 项的数字
    ///   power.systemWatts     → 只在面板里显示(菜单栏不显示)
    static var preview: Snapshot {
        var snapshot = Snapshot()
        snapshot.date = Date()

        var cpu = CPUSample()
        cpu.total = 0.37          // 菜单栏 CPU 项显示 37%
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
        memory.total = 17_179_869_184        // 17.2 GB
        memory.used = 11_811_069_952         // 约 66%
        memory.app = 5_921_000_000           // 饼图: 蓝
        memory.wired = 2_581_000_000         // 饼图: 橙
        memory.compressed = 3_309_000_000    // 饼图: 紫
        memory.cached = 4_900_000_000
        memory.free = 300_000_000            // 注意: 饼图的灰色片用的是 total-app-wired-compressed, 不是这个字段
        memory.swapUsed = 1_670_000_000      // 饼图: 红
        memory.swapTotal = 3_220_000_000
        memory.pressureLevel = 1
        snapshot.memory = memory

        var network = NetworkSample()
        network.uploadBytesPerSecond = 4_600      // ↑ 4.6KB/s
        network.downloadBytesPerSecond = 42_000   // ↓ 42.0KB/s(4 字符, 可用来对比 3 字符的情况)
        network.totalUploaded = 1_410_000_000
        network.totalDownloaded = 4_300_000_000
        network.activeInterface = "en0"
        snapshot.network = network

        var disk = DiskSample()
        disk.readBytesPerSecond = 45_500      // ↓ 45.5KB/s
        disk.writeBytesPerSecond = 0          // ↑ 0.0B/s
        disk.freeBytes = 90_300_000_000
        disk.totalBytes = 494_000_000_000
        snapshot.disk = disk

        // 风扇与温度: 只有对应角色存在, 菜单栏的 CPU/GPU 温度项才有数字
        snapshot.fans = [FanSample(id: "F0", name: "风扇", rpm: 1188, minRPM: 1199, maxRPM: 7199)]
        snapshot.thermals = [ThermalReading(key: "Tp09", name: "CPU Tp09", role: .cpu, celsius: 85.2)]
        snapshot.power = PowerSample(systemWatts: 16.4)
        return snapshot
    }
}

/// 生成一段正弦曲线, 用作走势图的历史数据。
/// - base: 基准值; amplitude: 波动幅度。
/// 想验证"曲线贴满/贴底"的观感, 可以把 amplitude 调大。
private func previewHistory(from base: Double, amplitude: Double) -> [Double] {
    (0..<30).map { index in
        base + sin(Double(index) / 4.0) * amplitude
    }
}

// MARK: - 预览一: 常用三项(CPU / 内存 / 网络)

/// 对应默认配置: 三个指标, 每项都是「图标 + 走势图 + 数值」。
/// displays 传空字典 → 全部走 BarItemDisplay 的默认值(icon/chart/value 全开, pie 关闭)。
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
                       colorScheme: .dark)
        // 预览的外围留白, 只影响画布, 不影响 App 里菜单栏的 padding(那个在 MenuBarContentView 里)。
        .padding(10)
        .background(Color.black)
}

// MARK: - 预览二: 全部七个指标(内存用饼图)

/// 用来检查:
///   * 七个指标串起来之后的总宽度(真实菜单栏放不下时系统会隐藏整项);
///   * 内存饼图与走势图的切换效果(displays 里把 pie 设为 true、chart 设为 false);
///   * 温度/风扇这类"数字 + 图表"的搭配是否协调。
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
                       colorScheme: .dark)
        .padding(10)
        .background(Color.black)
}
#endif
