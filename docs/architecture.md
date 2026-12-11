# Capslock2 架构基线（2026-12-09）

> **状态（2026-12-09 重构后）**：第 2–7 节描述的是重构前实现（`Engine`、全局适配函数、旧模块），已删除，保留为历史记录；当前实现以第 10 节和 `AGENTS.md` 为准。第 8 节的决策 1–10 仍是当前依据。
> 第 2–7 节只用于追溯重构动机，不要按它写新代码。改动架构后请同步更新第 10 节。
> 其余 `docs/` 文件是本地排障/复盘记录，不入库。

## 1. 约束

- AutoHotkey v2，仅 Windows，解释执行，无构建步骤。
- 单进程、单脚本入口；`#Include` 是文本拼接，包含顺序有意义。
- 全部按键绑定来自 `Settings.ini`，键位字符串在加载/保存时解析，按键只调用已注册适配器。
- 主线程 + AHK 定时器模型：`TaskHost` 是唯一 `SetTimer` 入口，耗时/可重入工作一律 `SetTimer(fn, -1)`。

## 2. 运行时骨架（重构前）

`capslock2.ahk` 是组合根（composition root）：

1. `#Requires` / `#Warn` / `#SingleInstance Force`，安装键鼠钩子，`SetWorkingDir(A_ScriptDir)`；
2. 按依赖顺序 `#Include` 15 个 `lib/*.ahk`；
3. `Engine().Init()` 构造并初始化各模块；
4. 注册无法被 InputHook 抑制的静态热键：CapsLock down/up、`#HotIf IsCapturing` 下的滚轮、`#HotIf BlockWinKeys` 下的 LWin/RWin。

`Engine`（`lib/engine.ahk`）是单例 + service locator：

- 持有 `config / notify / managed / window / translate / input / tray`；
- `Init` 决定模块初始化顺序；
- `OnHotReload` 重读配置并重建 `notify`/`translate`，刷新 managed/input/tray；
- `OnSuspend` 切换输入层暂停状态。

## 3. 模块分层（重构前，已删除）

| 层 | 文件 | 职责 |
|---|---|---|
| 基础设施 | `config.ahk` | 配置路径解析、INI 读写/剪枝、默认值、变更监控、自启链接、提权 |
| | `input.ahk` | CapsLock 状态机、InputHook、键名归一化、修饰层前缀、键位解析/分发、锁定层 |
| | `window.ahk` | 窗口激活/启动、QWindow、同进程切换、置顶、全屏检测 |
| | `helpers.ahk` | HTTP、代理注册表、剪贴板取词、隐藏启动进程 |
| 服务 | `managed.ahk` + `managed_panel.ahk` | `[Managed.*]` 探测、排队启停、状态定时器、面板视图 |
| | `translate.ahk` | MyMemory 翻译、暗色结果弹窗 |
| | `python.ahk` | 临时脚本 → 隐藏 bat → 有界等待 → 清理 |
| UI | `notify.ahk` | 通知 GUI、级别钳制、最近错误环形缓冲、错误日志 |
| | `tray.ahk` | 托盘菜单/图标/提示、重载/暂停/设置入口 |
| | `settings_gui.ahk` | 4 标签编辑器、应用层键位、导入导出、保存校验 |
| | `diagnostics.ahk` | 只读健康面板 |
| 适配层 | `functions.ahk` | 25 个全局适配函数，键位字符串的落点 |
| 装配 | `engine.ahk` | 单例、初始化顺序、热重载/暂停 |

## 4. 关键链路（重构前）

### 按键

```
*CapsLock hotkey
  → InputMgr.OnCapsDown()        全屏/暂停判断，记录 Alt/Win 预按下状态
  → InputHook (V 模式, +S 抑制)  字母/数字/符号
  → _GetModifierPrefix()          base / alt_ / win_（Alt 优先）
  → 键位查找                       应用层 [Keymap_<exe>] 优先，回退 [Keymap]
  → _Dispatch("Fn(args)")         缓存解析结果
  → SetTimer(adapter, -1)         线程化
  → functions.ahk → Engine.Instance.<service>
```

短按（<250ms 且未消费按键）走 `[Basic] ShortPress=`；双击 Caps 进入锁定层，Esc 或再次短按退出。

### 配置

```
Config.ResolvePath(): --config → 启动目录 Settings.ini（兼容）→ %LOCALAPPDATA%\Capslock2\Settings.ini
  → INI 读取 + 默认值
  → 各模块按需 Get(section, key, default)
```

`SettingMonitor` / `ScriptMonitor` 以 1s 轮询 `A_ScriptDir`；变化只提示，用户确认后 `OnHotReload`。

### Managed

```
[Managed.*] Kind=process|task|service
  → _Probe() 只读状态（process 查 PID / task 查 schtasks / service 查 sc query）
  → Start/Stop: SetTimer(-1) 排队 → _RunStart/_RunStop → _WaitFor(5s/30s)
  → 状态定时器 3s 刷新；面板 1s 刷新（懒创建，自带定时器）
```

## 5. 依赖方向（重构前）

