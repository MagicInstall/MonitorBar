//
//  SMC.swift
//  MonitorBar
//
//  对 C 层(SMCCore.c)的 Swift 封装。
//  - 单例连接, 避免重复打开 AppleSMC;
//  - 全部调用串行化, 保证线程安全;
//  - 缓存 key 列表, 避免每次刷新都枚举 1500+ 个 key。
//

import Foundation
import IOKit

/// 一次 SMC 读数的原始数据与解码值。
struct SMCValue {
    let key: String
    let dataType: String
    let dataSize: Int
    let bytes: [UInt8]

    /// 解码为 Double, 无法解码时返回 nil。
    var doubleValue: Double? {
        SMCDataDecoder.decode(type: dataType, size: dataSize, bytes: bytes)
    }

    /// 解码为整数(用于风扇数量、key 数量等)。
    var intValue: Int? {
        guard let value = doubleValue, value.isFinite else { return nil }
        return Int(value)
    }

    /// 是否为字符串类型(ch8*)。
    var stringValue: String? {
        guard dataType == "ch8*" else { return nil }
        let end = bytes.firstIndex(of: 0) ?? bytes.count
        return String(bytes: bytes[0..<end], encoding: .utf8)
    }

    var debugDescription: String {
        "(\(key), \(dataType), \(dataSize)B)"
    }
}

// MARK: - 类型解码

enum SMCDataDecoder {

    /// 把 SMC 的 4 字符类型解码成 Double。
    ///
    /// Apple Silicon 上温度/风扇等大部分 key 使用 `flt `(4 字节小端 float),
    /// 少量使用 `sp78`/`fpe2` 等定点数; 整数类型一律为大端。
    static func decode(type: String, size: Int, bytes: [UInt8]) -> Double? {
        guard size > 0, bytes.count >= size else { return nil }

        switch type {
        case "flt ":
            guard size == 4 else { return nil }
            return Double(bytes.withUnsafeBytes { $0.loadUnaligned(as: Float32.self) })

        case "ui8 ":
            return Double(bytes[0])
        case "si8 ":
            return Double(Int8(bitPattern: bytes[0]))

        case "ui16":
            guard size == 2 else { return nil }
            return Double(UInt16(bytes[0]) << 8 | UInt16(bytes[1]))
        case "si16":
            guard size == 2 else { return nil }
            return Double(Int16(bitPattern: UInt16(bytes[0]) << 8 | UInt16(bytes[1])))

        case "ui32":
            guard size == 4 else { return nil }
            return Double(beUInt32(bytes))
        case "si32":
            guard size == 4 else { return nil }
            return Double(Int32(bitPattern: beUInt32(bytes)))

        case "ui64":
            guard size == 8 else { return nil }
            var value: UInt64 = 0
            for i in 0..<8 { value = value << 8 | UInt64(bytes[i]) }
            return Double(value)

        case "sp78":
            guard size == 2 else { return nil }
            return Double(Int16(bitPattern: beUInt16(bytes))) / 256.0
        case "sp87":
            guard size == 2 else { return nil }
            return Double(Int16(bitPattern: beUInt16(bytes))) / 128.0
        case "sp5a":
            guard size == 2 else { return nil }
            return Double(Int16(bitPattern: beUInt16(bytes))) / 1024.0
        case "fpe2":
            guard size == 2 else { return nil }
            return Double(beUInt16(bytes)) / 4.0
        case "fp88":
            guard size == 2 else { return nil }
            return Double(beUInt16(bytes)) / 256.0
        case "fp1f":
            guard size == 2 else { return nil }
            return Double(beUInt16(bytes)) / 32768.0
        case "fp4c":
            guard size == 2 else { return nil }
            return Double(beUInt16(bytes)) / 4096.0

        case "flag":
            return bytes[0] != 0 ? 1 : 0

        case "ioft":
            // Apple SMC 的 48.16 无符号定点数(不是 IEEE754 double!):
            // 高 48 位整数、低 16 位小数, 小端。常见于电池 gas gauge 温度
            // (TG0B/TG0C/TG0H/TR0Z 等)。
            guard size == 8 else { return nil }
            let raw = bytes.withUnsafeBytes { $0.loadUnaligned(as: UInt64.self) }
            return Double(raw) / 65536.0

        default:
            // 未知类型: 退化为按长度读取大端无符号整数。
            switch size {
            case 2: return Double(beUInt16(bytes))
            case 4: return Double(beUInt32(bytes))
            default: return nil
            }
        }
    }

