//
//  ProcessMonitor.swift
//  MonitorBar
//
//  按进程统计 CPU 与内存占用, 供仪表板的「CPU 进程 / 内存进程」卡片使用。
//
//  CPU 占用用两次采样之间的进程 CPU 时间差除以墙钟时间差得到, 与活动监视器
//  一样以单核为 100%; 内存用 phys_footprint, 更接近活动监视器的「内存」列。
//

import Foundation
import AppKit
import Darwin

final class ProcessMonitor {

    /// 上一次采样时每个进程的累计 CPU 时间(单位与 mach_absolute_time 相同)。
    private var previousCPUTime: [pid_t: UInt64] = [:]

    /// 上一次采样的时刻, 用来把 CPU 时间差换算成占用率。
    private var lastSampleTime: UInt64 = 0

    private let physicalMemory = ProcessInfo.processInfo.physicalMemory

    /// 一次采样: 返回按 CPU / 内存排序后的进程摘要。
    ///
    /// 同名进程会合并(例如多个 Safari Web 内容进程), 避免同一张卡片里
    /// 连续几行都是同一个名字; `processCount` 记录合并了多少个进程。
    func sample(topCount: Int = 5) -> (cpu: [ProcessUsage], memory: [ProcessUsage]) {
        let now = mach_absolute_time()
        let elapsed = lastSampleTime == 0 ? 0 : now - lastSampleTime
        lastSampleTime = now

        let ownPID = getpid()
        var accumulated: [String: Accumulator] = [:]
        var currentCPUTime: [pid_t: UInt64] = [:]

        for pid in allPIDs() {
            // PID 0 与自己的采样开销没有展示价值。
            guard pid > 0, pid != ownPID else { continue }
            guard let usage = rusage(for: pid) else { continue }

            let cpuTicks = usage.ri_user_time &+ usage.ri_system_time
            let delta: UInt64
            if let previous = previousCPUTime[pid], cpuTicks >= previous {
                delta = cpuTicks - previous
            } else {
                // 新进程或 PID 被复用: 第一次不把它的历史 CPU 时间算进当前瞬间。
                delta = 0
            }
            currentCPUTime[pid] = cpuTicks

            let cpuFraction = elapsed > 0 ? Double(delta) / Double(elapsed) : 0
            let name = displayName(for: pid)
            var entry = accumulated[name] ?? Accumulator()
            entry.cpuFraction += cpuFraction
            entry.memoryBytes += usage.ri_phys_footprint
            entry.count += 1
            accumulated[name] = entry
        }

        previousCPUTime = currentCPUTime

        let totalMemory = Double(physicalMemory)
        let processes = accumulated.map { name, entry in
            ProcessUsage(name: name,
                         cpuFraction: entry.cpuFraction,
                         memoryBytes: entry.memoryBytes,
                         memoryFraction: totalMemory > 0 ? Double(entry.memoryBytes) / totalMemory : 0,
                         processCount: entry.count)
        }

        let cpu = processes
            .filter { $0.cpuFraction > 0.0001 }
            .sorted { $0.cpuFraction > $1.cpuFraction }
            .prefix(max(0, topCount))
        let memory = processes
            .filter { $0.memoryBytes > 0 }
            .sorted { $0.memoryBytes > $1.memoryBytes }
            .prefix(max(0, topCount))

        return (Array(cpu), Array(memory))
    }

    // MARK: - 系统调用

    private struct Accumulator {
        var cpuFraction: Double = 0
        var memoryBytes: UInt64 = 0
        var count: Int = 0
    }

    private func allPIDs() -> [pid_t] {
        // 先问数量, 再多留一点余量给两次调用之间新启动的进程。
        let estimate = proc_listallpids(nil, 0)
        guard estimate > 0 else { return [] }

        var pids = [pid_t](repeating: 0, count: Int(estimate) + 64)
        let count = pids.withUnsafeMutableBytes { buffer in
            proc_listallpids(buffer.baseAddress, Int32(buffer.count))
        }
        guard count > 0 else { return [] }
        return Array(pids.prefix(Int(count)))
    }

    private func rusage(for pid: pid_t) -> rusage_info_v2? {
        var info = rusage_info_v2()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { rebound in
                proc_pid_rusage(pid, RUSAGE_INFO_V2, rebound)
            }
        }
        return result == 0 ? info : nil
    }

    /// 优先用 App 的本地化名称; 没有 App 包装的可执行文件退回路径末段。
    private func displayName(for pid: pid_t) -> String {
        if let app = NSRunningApplication(processIdentifier: pid),
           let name = app.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
            return name
        }

        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        if proc_pidpath(pid, &path, UInt32(MAXPATHLEN)) > 0 {
            let name = URL(fileURLWithPath: String(cString: path)).lastPathComponent
            if !name.isEmpty { return name }
        }

        var comm = [CChar](repeating: 0, count: 256)
        if proc_name(pid, &comm, UInt32(comm.count)) > 0 {
            let name = String(cString: comm)
            if !name.isEmpty { return name }
        }

        return "PID \(pid)"
    }
}
