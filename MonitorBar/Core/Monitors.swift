//
//  Monitors.swift
//  MonitorBar
//
//  各类硬件信息的采集器。全部为纯 Swift + Darwin/IOKit 实现,
//  不再依赖 Intel 时代的 SMC key(例如 TCAD / TC0P / TF0Ac)。
//

import Foundation
import Darwin
import IOKit

// MARK: - CPU

/// 通过 host_processor_info 采集每个核心的 tick 数, 计算总占用率与单核占用率。
final class CPUMonitor {

    private struct Ticks {
        var user: UInt32
        var system: UInt32
        var nice: UInt32
        var idle: UInt32
    }

    private var previous: [Ticks] = []
    private let topology: [CoreKind]

    init() {
        topology = CPUMonitor.coreTopology()
    }

    func sample() -> CPUSample {
        var cpuCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0

        let result = host_processor_info(mach_host_self(),
                                         PROCESSOR_CPU_LOAD_INFO,
                                         &cpuCount,
                                         &info,
                                         &infoCount)

        guard result == KERN_SUCCESS, let info, cpuCount > 0 else {
            return CPUSample()
        }

        defer {
            vm_deallocate(mach_task_self_,
                          vm_address_t(bitPattern: info),
                          vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride))
        }

        let stateMax = Int(CPU_STATE_MAX)
        var current: [Ticks] = []
        current.reserveCapacity(Int(cpuCount))