- `Engine` 依赖所有模块；模块反过来通过 `Engine.Instance` 取 `notify` / `config` / `tray`，形成环：
  - `config.ahk` 8 处（通知托盘刷新、错误提示）
  - `settings_gui.ahk` 9 处（重载、通知、窗口激活）
  - `translate.ahk` 3 处、`python.ahk` 4 处、`input.ahk` 3 处、`functions.ahk` 24 处
- 纯逻辑与副作用同处一类：`input.ahk` 同时做解析、状态机、钩子和分发；`config.ahk` 同时做路径、存储、监控、自启、提权。
- 类名与全局函数名共享一个命名空间（`ManagedPanel` 适配函数 vs `ManagedPanelGui` 类）。

## 6. 已知架构问题（重构前，均已由 v4 处理）

1. **Service locator 环依赖**：模块无法单独构造，探针只能写 `FakeConfig`/`FakeNotify` 桩；初始化顺序隐式且集中在 `Engine.Init`。
2. **动态函数名分发**：`%fnName%(params*)` 无注册表、无加载期校验；拼错只在按键时报错，且与类/全局函数抢名字。
3. **`InputMgr` 偏大**（约 470 行）：钩子生命周期、状态机、键名解析、分发、锁定层混在一起。
4. **`Config` 偏大**（约 380 行）：路径解析、INI、默认值、监控、自启、提权；默认值散落在 30+ 个 `Get(..., default)` 调用点。
5. **配置无 schema/版本/迁移**：字段类型靠调用点约定，未来改结构没有升级路径。
6. **定时器生命周期靠约定**：18 处 `SetTimer`，谁创建谁取消分散在各模块；面板已踩过叠加定时器的坑。
7. **测试是集成探针**：多数只写结果文件、靠人看；没有纯逻辑单测，CI 价值有限。
8. **`#Include` 顺序手工维护**：类继承/静态初始化对顺序敏感，`#Warn VarUnset` 被降级到调试器来掩盖告警。

## 7. 测试与发布（重构前）

- `tests/run-tests.ps1`：`/validate` + 16 个探针（历史数据；当前是 32 个单元/集成测试 + 5 个结构闸门 = 38 项）。
- 探针自带 `Fake*` 桩，`#Include ..\lib\…`，结果写 `tests/*-result.txt`（gitignored）。
- 仍缺：断言化、CI、真实键盘路径自动化（InputHook 忽略合成输入）。
- 公开仓库停在 2026-05-30（未发布）；到 2026-12-11，本地 `dev` 领先 `origin/main` 90+ 个提交，发布快照在本地 `main` + tag `v3.1.0` 上，两者都未推送。

## 8. 讨论议程与决策记录

按 9 项、三轮推进；每项定稿后追加到本节，未定项的结论以「讨论中」标记。

| 轮次 | # | 主题 | 状态 |
|---|---|---|---|
| 骨架 | 1 | 约束与兼容边界 | ✅ 已定 |
| | 2 | 分层与目录 | ✅ 已定 |
| | 3 | 装配、生命周期与并发 | ✅ 已定（决策 4） |
| 核心 | 4 | 配置模型 | ✅ 已定（决策 5） |
| | 5 | 键位与适配器 | ✅ 已定（决策 6） |
| | 6 | 输入管线 | ✅ 已定（决策 7） |
| 落地 | 7 | 服务层 | ✅ 已定（决策 8） |
| | 8 | UI 层 | ✅ 已定（决策 9） |
| | 9 | 测试与迁移 | ✅ 已定（决策 10） |

### 决策 1：约束与兼容边界（2026-12-09，已定）

内部 API（类名、函数名、`Engine.Instance`、文件位置）全部可改，不做 shim、不留别名。

用户可见面：

| 面 | 决定 |
|---|---|
| `Settings.ini` | 保留 INI 格式；新增 `[Meta] Version`，加载时一次性迁移；迁移后删除所有旧分支 |
| 键位语法 | 保留 `FunctionName(args)`；解析从运行时前移到加载/保存时 |
| CLI / 路径 | 只保留 `--config`；删除「启动目录 `Settings.ini`」兼容分支；默认 `%LOCALAPPDATA%\Capslock2\Settings.ini` |
| 扩展点 | 只保留单一可选 `lib/user.ahk`，在其中向适配器注册表登记函数；不再支持往 `lib/` 任意加文件并在入口 `#Include` |
| 运行时 | `#Requires AutoHotkey v2.0.33+`；Windows 10 1809+ |

质量门槛（硬）：`/validate` 退出 0；`#Warn All, StdOut` 无输出；`Engine.Instance` 只允许出现在入口和 App 内部；无全局适配函数；`SetTimer` 只经 `TaskHost`；错误回调只写日志 + 非模态提示。
质量门槛（软）：单文件 ≤ 300 行（core ≤ 200）；冷启动 < 500ms；配置热重载 < 200ms。

允许的行为变更：未知适配器/参数个数不符在加载或保存时报错并禁用该条；非法配置值回落默认值并警告；设置 GUI 走「模型校验 → 写盘 → 触发重载」。

### 决策 2：分层与目录（2026-12-09，已定）

