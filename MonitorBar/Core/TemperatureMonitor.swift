//
//  TemperatureMonitor.swift
//  MonitorBar
//
//  温度传感器的发现与读取。
//
//  旧代码把 Intel 时代的 key(TCAD/TC0P/TG0D/Tm0P...)硬编码在代码里,
//  在 Apple Silicon 上一律不存在, 因此这里改为:
//    * 枚举 SMC 中全部以 "T" 开头的 key;
//    * 读取一次, 按数值范围过滤掉无意义的 key(0、负数、明显越界);
//    * 按 key 前缀归类: Tp = CPU, Tg = GPU, TB = 电池, 其余归为其它;
//    * 每 60 秒重新发现一次, 兼容不同机型。
//

import Foundation

final class TemperatureMonitor {

    private let smc = SMCConnection.shared

    private var keys: [String] = []
    private var lastDiscovery = Date.distantPast
    private let discoveryInterval: TimeInterval = 60

    /// 已知 key 的友好名称。
    private static let knownNames: [String: String] = [
        "TB0T": "电池温度 1",
        "TB1T": "电池温度 2",
        "TB2T": "电池温度 3",
        "TCHP": "充电管理",
        "TSCD": "存储控制器",
        "TIOP": "I/O 芯片",
        "TCMb": "内存",
        "TCMz": "内存",
        "TPMP": "电源管理",
        "TPSP": "电源管理",
    ]

    func sample() -> [ThermalReading] {
        if keys.isEmpty || Date().timeIntervalSince(lastDiscovery) > discoveryInterval {
            keys = discoverKeys()
            lastDiscovery = Date()
        }

        var readings: [ThermalReading] = []
        readings.reserveCapacity(keys.count)

        for key in keys {
            guard let value = smc.read(key)?.doubleValue, value.isFinite else { continue }
            guard value > 1, value < 120 else { continue }

            readings.append(ThermalReading(key: key,
                                           name: TemperatureMonitor.name(for: key),
                                           role: TemperatureMonitor.role(for: key),
                                           celsius: value))
        }
        return readings
    }

    private func discoverKeys() -> [String] {
        let candidates = smc.keys(withPrefix: "T")
        var result: [String] = []
        result.reserveCapacity(candidates.count)

        for key in candidates {
            guard let value = smc.read(key), let number = value.doubleValue, number.isFinite else { continue }
            let supported = ["flt ", "sp78", "fpe2", "ioft"]
            guard supported.contains(value.dataType) else { continue }
            guard number > 0.5, number < 125 else { continue }
            result.append(key)
        }
        return result
    }

    /// 按 key 前缀判断传感器归属。
    ///
    /// 注意 SMC 的 key 区分大小写: `Tg0B` 是 GPU 温度, `TG0B` 是电池电量计温度。
    /// 各代 SoC 的 CPU 簇 key 前缀并不相同:
    ///   M1/M2/M4: Tp*;  M2/M3 的能效簇: Te*;  M3 的性能簇: Tf0*;  M3 的 GPU: Tf1*/Tf2*。
    static func role(for key: String) -> ThermalRole {
        if key.hasPrefix("Tp") || key.hasPrefix("Te") { return .cpu }
        if key.hasPrefix("Tf0") { return .cpu }
        if key.hasPrefix("Tf1") || key.hasPrefix("Tf2") { return .gpu }
        if key.hasPrefix("Tg") { return .gpu }
        if key.hasPrefix("TB") || key.hasPrefix("TG") { return .battery }
        return .other
    }

    static func name(for key: String) -> String {
        if let known = knownNames[key] { return known }

        switch role(for: key) {
        case .cpu: return "CPU \(key)"
        case .gpu: return "GPU \(key)"
        case .battery: return "电池 \(key)"
        case .storage: return "存储 \(key)"
        case .other: return key
        }
    }
}
