# MonitorBar

macOS 菜单栏硬件状态监视器 — 基于 **Swift / SwiftUI**, 只支持 **Apple Silicon**。

这是 2016–2020 年那版 MonitorBar 的现代化重写版本: 旧的 Intel 时代 SMC key、
XIB 界面、Helper App 开机启动方案全部被替换掉, 保留了原有的使用方式 ——
在菜单栏常驻显示 CPU / 内存 / 网络 / 磁盘 / 温度 / 风扇, 点开仪表板看详情。

---

## 系统要求

| 项目 | 要求 |
| --- | --- |
| 芯片 | Apple Silicon(M1 及之后), 已移除 Intel 支持, `ARCHS = arm64` |
| 系统 | macOS 14 Sonoma 及以上 |
| 构建 | Xcode 16 及以上(工程使用 file-system synchronized group) |

## 功能

### 菜单栏

- 可自由勾选显示的指标: CPU 占用率、内存占用率、网络速率、磁盘吞吐、
  CPU 温度、GPU 温度、风扇转速(顺序按勾选先后排列)。
- 每个指标都可以单独开关图标、走势图与数值, 也可以在菜单栏中为该指标最左侧留出 3pt 隔空(最顶项除外)。
- 内容由 SwiftUI 视图经 `ImageRenderer` 离屏渲染成 `NSImage`,
  会跟随系统浅色/深色外观自动切换文字颜色。

### 点击图标(左键)

弹出一个 SwiftUI 仪表板:

- CPU 总占用率 + 迷你曲线、每个核心的负载条、用户/系统/空闲占比;
- 内存: 应用内存、联动内存、压缩内存、交换空间、内存压力;
- 网络: 上下行实时速率、本次开机累计流量;
- 磁盘: 读写速率、容量占用;
- 温度: CPU / GPU 最高温度、电池温度, 以及用户固定的任意 SMC 温度传感器;
- 风扇与整机功耗(部分机型不可用)。
- 仪表板内容可以在「设置 › 仪表板」里勾选开关、拖动排序, 与菜单栏指标的设置相互独立。
- 每张卡片可以在「设置 › 仪表板」里切换半宽显示: 半宽卡片按顺序交替排进左右两列, 每列各自向上贴紧, 卡片保持原本高度、不会被拉长; 整宽卡片独占一行。
- 「设置 › 仪表板」用小组件式的格子展示卡片: 点格子开关、格子内选整宽/半宽、拖动格子排序。
- 仪表板高度随勾选的卡片自动缩放; 卡片总高超过屏幕可用高度时, 仪表板内部滚动。
- 点仪表板右上角的窗口图标可以把它变成独立窗口(标准系统标题栏 + 三色按钮, 普通窗口层级、不置顶); 窗口内容里不再重复显示仪表板标题行。窗口模式下点击菜单栏图标只会把窗口拿到前面, 不会再弹面板; 关掉窗口就回到菜单栏模式。独立窗口状态不保存, 重启 App 后仍是菜单栏弹出。

### 开机自启

使用 macOS 13 起官方推荐的 **`SMAppService`**(`ServiceManagement` 框架):

- 不再需要 `MagicInstall.MonitorBarHelper` 这个辅助 App, 也不需要往 App 内部塞 `SMLoginItemSetEnabled` 的启动项 plist;
- 设置里会显示真实状态(未启用 / 已启用 / 等待批准), 需要时可以直接跳到「系统设置 › 通用 › 登录项」。

> 注意: 登录项注册要求 App 位于稳定位置(建议放进 `/Applications`), 并具备有效签名。
> 在 Xcode 里以 Debug 方式从 DerivedData 运行时, 状态可能显示「尚未注册」。

---

## 与旧版本的差异

| 旧实现 | 现在 |
| --- | --- |
| 硬编码 Intel SMC key(`TCAD`/`TC0P`/`TG0D`/`TF0Ac`…) | 启动时枚举 SMC 全部 key, 按前缀 + 数值范围动态发现传感器 |
| 只认 `sp78` 一种温度类型 | 支持 `flt`/`sp78`/`fpe2`/`ioft`(48.16 定点)/`ui*`/`si*`/`ch8*` 等 |
| Objective-C 传感器类 + Swift 混编、全局可变字典 | 纯 Swift 采集器(`CPUMonitor`/`MemoryMonitor`/…) |
| XIB + 手写 CoreGraphics 状态栏绘制 | SwiftUI 视图(仪表板、设置、菜单栏内容) |
| `SMLoginItemSetEnabled` + Helper App | `SMAppService.mainApp` |
| 假设「前 N 个是能效核」 | 读 IORegistry `AppleARMPE` 下 `cpuN` 的 `cluster-type` 判断 P/E |
| 未释放 `host_processor_info` 的缓冲区 | 用 `infoCount` 精确 `vm_deallocate`, tick 用 `&-` 防回绕 |

