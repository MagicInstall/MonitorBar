# MonitorBar 性能剖析:CPU / 内存 / 高耗能点

> 测量对象:`build/Release/MonitorBar.app`(默认设置: 菜单栏 3 项、刷新间隔 2s)
> 环境:Apple Silicon / macOS 27.2.1 (26B131)
> 方法:`ps` cputime 差分(CPU)、`sample` 1ms 栈采样(归属)、`footprint` / `heap`(内存)、
> 独立 SMC 微基准(单次读取与整轮温度轮询的真实开销)。所有数字为多次测量的典型值。

---

## 1. 结论速览

**整体不算高耗能**:常驻空闲 0.7–0.8% CPU、24 MB 内存,优于多数同类菜单栏监控应用。
但有两个明显的"高耗能/高打扰"点:

| 排名 | 位置 | 表现 | 影响 |
| --- | --- | --- | --- |
| 1 | **温度传感器轮询**(`TemperatureMonitor`) | 每个刷新周期读 **125 个** `T*` key + 风扇 + 功耗 ≈ 131 次 SMC 调用,单次约 0.19–0.23 ms,**一轮 25–35 ms 全程阻塞主线程** | 主线程每 2 s 被占用 ~30 ms(占 1.5% 墙钟);此期间 UI 与采样回调无法推进 |
| 2 | **每个 tick 重建菜单栏 NSImage**(`ImageRenderer`) | 每次快照都新建 `ImageRenderer` → SwiftUI 图 → 光栅化,**~8–10 ms CPU/tick** | 空闲 CPU 的 ~60%;与菜单栏项数关系不大,基本是固定开销 |
| 3 | **面板打开后不释放**(`NSPopover` 内容常驻) | 打开过一次面板后,关闭仍保留 **+28 MB** 内存,且隐藏的 SwiftUI 树继续随每次发布重算 | CPU 从 0.72% 升到 1.10%,内存 24 → 52 MB |
| 4 | 0.5 s 刷新档位 | 4.4%(7 项)/ 2.8%(3 项),相对 2 s 的 0.87% 高 3–5 倍 | 用户可无提示地选到明显费电的档位 |
| 5 | 右键菜单每 1 s 全量 `refresh()` | 菜单打开期间 SMC 读取翻倍(131 次/秒),只为更新十几行文字 | 菜单打开期间主线程每秒多 25–35 ms 阻塞 |
| 6 | `Sparkline.drawingGroup()` | 20×20 的迷你图也走 Metal 离屏渲染 | 常驻 **3.4 MB** `IOAccelerator` + 每图 ~0.5 ms |

内存构成没有任何泄漏迹象:空转 5.5 分钟 footprint 恒定 24 MB,RSS 仅 +128 KB 噪声波动。

---

## 2. 各状态/各"部分"的实测占用

CPU 用 `ps -o time` 差分(窗口 40–120 s);内存为 `footprint` 物理占用。

| 场景 | CPU | 内存 | 说明 |
| --- | --- | --- | --- |
| 空闲(从未开面板),2 s,3 项 | **0.72%** | 24 MB | 基准 |
| 空闲,2 s,全部 7 项 | 0.87% | 30 MB | 多 4 项只 +0.15pp、+6 MB |
| 空闲,1 s,3 项 | 1.29% | 24 MB | |
| 空闲,0.5 s,3 项 | 2.78% | 25 MB | |
| 空闲,0.5 s,全部 7 项 | 4.42% | 30 MB | 最费电配置 |
| 空闲,0.5 s,7 项但关闭走势图 | 3.75% | — | 图表本身 ≈ 0.67pp |
| 空闲,0.5 s,一个菜单栏项都不选 | 3.49% | — | 只剩回退图标仍要重建图像 |
| 空闲,5 s,3 项 | 0.40% | 21 MB | |
| 面板打开(`--debug-popover`) | 1.02–1.16% | 43–57 MB | +19~33 MB |
| 面板关闭后(同实例) | 1.10% | 52 MB | **CPU / 内存都不回落** |
| 设置窗口 | 0.87% | 40 MB | |
| 右键菜单打开(1 s 刷新) | 0.73–1.0% | 30 MB | 阻塞翻倍,CPU 变化不大 |
| 当前运行中的实例(已积累 UI 状态) | **1.51%** | 32 MB | 约为新实例的 2 倍,见 §4 |

