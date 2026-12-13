//
//  SystemMonitor.swift
//  MonitorBar
//
//  采样中枢: 定时采集全部硬件信息, 维护历史曲线, 并把结果发布给界面。
//

import Foundation
import Combine
import AppKit

@MainActor
final class SystemMonitor: ObservableObject {

    static let shared = SystemMonitor()

    // MARK: 输出

    @Published private(set) var snapshot = Snapshot()

    /// CPU 历史比其它指标多留一倍: 整宽 CPU 卡片的走势图横跨卡片,
    /// 90 个点在加宽后会显得稀疏, 180 个点才能保持和半宽时接近的点距。
    @Published private(set) var cpuHistory = History(capacity: 180)
    @Published private(set) var memoryHistory = History(capacity: 90)
    @Published private(set) var uploadHistory = History(capacity: 90)
    @Published private(set) var downloadHistory = History(capacity: 90)
    @Published private(set) var diskReadHistory = History(capacity: 90)
    @Published private(set) var diskWriteHistory = History(capacity: 90)
    @Published private(set) var cpuTemperatureHistory = History(capacity: 90)
    @Published private(set) var gpuTemperatureHistory = History(capacity: 90)
    @Published private(set) var fanHistory = History(capacity: 90)
    @Published private(set) var performanceHistory = History(capacity: 90)
    @Published private(set) var efficiencyHistory = History(capacity: 90)
    @Published private(set) var diskUsedHistory = History(capacity: 90)
    @Published private(set) var diskFreeHistory = History(capacity: 90)
    @Published private(set) var powerHistory = History(capacity: 90)

    @Published private(set) var isRunning = false
    @Published private(set) var smcAvailable = false

    // MARK: 采集器

    private let cpuMonitor = CPUMonitor()
    private let memoryMonitor = MemoryMonitor()
    private let networkMonitor = NetworkMonitor()
    private let diskMonitor = DiskMonitor()
    private let fanMonitor = FanMonitor()
    private let temperatureMonitor = TemperatureMonitor()
    private let powerMonitor = PowerMonitor()
    private let processMonitor = ProcessMonitor()

    private var timer: Timer?
    private var refreshInterval: TimeInterval = 2
    private var isRefreshing = false

    private init() {}

    // MARK: 生命周期

    func start(interval: TimeInterval) {
        refreshInterval = max(0.5, interval)

        if !smcAvailable {
            smcAvailable = SMCConnection.shared.open()
        }

        if timer == nil {
            let timer = Timer(timeInterval: refreshInterval, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.refresh() }
            }
            timer.tolerance = refreshInterval * 0.1
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }

        isRunning = true

        // 第一次采样没有上一帧的 tick 作为参照, 占用率必然是 0,
        // 因此先预热一次, 稍后再补一次真实采样。
        _ = cpuMonitor.sample()
        refresh()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.refresh()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        isRunning = false
    }

    func updateInterval(_ interval: TimeInterval) {
        guard abs(interval - refreshInterval) > 0.01 else { return }
        let running = isRunning
        stop()
        if running { start(interval: interval) }
        else { refreshInterval = interval }
    }

    func shutdown() {
        stop()
        SMCConnection.shared.close()
        smcAvailable = false
    }

    // MARK: 采样

    func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        var newSnapshot = Snapshot()
        newSnapshot.date = Date()
        newSnapshot.cpu = cpuMonitor.sample()
        newSnapshot.memory = memoryMonitor.sample()
        newSnapshot.network = networkMonitor.sample()
        newSnapshot.disk = diskMonitor.sample()
        newSnapshot.fans = fanMonitor.sample()
        newSnapshot.thermals = temperatureMonitor.sample()
        newSnapshot.power = powerMonitor.sample()

        let processes = processMonitor.sample(topCount: 5)
        newSnapshot.topCPUProcesses = processes.cpu
        newSnapshot.topMemoryProcesses = processes.memory

        snapshot = newSnapshot

        cpuHistory.append(newSnapshot.cpu.total)
        memoryHistory.append(newSnapshot.memory.usedFraction)
        uploadHistory.append(newSnapshot.network.uploadBytesPerSecond)
        downloadHistory.append(newSnapshot.network.downloadBytesPerSecond)
        diskReadHistory.append(newSnapshot.disk.readBytesPerSecond)
        diskWriteHistory.append(newSnapshot.disk.writeBytesPerSecond)

        if let cpuTemp = newSnapshot.cpuTemperature {
            cpuTemperatureHistory.append(cpuTemp)
        }
        if let gpuTemp = newSnapshot.gpuTemperature {
            gpuTemperatureHistory.append(gpuTemp)
        }
        if let fan = newSnapshot.fans.first {
            fanHistory.append(fan.rpm)
        }
        if let performance = averageUsage(newSnapshot.cpu.performanceCores) {
            performanceHistory.append(performance)
        }
        if let efficiency = averageUsage(newSnapshot.cpu.efficiencyCores) {
            efficiencyHistory.append(efficiency)
        }
        if newSnapshot.disk.totalBytes > 0 {
            diskUsedHistory.append(min(1, max(0, 1 - newSnapshot.disk.freeFraction)))
            diskFreeHistory.append(min(1, max(0, newSnapshot.disk.freeFraction)))
        }
        if let watts = newSnapshot.power.systemWatts {
            powerHistory.append(watts)
        }
    }

    private func averageUsage(_ cores: [CPUCore]) -> Double? {
        guard !cores.isEmpty else { return nil }
        return cores.reduce(0) { $0 + $1.usage } / Double(cores.count)
    }
}
