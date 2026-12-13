//
//  Models.swift
//  MonitorBar
//
//  一次采样得到的数据模型。全部是值类型, 方便 SwiftUI 比较与刷新。
//

import Foundation

// MARK: - CPU

enum CoreKind {
    case performance
    case efficiency

    var shortName: String {
        switch self {
        case .performance: return "P"
        case .efficiency: return "E"
        }
    }

    var localizedName: String {
        switch self {
        case .performance: return L.t("core.performance")
        case .efficiency: return L.t("core.efficiency")
        }
    }
}

struct CPUCore: Identifiable, Equatable {
    let id: Int
    let kind: CoreKind
    /// 该核心在同类核心中的序号(从 1 开始), 用于显示 P1 / E2。
    var indexInKind: Int
    var usage: Double   // 0...1
}

struct CPUSample: Equatable {
    var total: Double = 0
    var user: Double = 0
    var system: Double = 0
    var nice: Double = 0
    var idle: Double = 0
    var cores: [CPUCore] = []
    var loadAverages: [Double] = [0, 0, 0]

    var performanceCores: [CPUCore] { cores.filter { $0.kind == .performance } }
    var efficiencyCores: [CPUCore] { cores.filter { $0.kind == .efficiency } }
}

// MARK: - 内存

struct MemorySample: Equatable {
    var total: UInt64 = 0
    var used: UInt64 = 0
    var app: UInt64 = 0
    var wired: UInt64 = 0
    var compressed: UInt64 = 0
    var cached: UInt64 = 0
    var free: UInt64 = 0
    var swapUsed: UInt64 = 0
    var swapTotal: UInt64 = 0
    /// 1 = 正常, 2 = 警告, 4 = 紧急
    var pressureLevel: Int = 1

    var usedFraction: Double {
        guard total > 0 else { return 0 }
        return min(1, Double(used) / Double(total))
    }

    var pressureText: String {
        switch pressureLevel {
        case 4: return L.t("pressure.critical")
        case 2: return L.t("pressure.warning")
        default: return L.t("pressure.normal")
        }
    }
}

// MARK: - 网络

struct NetworkSample: Equatable {
    var uploadBytesPerSecond: Double = 0
    var downloadBytesPerSecond: Double = 0
    var totalUploaded: UInt64 = 0
    var totalDownloaded: UInt64 = 0
    var activeInterface: String = ""
}

// MARK: - 磁盘

struct DiskSample: Equatable {
    var readBytesPerSecond: Double = 0
    var writeBytesPerSecond: Double = 0
    var freeBytes: UInt64 = 0
    var totalBytes: UInt64 = 0

    var freeFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return Double(freeBytes) / Double(totalBytes)
    }
}

// MARK: - 风扇

struct FanSample: Identifiable, Equatable {
    var id: String
    var name: String
    var rpm: Double
    var minRPM: Double
    var maxRPM: Double

    var fraction: Double {
        guard maxRPM > minRPM else { return 0 }
        return max(0, min(1, (rpm - minRPM) / (maxRPM - minRPM)))
    }
}

// MARK: - 温度

enum ThermalRole: String {
    case cpu
    case gpu
    case battery
    case storage
    case other
}

struct ThermalReading: Identifiable, Equatable {
    var id: String { key }
    let key: String
    let name: String
    let role: ThermalRole
    let celsius: Double
}

// MARK: - 功耗

struct PowerSample: Equatable {
    /// 整机功耗(PSTR), 部分机型没有该 key。
    var systemWatts: Double?
    /// 由 SMC 提供的其它功耗读数。
    var otherReadings: [(key: String, watts: Double)] = []

    static func == (lhs: PowerSample, rhs: PowerSample) -> Bool {
        lhs.systemWatts == rhs.systemWatts && lhs.otherReadings.count == rhs.otherReadings.count
    }
}

// MARK: - 进程

/// 一个进程(或同名进程组)的 CPU / 内存摘要。
struct ProcessUsage: Identifiable, Equatable {
    /// 显示名称; 同名进程会合并, 所以用它做稳定标识。
    var name: String
    /// 单核为 1.0, 多线程进程可能大于 1。
    var cpuFraction: Double
    var memoryBytes: UInt64
    /// 占物理内存的比例, 0...1。
    var memoryFraction: Double
    /// 合并了多少个同名进程。
    var processCount: Int

    var id: String { name }
}

// MARK: - 汇总

struct Snapshot: Equatable {
    var date: Date = .init()
    var cpu = CPUSample()
    var memory = MemorySample()
    var network = NetworkSample()
    var disk = DiskSample()
    var fans: [FanSample] = []
    var thermals: [ThermalReading] = []
    var power = PowerSample()
    var topCPUProcesses: [ProcessUsage] = []
    var topMemoryProcesses: [ProcessUsage] = []

    var cpuTemperature: Double? {
        let values = thermals.filter { $0.role == .cpu }.map(\.celsius)
        return values.max()
    }

    var gpuTemperature: Double? {
        let values = thermals.filter { $0.role == .gpu }.map(\.celsius)
        return values.max()
    }

    var batteryTemperature: Double? {
        thermals.filter { $0.role == .battery }.map(\.celsius).max()
    }

    var storageTemperature: Double? {
        thermals.filter { $0.role == .storage }.map(\.celsius).max()
    }
}

// MARK: - 历史值(用于迷你折线图)

/// 固定容量的环形历史, 最新的值在末尾。
struct History: Equatable {
    private(set) var values: [Double] = []

    /// 从创建到现在一共追加过多少个采样(只增不减)。
    /// 时间刻度用它锚定在全局采样序号上, 这样窗口前进时刻度才会真的左移。
    private(set) var totalAppended: Int = 0

    let capacity: Int

    init(capacity: Int = 60) {
        self.capacity = max(1, capacity)
    }

    mutating func append(_ value: Double) {
        values.append(value)
        totalAppended += 1
        if values.count > capacity {
            values.removeFirst(values.count - capacity)
        }
    }

    var latest: Double { values.last ?? 0 }
    var maximum: Double { values.max() ?? 0 }
    var minimum: Double { values.min() ?? 0 }
}