CPU 随刷新间隔近似线性:`CPU% ≈ 14 ms / 间隔(s) + 0.1%`,即每个 tick 固定 ~14 ms,
说明成本是"每次刷新"的固定开销,而不是某项数据本身。

---

## 3. 一个 tick(2 s)的时间去向

实测 3 项配置每 tick ≈ 14 ms CPU;7 项 +2–3 ms。

| 子步骤 | 每 tick 成本 | 性质 |
| --- | --- | --- |
| `TemperatureMonitor.sample()`:125 个温度 key + `FanMonitor`(FNum/F0Ac/F0Mn/F0Mx)+ `PowerMonitor`(PSTR 等) | **25–35 ms 墙钟,~1.3 ms CPU** | 内核往返,主线程阻塞 |
| `ImageRenderer` 重建菜单栏图像(SwiftUI → AttributeGraph → CoreGraphics,含 SF Symbol 的 CoreSVG 解析) | **8–10 ms CPU** | 纯用户态 CPU,近六成 CPU 在此 |
| `Sparkline` 的 `.drawingGroup()`(每图一次 Metal 离屏) | ~0.5 ms/图 | GPU/Metal |
| 其它采集器:`NetworkMonitor`(sysctl)、`DiskMonitor`(IOKit 枚举 + `attributesOfFileSystem`)、`MemoryMonitor` | 1–2 ms | 系统调用 |
| 10 次 `@Published` 写入(snapshot + 9 条 History) | 面板打开时 10 轮图重算 | SwiftUI 失效传播 |

SMC 微基准(独立进程,125 个 key 一轮 × 20):

```
single key x200 : wall 19.6–24.3 ms (≈0.10–0.12 ms/次) , cpu ≈1.8 ms
full pass   x20 : wall 24.6–28.8 ms/轮                  , cpu ≈1.25–1.49 ms/轮
```

> 也就是说 SMC 读取代价主要不在 CPU,而在**串行阻塞**:131 次调用必须一次一次等内核返回。
> 这也是"右键菜单刷新一次就卡一下"的根源。

---

## 4. 面板打开后:内存不回收 + 隐藏视图继续刷新

`StatusItemController.setUp()` 里 `NSHostingController(rootView: DashboardView())` 是**启动时立即创建**并挂到
`NSPopover` 上的;`NSPopover` 内容在关闭后不释放。实测同一实例:

| 状态 | CPU | Footprint |
| --- | --- | --- |
| 打开面板 | 1.02% | 57 MB |
| 关闭面板(4 s 后) | 1.10% | 52 MB |

关闭只回收了 ~5 MB;`IOSurface`(5.4 MB)、`CoreAnimation`(2.2 MB)、SwiftUI 的
`_DictionaryStorage<ObjectIdentifier, AnyTrackedValue>` 等全部留下。

更重要的是:关闭后 `DashboardView` 的 body 仍会随每次 `@Published` 变化被重新求值,
而 `refresh()` 每 tick 会连续写 **10 次** `@Published`(1 个 snapshot + 9 个 History),
因此隐藏的面板相当于每 tick 触发 10 轮图更新。

**这解释了为什么当前运行中的实例是 1.51%,而刚启动的新实例只有 0.72%**:
前者在会话中打开过面板,后者没有。

---

## 5. 内存构成(空闲 24 MB)

