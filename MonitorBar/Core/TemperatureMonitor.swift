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
//    * 按 key 前缀/角色自适应归并, 不依赖具体机型的 key 列表:
//        Tp/Tf0/Tf4 = 处理器核心, Te = 能效核,
//        Tg/Tf1/Tf2 = 图形处理器, Th = 散热片, Ts0 = 芯片复合体,
//        TB = 电池温度, TG = 电池电量计, TH0/TN0 = 闪存,
//        TPD/TP*b = 主电源管理芯片, TRD/TR*b = 副电源管理芯片, ...
//    * 同一逻辑传感器只显示一项, 取当前读数最高的测点;
//    * 每 60 秒重新发现一次, 兼容不同机型。
//

import Foundation

final class TemperatureMonitor {

    private let smc = SMCConnection.shared

    private var keys: [String] = []
    private var lastDiscovery = Date.distantPast
    private let discoveryInterval: TimeInterval = 60

    /// 逻辑传感器分组 id。
    ///
    /// 用 `group.` 前缀与真实的 4 字符 SMC key 区分开, 只用于内部标识和固定项。
    private enum Group {
        static let cpu = "group.cpu"
        static let eCore = "group.cpu.efficiency"
        static let gpu = "group.gpu"
        static let heatsink = "group.heatsink"
        static let soc = "group.soc"
        static let palm = "group.palm"
        static let battery = "group.battery"
        static let gauge = "group.gauge"
        static let storage = "group.storage"
        static let pmu = "group.pmu"
        static let pmu2 = "group.pmu2"
        static let pmuNTC = "group.pmu.ntc"
        static let pmu2NTC = "group.pmu2.ntc"
        static let memory = "group.memory"
        static let skin = "group.skin"
        static let aux = "group.aux"
    }

    /// 不能归组的单点 key 对应的界面文案 key。
    private static let knownNameKeys: [String: String] = [
        "TCMz": "sensor.cpuHotspot",
        "TCMb": "sensor.cpuAverage",
        "TVD0": "sensor.cpuSmoothed",
        "TSCD": "sensor.socDie",
        "TCHP": "sensor.charging",
        "TIOP": "sensor.ioChip",
        "TMVR": "sensor.memoryVRM",
        "TPMP": "sensor.powerManagement",
        "TPSP": "sensor.powerInput",
        "TW0P": "sensor.wireless",
        "TVA0": "sensor.ambient",
        "TaMP": "sensor.mainboard",
        "TR0Z": "sensor.powerSensor",
    ]

    /// 未固定传感器的固定显示顺序。
    ///
    /// 只认逻辑 id(`group.*`)和少数单点 key, 不认具体机型的原始 key;
    /// 某个机型没有的项会自然跳过, 表里没有的项排到最后。
    private static let displayOrder: [String] = [
        "TCMz", "TCMb", "TVD0", "TSCD",
        Group.cpu, Group.eCore,
        Group.gpu,
        Group.battery, Group.gauge,
        Group.storage, "TMVR", Group.memory,
        Group.heatsink, Group.soc, "TVA0", Group.skin, Group.palm, Group.aux,
        "TCHP", "TIOP", "TW0P", "TaMP", "TR0Z", "TPSP", "TPMP",
        Group.pmu, Group.pmu2, Group.pmuNTC, Group.pmu2NTC,
    ]

    /// 固定顺序里的位置; 不在表里的排到最后。
    static func sortIndex(for key: String) -> Int {
        let key = mergedKey(for: key)
        return displayOrder.firstIndex(of: key) ?? displayOrder.count
    }

