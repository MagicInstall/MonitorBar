//
//  main.swift
//  MonitorBar Tools
//
//  开发期用的命令行工具: 打印一次完整的传感器采样结果,
//  用来验证 CPU / 内存 / 网络 / 磁盘 / 温度 / 风扇 的采集是否正常。
//
//  编译方式(在仓库根目录):
//      clang -c MonitorBar/Core/SMC/SMCCore.c -o /tmp/smc.o
//      swiftc -import-objc-header MonitorBar/BridgingHeader.h \
//          MonitorBar/Core/Models.swift \
//          MonitorBar/Core/Formatting.swift \
//          MonitorBar/Core/SMC/SMC.swift \
//          MonitorBar/Core/Monitors.swift \
//          MonitorBar/Core/TemperatureMonitor.swift \
//          Tools/MonitorDump/main.swift /tmp/smc.o -o /tmp/monitordump
//

import Foundation
import Darwin

_ = SMCConnection.shared.open()

let cpu = CPUMonitor()
let memory = MemoryMonitor()
let network = NetworkMonitor()
let disk = DiskMonitor()
let fan = FanMonitor()
let temperature = TemperatureMonitor()
let power = PowerMonitor()

print("== CPU ==")
_ = cpu.sample()
usleep(700_000)
let cpuSample = cpu.sample()
print("总占用: \(Format.percent(cpuSample.total))  用户: \(Format.percent(cpuSample.user))  系统: \(Format.percent(cpuSample.system))")
print("负载: \(Format.load(cpuSample.loadAverages))")
for core in cpuSample.cores {
    print(String(format: "  %@%-2d  %5.1f%%", core.kind.shortName, core.indexInKind, core.usage * 100))
}

print("\n== 内存 ==")
let memorySample = memory.sample()
print("总量: \(Format.byteString(Double(memorySample.total)))  已用: \(Format.byteString(Double(memorySample.used))) (\(Format.percent(memorySample.usedFraction)))")
print("应用: \(Format.byteString(Double(memorySample.app)))  联动: \(Format.byteString(Double(memorySample.wired)))  压缩: \(Format.byteString(Double(memorySample.compressed)))")
print("缓存: \(Format.byteString(Double(memorySample.cached)))  交换: \(Format.byteString(Double(memorySample.swapUsed))) / \(Format.byteString(Double(memorySample.swapTotal)))  压力: \(memorySample.pressureText)")

print("\n== 网络 ==")
_ = network.sample()
sleep(1)
let networkSample = network.sample()
print("↑ \(Format.bytesPerSecond(networkSample.uploadBytesPerSecond))  ↓ \(Format.bytesPerSecond(networkSample.downloadBytesPerSecond))  网卡: \(networkSample.activeInterface)")
print("累计 ↑ \(Format.byteString(Double(networkSample.totalUploaded)))  ↓ \(Format.byteString(Double(networkSample.totalDownloaded)))")

print("\n== 磁盘 ==")
_ = disk.sample()
sleep(1)
let diskSample = disk.sample()
print("读 \(Format.bytesPerSecond(diskSample.readBytesPerSecond))  写 \(Format.bytesPerSecond(diskSample.writeBytesPerSecond))")
print("可用 \(Format.byteString(Double(diskSample.freeBytes))) / \(Format.byteString(Double(diskSample.totalBytes)))")

print("\n== 风扇 ==")
for item in fan.sample() {
    print("\(item.name): \(Format.rpm(item.rpm))  (\(Int(item.minRPM))–\(Int(item.maxRPM)) rpm)")
}

print("\n== 温度 ==")
let readings = temperature.sample()
print("共 \(readings.count) 个可用温度传感器")
for role in [ThermalRole.cpu, .gpu, .battery] {
    let values = readings.filter { $0.role == role }
    if let maximum = values.map(\.celsius).max() {
        print("\(role.rawValue): 最高 \(Format.temperature(maximum))  (\(values.count) 个)")
    }
}
for reading in readings.filter({ $0.role == .other }).prefix(8) {
    print("  其它: \(reading.name) \(Format.temperature(reading.celsius))")
}

print("\n== 功耗 ==")
let powerSample = power.sample()
print("整机: \(powerSample.systemWatts.map(Format.watts) ?? "不可用")")
