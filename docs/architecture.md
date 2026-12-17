# Capslock2 架构

> 当前实现的架构基线。历史版本见 git history；本文只描述现在必须保持的边界和契约。

## 1. 约束

- AutoHotkey v2，仅 Windows 10 1809+，解释执行，无构建步骤。
- 单进程、单入口；`#Include` 是文本拼接，包含顺序有意义。
- 全部按键绑定来自 `Settings.ini`；键位字符串在加载/保存时解析，按键只调用已注册适配器。
- 不引入安装器、后台服务、遥测、插件系统、DI 容器、事件总线或 2.1 模块。
- 内部 API 可直接调整，不提供 shim/别名；用户可见面只有 INI、键位语法、`lib/user.ahk` 和 CLI。

## 2. 分层与 include

`lib/bootstrap.ahk` 是唯一的 include 顺序来源：

```text
core → platform → services → ui → app → user.ahk
```

- `core/`：纯逻辑，不碰 OS/GUI/钩子/文件；`Result`/`Failure`、schema、keymap 解析、registry、layers、paths、text、JSON。
- `platform/`：Windows/AHK 副作用；clipboard、process、window、WinHTTP、InputHook、autostart。
- `services/`：config、keymap、Caps 状态机、input facade、managed、translate、ai、python。
- `ui/`：strings、notify、tray、settings model/GUI、dialogs、diagnostics、about、managed panel、result popup、AI action menu。
- `app/`：`TaskHost`、`HotkeyBinder`、内置适配器、`App` 组合根。

依赖只向内：`core ← platform ← services ← ui`；`app` 可以依赖全部模块。服务不 include UI，UI 不引用 `App`。

## 3. 组合根与生命周期

`capslock2.ahk` 只负责运行时指令、钩子、`#Include lib\bootstrap.ahk`、`App().Start()`。

`App` 构造并持有对象图：

```text
Notifier → ConfigStore → TaskHost → platform → services → registry → UI → hotkeys → watcher
```

- `Start` 顺序固定：配置路径 → Notifier/Config → 管理员重启（如需）→ TaskHost → platform → services → adapters → UI → hotkeys → timers → autostart → 首次运行检查。
- `ReloadConfig` 只重读配置并重配 notifier/translate/ai/strings，重载 managed/keymap/caps，重新绑定 panic，刷新托盘和 autostart；不重建服务。
- `ReloadScript` 用同一 `--config`/`--safe-mode` 参数重启进程。
- `--safe-mode` 不安装 InputHook/热键、不加载 `user.ahk`、不改 autostart，但保留托盘、设置、诊断和 panic 热键。
- `--config <path>` 或 `%LOCALAPPDATA%\Capslock2\Settings.ini`；没有启动目录 fallback。

## 4. 配置

- `ConfigSchema` 是 `[Basic]`/`[Notify]`/`[Trans]`/`[AI]` 的类型、默认值和校验规则的唯一来源；`Get("Basic", "DoubleTapMs")` 返回类型化值，未知键抛 `ConfigError`。
- `ConfigStore` 负责读取、规范化、原子保存（`.tmp` + `FileMove`）和导入/导出；未知键/段保留并告警，注释不保留。
- 配置文件由 Capslock2 自己按 UTF-8 解析（`IniRead` 会用 ANSI 解码 UTF-8 文件，并且会重排 section），行序决定 `[AI.Action.*]` 的基础菜单顺序（收藏置顶的动作先显示）；`ConfigStore` 单独维护 section 顺序，因为 AHK `Map` 的枚举顺序不是插入顺序。
- `[Meta] Version=2`：`Version` 高于当前程序时只读并告警，避免旧程序覆盖新配置。**不做旧配置迁移**；低版本/无 `Version` 按当前 schema 读取，保存时写入当前版本。
- `ConfigWatcher` 以 1s 轮询配置和 `lib/`，只发出回调；`SettingMonitor`/`ScriptMonitor` 可关闭。配置保存后由 App 防抖重载；脚本变化只提示重载脚本。
- `platform/autostart.ahk` 独立维护 Startup 快捷方式；显式 `--config` 才会更新快捷方式指向。

