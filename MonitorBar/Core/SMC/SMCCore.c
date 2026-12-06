//
//  SMCCore.c
//  MonitorBar
//
//  参考 devnull 的 smc.c (GPLv2) 与 HWSensors 的实现重写。
//

#include "SMCCore.h"

#include <string.h>
#include <stdio.h>
#include <os/lock.h>

#define MB_KEY_INFO_CACHE_SIZE 256

typedef struct {
    uint32_t key;
    uint32_t dataSize;
    uint32_t dataType;
} mb_key_info_entry_t;

static mb_key_info_entry_t g_cache[MB_KEY_INFO_CACHE_SIZE];
static int g_cache_count = 0;
static os_unfair_lock g_cache_lock = OS_UNFAIR_LOCK_INIT;

void mb_smc_key_to_string(uint32_t key, char *out)
{
    out[0] = (char)((key >> 24) & 0xFF);
    out[1] = (char)((key >> 16) & 0xFF);
    out[2] = (char)((key >> 8) & 0xFF);
    out[3] = (char)(key & 0xFF);
    out[4] = '\0';
}

static uint32_t mb_smc_key_from_string(const char *key)
{
    return ((uint32_t)(uint8_t)key[0] << 24) |
           ((uint32_t)(uint8_t)key[1] << 16) |
           ((uint32_t)(uint8_t)key[2] << 8)  |
           ((uint32_t)(uint8_t)key[3]);
}

int mb_smc_open(io_connect_t *conn_out)
{
    io_iterator_t iterator = IO_OBJECT_NULL;
    io_object_t   device   = IO_OBJECT_NULL;
    kern_return_t kr;

    CFMutableDictionaryRef matching = IOServiceMatching("AppleSMC");
    if (matching == NULL) {
        return kIOReturnError;
    }

    kr = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator);
    if (kr != kIOReturnSuccess) {
        return kr;
    }

    device = IOIteratorNext(iterator);
    IOObjectRelease(iterator);
    if (device == IO_OBJECT_NULL) {
        return kIOReturnNotFound;
    }

    kr = IOServiceOpen(device, mach_task_self(), 0, conn_out);
    IOObjectRelease(device);

    if (kr == kIOReturnSuccess) {
        os_unfair_lock_lock(&g_cache_lock);
        g_cache_count = 0;
        os_unfair_lock_unlock(&g_cache_lock);
    }

    return kr;
}

int mb_smc_close(io_connect_t conn)
{
    os_unfair_lock_lock(&g_cache_lock);
    g_cache_count = 0;
    os_unfair_lock_unlock(&g_cache_lock);

    if (conn == MACH_PORT_NULL) {
        return kIOReturnSuccess;
    }
    return IOServiceClose(conn);
}

static kern_return_t mb_smc_call(io_connect_t conn, int index,
                                 mb_smc_keydata_t *input,
                                 mb_smc_keydata_t *output)
{
    size_t output_size = sizeof(mb_smc_keydata_t);

    return IOConnectCallStructMethod(conn,
                                     (uint32_t)index,
                                     input,
                                     sizeof(mb_smc_keydata_t),
                                     output,
                                     &output_size);
}

/// 读取 key 的基本信息(dataSize / dataType), 带缓存。
static kern_return_t mb_smc_get_key_info(io_connect_t conn, uint32_t key,
                                         uint32_t *data_size, uint32_t *data_type)
{
    kern_return_t kr = kIOReturnSuccess;
    int i = 0;

    os_unfair_lock_lock(&g_cache_lock);
    for (i = 0; i < g_cache_count; ++i) {
        if (g_cache[i].key == key) {
            *data_size = g_cache[i].dataSize;
            *data_type = g_cache[i].dataType;
            os_unfair_lock_unlock(&g_cache_lock);
            return kIOReturnSuccess;
        }
    }
    os_unfair_lock_unlock(&g_cache_lock);

    mb_smc_keydata_t input;
    mb_smc_keydata_t output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));

    input.key  = key;
    input.data8 = MB_SMC_CMD_READ_KEYINFO;

    kr = mb_smc_call(conn, MB_SMC_KERNEL_INDEX, &input, &output);
    if (kr != kIOReturnSuccess) {
        return kr;
    }

    *data_size = output.keyInfoDataSize;
    *data_type = output.keyInfoDataType;

    os_unfair_lock_lock(&g_cache_lock);
    if (g_cache_count < MB_KEY_INFO_CACHE_SIZE) {
        g_cache[g_cache_count].key      = key;
        g_cache[g_cache_count].dataSize = *data_size;
        g_cache[g_cache_count].dataType = *data_type;
        g_cache_count++;
    }
    os_unfair_lock_unlock(&g_cache_lock);

    return kIOReturnSuccess;
}