        for index in 0..<Int(cpuCount) {
            let base = stateMax * index
            current.append(Ticks(user: UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]),
                                 system: UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]),
                                 nice: UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]),
                                 idle: UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)])))
        }

        var sample = CPUSample()
        var totalUser: Double = 0
        var totalSystem: Double = 0
        var totalNice: Double = 0
        var totalIdle: Double = 0

        let cores = current.enumerated().map { index, ticks -> CPUCore in
            let kind: CoreKind
            if index < topology.count { kind = topology[index] } else { kind = .performance }

            var user = 0.0, system = 0.0, nice = 0.0, idle = 0.0
            if index < previous.count {
                let old = previous[index]
                user = Double(ticks.user &- old.user)
                system = Double(ticks.system &- old.system)
                nice = Double(ticks.nice &- old.nice)
                idle = Double(ticks.idle &- old.idle)
            }

            let total = user + system + nice + idle
            let usage = total > 0 ? min(1, max(0, (user + system + nice) / total)) : 0

            totalUser += user
            totalSystem += system
            totalNice += nice
            totalIdle += idle

            return CPUCore(id: index,
                           kind: kind,
                           indexInKind: 0,
                           usage: usage)
        }

        // 计算同类型核心中的序号(P1/P2/E1/E2 ...)
        var counters: [CoreKind: Int] = [:]
        sample.cores = cores.map { core in
            var core = core
            let next = (counters[core.kind] ?? 0) + 1
            counters[core.kind] = next
            core.indexInKind = next
            return core
        }

        let grandTotal = totalUser + totalSystem + totalNice + totalIdle
        if grandTotal > 0 {
            sample.user = totalUser / grandTotal
            sample.system = totalSystem / grandTotal
            sample.nice = totalNice / grandTotal
            sample.idle = totalIdle / grandTotal
            sample.total = (totalUser + totalSystem + totalNice) / grandTotal
        }

        previous = current

        var loads = [Double](repeating: 0, count: 3)
        if getloadavg(&loads, 3) > 0 {
            sample.loadAverages = loads
        }

        return sample
    }

    /// 读取 P/E 核拓扑。
    ///
    /// 优先读 IORegistry 里 AppleARMPE 下 cpuN 节点的 `cluster-type`,
    /// 这是唯一可靠的“逻辑 CPU 序号 → 簇类型”映射(不同代 SoC 的枚举顺序不同,
    /// 不能假设前 N 个一定是能效核)。
    /// 读不到时退回按 hw.perflevel 推断: 能效核在前、性能核在后。
    static func coreTopology() -> [CoreKind] {
        var logicalCPU: Int32 = 0
        var size = MemoryLayout<Int32>.size
        sysctlbyname("hw.logicalcpu", &logicalCPU, &size, nil, 0)
        let total = max(1, Int(logicalCPU))

        if let clusters = clusterTypes() {
            if clusters.count < total {
                return clusters + Array(repeating: .performance, count: total - clusters.count)
            }
            return Array(clusters.prefix(total))
        }

        var levels: Int32 = 0
        size = MemoryLayout<Int32>.size
        guard sysctlbyname("hw.nperflevels", &levels, &size, nil, 0) == 0, levels >= 2 else {
            return Array(repeating: .performance, count: total)
        }

        func count(forLevel level: Int) -> Int {
            var value: Int32 = 0
            var s = MemoryLayout<Int32>.size
            let name = "hw.perflevel\(level).logicalcpu"
            guard sysctlbyname(name, &value, &s, nil, 0) == 0 else { return 0 }
            return Int(value)
        }

        let performanceCount = count(forLevel: 0)
        let efficiencyCount = count(forLevel: 1)

        var kinds: [CoreKind] = []
        kinds += Array(repeating: .efficiency, count: efficiencyCount)
        kinds += Array(repeating: .performance, count: performanceCount)

        if kinds.count < total {
            kinds += Array(repeating: .performance, count: total - kinds.count)
        } else if kinds.count > total {
            kinds = Array(kinds.prefix(total))
        }
        return kinds
    }

    /// 通过 IORegistry 读取每个逻辑 CPU 的簇类型。
    ///
    /// AppleARMPE 的子节点 cpu0…cpuN 带有一个 `cluster-type` 属性, 值通常是
    /// "E"(能效)、"P"(性能), M5 之后还可能出现 "M"/"S"。
    private static func clusterTypes() -> [CoreKind]? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault,
                                           IOServiceMatching("AppleARMPE"),
                                           &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var found: [(index: Int, type: String)] = []
        var service = IOIteratorNext(iterator)

        while service != 0 {
            defer { IOObjectRelease(service) }

            var childIterator: io_iterator_t = 0
            guard IORegistryEntryGetChildIterator(service, kIOServicePlane, &childIterator) == KERN_SUCCESS else {
                service = IOIteratorNext(iterator)
                continue
            }

            var child = IOIteratorNext(childIterator)
            while child != 0 {
                defer { IOObjectRelease(child) }

                var nameBuffer = [CChar](repeating: 0, count: 128)
                if IORegistryEntryGetName(child, &nameBuffer) == KERN_SUCCESS {
                    let name = String(cString: nameBuffer)
                    if name.hasPrefix("cpu"), let index = Int(name.dropFirst(3)) {
                        var properties: Unmanaged<CFMutableDictionary>?
                        if IORegistryEntryCreateCFProperties(child, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                           let dictionary = properties?.takeRetainedValue() as? [String: Any] {
                            var type: String?
                            if let data = dictionary["cluster-type"] as? Data {
                                type = String(data: data, encoding: .utf8)
                            } else if let string = dictionary["cluster-type"] as? String {
                                type = string
                            }
                            if let type {
                                found.append((index, type.trimmingCharacters(in: .whitespaces)))
                            }
                        }
                    }
                }

                child = IOIteratorNext(childIterator)
            }
            IOObjectRelease(childIterator)
            service = IOIteratorNext(iterator)
        }

        guard !found.isEmpty else { return nil }

        return found.sorted { $0.index < $1.index }.map { item in
            item.type.uppercased().hasPrefix("E") ? .efficiency : .performance
        }
    }
}

// MARK: - 内存

final class MemoryMonitor {

    private let totalMemory = ProcessInfo.processInfo.physicalMemory