    func sample() -> [ThermalReading] {
        if keys.isEmpty || Date().timeIntervalSince(lastDiscovery) > discoveryInterval {
            keys = discoverKeys()
            lastDiscovery = Date()
        }

        // 同一个逻辑传感器的多个测点合成一项, 取当前读数最高的测点。
        var merged: [String: (name: String, role: ThermalRole, celsius: Double)] = [:]

        for key in keys {
            guard let value = smc.read(key)?.doubleValue, value.isFinite else { continue }
            guard value > 1, value < 120 else { continue }

            let groupKey = TemperatureMonitor.mergedKey(for: key)
            if let existing = merged[groupKey] {
                if value > existing.celsius {
                    merged[groupKey] = (existing.name, existing.role, value)
                }
            } else {
                merged[groupKey] = (TemperatureMonitor.name(for: groupKey),
                                    TemperatureMonitor.role(for: groupKey),
                                    value)
            }
        }

        return merged.keys.sorted().compactMap { key in
            guard let item = merged[key] else { return nil }
            return ThermalReading(key: key,
                                  name: item.name,
                                  role: item.role,
                                  celsius: item.celsius)
        }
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

    // MARK: - 归组

    /// 把 SMC key 归到一个逻辑传感器。
    ///
    /// 只看前缀和字符结构, 不依赖某台机器枚举出来的具体 key;
    /// 新机型只要沿用这些前缀(Apple 从 M1 到 M5 都是如此), 就会自动合并。
    /// 未识别的 key 原样返回, 由 `name(for:)` 回退到通用名称。
    static func mergedKey(for key: String) -> String {
        // 电池(大写 B/G)。注意 Tg*(小写 g) 是 GPU, TG* 才是电量计。
        if key.hasPrefix("TB") { return Group.battery }
        if key.hasPrefix("TG") { return Group.gauge }

        // 闪存 / NAND(大写 H、N)
        if key.hasPrefix("TH0") || key.hasPrefix("TN0") { return Group.storage }

        // 处理器核心: M1/M2/M4 是 Tp*, M3 的性能核是 Tf0*/Tf4*
        if key.hasPrefix("Tp") || key.hasPrefix("Tf0") || key.hasPrefix("Tf4") {
            return Group.cpu
        }
        // 能效核: M2/M3 的 Te*
        if key.hasPrefix("Te") { return Group.eCore }

        // 图形处理器: M1/M2/M4 是 Tg*, M3 是 Tf1*/Tf2*
        if key.hasPrefix("Tg") || key.hasPrefix("Tf1") || key.hasPrefix("Tf2") {
            return Group.gpu
        }

        // 散热片 / 热管(小写 h)
        if key.hasPrefix("Th") { return Group.heatsink }

        // 芯片复合体热阵列 / 掌托
        if key.hasPrefix("Ts0") { return Group.soc }
        if key == "Ts1P" || key == "TsOP" { return Group.palm }

        // 主 / 副电源管理芯片的 die
        if key.hasPrefix("TPD") || isPMUDie(key, prefix: "TP") { return Group.pmu }
        if key.hasPrefix("TRD") || isPMUDie(key, prefix: "TR") { return Group.pmu2 }

        // 主 / 副电源管理芯片的板载 NTC
        if isPMUNTC(key, prefix: "TP") { return Group.pmuNTC }
        if isPMUNTC(key, prefix: "TR") { return Group.pmu2NTC }

        // 内存 / 机身表面 / 辅助探头(TaMP 有专名, 不并入)
        if key.hasPrefix("TVM") { return Group.memory }
        if key.hasPrefix("TVS") { return Group.skin }
        if key.hasPrefix("Ta"), key != "TaMP" { return Group.aux }

        return key
    }

    /// 主/副 PMU 的 die 测点: `TP1b`、`TP7l`、`TR1b`…
    private static func isPMUDie(_ key: String, prefix: String) -> Bool {
        guard key.count == 4, key.hasPrefix(prefix) else { return false }
        let chars = Array(key)
        return chars[2].isNumber && (chars[3] == "b" || chars[3] == "l")
    }

    /// 主/副 PMU 的 NTC 热敏电阻: `TP1d`、`TR3d`…
    private static func isPMUNTC(_ key: String, prefix: String) -> Bool {
        guard key.count == 4, key.hasPrefix(prefix) else { return false }
        let chars = Array(key)
        return chars[2].isNumber && chars[3] == "d"
    }

    // MARK: - 角色与名称

    /// 按 key 判断传感器归属。
    ///
    /// 注意 SMC 的 key 区分大小写: `Tg0B` 是 GPU 温度, `TG0B` 是电池电量计温度。
    static func role(for key: String) -> ThermalRole {
        let key = mergedKey(for: key)

        switch key {
        case Group.cpu, Group.eCore: return .cpu
        case Group.gpu: return .gpu
        case Group.battery, Group.gauge: return .battery
        case Group.storage: return .storage
        default: break
        }

        // 处理器封装温度的几个聚合 key
        if ["TCMb", "TCMz", "TVD0", "TSCD"].contains(key) { return .cpu }
        if key.hasPrefix("Tp") || key.hasPrefix("Te") || key.hasPrefix("Tf0") || key.hasPrefix("Tf4") {
            return .cpu
        }
        if key.hasPrefix("Tg") || key.hasPrefix("Tf1") || key.hasPrefix("Tf2") {
            return .gpu
        }
        if key.hasPrefix("TB") || key.hasPrefix("TG") { return .battery }
        if key.hasPrefix("TH0") || key.hasPrefix("TN0") { return .storage }
        return .other
    }

    /// 把 SMC key / 分组 id 翻译成人类可读的名称(跟随界面语言)。
    ///
    /// 设置窗口和仪表板都只显示这个名称; 原始 key 只用于内部标识和搜索。
    static func name(for key: String) -> String {
        let key = mergedKey(for: key)

        switch key {
        case Group.cpu: return L.t("sensor.cpuCore")
        case Group.eCore: return L.t("sensor.eCoreName")
        case Group.gpu: return L.t("sensor.gpuCluster")
        case Group.heatsink: return L.t("sensor.heapName")
        case Group.soc: return L.t("sensor.socComplexName")
        case Group.palm: return L.t("sensor.palm")
        case Group.battery: return L.t("sensor.battery")
        case Group.gauge: return L.t("sensor.gauge")
        case Group.storage: return L.t("sensor.nand")
        case Group.pmu: return L.t("sensor.pmuName")
        case Group.pmu2: return L.t("sensor.pmu2Name")
        case Group.pmuNTC: return L.t("sensor.pmuNTC")
        case Group.pmu2NTC: return L.t("sensor.pmu2NTC")
        case Group.memory: return L.t("sensor.memory")
        case Group.skin: return L.t("sensor.skin")
        case Group.aux: return L.t("sensor.aux")
        default: break
        }

        if let nameKey = knownNameKeys[key] { return L.t(nameKey) }

        // 未识别的 key: 按角色回退到通用名称
        switch role(for: key) {
        case .cpu: return L.t("sensor.cpuSensor")
        case .gpu: return L.t("sensor.gpuSensor")
        case .battery: return L.t("sensor.battery")
        case .storage: return L.t("sensor.nand")
        case .other: return L.t("sensor.other")
        }
    }
}