```text
capslock2.ahk                 入口：运行时要求、单实例、钩子、include bootstrap、App().Start()
lib/
  bootstrap.ahk               唯一的 include 顺序来源
  user.ahk                    可选扩展桩：RegisterUserAdapters(registry, app)
  vendor/json.ahk             第三方 JSON（保留原许可头）
  core/                       result / version / text / reporter / paths / schema / registry / keymap / layers
  platform/                   hook / window / http / system（剪贴板+进程+代理）
  services/                   config / input / managed / translate / python
  ui/                         notify / tray / settings_model / settings_gui / diagnostics /
                              about / managed_panel / translate_popup
  app/                        app / tasks / hotkeys / adapters
```

规则：

1. 依赖只向内：`core ← platform ← services ← ui`；`app` 是唯一可以用全部模块的组合根。
2. `core` 纯逻辑，不碰 OS/GUI/钩子/文件；`platform` 收口所有副作用，可被 fake 替换。
3. `services` 不 include `ui`，只依赖 `Reporter` 契约；不直接 `SetTimer`（用注入的 `TaskHost`）。
4. `SetTimer` 只在 `app/tasks.ahk`；`Hotkey()`/`HotIf()` 只在 `app/hotkeys.ahk`；`#Include` 只在 `bootstrap.ahk` 和入口一行。
5. 命名：文件 snake_case 领域名，一文件一主类，类 PascalCase，私有 `_camelCase`；接受 `ConfigStore`/`ConfigSchema`/`ConfigPaths`/`SettingsModel`/`SettingsUi` 这类职责后缀。
6. `helpers.ahk` 拆四个（http/system/window/hook），不是六个；`json.ahk` 移到 `vendor/`。
7. `core/reporter.ahk` 定义 `Reporter` 契约 + `NullReporter`，`Notifier` 实现；服务永远看不到 UI 类型。

注：等 2.1 转 beta/稳定后再把 `bootstrap.ahk` 与 `#Include` 机械迁移为 `#Module`/`#Import`，上面的树和依赖规则不变。

### 决策 3：运行时基线与 JSON（2026-12-09，已定）

- **运行时**：稳定线 **2.0.33**（2026-11-28），`#Requires AutoHotkey v2.0.33+`；Windows 10 1809+。
- **不采用 2.1-alpha**：模块/无模态菜单等特性等 beta/稳定后再迁移；代码按「模块就绪」写（一文件一职责、显式构造依赖、无全局状态）。
- **本机已升级** 2.0.17 → 2.0.33（安装包 SHA256 与 GitHub release digest 一致）；当时旧版保留在 `C:\Program Files\AutoHotkey\v2.0.17`（该目录后来已移除，回滚运行时需重装 2.0.17）。
- **升级后验证**：`/validate` + 16 个探针 17/17 通过；真键盘路径（Caps 前缀、key-up、Alt/Win）需人工复测，不能由探针代替。
- **JSON**：AHK 没有官方内置（2.0.33 与 2.1-alpha.40 都没有）。保留 Jxon 于 `lib/vendor/json.ahk`，加 `lib/core/json.ahk` 门面 `Json.Parse` / `Json.Stringify`，业务代码只依赖门面；给 MyMemory 响应加 fixture 单测。
- **2.0.33 采纳**：动态 `Hotkey()`/`HotIf()`、`OnError`/`OnExit`、`InputHook.KeyOpt`、`Map`/`Array`、`Property` getter、自定义 `Error`、`#Warn All`。
- **2.1 再评估**：Modules、无模态菜单、per-monitor DPI、InputHook H、`A_KeybdHookInstalled`、`WinGetEnabled`/`WinGetAlwaysOnTop`、`Error.Show`、`unset`/`?`/`??`。
- **明确不用**：Struct/类型化属性/虚引用、CallbackCreate 数组、RegExReplace 回调、ATan2。

### 决策 4：装配、生命周期、并发与告警（2026-12-09，已定）

**装配**：`App` 是组合根，显式字段 + 构造注入；模块不引用 `App`；UI 只接收命令表/回调（`Map("reload", ...)`），不接收 `App` 实例。

**热键**：`HotkeyBinder` 用 `Hotkey()`/`HotIf()` 动态注册，启动时绑定、退出解绑；注册失败记录告警但不阻塞启动。

**并发**：`TaskHost` 是唯一 `SetTimer` 入口：

```text
Every(name, period, fn)   周期任务；同名重复调用 = 替换
After(name, delay, fn)    一次性任务；同名 = 覆盖
Cancel(name) / CancelAll()
```

规则：任务命名、统一异常兜底（带任务名）、钩子/热键回调只改状态、耗时工作一律 `After(0, ...)`。

**生命周期**：`Start` / `ReloadConfig`（原地重配 + 原子换配置 + 300ms 防抖）/ `ToggleSuspend` / `Exit`。启动顺序固定：路径 → Notifier → Config.Load → Admin 重启 → TaskHost → platform → services → adapters → UI → hotkeys → timers → 自启检查。

**错误边界**：全局 `OnError` + `OnExit`；永不弹模态；`Reporter` 分级；任务/服务异常带上下文写日志。