| 类别 | 大小 | 来源 |
| --- | --- | --- |
| Malloc Small | 10 MB | Swift/SwiftUI 对象、字符串、字典(non-object 节点 19k 个 ≈6 MB) |
| `IOAccelerator (graphics)` | 3.4 MB | `Sparkline` 的 `drawingGroup()`(Metal) |
| `CG Image` | 0.9–1.9 MB | 菜单栏渲染出的 NSImage |
| `CoreAnimation` | 0.8–2.2 MB | 状态栏按钮图层 |
| CoreSVG | ~1 MB | SF Symbol 几何(1044 个 `SVGAttribute` + 895 个 `SVGPathCommand`) |
| Class metadata / method cache | ~1.6 MB | 1437 个 ObjC 类 + 656 个 Swift 类(启动一次性) |

配置影响:

* 7 项菜单栏:+6 MB(Malloc +3 MB、CoreAnimation +1.2 MB、CG Image +1 MB);
* 面板打开:+19~33 MB(`IOSurface` +5.4 MB、Malloc +13 MB、CoreAnimation +1.4 MB);
* 设置窗口:+16 MB。

---

## 6. 优化建议(按收益排序)

1. **温度轮询降频 / 收窄范围**(收益最大)
   温度是慢变量,没必要跟 CPU 占用率同频。把 `TemperatureMonitor` 改成 10 s 一采
   (或只采"当前面板/菜单栏真正显示的 key",其余缓存),即可把每 tick 25–35 ms 的主线程阻塞
   降到每 10 s 一次;CPU 也能省 ~1.3 ms/tick。

2. **菜单栏不再每 tick 重建 `ImageRenderer`**
   - 只为发生变化的内容重渲染(值没变就复用上一张 `NSImage`);
   - 或者给 `NSStatusItem.button` 挂 `NSHostingView`(需要自定义 `NSStatusItem` 尺寸管理),
     跳过"渲染成图再设置"的路径;
   - 若保留 `ImageRenderer`,把它做成常驻实例而不是每次 `ImageRenderer(content:)`。

3. **面板关闭时释放内容视图**
   `popover.contentViewController = nil`(或改成首次点击才创建),并在关闭后停止向
   Dashboard 推送更新。可回收 ~28 MB,并把关闭态 CPU 从 1.1% 拉回 0.8%。

4. **合并发布**
   把 `snapshot` + 9 个 `History` 合并成一个 `@Published var state: MonitorState`,
   每 tick 只发一次失效,面板打开时的重算从 10 轮降到 1 轮。

5. **去掉迷你图的 `drawingGroup()`**
   20×20 的图用 Metal 离屏不划算:省 3.4 MB 常驻显存 + ~0.5 ms/图。

6. **右键菜单只刷新必要数据**
   `refreshMenuRows()` 现在调用全量 `monitor.refresh()`;只读 `host_processor_info` 的
   tick(1 次调用)即可,避免菜单打开期间每秒多 131 次 SMC 调用。

7. **限制/提示 0.5 s 档位**
   0.5 s 时 CPU 是 2 s 的 3–5 倍(2.8–4.4%)。建议最小间隔设为 1 s,或在设置里标注
   "更频繁 = 更费电"。

8. **设置变更做防抖**
   `settings.objectWillChange` 直接触发 `renderStatusItem()`;拖动刷新间隔滑块时每次
   变化都会立刻重建菜单栏图像并重启定时器,建议 200 ms 防抖。

---

## 7. 复现方式

```bash
# CPU(进程累计 CPU 时间差分)
ps -p <pid> -o time=            # 取两次,差值/墙钟

# 归属
sample <pid> 30 -file /tmp/mb.sample.txt

# 内存
footprint -p <pid>
heap <pid>

# 各 UI 状态(注意: 同一时刻只能有一个实例真正连上 SMC 读数)
MonitorBar.app/Contents/MacOS/MonitorBar --debug-popover
MonitorBar.app/Contents/MacOS/MonitorBar --debug-menu
MonitorBar.app/Contents/MacOS/MonitorBar --debug-settings

# SMC 单次读取成本微基准: 见 §3 数据(独立进程读 125 个温度 key 整轮)
```

> 测量注意:多实例同时运行会争抢 AppleSMC,读取延迟与 CPU 都会变化,比较不同配置时
> 应保持同一时刻只有一个实例在读数。