## 5. 键位与适配器

- `Keymap.Parse` 接受 `Name` / `Name(args)`，返回 `{Ok, Expr, Failure}`。
- `AdapterRegistry` 保存 `{Name, Fn, MinArgs, MaxArgs, Help, Group}`；名字大小写不敏感；未知适配器/参数个数/重复键在加载或保存时被拒绝。
- `KeymapService` 加载时解析每个 `[Keymap]`/`[Keymap_*]`，非法条目禁用并告警；合法条目变成 `Binding`，按应用层预合并并缓存。
- 应用层按 exe 名匹配（小写、去尾部 `.exe`），section 名大小写不敏感；基础层 + 应用层在加载时合并。
- `Send` 是唯一内置的 AHK 函数适配器；其他 AHK 函数必须由用户在 `lib/user.ahk` 注册。
- `[Switch]` 只定义窗口匹配/启动；键位里的 `Window(name)` 才触发。
- `[Managed.<name>]` 的 Kind 为 `process`/`task`/`service`；GUI 保存按 schema 写入。

## 6. 输入

- `HookHost` 独占 InputHook：`vk/sc` 归一化、`+S` 抑制集、generation 守卫；不判断 Caps 状态。
- `CapsController` 是状态机：`Idle`/`Held`/`Latched` + suspended；250ms 短按；`DoubleTapMs` 双击锁定；锁定时 Esc 优先解锁；Alt/Win 前缀；粘键恢复；全屏/桌面判断；滚轮分发。
- `CapsController.StartSafety`/`StopSafety`：500ms 安全定时器，暂停时停止，恢复时重启。
- `InputService` 是 HotkeyBinder 使用的门面，不碰托盘/通知。
- 未绑定的键盘键被吞掉并提示一次；不向应用透传。

## 7. 服务