**告警（warning）双通道**：

1. **编译期**：入口用 `#Warn All, StdOut`（不用 MsgBox/OutputDebug）。已实测：警告输出格式为
   `file (line) : ==> Warning: ...`，**退出码仍为 0**，所以 `tests/run-tests.ps1` 必须捕获 stdout，出现 `==> Warning:` 即判失败；加载错误用 `/ErrorStdOut`。
2. **运行期**：`Reporter.Warn(msg, context)` 写事件日志（级别 WARN）、按消息去重 toast（默认 10s）、Diagnostics 分开显示最近 WARN/ERROR 及计数；配置/适配器加载告警聚合成一条摘要，不逐条弹。
3. 日志沿用 `%LOCALAPPDATA%\Capslock2\error.log`，行格式 `timestamp [WARN|ERROR] context: message`，轮转覆盖两种级别。

### 决策 5：配置模型（2026-12-09，已定）

结构：

```text
core/paths.ahk          ConfigPaths.Resolve(args, initialWorkDir, localAppData)  纯函数
core/schema.ahk         ConfigSchema：Sections → Keys → Field{Type,Default,Enum,Min,Max,Label}
core/migrate.ahk        ConfigMigrator：v1 → v2
services/config_store.ahk    ConfigStore：Load/Get/Set/Save/Reload/Replace + 动态段读取
services/config_watcher.ahk  ConfigWatcher：轮询、回调、自保存抑制
platform/autostart.ahk       AutostartService：Ensure/Matches/Rewrite
```

- 默认值/类型集中在 `ConfigSchema`；`config.Get("Basic","DoubleTapMs")` 返回 `Integer`，**不再传 default**；未知键是编程错误，抛 `ConfigError`。
- 动态段（`[Keymap]`、`[Keymap_<app>]`、`[Switch]`、`[Managed.*]`）不进字段表，由 `GetKeymap()`/`GetSwitchEntries()`/`GetManagedEntries()` 校验。
- `[Meta] Version=2` 是唯一版本来源。v1 迁移：删除 `win_alt_*`、钳 `MsgLevel`/`DoubleTapMs`、补新键；迁移前写 `Settings.ini.bak`；`Version > 2` 只读加载 + 告警，拒绝写回。
- 保存：规范化重写（固定段顺序）+ 原子替换（同目录 `.tmp` → `FileMove(...,1)`）；未知键/未知段保留并告警；注释/原顺序不保留；`.bak` 只在迁移/导入时生成。
- 监控移到 `ConfigWatcher`（`TaskHost` 1s + 防抖回调）；自启移到 `AutostartService`；提权检查在 `App`。
- 配置告警：`Load()` 返回 `{Ok, Warnings}`，App 逐条写日志 + 一条摘要 toast + Diagnostics 可查；设置 GUI 保存前用同一 schema 校验。

### 决策 6：键位与适配器（2026-12-09，已定）

- 文件：`core/keymap.ahk`（Parse/Format/Validate/NormalizeKey）、`core/registry.ahk`（AdapterRegistry/Descriptor）、`core/layers.ahk`（LayerResolver）、`services/keymap.ahk`（加载期解析/校验/缓存）、`app/adapters.ahk`（内置注册）、`lib/user.ahk`（用户扩展）。
- 描述符：`{Name, Fn, MinArgs, MaxArgs, Help, Group}`；名字大小写不敏感，内部 lower-case，保留显示名。
- 参数只校验个数 min/max；值语义由适配器自己负责。
- **取消全局函数回退**：键位只能调用注册过的适配器；`Send` 作为唯一 AHK 内置显式注册，其余（`SendInput`/`Run`/`MsgBox` 等）要用户自己在 `user.ahk` 注册。
- 解析在加载时完成：未知适配器/参数个数不符/语法错误 → 禁用该条 + 告警（带 section/key/原始串/位置），不阻塞启动；应用层非法条目不回退 base。
- 设置 GUI 保存前全量校验，错误标红并阻止保存；`[Basic] ShortPress=` 走同一注册表和校验，非法值回落 `ToggleCapsLock`。
- 分发：预解析成 `Binding{Raw, Section, Key, Adapter, Args}`，按键时 `tasks.After(0, ...)` 调用；错误带 key/section/raw 上下文。
- 应用层按 exe 名匹配（小写、去尾部 `.exe`），section 名大小写不敏感；base + layer 在加载时预合并并缓存。
- 未知适配器给 “did you mean” 建议（简单编辑距离）。

### 决策 7：输入管线（2026-12-09，已定）