    func sample() -> MemorySample {
        var sample = MemorySample()
        sample.total = totalMemory

        var stats = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)

        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }

        guard result == KERN_SUCCESS else { return sample }

        var pageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &pageSize)
        let page = UInt64(pageSize)

        let app = UInt64(stats.internal_page_count &- min(stats.internal_page_count, stats.purgeable_count))
        let wired = UInt64(stats.wire_count)
        let compressed = UInt64(stats.compressor_page_count)
        let cached = UInt64(stats.external_page_count) + UInt64(stats.purgeable_count)
        let free = UInt64(stats.free_count)

        sample.app = app * page
        sample.wired = wired * page
        sample.compressed = compressed * page
        sample.cached = cached * page
        sample.free = free * page
        sample.used = sample.app + sample.wired + sample.compressed

        if let swap = MemoryMonitor.swapUsage() {
            sample.swapUsed = swap.used
            sample.swapTotal = swap.total
        }

        sample.pressureLevel = MemoryMonitor.pressureLevel()
        return sample
    }

    static func swapUsage() -> (used: UInt64, total: UInt64)? {
        var usage = xsw_usage()
        var size = MemoryLayout<xsw_usage>.stride
        var mib: [Int32] = [CTL_VM, VM_SWAPUSAGE]
        guard sysctl(&mib, 2, &usage, &size, nil, 0) == 0 else { return nil }
        return (usage.xsu_used, usage.xsu_total)
    }

    /// 内存压力等级: 1 正常, 2 警告, 4 紧急。
    static func pressureLevel() -> Int {
        var level: Int32 = 1
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else {
            return 1
        }
        switch level {
        case 2, 4: return Int(level)
        default: return 1
        }
    }
}

// MARK: - 网络

/// 读取各网卡的收发字节数, 计算实时速率。
final class NetworkMonitor {

    private var lastIn: UInt64 = 0
    private var lastOut: UInt64 = 0
    private var lastDate: Date?

    func sample() -> NetworkSample {
        let totals = NetworkMonitor.interfaceTotals()

        var sample = NetworkSample()
        sample.totalDownloaded = totals.in
        sample.totalUploaded = totals.out
        sample.activeInterface = totals.name

        let now = Date()
        if let lastDate {
            let interval = max(0.001, now.timeIntervalSince(lastDate))
            if totals.in >= lastIn {
                sample.downloadBytesPerSecond = Double(totals.in - lastIn) / interval
            }
            if totals.out >= lastOut {
                sample.uploadBytesPerSecond = Double(totals.out - lastOut) / interval
            }
        }
        lastIn = totals.in
        lastOut = totals.out
        lastDate = now

        return sample
    }

    /// 使用 NET_RT_IFLIST2 取 64 位计数器, 避免 if_data 的 32 位回绕。
    static func interfaceTotals() -> (in: UInt64, out: UInt64, name: String) {
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var length = 0
        guard sysctl(&mib, u_int(mib.count), nil, &length, nil, 0) == 0, length > 0 else {
            return (0, 0, "")
        }

        var buffer = [UInt8](repeating: 0, count: length)
        guard sysctl(&mib, u_int(mib.count), &buffer, &length, nil, 0) == 0 else {
            return (0, 0, "")
        }

        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0
        var primaryName = ""

        buffer.withUnsafeBytes { raw in
            var offset = 0
            while offset + MemoryLayout<if_msghdr2>.size <= length {
                let header = raw.loadUnaligned(fromByteOffset: offset, as: if_msghdr2.self)
                let messageLength = Int(header.ifm_msglen)
                guard messageLength > 0 else { break }

                if Int32(header.ifm_type) == RTM_IFINFO2 {
                    let nameOffset = offset + MemoryLayout<if_msghdr2>.size
                    if nameOffset + MemoryLayout<sockaddr_dl>.size <= length {
                        let sdl = raw.loadUnaligned(fromByteOffset: nameOffset, as: sockaddr_dl.self)
                        if Int32(sdl.sdl_family) == AF_LINK, sdl.sdl_nlen > 0 {
                            let nameBytes = UnsafeRawBufferPointer(start: raw.baseAddress!.advanced(by: nameOffset + 8),
                                                                   count: Int(sdl.sdl_nlen))
                            let name = String(decoding: nameBytes, as: UTF8.self)

                            let isLoopback = (Int32(header.ifm_flags) & IFF_LOOPBACK) != 0
                            let isUp = (Int32(header.ifm_flags) & IFF_UP) != 0

                            if !isLoopback && isUp && name.hasPrefix("en") {
                                totalIn += header.ifm_data.ifi_ibytes
                                totalOut += header.ifm_data.ifi_obytes
                                if name == "en0" {
                                    primaryName = "en0"
                                } else if primaryName.isEmpty {
                                    primaryName = name
                                }
                            }
                        }
                    }
                }

                offset += messageLength
                if offset <= 0 { break }
            }
        }

        return (totalIn, totalOut, primaryName)
    }
}

