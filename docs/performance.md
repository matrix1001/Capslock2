# 性能基线

> 开发记录，不是发布验收指标。先看趋势和单机回归，不做跨机器绝对值比较。

运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tools\performance-baseline.ps1
```

脚本使用隔离的临时配置启动一个无全局热键、无托盘通知的 App，测量后删除临时文件。结果同时写入 `temp\performance-baseline.json`（gitignored）。

## 2026-12-20 基线（启动器首开优化前）

环境：Windows 11 22631.0，AutoHotkey 2.0.33，32 个逻辑处理器（Intel64 Family 6 Model 183）。进程工作集与 CPU 时间由外层 PowerShell 采样。

| 指标 | 值 | 含义 |
|---|---:|---|
| `startupMs` | 5.02 ms | 代码已加载后，隔离 `App.Start` 到返回；不含 AHK 解释器启动和脚本解析 |
| `launcherShowMs` | 540.44 ms | 隐藏启动器首次创建并完成首页布局 |
| `queryMedianMs` | 14.51 ms | 12 个查询 × 3 轮，设置查询文本后执行一次内部结果刷新；不含按键到窗口首帧 |
| `queryP95Ms` | 35.40 ms | 同上，36 个样本的第 95 百分位 |
| `fileIndexMs` | 101.37 ms | 分块扫描 2000 个临时 `.txt` 文件到可搜索状态；结果 2020 条（含目录） |
| `peakWorkingSetMB` | 53.7 MB | 整个基线进程的峰值工作集，含脚本运行时 |
| `totalCpuMs` | 656.2 ms | 整个基线进程的累计 CPU 时间 |

这是一份**热态内部基线**：没有覆盖真实冷启动到托盘可用、真实按键到屏幕首帧、用户真实的三万条索引目录或 AI 服务商网络耗时。后续改变测量口径时要标注，不能直接和上表做百分比比较。

## 回归判断

- 先在同一机器、同一配置下运行，至少取三次结果的中位数；第一次运行可能受杀毒扫描和文件缓存影响较大。
- 目前只记录，不把绝对值当发布门槛。后续若核心指标持续相对基线退化约 20% 以上，先复测并解释原因，再决定是否作为回归处理。
- AI 等待另看本地开销与用户感受，不用这份基准评价外部服务速度。

## 2026-12-20 启动器首开优化后

同一环境，三次基线运行的中位数：

| 指标 | 值 | 含义 |
|---|---:|---|
| `launcherShowMs` | 29.79 ms | 没有内存/磁盘快照时，`ShowLauncher` 返回第一帧的耗时；只含本地窗口/命令等，应用列表随后分批补齐 |
| `launcherAppsReadyMs` | 511.21 ms | 从开始 `ShowLauncher` 到后台扫描完成并刷新首页/搜索的时间；首次运行会包含一次性 Shell COM 预热 |
| `launcherCachedShowMs` | 41.79 ms | 清空内存快照后，仅从磁盘缓存加载应用并完成首帧；170 个应用和 196 个候选条目均在本次内容中；文件系统缓存是热的，不等同于真实重启后的冷磁盘 |
| `queryMedianMs` | 12.24 ms | 36 个查询刷新样本的中位数 |
| `fileIndexMs` | 69.23 ms | 本轮 2000 个临时文件分块索引；文件系统缓存和调度噪声会波动 |

同一机器在这次修改前连续测得的旧口径 `launcherShowMs`（包含同步完整应用扫描）为 819.23 / 978.73 / 958.51 ms，中位数 958.51 ms。旧指标不能和上表的 `launcherShowMs` 直接对比；冷缓存首次打开用 `launcherAppsReadyMs` 对照（约 511 ms），已有磁盘快照时用 `launcherCachedShowMs` 对照（约 42 ms）。

注意：首次 Shell `AppsFolder` 枚举仍是单次原生 COM 调用，实测有一段约 300 ms 的最长单块；其余扫描时间片约 8–30 ms。已有快照过期时不会在启动器打开期间触发这段调用，而是关闭后再刷新。

## 2026-12-21 设置窗口与键位内部派发

同一台机器、同一 AHK 2.0.33 的一次扩展基线（单次值，只用于定位方向，不当作发布门槛）：

| 指标 | 值 | 当前口径 |
|---|---:|---|
| `settingsOpenMs` | 628.14 ms | 构造 `SettingsGui` 并隐藏调用 `Show(true)`，含创建全部 8 页和初始第 1 页；不含可见首帧 |
| `settingsPageSwitchMedianMs` | 25.19 ms | 隐藏窗口内 `_SelectPage(2..8,1)` 两轮共 16 个样本 |
| `settingsPageSwitchP95Ms` | 80.69 ms | 同上 P95；进入第 8 页会读 `Settings.ini.example` 并重建对比列表 |
| `launcherSubpageSwitchMedianMs` | 23.14 ms | 见上，启动器四个子页切换两轮共 8 个样本 |
| `launcherSubpageSwitchP95Ms` | 29.65 ms | 同上 P95 |
| `keyResolveMedianMs` | 0.0016 ms | `KeymapService.Resolve("", "h", false, false)`，600 个样本 |
| `keyResolveP95Ms` | 0.0018 ms | 同上 P95 |
| `keyActionMedianMs` | 0.0011 ms | 直接调用无副作用的注册适配器 Binding，600 个样本 |
| `keyActionP95Ms` | 0.0013 ms | 同上 P95 |
| `keySamples` | 600 | 每个内部指标的样本数 |

**口径限制**：设置和子页计时是隐藏窗口内的控件创建、状态切换与重绘调用；不包含可见屏幕真正刷新的时间。键位指标只覆盖内部查找和适配器调用，不包含 InputHook、Caps 状态机、实际按键或窗口首帧，也不能用 `SendInput` 代替真实按键。`settingsOpenMs` 约 628 ms 说明“设置窗口打开慢”确实存在，下一次若优化应是按需构建非首页页面，而不是继续微调隐藏切换时间。

## 2026-12-21 设置窗口按需建页后

按需建页后复测（同机单次，环境波动存在，中位数/P95 优先于单次数值）：

| 指标 | 值 | 说明 |
|---|---:|---|
| `settingsOpenMs` | 217.35 ms | 只先创建“基础”页并隐藏 Show；较优化前的 628.14 ms 降低约 65% |
| `settingsPageFirstOpenMedianMs` | 106.86 ms | 首次进入其余 7 页各自耗时的中位数 |
| `settingsPageFirstOpenP95Ms` / `MaxMs` | 574.45 ms | 最慢的是第 7 页“启动器”，因为该页仍一次性创建四个子页 |
| `settingsPageSwitchMedianMs` | 27.66 ms | 所有页面已建好后的普通切页，16 个样本 |
| `settingsPageSwitchP95Ms` | 79.86 ms | 同上 P95 |
| `launcherSubpageSwitchMedianMs` | 22.72 ms | 四个子页已建好后的切换 |
| `launcherSubpageSwitchP95Ms` | 27.86 ms | 同上 P95 |
| `keyResolveMedianMs` | 0.0015 ms | keymap 内部查找 600 样本，不含 InputHook 和首帧 |
| `keyActionMedianMs` | 0.0011 ms | 无害适配器 Binding 调用 600 样本 |

按需建页已把“打开设置”的高固定成本拆成“首次访问某页”的一次性成本。下一个明确热点是首次点击“启动器”页约 574 ms，后续可把启动器四个子页也改成按需创建，预计能显著缩短首次进入该页的等待。普通切页和已建好的启动器子页切换在数十毫秒级。隐藏窗口计时仍不等于可见首帧。

随后连续三次复测（同机、同一基线）：`settingsOpenMs` 分别为 91.20 / 149.14 / 120.53 ms；首次最慢页始终是第 7 页“启动器”，分别为 299.37 / 297.63 / 361.70 ms；页面首次打开中位数约 60 ms；所有页面建好后的切页中位数为 17.58 / 13.53 / 14.88 ms。说明绝对数值有环境波动，但“启动器页首开最慢”是稳定热点。鉴于此页一次构建大量控件，目前不采用后台预建（AHK 单线程会把整页构建变成一次主线程停顿），稳定替代方案是继续把启动器四个子页改为首次选中时才创建。

## 2026-12-21 启动器子页按需创建后

启动器页只先创建页签和“文本片段”子页；其他三个子页在首次选中时才创建。连续三次复测：

| 指标 | 三次结果 |
|---|---:|
| `settingsOpenMs` | 96.42 / 82.38 / 80.43 ms |
| `settingsPageFirstOpenMaxMs` | 118.99 / 110.14 / 112.35 ms |
| `settingsPageFirstOpenSlowest` | 7 / 7 / 6（第 7 页启动器只在两次中最高；第 6 页 AI 首次进入略高一次） |
| `settingsPageFirstOpenMedianMs` | 80.52 / 61.56 / 50.38 ms |
| `settingsPageSwitchMedianMs` | 13.70 / 15.08 / 15.69 ms |
| `settingsPageSwitchP95Ms` | 36.29 / 38.37 / 41.27 ms |
| `launcherSubpageSwitchMedianMs` | 12.92 / 14.90 / 14.14 ms |
| `launcherSubpageSwitchP95Ms` | 25.60 / 26.33 / 30.00 ms |
| `startupErrors` | 0 / 0 / 0 |

首次进入启动器从约 300–362 ms 降到 110–119 ms；所有页面首次进入的最大耗时已降到约 110–119 ms，不再有单独一个 300 ms 以上的页面构建尖峰。已建页面和子页切换仍在约 13–16 ms 中位。子页切换样本包含前三个子页的首次创建，因此不是纯热态。仍不使用后台预建；隐藏窗口计时不代表可见首帧。