- 拆分：`platform/hook.ahk`（HookHost）、`services/caps.ahk`（CapsController）、`services/input.ahk`（InputService 门面 + safety）、`app/hotkeys.ahk`（HotkeyBinder）。
- 状态：`Idle` / `Held` / `Latched` + 正交 `suspended` 标志；事件表见讨论稿；`IsCapturing` 是纯 getter，粘键恢复只由 safety 任务和 hook 回调触发。
- 依赖注入：`clock`、`hook`、`keymap`、`window`、`tasks`、`reporter`、`settings`，状态机可用 fake 单测。
- HookHost：`Start(suppressKeys)` / `Stop()` / `StopAsync(tasks)` / `IsCapsPhysicallyDown()`；只做 InputHook 生命周期、`vk/sc` 归一化、键名转换，不判断 Caps/键位。捕获期间吞掉所有非修饰键，保留 Caps/修饰键/鼠标/滚轮；由 CapsController 决定执行 action 或提示未绑定，不做无绑定透传。
- 抑制集按层缓存，每次 capture 新建 InputHook（不长期复用 + `KeyOpt` 增删）；`TaskHost` 增加 `Once(fn, delay := 0)` 供按键分发，避免同名覆盖。
- 修饰键（Alt/Win）跟踪放 `CapsController`；Win 键 `HotIf` 占位与 `{vk07}` 先做 2.0.33 最小验证，能删就删，删不掉保留并注释原因。
- 短按阈值 250ms；`DoubleTapMs` 100–1000；`ShortPress` 加载期解析成 `Binding`；Latched 下 Esc 优先解锁。
- `InputService` 不碰托盘/通知，只调 `Reporter`；全屏、暂停、滚轮语义保持现状。
- 测试：FakeClock/FakeHook/FakeKeymap/FakeWindow/FakeTasks/FakeReporter 覆盖短按、长按、双击、锁定、Esc、粘键、Win 预按下、Alt/Win 前缀、全屏、暂停；真键盘清单保留。

### 决策 8：服务层（2026-12-09，已定）

- 文件：`platform/http.ahk`（HttpClient）、`platform/system.ahk`（ClipboardService/ProcessService/ProxyRegistry）、`services/managed.ahk`、`services/translate.ahk`、`services/python.ahk`；UI 弹窗留在 `ui/`。
- 统一失败模型：`Result{Ok, Value, Failure}` / `Failure{Code, Message, Context, Retryable}`；预期失败返回 `Result.Fail`，编程错误继续抛。
- 服务层不弹 toast、不碰 UI；`reporter` 只用于写日志（Debug/Warn），用户可见提示由 App/适配器按失败码映射。
- 级别映射：`no_selection`/`cancelled` → Info；`not_configured`/`not_found`/`access_denied`/`timeout`/`disabled`/`network`/`http_status`/`api_limit`/`empty`/`bad_config` → Warn；`parse`/`failed`/`unknown` → Error。
- Managed：`Reload/Refresh/Snapshot/GetStatus/Start/Stop/Toggle/onChanged`；排队执行、`pending` 防重复、`onChanged` 替代直接调 tray/panel；面板自己用 `TaskHost("managed.panel")` 刷新；不做自动拉起。
- Managed 失败映射：Win32 `5`→access_denied、`1060`→not_found、`1072`→disabled、`1053`→timeout；Task COM `0x80070002`→not_found、`0x80070005`→access_denied；UAC 取消 1223→cancelled；缺字段→bad_config。
- Managed 动作全部有界，采用**有界轮询**：`Run('*RunAs sc.exe ...')` + 每 150ms 探测 + 进程/任务 5s、服务 30s 截止 + 超时 `taskkill`；进程停止用 `WaitForExit(name, timeout)`。AHK 的 `Sleep` 会让热键/定时器插队，所以界面保持响应、面板能看到 `StartPending → Running`；等待期间同一条目保持 `pending`，再点 Start/Stop 返回 `busy`（设计如此，`Reload` 会保留这个锁）。不使用 `RunWait`（它会阻塞到目标退出）。
- Translate：`Translate(text) -> Result`；`responseStatus`/配额/空译文分类；不做自动重试；`TranslatePopup` 独立；`TranslateSelected` 适配器负责取词、trim、调用、弹窗。
- Python：`Run(code) -> Result`；`Python` 空→not_configured；`PythonTimeout` 进 schema（1–300，默认 10）；临时文件 `finally` 清理；超时 `taskkill /T /F`；输出封顶 64KB。
- HttpClient：`Get(...) -> Result`，映射 DNS/超时/连接/TLS/非 2xx；`ProxyMode` 支持 `""`/`system`/`force`。
- ProcessService：`Run/RunElevated/WaitForExit/KillTree/Exists/RunBounded`；禁止 `RunWait`（阻塞到目标退出）；有界等待统一走 `WaitForExit`/`RunBounded` 里的 `Sleep` 轮询（可被热键/定时器插队）。
- `UriEncode`/`PunctTrim`/`Truncate` 收进 `core/text.ahk`；删除无调用的 `OnMouseToolTip`/`RefreshProxy`。

### 决策 9：UI 层（2026-12-09，已定）

