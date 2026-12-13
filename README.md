<p align="center">
  <img src="MonitorBar/Resources/Assets.xcassets/AppIcon.appiconset/icon_512x512.png" width="120" alt="MonitorBar 图标">
</p>

<h1 align="center">MonitorBar</h1>

<p align="center">
  <b>macOS 菜单栏上的硬件状态监视器</b><br>
  CPU · 内存 · 网络 · 磁盘 · 温度 · 风扇，一眼看完。
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-111827?logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Apple_Silicon-arm64-111827" alt="Apple Silicon">
  <img src="https://img.shields.io/badge/SwiftUI-%E5%8E%9F%E7%94%9F-F05138?logo=swift&logoColor=white" alt="SwiftUI">
  <img src="https://img.shields.io/github/v/release/MagicInstall/MonitorBar?label=release" alt="Release">
</p>

MonitorBar 常驻菜单栏，把 CPU 占用、内存、网络、磁盘、温度、风扇这些随时在变的数字，压缩到菜单栏的一小块空间里；想看清细节时，左键点一下就能展开完整仪表板。

它用 Swift / SwiftUI 原生实现，只支持 Apple Silicon。传感器在启动时从本机实时发现，不依赖按机型写死的传感器列表；不安装辅助 App、不写启动项 plist，除了检查更新之外不联网。

## 功能

### 菜单栏

| 指标 | 菜单栏显示 |
| --- | --- |
| CPU 占用 | 百分比 + 走势图 |
| 内存占用 | 百分比 + 走势图，也可以切换成方形饼图 |
| 网络 | ↑ 上行 / ↓ 下行，两行紧贴显示 |
| 磁盘读写 | 读 / 写速率，两行显示 |
| CPU 温度 | 温度数值 |
| GPU 温度 | 温度数值 |
| 风扇转速 | rpm |

- 另有六组成对的两行数值块, 沿用网络 / 磁盘读写的两行样式:
  CPU+GPU 温度、P 核+E 核、磁盘已用 / 可用、CPU 占用+温度、
  CPU 温度+风扇、功耗+风扇。新组合按各自内容收紧宽度, 并各带左右两根柱状图;
  设置页里左右两个图表开关分别对应标题里的前、后两项(右侧默认关闭, 按需打开)。
- 图标、走势图、数值可以逐项开关；勾选顺序就是显示顺序，每项还能额外留出 3pt 隔空。
- 整体跟着系统浅色 / 深色外观走，不会在深色菜单栏里冒出黑字。
- 菜单栏空间有限，系统会自行隐藏放不下的项，建议同时显示不超过 4 项。

### 仪表板

左键点击菜单栏图标弹出，每张卡片对应一个子系统：

- **CPU** — 总占用率与迷你曲线、每个核心的负载条（P / E 核分组）、用户 / 系统 / 空闲占比。
- **内存** — 已用容量与占比、应用内存、联动内存、压缩内存、交换空间、内存压力。
- **CPU 进程 / 内存进程** — 分别按 CPU 与内存占用排序的进程排行，同名进程（如多个网页内容进程）会合并显示。
- **网络** — 实时上下行速率、本次开机以来的累计流量。
- **磁盘** — 实时读写速率、容量占用。
- **温度** — CPU / GPU / 电池温度，以及自选的 SMC 温度传感器。
- **风扇** — 每个风扇的转速，以及相对该风扇最低 / 最高转速的速度条。
- **功耗** — 整机功耗（部分机型没有可用的读数）。

卡片可以在「设置 › 仪表板」里开关和拖动排序，与菜单栏显示哪些指标互不影响。每张卡片可切换整宽 / 半宽：半宽卡片按两列紧凑排布，整宽卡片独占一行；仪表板高度随内容自动调整，超出屏幕可用高度时在内部滚动。

点仪表板右上角的窗口按钮，可以把它变成一个独立窗口（标准窗口层级、不置顶）；窗口模式下再点菜单栏图标只会把窗口带到前面，关掉窗口就回到弹出式仪表板。

### 设置

