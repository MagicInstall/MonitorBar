//
//  SMCCore.h
//  MonitorBar
//
//  Apple Silicon 专用的 SMC(系统管理控制器)底层访问层。
//  原始代码来自 devnull 的 smc.c 与 HWSensors 项目, 这里重写为:
//    * 只使用 kIOMainPortDefault(macOS 12+), 去掉已废弃的 IOMasterPort;
//    * 显式对齐的 C 结构体(80 字节的 key data / 52 字节的 value), 避免布局歧义;
//    * 线程安全的 key-info 缓存, 降低每次读数的内核调用开销;
//    * 提供按索引枚举全部 key 的接口, 温度/风扇等传感器全部由枚举发现,
//      不再硬编码 Intel 时代的 key(T CAD / T C0D ...)。
//

#ifndef MB_SMC_CORE_H
#define MB_SMC_CORE_H

#include <IOKit/IOKitLib.h>
#include <stdint.h>

#define MB_SMC_KEY_DATA_SIZE 80

/// 与 SMC 内核驱动交换数据的结构体(80 字节)。
/// 偏移量固定: key=0, vers=4, pLimitData=12, keyInfo=28,
/// result=40, status=41, data8=42, data32=44, bytes=48。
typedef struct {
    uint32_t key;                      // 0
    uint8_t  vers[8];                  // 4  (6 字节有效 + 2 字节对齐)
    uint8_t  pLimitData[16];           // 12
    uint32_t keyInfoDataSize;          // 28
    uint32_t keyInfoDataType;          // 32
    uint8_t  keyInfoDataAttributes;    // 36
    uint8_t  pad0[3];                  // 37
    uint8_t  result;                   // 40
    uint8_t  status;                   // 41
    uint8_t  data8;                    // 42
    uint8_t  pad1;                     // 43
    uint32_t data32;                   // 44
    uint8_t  bytes[32];                // 48
} mb_smc_keydata_t;

/// 一次读数结果。
typedef struct {
    char     key[5];        // "TC0P"
    char     dataType[5];   // "flt ", "sp78", "ui16" ...
    uint32_t dataSize;      // 有效字节数
    uint8_t  bytes[32];     // 原始数据
} mb_smc_value_t;

/// SMC 命令
enum {
    MB_SMC_CMD_READ_BYTES   = 5,
    MB_SMC_CMD_WRITE_BYTES  = 6,
    MB_SMC_CMD_READ_INDEX   = 8,
    MB_SMC_CMD_READ_KEYINFO = 9,
    MB_SMC_KERNEL_INDEX     = 2,
};

/// 打开 AppleSMC 服务。成功返回 0, 失败返回非 0 的 kern_return_t。
int mb_smc_open(io_connect_t *conn_out);

/// 关闭连接并清空缓存。
int mb_smc_close(io_connect_t conn);

/// 读取 key 总数(#KEY)。
int mb_smc_key_count(io_connect_t conn, uint32_t *count_out);

/// 读取第 index 个 key 的名称(4 个字符), key_out 需要至少 5 字节。
int mb_smc_key_at_index(io_connect_t conn, uint32_t index, char *key_out);

/// 读取一个 key 的值。
int mb_smc_read(io_connect_t conn, const char *key, mb_smc_value_t *val_out);

/// 写入一个 key 的值(风扇转速等, 需要 root 权限, 默认不使用)。
int mb_smc_write(io_connect_t conn, const mb_smc_value_t *val);

/// 把 4 字节整数转换成 4 字符的 key。
void mb_smc_key_to_string(uint32_t key, char *out);

#endif /* MB_SMC_CORE_H */