- 文件：`ui/notify.ahk`、`ui/tray.ahk`、`ui/settings_model.ahk`、`ui/settings_gui.ahk`、`ui/diagnostics.ahk`、`ui/about.ahk`、`ui/managed_panel.ahk`、`ui/translate_popup.ahk`。
- UI 只依赖注入的 model/commands 和只读快照；不 include App/服务的内部实现，不直接读写配置/注册表/进程。
- 命令表：`Map("settings", ...)`、`"diagnostics"`、`"managedPanel"`、`"managedStartAll"`、`"managedStopAll"`、`"configFolder"`、`"scriptFolder"`、`"errorLog"`、`"toggleFullScreen"`、`"toggleStartup"`、`"setMsgLevel"`、`"about"`、`"reload"`、`"reloadScript"`、`"relaunchAdmin"`、`"toggleSuspend"`、`"exit"`；Tray/Settings/Diagnostics 都通过命令表回调 App。
- Notifier：实现 `Reporter`；级别 Debug/Normal/WarnOnly/Disable；toast 队列（最多 3 条堆叠）；自动消失走 `TaskHost`；Error/Warn 都写日志；永不模态。
- TrayUi：一级菜单为 Settings / Managed / Suspend / Reload Script / Diagnostics / More / Exit；`Managed` 与 Suspend 标签用 `Menu.Rename` 动态更新；tooltip 显示状态/配置路径/层/Hook/Managed 运行数；图标 normal/suspend。
- SettingsModel：读 `ConfigStore` + schema + registry；维护 pending/dirty；保存 = 校验 → `ConfigStore.Replace` → `App.ReloadConfig`；导入/导出负责复制 + `.bak`。
- SettingsUi：纯视图；四标签；keymap 层下拉；窗口选择器；校验错误就地显示。
- DiagnosticsUi：接收 `Snapshot` 值对象（配置/钩子/层/Managed/最近 WARN/ERROR/计数），只读 + Copy + Refresh；不直接调服务。
- ManagedPanelUi：`Snapshot` + 命令；自己的 `TaskHost("managed.panel")` 定时器，关闭即取消。
- TranslatePopup：只接收结果文本；Esc 动态 `Hotkey`；滚动/复制/关闭；不包含翻译逻辑。
- 主题常量留在各 UI 文件（不引入主题框架）；UI 文案保持英文。

### 决策 10：测试与迁移（2026-12-09，已定）

- `tests/lib/assert.ahk`：`Assert.True/Equal/Contains` + `Done()`；失败 `ExitApp(1)`。
- `tests/unit` 只 include core 纯模块；`tests/integration` 用 fake platform（hook/process/http/config），跑真实 service。
- 每个探针 `#Warn All, StdOut`；runner 捕获 stdout，出现 `==> Warning:` 判失败；加载错误用 `/ErrorStdOut`；单探针超时 40s。
- 保留真键盘 manual checklist（合成输入被 InputHook 忽略，无法自动化）。
- CI 在仓库推送后启用：windows-latest + AHK 2.0.33 zip（SHA256 校验）+ `/validate` + unit/integration；GUI/manual 不进 CI。
- 迁移：冻结功能；分支 `refactor/v4`；本地 annotated tag `v3.1.0-pre-refactor`（不推送）。
- 提交顺序：脚手架/core → adapters/keymap → config → platform → input → services → UI → App/入口切换/删除旧文件 → tests/docs/release。
- 每步 `/validate` + 相关测试；切换前旧入口不动；切换后全量测试 + 真键盘。
- 配置迁移用真实 LAPTOP/DESKTOP 副本验证并写 `.bak`；回滚靠 tag + `git reset`。
- 本轮不推送、不打 release；只准备发布材料。

## 9. 决策自检（2026-12-09）

**编号对照**：议程 1–9 对应决策 1、2、4、5、6、7、8、9、10；决策 3（运行时/JSON）是议程前置项。

**发现并修正**：

1. 决策 1 的质量门槛写的是 `OutputDebug`，与决策 4 的 `StdOut` 冲突——已改为 `#Warn All, StdOut`。
2. 决策 7 提过 `core/url.ahk` + `core/text.ahk`，两个文件各只有一两个函数，收益低——合并为 `core/text.ahk`（UriEncode/PunctTrim/Truncate），少一个文件。
3. 决策 4 的 `TaskHost` 只有 `Every/After/Cancel/CancelAll`，但按键分发需要并发一次性任务——补 `Once(fn, delay := 0)`，避免同名覆盖丢按键。
4. 决策 2 的文件树没有 `services/caps.ahk`，决策 7 新增了它——属于按测试性拆分的合理补充，已记录。
5. 决策 1 写“`Engine.Instance` 只允许入口/App”，目标实际是**完全删除**——最终门槛改为“任何地方都不出现 `Engine.Instance`”，热键闭包直接捕获服务。
6. 决策 8 的 `platform/system.ahk` 保留剪贴板/进程/代理三个小类，不再拆三个文件——三个类都短，拆开只增加 include 噪音。
7. UI 命令表在决策 4 已定，决策 9 保持同一形状；`SettingsModel` 不直接改写 INI，避免绕过校验。
8. `Send` 是唯一注册的 AHK 内置适配器；`TranslateSelected` 等业务适配器仍保留，否则现有配置全部失效。
9. 配置版本最终定为 `[Meta] Version=2`；迁移是数据迁移，不是代码兼容分支。
10. 告警策略统一为“编译期 StdOut 零告警 + 运行期 WARN 日志/去重 toast/诊断可见”，服务失败不再直接弹窗。

**明确不做（简单有效）**：

