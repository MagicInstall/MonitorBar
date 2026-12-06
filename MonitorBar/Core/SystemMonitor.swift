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

    @Published private(set) var cpuHistory = History(capacity: 90)
    @Published private(set) var memoryHistory = History(capacity: 90)
    @Published private(set) var uploadHistory = History(capacity: 90)
    @Published private(set) var downloadHistory = History(capacity: 90)
    @Published private(set) var diskReadHistory = History(capacity: 90)
    @Published private(set) var diskWriteHistory = History(capacity: 90)
    @Published private(set) var cpuTemperatureHistory = History(capacity: 90)
    @Published private(set) var gpuTemperatureHistory = History(capacity: 90)
    @Published private(set) var fanHistory = History(capacity: 90)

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
    }
}