Intel 时代的 SATA / 光驱 / 北桥温度等传感器在 Apple Silicon 上已不存在,
因此这些条目被移除; 任何本机实际存在的 SMC 温度传感器都可以在
「设置 › 传感器」里勾选固定到仪表板上。

---

## 目录结构

```
MonitorBar/
├── MonitorBar.xcodeproj          # 新工程(单 target, arm64)
├── MonitorBar/
│   ├── App/
│   │   ├── main.swift            # AppKit 入口
│   │   ├── AppDelegate.swift     # 生命周期、休眠/唤醒
│   │   ├── StatusItemController.swift  # 菜单栏按钮、弹窗、独立窗口
│   │   └── SettingsWindowController.swift
│   ├── Core/
│   │   ├── SMC/
│   │   │   ├── SMCCore.h/.c      # 底层 AppleSMC 访问(key-info 缓存)
│   │   │   └── SMC.swift         # Swift 封装 + 类型解码
│   │   ├── Monitors.swift        # CPU / 内存 / 网络 / 磁盘 / 风扇 / 功耗
│   │   ├── TemperatureMonitor.swift  # 温度传感器发现与归类
│   │   ├── Models.swift          # 数据模型与历史环形缓冲
│   │   ├── Formatting.swift      # 数值格式化
│   │   ├── AppSettings.swift     # UserDefaults 设置
│   │   ├── SystemMonitor.swift   # 采样中枢(定时器)
│   │   └── LoginItem.swift       # SMAppService
│   ├── UI/                       # 全部 SwiftUI 视图
│   ├── Resources/Assets.xcassets
│   └── BridgingHeader.h          # Swift ↔ C
├── Support/Info.plist
└── Tools/                        # 开发期命令行工具(不参与 App 构建)
    ├── SMCDump/                  # 打印本机全部 SMC 温度/风扇/功耗 key
    ├── MonitorDump/              # 打印一次完整的传感器采样
    └── make_icon.py              # 生成 AppIcon
```

## 构建

Xcode:

```bash
open MonitorBar.xcodeproj
# 选择 MonitorBar scheme 后 Run
```

命令行:

```bash
# Debug
xcodebuild -project MonitorBar.xcodeproj -target MonitorBar -configuration Debug build

# Release(未签名, 便于本地验证)
xcodebuild -project MonitorBar.xcodeproj -target MonitorBar -configuration Release build CODE_SIGNING_ALLOWED=NO
```

调试开关(可选):

```bash
MonitorBar.app/Contents/MacOS/MonitorBar --debug-popover   # 启动后自动弹出仪表板
MonitorBar.app/Contents/MacOS/MonitorBar --debug-settings  # 启动后自动打开设置
```

## 开发工具

```bash
# 打印本机 SMC 传感器(Swift + C 混编)
clang -c MonitorBar/Core/SMC/SMCCore.c -o /tmp/smc.o
swiftc -import-objc-header MonitorBar/BridgingHeader.h \
    MonitorBar/Core/SMC/SMC.swift Tools/SMCDump/main.swift /tmp/smc.o -o /tmp/smcdump
/tmp/smcdump
```

## 已知限制

- **不能开启 App Sandbox**: 沙盒下 `IOServiceOpen("AppleSMC")` 会被拒绝,
  且没有对应的临时例外。当前工程未启用沙盒。
- 功耗只有整机读数(SMC `PSTR`); CPU/GPU 分项功耗需要私有框架 IOReport,
  在 macOS 27 上还需要私有 entitlement, 因此没有实现。
- 不同 SoC 的 SMC key 命名差异很大, 传感器名称以 key 名为准
  (`Tp09`、`Tg0f` 等), 只对少数已知 key(TB0T/TB1T/TB2T/TCHP…)做了友好命名。
- 无风扇机型(MacBook Air)会自动隐藏风扇相关界面。

## 许可

旧代码中来自 devnull 的 `smc.c` 与 HWSensors 项目(kozlek)的部分为 GPLv2,
本仓库的 SMC 底层实现沿用其协议; 其余原创代码版权归 Magic Install 所有。