- 不引入 DI 容器、事件总线、接口层、类型化属性、Struct、2.1 模块。
- 不改配置格式（仍是 INI），不做 JSON/TOML。
- 不做插件系统（只有 `user.ahk` 注册表）、不做安装器、不做自动拉起。
- 不做 UI 主题框架、不做 GUI 自动化测试、不做 i18n。
- 不为“以后可能用到”预留抽象；每个新文件必须有当前调用方。

**待实测验证**（不阻塞计划，但实现时必须先做）：

- 2.0.33 下 Caps 前缀、key-up、Alt/Win 的真键盘行为。
- `{vk07}` 与 Win 键 `HotIf` 占位是否还需要。
- 动态 `Hotkey()`/`HotIf()` 在 2.0.33 下的注册/注销行为。
- 配置迁移对 LAPTOP/DESKTOP 两份真实配置的结果。
- 冷启动/热重载预算（500ms/200ms）实测。









## 10. 实现状态（2026-12-11）

决策 1–10 已落地，旧入口/旧模块已删除。

- 入口：`capslock2.ahk` 只保留运行时指令、键盘钩子、`#Include lib\bootstrap.ahk`、`App().Start()`。
- 代码树：`lib/core`、`lib/platform`、`lib/services`、`lib/ui`、`lib/app`、`lib/vendor`，`bootstrap.ahk` 是唯一 include 顺序来源。
- 键位：加载期解析 + 适配器注册表；未知/参数不符的条目被禁用并告警；`lib/user.ahk` 是唯一扩展点。
- 输入：HookHost / CapsController / InputService / HotkeyBinder；Caps 状态机有 fake 单测。
- 服务：Managed/Translate/Python 使用 `Result`/`Failure`；Managed 有 `onChanged` 和失败码映射。
- UI：Notifier（含 WARN 日志/去重）、TrayUi、SettingsModel/SettingsUi、KeymapDialog、DiagnosticsUi、ManagedPanelUi、TranslatePopup。
- 配置：`[Meta] Version=2` 迁移、schema 校验、原子保存；两份真实配置迁移 0 警告。
- 测试：`/validate` + 32 个单元/集成测试 + 5 个结构闸门，38 项全过；runner 捕获 `==> Warning:`，任何警告判失败。
- CI：`.github/workflows/tests.yml` 就绪（推送后启用）。
- 已验证：2.0.33 上 `/validate`、38 项检查、带临时配置的启动 smoke、Settings/Diagnostics/Managed/Popup 打开并退出；App 热重载与脚本监控有独立集成测试。
- 性能（2026-12-09）：`App.Start` 31ms（进程内，includes 已加载），`ReloadConfig` 100 次平均 1.1ms、最坏 16ms。
- 真键盘：2026-12-10 用户手动复核通过（未绑定键拦截、锁定态 Esc 只解锁、启动通知和浮窗定位修正后）；自动化子集 32/32 通过；发布冻结，等待明确的发布指令。
- P0 可恢复性修复（2026-12-09）：`Caps+Esc` 暂停后再次按 `Caps+Esc` 或点托盘 Suspend/Resume 恢复；暂停期间普通 Caps 保持原生行为（只切换 CapsLock，不恢复层）；`HookHost` 用 `InProgress` 做健康检查并带 generation 守卫；设置界面改用 `DropDownList.Text`；配置读取失败/空文件只读；`[switch]`/`[meta]` 大小写归一；Admin 提权取消继续非 Admin；`SameProcessSwitch` 真循环。
- B 批次（2026-12-10）：翻译改为 WinHttp 异步 + `TaskHost` 轮询（不再阻塞钩子，500 UTF-8 字节上限、12s 截止、取消旧请求）；剪贴板取词 `try/finally` + 控制台外 `Ctrl+C` 回退；Python 用 `call` 包装并读退出码，非 0 报 `failed`；`Keymap.SendKeyName` 扩到 NumPad/媒体/F13–F24，不可抑制键在加载期给出 advisory；新增 `--safe-mode` 与 `[Basic] PanicHotkey`；`QWindow` 明确本次运行有效；双击锁定不再重放自定义短按；诊断补 uptime/上次重载/配置告警/用户适配器/自启/前台提权/键位告警/安全模式。发布仍冻结。
- C 批次（2026-12-10）：设置窗口 X 销毁 + 未保存确认 + 单例 + 外部改动提示 + Reload 重开；Export 导出当前待保存值，Import 先 probe 并展示 warning 再覆盖；新增 Managed 标签页（进程/任务/服务、Start/Stop、Open UI、校验）；首次运行上手提示 + 自启询问 + PowerToys/CapsLockX/Scancode Map 冲突检测；状态栏改为可复制的多行字段；Pick Window 支持 Esc/右键/15s 取消；托盘与 Managed 面板的启停走 App 命令并统一上报失败。发布仍冻结。
- D-1 中文 UI（2026-12-10）：托盘菜单/tooltip、设置窗口（5 标签）、键位/窗口/托管对话框、诊断、关于、托管面板、翻译弹窗、首次运行提示和常用通知改为中文；INI 键名、适配器名和底层 Win32/COM 错误详情保持原文。发布仍冻结。
- D1 发布材料（2026-12-10）：`assets/screenshots/` 中文界面截图、根目录 `FAQ.md`、README/README-EN 首屏“30 秒上手”与 FAQ 链接；release zip 包含两者。取词调研（本地）：UIA TextPattern 不适合作为主路径，标准 Win32 Edit 可用 `EM_GETSEL` + `WM_GETTEXT` 跨进程取词，建议配合剪贴板兜底。发布仍冻结。
- 取词快速路径（2026-12-10）：`ClipboardService.GetSelectedText` 先读前台标准 `Edit` 的选区（`EM_GETSEL` + `WM_GETTEXT`，100ms 超时），不改写剪贴板；密码框直接拒绝；其他控件回退剪贴板。新增 `tests/unit/clipboard-test.ahk`。