// MARK: - 磁盘

/// 通过 IOBlockStorageDriver 的统计信息计算磁盘读写速率。
final class DiskMonitor {

    private var lastRead: UInt64 = 0
    private var lastWrite: UInt64 = 0
    private var lastDate: Date?

    func sample() -> DiskSample {
        var sample = DiskSample()

        let counters = DiskMonitor.ioCounters()
        sample.freeBytes = DiskMonitor.freeSpace()
        sample.totalBytes = DiskMonitor.totalSpace()

        let now = Date()
        if let lastDate {
            let interval = max(0.001, now.timeIntervalSince(lastDate))
            if counters.read >= lastRead {
                sample.readBytesPerSecond = Double(counters.read - lastRead) / interval
            }
            if counters.write >= lastWrite {
                sample.writeBytesPerSecond = Double(counters.write - lastWrite) / interval
            }
        }
        lastRead = counters.read
        lastWrite = counters.write
        lastDate = now

        return sample
    }

    static func ioCounters() -> (read: UInt64, write: UInt64) {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault,
                                           IOServiceMatching("IOBlockStorageDriver"),
                                           &iterator) == KERN_SUCCESS else {
            return (0, 0)
        }
        defer { IOObjectRelease(iterator) }

        var totalRead: UInt64 = 0
        var totalWrite: UInt64 = 0

        while case let drive = IOIteratorNext(iterator), drive != 0 {
            defer { IOObjectRelease(drive) }

            var properties: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(drive, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let dictionary = properties?.takeRetainedValue() as? [String: Any],
                  let statistics = dictionary["Statistics"] as? [String: Any] else {
                continue
            }

            if let bytesRead = (statistics["Bytes (Read)"] as? NSNumber)?.uint64Value {
                totalRead += bytesRead
            }
            if let bytesWritten = (statistics["Bytes (Write)"] as? NSNumber)?.uint64Value {
                totalWrite += bytesWritten
            }
        }

        return (totalRead, totalWrite)
    }

    /// 可用空间。
    ///
    /// 用 `volumeAvailableCapacityForImportantUsage`: 它包含 APFS 可清除空间(快照、缓存等),
    /// 和访达「显示简介」、系统设置里的「可用」一致;
    /// `systemFreeSize` 只是原始空闲块, 会比系统显示的可用容量小一大截。
    static func freeSpace() -> UInt64 {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let capacity = values.volumeAvailableCapacityForImportantUsage,
           capacity > 0 {
            return UInt64(capacity)
        }

        let attributes = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
        return (attributes?[.systemFreeSize] as? NSNumber)?.uint64Value ?? 0
    }

    static func totalSpace() -> UInt64 {
        let attributes = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory())
        return (attributes?[.systemSize] as? NSNumber)?.uint64Value ?? 0
    }
}

// MARK: - 风扇

final class FanMonitor {

    private let smc = SMCConnection.shared

    func sample() -> [FanSample] {
        guard let countValue = smc.read("FNum")?.intValue, countValue > 0 else {
            return []
        }

        var fans: [FanSample] = []
        for index in 0..<min(countValue, 8) {
            let prefix = "F\(index)"
            guard let rpm = smc.read(prefix + "Ac")?.doubleValue else { continue }

            let minimum = smc.read(prefix + "Mn")?.doubleValue ?? 0
            let maximum = smc.read(prefix + "Mx")?.doubleValue ?? 0

            fans.append(FanSample(id: prefix,
                                  name: countValue == 1 ? L.t("fan.single") : L.f("fan.indexedFormat", index + 1),
                                  rpm: rpm,
                                  minRPM: minimum,
                                  maxRPM: maximum))
        }
        return fans
    }
}

// MARK: - 功耗

final class PowerMonitor {

    private let smc = SMCConnection.shared

    func sample() -> PowerSample {
        var sample = PowerSample()
        sample.systemWatts = smc.read("PSTR")?.doubleValue

        for key in ["PDTR", "PPBR"] where smc.hasKey(key) {
            if let value = smc.read(key)?.doubleValue, value.isFinite, value > 0 {
                sample.otherReadings.append((key: key, watts: value))
            }
        }
        return sample
    }
}