    private static func beUInt16(_ bytes: [UInt8]) -> UInt16 {
        UInt16(bytes[0]) << 8 | UInt16(bytes[1])
    }

    private static func beUInt32(_ bytes: [UInt8]) -> UInt32 {
        UInt32(bytes[0]) << 24 | UInt32(bytes[1]) << 16 | UInt32(bytes[2]) << 8 | UInt32(bytes[3])
    }
}

// MARK: - 连接

final class SMCConnection {

    static let shared = SMCConnection()

    private var connection: io_connect_t = 0
    private var opened = false
    private let lock = NSRecursiveLock()

    private var cachedKeys: [String]?
    private var cachedKeySet: Set<String> = []

    private init() {}

    var isOpen: Bool {
        lock.lock(); defer { lock.unlock() }
        return opened
    }

    /// 建立连接, 已连接时直接返回 true。
    @discardableResult
    func open() -> Bool {
        lock.lock(); defer { lock.unlock() }
        if opened { return true }

        var conn: io_connect_t = 0
        let result = mb_smc_open(&conn)
        guard result == kIOReturnSuccess else {
            NSLog("[SMC] 打开 AppleSMC 失败: 0x%x", result)
            return false
        }
        connection = conn
        opened = true
        return true
    }

    /// 断开连接。
    func close() {
        lock.lock(); defer { lock.unlock() }
        guard opened else { return }
        _ = mb_smc_close(connection)
        connection = 0
        opened = false
        cachedKeys = nil
        cachedKeySet = []
    }

    /// 读取指定 key。
    func read(_ key: String) -> SMCValue? {
        guard key.utf8.count == 4 else { return nil }

        lock.lock(); defer { lock.unlock() }
        guard opened else { return nil }

        var raw = mb_smc_value_t()
        let result = key.withCString { mb_smc_read(connection, $0, &raw) }
        guard result == kIOReturnSuccess else { return nil }

        return SMCValue(
            key: key,
            dataType: withUnsafePointer(to: &raw.dataType) {
                $0.withMemoryRebound(to: CChar.self, capacity: 5) { String(cString: $0) }
            },
            dataSize: Int(raw.dataSize),
            bytes: withUnsafeBytes(of: raw.bytes) { Array($0.prefix(Int(raw.dataSize))) }
        )
    }

    /// 枚举全部 key(结果缓存)。
    func allKeys() -> [String] {
        lock.lock()
        if let cached = cachedKeys {
            lock.unlock()
            return cached
        }
        lock.unlock()

        guard open() else { return [] }

        lock.lock(); defer { lock.unlock() }
        guard opened else { return [] }

        var count: UInt32 = 0
        guard mb_smc_key_count(connection, &count) == kIOReturnSuccess, count > 0 else {
            return []
        }

        var keys: [String] = []
        keys.reserveCapacity(Int(count))
        var buffer = [CChar](repeating: 0, count: 5)

        for index in 0..<count {
            let result = buffer.withUnsafeMutableBufferPointer { pointer -> kern_return_t in
                mb_smc_key_at_index(connection, index, pointer.baseAddress)
            }
            if result == kIOReturnSuccess {
                keys.append(String(cString: buffer))
            }
        }

        cachedKeys = keys
        cachedKeySet = Set(keys)
        return keys
    }

    /// 按首字符过滤 key, 例如 "T" 返回全部温度 key。
    func keys(startingWith prefix: Character) -> [String] {
        let all = allKeys()
        return all.filter { $0.first == prefix }
    }

    /// 是否存在某个 key。
    func hasKey(_ key: String) -> Bool {
        _ = allKeys()
        lock.lock(); defer { lock.unlock() }
        return cachedKeySet.contains(key)
    }

    /// 按前缀过滤并保持 key 顺序稳定。
    func keys(withPrefix prefix: String) -> [String] {
        allKeys().filter { $0.hasPrefix(prefix) }.sorted()
    }
}