- 可靠性修补（2026-12-10 晚）：`WindowService.IsProcessElevated` 的 `GetTokenInformation` 补上 `advapi32\` 前缀（裸名在部分 Windows 构建上抛“nonexistent function”，会让诊断“前台提权”整行失败）；`Snapshot` 对代理/前台/自启三个外部探针逐项容错，`DiagnosticsUi._Format` 在快照整体失败时仍输出错误面板；`run-tests.ps1` 新增结构闸门，裸 `DllCall` 名字必须能由 kernel32/user32/gdi32/comctl32 解析。
- 质量批次（2026-12-10 晚）：`ConfigWatcher` 的两个定时器改为各查一半（原先两个都调 `Poll()`，每秒重复读配置并把 `lib/` 扫两遍）；安全定时器从 `InputService` 构造器移到 `CapsController`（暂停停止、恢复重启）；双击锁定对 `ToggleCapsLock` 的判定改用注册适配器的 `Name` 而不是匹配原始文本；新增 Managed 面板/Tray 的 UI 冒烟测试（`tests/unit/ui-smoke-test.ahk`），37 项全过。
- 翻译缓存（2026-12-10）：`TranslateService` 增加纯内存 LRU（键 = provider + 语言对 + 原文，只缓存成功结果，命中后移到队尾）；adapter 命中时直接出浮窗、不发请求；`[Trans] CacheSize` 默认 50，0 关闭，缓存不落盘。
- 英文 UI（2026-12-10）：`[Basic] Language=auto|zh|en`（`auto` 跟随 `A_Language`）；字符串以中文原文为 key（`Strings.T("设置...")`），按模块拆成 `strings.ahk` + `strings_settings/panels/app/services.ahk`，缺映射回退中文；托盘菜单项直接绑定命令，语言切换只需重建菜单。已覆盖托盘、设置五个标签与对话框、诊断、关于、托管面板、翻译浮窗、App 通知、服务层告警和错误；INI 键名、适配器名和原始 Win32/COM 错误保持原文。测试校验每条 `T()` 字面量都有英文、无空值、跨模块同 key 译文一致。
- 发布准备（2026-12-11）：从 `dev` 重建 `dist/Capslock2-v3.1.0.zip`（58 个文件，含 5 个 `strings*.ahk`，内容与树一致；哈希与快照状态见 `docs/release-process.md`），`build-release.ps1` 把字符串表加入必含清单；`main` 快照刷新为 `dev` 树、本地 tag `v3.1.0` 重指；CHANGELOG 补齐双语 UI、翻译缓存和质量批次条目。新增静态审计：`lib/` 内除 `strings*.ahk` 外没有绕开 `T()` 的中文字面量。发布仍冻结，未 push/tag/release。`[Basic] Language`、`[Basic] PanicHotkey`、`[Trans] CacheSize` 均已进入设置界面（2026-12-11）。
- 审计修复（2026-12-11，提交 `1120105`/`f3b3a46`/`c6b58bc`/`c15bfc6`）：设置保存改用下拉下标（语言切换不再改写 Proxy/MsgLevel）；导入遵守只读规则并在备份失败时中止；迁移备份失败不再覆盖原文件；Managed 重载保留在飞锁并把结果写回新条目，`sc.exe` 退出码经提权 `cmd` 包装映射为 access_denied/not_found/disabled；键名在配置侧同样归一化；剪贴板还原容错；热键注册错误文案入字符串表；`PanicHotkey` 随重载配置生效；外部改动改为内容快照比较；`Language`/`CacheSize` 进入设置界面。
- 契约修订（2026-12-11）：决策 8 的 Managed/Python 等待方式改写成明确的“有界轮询”——AHK `Sleep` 可被热键/定时器插队，等待期间同一条目保持 `pending` 并返回 `busy`；删除“服务层禁止 Sleep 轮询”与实现不符的表述（`RunWait` 仍禁止）。U-01 的“提权冻结”经实测推翻：`Run("*RunAs")` 的 UAC 等待期间定时器照常触发，只有不泵消息的 `DllCall` 阻塞才会停事件循环。

较大的文件：`settings_gui.ahk` 约 860 行、`config_store.ahk` 约 520 行、`app.ahk` 约 510 行、`managed.ahk` 约 430 行、`tray.ahk` 约 290 行；超过 300 行软门槛，键位对话框已拆出，暂不再拆。