- **通用** — 刷新间隔 0.5–10 秒；温度单位（摄氏 / 华氏）；开机自启。登录项使用系统的 `SMAppService`，会显示「已启用 / 等待批准 / 未启用」的真实状态，并可直接跳转到「系统设置 › 通用 › 登录项」。
- **菜单栏** — 勾选要显示的指标、拖动排序，逐项设置图标 / 图表 / 数值 / 3pt 隔空（内存可切换饼图）。
- **仪表板** — 用小组件式的格子开关卡片、选择整宽 / 半宽、拖动排序。
- **传感器** — 搜索并固定本机任意 SMC 温度传感器，固定后出现在温度卡片里。
- **关于** — 版本信息与检查更新。

### 温度单位

「通用」里的温度单位是独立设置，不与界面语言绑定；新安装默认显示摄氏。

传感器采样、历史曲线与高温告警阈值始终按摄氏处理，只在界面显示时换算为华氏，因此切换单位不会影响数据或阈值。

### 应用内更新

「关于」页会从 GitHub Releases 获取最新版本。有新版本时可以直接下载更新包，校验签名后就地替换并重启；如果 App 所在位置不允许就地替换，会提示改为手动安装。

## 多语言

界面支持简体中文、繁體中文（香港）、繁體中文（台灣）、English、日本語、한국어，共六种语言。

- 跟随 macOS 系统语言，启动时自动选择；没有适配的系统语言回退 English。
- 也可以在「系统设置 › 语言与地区 › 应用程序」中为 MonitorBar 单独指定语言，重启 App 后生效。
- 香港与台湾版本使用当地用词（用戶／使用者、網絡／網路、硬件／硬體等），而非单纯的字形转换。
- 应用名称、CPU / GPU / SMC 等术语保持原样；传感器名称会本地化，原始 key 只用于内部标识和搜索。
- 界面文案集中在 `MonitorBar/Core/Translations.swift`；新增语言时在 `AppLanguage` 与 `LocalizedText` 中补一列，再补全表中的文案即可。

## 安装

1. 到 [Releases](https://github.com/MagicInstall/MonitorBar/releases/latest) 下载最新的 `.dmg`。
2. 打开磁盘映像，把 **MonitorBar** 拖进 **Applications**。
3. 推出磁盘映像，从「应用程序」里启动。

> **首次打开被系统拦截？**
> 当前发布包是 ad-hoc 签名、未经 Apple 公证。可以在「访达」里右键点击 MonitorBar → **打开** → 再确认一次；或者执行：
>
> ```bash
> xattr -dr com.apple.quarantine /Applications/MonitorBar.app
> ```

> 开机自启依赖系统登录项注册，请把 App 放在 `/Applications` 这类稳定位置，不要直接从磁盘映像或「下载」文件夹里运行。

## 系统要求

| 项目 | 要求 |
| --- | --- |
| 芯片 | Apple Silicon（M1 及之后） |
| 系统 | macOS 14 Sonoma 及以上 |

Intel Mac 的旧版实现保留在 `legacy-intel` 分支。

## 隐私

- 所有指标都在本机通过 SMC / IOKit / sysctl 读取，不上传任何数据。
- 唯一的网络请求发生在你点击「检查更新」时，用于访问 GitHub Releases。
- 不安装辅助 App、不写启动项 plist，开机自启由系统统一管理。

## 已知限制

- **不能开启 App Sandbox**：沙盒下无法访问 AppleSMC，因此没有上架 Mac App Store。
- **功耗只有整机读数**：CPU / GPU 分项功耗需要私有框架与额外 entitlement，暂未实现。
- **传感器按逻辑单元合并显示**：同一传感器的多个测点、以及仅靠编号区分的同类传感器（处理器核心 1…9、图形处理器簇 1…3、电池温度 1…3 等）只显示一项，取当前读数最高的测点。
- **进程排行只统计当前用户有权限读取的进程**：部分系统进程（如 WindowServer）不会出现在 CPU / 内存进程卡片里。
- **无风扇机型**（如 MacBook Air）会自动隐藏风扇相关界面。
- 发布包未经过 Apple 公证，首次启动需要手动放行一次。

## 从源码构建

需要 Xcode 16 或更新版本：打开 `MonitorBar.xcodeproj`，选择 **MonitorBar** scheme 运行即可。

## 反馈

遇到问题或有想法，欢迎[提 Issue](https://github.com/MagicInstall/MonitorBar/issues)。

## 许可

SMC 底层实现沿用 devnull 的 `smc.c` 与 [HWSensors](https://github.com/kozlek/HWSensors)（kozlek）的 GPLv2 协议；其余原创代码版权归 Magic Install 所有。