- 预期失败用 `Result{Ok, Value, Failure}` 表达；编程错误继续抛异常。`App.ReportFailure` 按 failure code 映射 Info/Warn/Error。
- `ManagedService`：只读探测、排队启停、`pending` 防重复、`onChanged` 通知；所有等待有界（进程 5s、服务 30s），不阻塞界面。
- `TranslateService`：MyMemory 请求/响应解析 + 内存 LRU；上限 500 UTF-8 字节；不做自动重试。取词和浮窗在 adapter/UI。
- `AiService`：OpenAI 兼容 `POST {BaseUrl}/chat/completions`；`Build(messages, action)` 接收完整消息序列（首轮 system=动作提示词、user=选中文本，追问追加 user/assistant），每条 user 消息受 `MaxInputChars` 限制；动作可用 `Model`/`MaxTokens`/`Temperature` 覆盖全局参数，空值回退全局，无效值忽略；`Prompt` 为空时按 id 取本地化默认；错误映射成 `auth`/`api_limit`/`too_long`/`provider`/`empty`/`parse`；内存 LRU 只覆盖首轮（键包含有效模型、输出上限、温度和解析后的提示词；追问、重新生成不读写）；不做流式。传输层会把超时、网络错误、HTTP 408/425/429/5xx 标为可重试，adapter 对每次用户请求自动重试一次（约 1 秒后）；第二次失败才进入错误视图，取消或切换动作会丢弃待执行重试且不会重读上下文。提示词历史存 `[AI] PromptHistory`（单行 JSON，最多 10 条），只记录临时提示词，追问不写入；“保存为动作”直接写存储并通知 App 同步配置 watcher；测试连接按表单值构建最小 chat 请求。会话状态（已确认消息、待发/待重试请求、来源窗口句柄、轮次）、异步轮询和弹窗视图在 adapter；`[AI] MaxTurns`（1–20，默认 5，含首轮）限制整段会话。动作按 `Favorite` 先排菜单，其余按文件顺序；`{{app}}`/`{{window}}`/`{{clipboard}}` 只在提示词出现时让 adapter 在动作开始时读取一次并单遍替换（按 `MaxInputChars` 截断，追问沿用），失败后发送新内容会丢弃失败轮次（首轮失败时替换原文）。
- 通用小助手由 `AiAssistant` 适配器启动：不读取选区，用内置的通用系统提示词建立空对话并调用 `AiChatPopup.FocusComposer` 聚焦输入区；首条消息起复用同一请求、追问、停止、失败恢复和轮数上限，但不读写回答缓存。上下文可见性在 adapter 层：原文后插入 `context` 块显示本次带入的应用、窗口标题和剪贴板预览；含 `{{clipboard}}` 且剪贴板非空、未命中缓存时，发送前通过 `App.ConfirmAiContext` 弹出归属来源窗口的确认框并展示动作与这次带入的上下文，取消则不发送。
- 自绘浮窗拖动：翻译结果、动作菜单、输入提示词和 AI 结果/小助手通过 `UiDragSet` 注册顶部标题区矩形；全局 `WM_LBUTTONDOWN` 监视器用 `UiDragMouseDown` 找到顶层窗口，命中后发送 `WM_NCLBUTTONDOWN/HTCAPTION` 启动系统拖动。结果窗在布局时用当前位置校正锚点，手动拖动后的高度变化不会把窗口拉回旧光标位置。
- AI 结果窗防跳：窗口尺寸变化时用 `ai.popup.resize` 同时补间窗口、RichEdit、输入区和页脚，并逐帧重绘窗口及子控件，避免快速移动留下旧位置的控件残影；重新生成/重试、发送、停止、收起/展开原文、Esc 取消或聚焦输入区后，窗口从光标锚点切换为左上角固定锚点，后续高度变化不再挪动标题栏。未交互时仍围绕光标锚点做动画，拖动后继续以实际位置为锚点。
- `PythonService`：`Python` 空则 not_configured；`PythonTimeout` 1–300s；临时文件 `finally` 清理；输出封顶。
- `HttpClient` 用 WinHTTP，`BeginGet`/`BeginPost`/`Poll` 异步；POST 体按 UTF-8 字节发送，响应按 `ResponseBody` 原始字节解码（OpenAI 兼容服务的 `Content-Type` 没有 charset，`ResponseText` 会按 Latin-1 解出乱码）；代理模式只影响 Capslock2 自己的请求；安全通道握手失败（如 `0x80072F7D`）时自动改用 TLS 1.2 重试一次。

## 8. UI 与语言

