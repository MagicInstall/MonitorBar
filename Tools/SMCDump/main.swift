//
//  SMCDump.swift
//  MonitorBar
//
//  开发期用的命令行工具: 打印当前机器上 SMC 的传感器情况。
//  它不属于 App target(放在 Tools/ 目录外), 需要手动编译:
//
//      clang -c MonitorBar/Core/SMC/SMCCore.c -o /tmp/smc.o
//      swiftc -import-objc-header MonitorBar/BridgingHeader.h \
//             MonitorBar/Core/SMC/SMC.swift Tools/SMCDump.swift /tmp/smc.o -o /tmp/smcdump
//      /tmp/smcdump
//

import Foundation

let smc = SMCConnection.shared
guard smc.open() else {
    print("无法打开 AppleSMC")
    exit(1)
}

let keys = smc.allKeys()
print("SMC key 总数: \(keys.count)")

func category(_ key: String) -> String {
    switch key.first {
    case "T": return "温度"
    case "F": return "风扇"
    case "P": return "功耗"
    case "V": return "电压"
    case "I": return "电流"
    case "B": return "电池"
    default: return "其它"
    }
}

var groups: [String: [(String, String, String, Double)]] = [:]
for key in keys {
    guard let value = smc.read(key), let number = value.doubleValue, number.isFinite else { continue }
    let unit: String
    switch key.first {
    case "T": unit = "°C"
    case "F": unit = "rpm"
    case "P": unit = "W"
    case "V": unit = "V"
    case "I": unit = "A"
    default: unit = ""
    }
    groups[category(key), default: []].append((key, value.dataType, unit, number))
}

for group in ["温度", "风扇", "功耗", "电压", "电流", "电池"] {
    guard let items = groups[group], !items.isEmpty else { continue }
    print("\n== \(group) (\(items.count)) ==")
    for item in items.sorted(by: { $0.0 < $1.0 }) {
        print(String(format: "  %@  %-4@  %10.3f %@", item.0, item.1, item.3, item.2))
    }
}

smc.close()