int mb_smc_key_count(io_connect_t conn, uint32_t *count_out)
{
    mb_smc_value_t val;
    if (mb_smc_read(conn, "#KEY", &val) != kIOReturnSuccess) {
        return kIOReturnError;
    }
    if (val.dataSize != 4) {
        return kIOReturnError;
    }
    uint32_t count = ((uint32_t)val.bytes[0] << 24) |
                     ((uint32_t)val.bytes[1] << 16) |
                     ((uint32_t)val.bytes[2] << 8)  |
                     ((uint32_t)val.bytes[3]);
    *count_out = count;
    return kIOReturnSuccess;
}

int mb_smc_key_at_index(io_connect_t conn, uint32_t index, char *key_out)
{
    mb_smc_keydata_t input;
    mb_smc_keydata_t output;

    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));

    input.data8  = MB_SMC_CMD_READ_INDEX;
    input.data32 = index;

    kern_return_t kr = mb_smc_call(conn, MB_SMC_KERNEL_INDEX, &input, &output);
    if (kr != kIOReturnSuccess) {
        return kr;
    }

    mb_smc_key_to_string(output.key, key_out);
    return kIOReturnSuccess;
}

int mb_smc_read(io_connect_t conn, const char *key, mb_smc_value_t *val_out)
{
    if (conn == MACH_PORT_NULL || key == NULL || val_out == NULL) {
        return kIOReturnBadArgument;
    }

    memset(val_out, 0, sizeof(*val_out));
    strncpy(val_out->key, key, 4);
    val_out->key[4] = '\0';

    uint32_t key_code = mb_smc_key_from_string(val_out->key);
    uint32_t data_size = 0;
    uint32_t data_type = 0;

    kern_return_t kr = mb_smc_get_key_info(conn, key_code, &data_size, &data_type);
    if (kr != kIOReturnSuccess) {
        return kr;
    }
    if (data_size > 32) {
        return kIOReturnError;
    }

    val_out->dataSize = data_size;
    mb_smc_key_to_string(data_type, val_out->dataType);

    mb_smc_keydata_t input;
    mb_smc_keydata_t output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));

    input.key = key_code;
    input.keyInfoDataSize = data_size;
    input.data8 = MB_SMC_CMD_READ_BYTES;

    kr = mb_smc_call(conn, MB_SMC_KERNEL_INDEX, &input, &output);
    if (kr != kIOReturnSuccess) {
        return kr;
    }

    memcpy(val_out->bytes, output.bytes, sizeof(output.bytes));
    return kIOReturnSuccess;
}

int mb_smc_write(io_connect_t conn, const mb_smc_value_t *val)
{
    if (conn == MACH_PORT_NULL || val == NULL) {
        return kIOReturnBadArgument;
    }

    mb_smc_keydata_t input;
    mb_smc_keydata_t output;
    memset(&input, 0, sizeof(input));
    memset(&output, 0, sizeof(output));

    input.key = mb_smc_key_from_string(val->key);
    input.keyInfoDataSize = val->dataSize;
    input.data8 = MB_SMC_CMD_WRITE_BYTES;
    memcpy(input.bytes, val->bytes, sizeof(input.bytes));

    return mb_smc_call(conn, MB_SMC_KERNEL_INDEX, &input, &output);
}