- `Notifier` 实现 `Reporter`；Warn/Error 写日志、按消息去重、非模态 toast；诊断读取最近 WARN/ERROR。
- `TrayUi` 通过命令 `Map` 调用 App；UI 不持有 `App`。
- `SettingsModel` 负责读取/校验/应用；`SettingsGui` 只做视图；键位/窗口/托管对话框各自校验。
- `SettingsGui` 保存 = 校验 → `ConfigStore.Replace` → Save → `App.ReloadConfig`；导入/导出保留 `.bak`。AI 页的测试连接用表单当前值异步请求（不保存、不要求先启用），清空缓存清内存 LRU，清空提示词历史直接写盘并同步当前窗口的外部修改基线；AI 页的“最多轮数”校验 1–20 并写入 `[AI] MaxTurns`。AI 动作编辑可设提示词、单动作的模型/最大输出/温度及置顶，校验范围并保存到 `[AI.Action.*]`。
- `DiagnosticsUi` 接收 `Snapshot`；`ManagedPanelUi` 自带刷新定时器；`ResultPopup` 只负责翻译结果（DPI 感知、按需滚动条；关闭/取消时通知 adapter 取消在途请求）。AI 结果改用独立的 `AiChatPopup`：它在 RichEdit 控件里渲染整段对话，头部显示 `AI` 标记、动作名和“第 n/m 轮”，第二行工具栏为重新生成/重试、复制回答、复制全部，长原文可折叠；底部是内联聊天输入区（多行 Edit + 发送按钮），支持 Enter 发送、Shift+Enter 换行，超过两行显示滚动条；生成中/允许发送时按钮在“停止”/“发送”之间切换，失败后可直接发送新内容丢弃失败轮次或重试，达到轮数上限时输入区显示“已达上限”。弹窗只接收 adapter 传来的视图（会话 id、轮次、状态、块列表）和回调，本身不发起请求；结果窗显示期间用临时 `$^Enter` 聚焦输入区，输入框获得焦点时通过回调结束 Caps 层，并暂停全局 `$Esc`、改由 Edit 的消息处理，页脚提示随焦点和状态切换；关闭且此前处于激活状态时把焦点还给来源窗口。 视图的 `Assistant` 模式会隐藏空对话的轮次徽标，把全部用户消息渲染为右对齐的 `ask` 块（标签“你”），并用“输入消息…”占位；`context` 块作为弱化样式的上下文摘要渲染，不进入复制全部。
- `AiChatPopup` 使用原生 `RICHEDIT50W`（Msftedit.dll），用 RTF 写入预换行的文本块以保留字体、颜色和段落对齐；64 位下 RichEdit 的 `EDITSTREAM` 结构按 4 字节布局（回调指针在 `A_PtrSize + 4`），回调逐段送出全局缓冲区并以 0 表示成功。窗口高度按与 RTF 一致的行距估算，超出时用 `EM_SETSCROLLPOS` 定位到最新回答/当前追问。
- `ActionMenu` 是 Caps+S 的非激活窗口（`WS_EX_NOACTIVATE`，点了不抢焦点），置顶动作优先显示并带 `★`，其余按文件顺序；顶部是 `AI` 标记、“动作”标题和关闭按钮，最多显示 9 行动作，超出时滚轮滚动并显示细位置条，底部固定“输入提示词…”行与键盘提示；方向键/Home/End/PageUp/PageDown/Enter 通过临时热键操作，鼠标一移动就切回鼠标悬停；关闭由 Esc、点击窗口外或 30s 超时触发。`PromptDialog` 是唯一会抢焦点的独立输入窗，现在用于菜单的“输入提示词…”行和自定义提示词；顶部显示标题与“将作为系统提示词发送给模型”的说明，选择在它打开前就已读出；Enter 经 Edit 自身的 `WM_KEYDOWN` 处理，避免干扰输入法；支持 `Ctrl+↑/↓` 翻阅 `[AI] PromptHistory`，并有“保存为动作”小窗。追问不再打开它，而是在结果窗底部内联输入。
- 浮层共用 `UiTheme`（颜色/圆角/面板宽度/动画时长）、`UiPlacement`（光标与显示器、屏幕中上/上下翻转定位、对话框相对 owner 居中）、`UiText`（用控件实际字体的 GDI 文本测量）与 `UiMotion`（淡入、缓动 tween；通过 `TaskHost` 计时，并遵守系统“显示动画”设置）。`Notifier` 的 toast 最多 3 条，按光标所在显示器从右下角堆叠，滑入/滑出；悬停暂停该条倒计时、点击提前关闭；`ResultPopup` 与 `AiChatPopup` 宽度固定、高度围绕稳定锚点做动画；`PromptDialog` 也淡入；`SettingsGui` 的子对话框都带 owner 并居中，按 Esc 关闭、单行输入框中按 Enter 确认；设置窗首次按光标所在显示器居中，本次运行内记住上次位置，重载时在原位置用新配置重建窗口而不闪。
- 深色界面由 `UiDark` 和 `UiDialog` 负责：`App.Start` 初始化 uxtheme 的 `SetPreferredAppMode`/`FlushMenuThemes`，`UiDark.Apply`/`AfterShow` 再为每个窗口设置 DWM 深色标题栏、`SetWindowTheme` 控件主题、`ListView` 颜色消息和深色编辑框背景；这些非公开接口不可用时只保留深色背景的降级。Windows 11 23H2 的深色 `ListView` 表头只改背景不改字色，因此 `UiDark` 会子类化 ListView，在表头 `NM_CUSTOMDRAW` 的 item prepaint 阶段设置浅色文字。`UiDialog.Confirm`/`Input` 用 owner、禁用 owner 和 `WinWaitClose` 实现带返回值的模态确认/输入，替代设置流程与首次运行中的系统 `MsgBox`/`InputBox`。因 Windows 11 23H2 会为 `DarkMode_Explorer` 复选框画黑字，基础页复选框保留默认深色样式；需要显式深色框的 AI 启用项、AI 动作对话框和代理编辑窗复选框，使用窄深色框加独立可点击文字，避免标签遮挡或黑字。
- 取窗口使用点击穿透的全屏遮罩、第二行显示目标窗口标题/进程名的提示窗，以及四条临时边框窗（优先用 `dwmapi\DwmGetWindowAttribute` 的真实外框）高亮将要选中的窗口；选择由临时鼠标热键（`HotkeyBinder.TempBind`）捕获，不隐藏设置窗。托管面板刷新只增删尾部行，诊断刷新通过 Edit 消息保留首个可见行。
- 启动时关闭了 AHK 默认的窗口/控件延迟（`SetWinDelay(-1)`、`SetControlDelay(-1)`），避免结果窗更新与对话框切换时自带 100ms/20ms 的停顿。
- `[Basic] Language=auto|zh|en`；中文是翻译 key，`Strings.T("...")` 返回英文映射或原文；INI 键名、适配器名、RegEx、路径和原始 Win32/COM 错误不翻译。适配器 help 在启动时注册，语言切换需重载脚本。

## 9. 并发、错误与告警

- `TaskHost` 是唯一 `SetTimer` 入口；`HotkeyBinder` 是唯一 `Hotkey`/`HotIf` 入口。
- 耗时/可重入工作走 `tasks.After(0, ...)` 或后台轮询；不在钩子回调里 `Sleep`。
- 全局 `OnError` → `Reporter.Error`；永不弹模态错误框。
- `#Warn All, StdOut`；runner 发现 `==> Warning:` 即失败。

## 10. 测试与发布

- `tests/run-tests.ps1`：`/validate` + 34 个单元/集成测试 + 4 个结构闸门 = 39 项。
- 单测在 `tests/unit/`，用 `tests/lib/harness.ahk` + `assert.ahk`；假 clock/hook/keymap/window/tasks/process/HTTP。
- 结构闸门：`TaskHost` 是唯一 `SetTimer`、`HotkeyBinder` 是唯一 `Hotkey`/`HotIf`、禁止 `RunWait`、裸 `DllCall` 必须能由 kernel32/user32/gdi32/comctl32 解析。
- UI/AI 回归：`adapters-test` 覆盖瞬时错误自动重试一次、重试耗尽后的错误视图、取消与上下文确认不重复、翻译窗 Esc/关闭取消；`platform-test` 覆盖可重试失败标记；`ui-smoke-test` 用隐藏窗口检查 AI 结果窗的锚点/高度动画和逐帧重绘调用（像素级残影仍在手工冒烟确认）。
- `tools/build-release.ps1` 生成 release zip；不自动 tag/push。发布快照是 `main` 上新增的一个 release commit（tree 来自 `dev`），保留之前的 release 历史；细节见 `AGENTS.md`。

## 11. 手工冒烟

真实键盘行为无法由合成输入覆盖，发布前至少检查：

- 首次运行提示、auto-start 询问和冲突检测。
- Caps 按下/松开、短按、双击锁定；锁定态 Esc 只解锁。
- Alt/Win 前缀，Caps+Esc 暂停/恢复。
- 未绑定键被吞掉且提示一次。
- 设置窗口及其子对话框、键位窗、诊断、托管面板和关于窗口的深色外观；设置窗打开/保存/原地重载、子对话框 Esc/Enter/初始焦点、取窗口高亮与点选、诊断滚动保持、托管面板刷新、翻译浮窗。
- 通知：多条堆叠、悬停暂停、点击关闭、超长文本截断；提示词窗淡入后输入法仍正常。
- 连续打开 Caps+S 动作菜单两次：顶部的 `AI` 标记/“动作”标题、底部提示与“输入提示词…”行位置正确，方向键/Home/End/PageUp/PageDown/Enter/滚轮/Esc 仍有效；连续使用两次取窗口：左键选择与 Esc/右键取消仍有效。
- AI 输入窗：标题/说明与“发送”按钮正常，`Ctrl+↑/↓` 翻阅最近 10 条历史；清空历史后不再出现；“保存为动作”校验标签/保留 ID/重复 ID 后，动作立即出现在菜单里且当前提示词不自动发送；结果窗“重新生成”绕过缓存且不写缓存。
- AI 结果窗：头部动作名、轮次徽标、重试/重新生成/复制回答/复制全部、折叠原文与页脚提示均可见；长原文默认折叠且复制全部仍包含完整原文；底部内联输入区可用鼠标聚焦输入，`Ctrl+Enter` 可在未聚焦时聚焦输入区，Enter 发送、Shift+Enter 换行；输入框聚焦时 Caps 层释放，Esc 关闭/取消；生成中按钮变为“停止”，可点击或按 Esc 取消，失败后可直接输入新内容发送并丢弃失败轮次（首轮失败时替换原文），重试仍原样重发；输入超过两行显示滚动条，达到上限后输入区显示“已达上限”；关闭结果窗后再次使用从新会话开始，关闭时焦点回到来源窗口。
- AI 小助手与上下文：`Caps+B` 打开空对话并自动聚焦输入区；不读取选区；首条消息后多轮、停止、重试和轮数上限正常；关闭后重开是空对话。动作使用 `{{app}}`/`{{window}}`/`{{clipboard}}` 时结果窗出现上下文摘要；使用非空 `{{clipboard}}` 且未命中缓存时先弹出确认，取消不发送，确认后请求继续；确认框归属来源窗口。
- 浮窗拖动：翻译结果、AI 结果/小助手、输入提示词、动作菜单都能按住顶部标题区拖动；拖到别处后请求返回、窗口高度变化时不会跳回原位置；标题里的按钮、文本选择区和动作行点击不受影响。
- 结果窗防跳：AI 结果窗点击重新生成/重试、发送或收起原文后标题位置不跳，等待回答及回答到达时窗口、正文和底部输入区平滑变化，动画结束后底部无旧控件残影；翻译结果窗高度变化仍平滑；动作菜单、输入提示词窗为固定尺寸。
- AI 自动重试：断网、HTTP 503/429 或超时后结果窗保持“正在生成…”并在约 1 秒后自动重试一次；第二次失败才出现错误与“重试”，等待重试期间 Esc/停止仍可取消；使用 `{{clipboard}}` 时重试不再弹出确认、不再重读剪贴板。
- 设置 → AI：“测试连接”用表单当前值（未保存也可）得到成功或失败反馈；“清空缓存”清内存 LRU；“清空提示词历史”后直接保存设置不再被误判为外部修改；“最多轮数”超出 1–20 时保存被拦截；动作的模型/最大输出/温度校验和置顶排序正常。
- AI：设置 → AI 启用并保存、`Caps+S` 菜单（点击/`Esc`/点窗口外）、动作增删与排序、`Caps+S` 后取词、上下文占位符、长回答滚动、`Esc` 取消在途请求、401/额度不足的错误文案、缓存命中、关掉 AI 后的提示、`Caps+B` 小助手、上下文摘要与剪贴板确认。
- `Caps+Alt+S` Python 冒烟；`Caps+T` 取词/翻译（含密码框拒绝和翻译中 Esc/关闭取消请求）。
