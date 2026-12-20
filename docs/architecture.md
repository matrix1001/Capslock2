# Capslock2 架构

> 当前实现的架构基线。历史版本见 git history；本文只描述现在必须保持的边界和契约。

## 1. 约束

- AutoHotkey v2，仅 Windows 10 1809+；源码解释执行，无构建步骤，发布时另用 Ahk2Exe 编译便携 EXE。
- 单进程、单入口；`#Include` 是文本拼接，包含顺序有意义。
- 全部按键绑定来自 `Settings.ini`；键位字符串在加载/保存时解析，按键只调用已注册适配器。
- 不引入安装器、后台服务、遥测、插件系统、DI 容器、事件总线或 2.1 模块。
- 内部 API 可直接调整，不提供 shim/别名；用户可见面只有 INI、键位语法、`lib/user.ahk` 和 CLI。

## 2. 分层与 include

`lib/bootstrap.ahk` 是唯一的 include 顺序来源：

```text
core → platform → services → ui → app → user.ahk
```

- `core/`：纯逻辑，不碰 OS/GUI/钩子/文件；`Result`/`Failure`、schema、keymap 解析、registry、layers、paths（含脚本/EXE 两态的启动命令）、text、JSON。
- `platform/`：Windows/AHK 副作用；clipboard、process、window、WinHTTP、InputHook、autostart。
- `services/`：config、keymap、Caps 状态机、input facade、managed、translate、ai、python、launcher 搜索/应用目录。
- `ui/`：strings、notify、tray、settings model/GUI、dialogs、diagnostics、about、managed panel、result popup、Markdown→RTF、AI chat popup、AI action menu、Caps 启动器。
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

- `ConfigSchema` 是 `[Basic]`/`[Notify]`/`[Trans]`/`[AI]`/`[WebSearch]`/`[FileSearch]`/`[ClipboardHistory]`/`[Palette]` 的类型、默认值和校验规则的唯一来源；`Get("Basic", "DoubleTapMs")` 返回类型化值，未知键抛 `ConfigError`。`[WebSearch]` 的 `g`/`b`/`bd`/`gh` 是网页搜索 URL 模板，`{}` 为查询占位符，默认内置 Google/Bing/百度/GitHub，空值禁用。`[FileSearch]` 的 `Enabled` 开关文件名搜索，`Dirs` 为空时使用桌面/文档/下载，否则使用分号或竖线分隔的目录，支持 `%VAR%`；`Exclude` 用同样分隔，按目录名或绝对路径前缀排除，默认含常见开发目录。`[ClipboardHistory]` 的 `Enabled` 与 `Limit` 控制默认开启的纯文本历史。`[Snippet.*]` 和 `[LauncherCommand.*]` 是由 `ConfigStore.GetSnippets`/`GetCustomCommands` 解析的动态段，随其他原始段一起保留与保存。`[Palette]` 的 `Pinned`/`Recent` 只存启动器条目 ID 的单行 JSON 数组，`Position` 只在用户手动拖动窗口后保存屏幕坐标 `[x, y]`，`Renderer`（`auto`/`canvas`/`classic`，默认 `auto`）用于选择新旧结果行渲染器，不存标题或剪贴板内容。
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
- Caps 启动器：`LauncherAppScanner` 合并开始菜单/桌面 `.lnk`、`shell:AppsFolder`（UWP/MSIX/注册应用）与 App Paths 别名，按目标/名称去重；应用扫描结果按 5 分钟缓存并由启动后延迟任务预热。`LauncherFileIndex` 按 `[FileSearch]` 的根目录分块扫描文件名和父路径（默认桌面/文档/下载，隐藏/系统/重解析目录跳过，最多约 3 万项），`Exclude` 按目录名或绝对路径前缀跳过常见开发目录；待用条目在下一轮扫描完成后替换，重建期间旧快照仍可搜索。索引在内存中缓存约 5 分钟并可由 UI 查询，并公开状态、条目数、待用数量和最近完成时间；查询中的 `ext:` / `in:` 由 `LauncherSearch.ParseFileQuery` 解析，只过滤文件结果；文件行带 Shell 图标路径，`LauncherUi` 以有界缓存加载真实文件图标，维护本次运行的最近打开文件并在后续搜索中加权；索引重建时页脚显示提示。结果与普通条目一起排序，但永远不读文件内容。`LauncherCatalog` 生成应用、窗口、命名/快速窗口、命令、自定义命令、AI、托管、文本片段和当前应用有效键位（`KeymapService.EffectiveBindings`）的统一条目；自定义命令经 `[LauncherCommand.*]` 配置，程序与参数分开保存，执行时只加引号/提权前缀，不经 shell。`LauncherSearch` 做分词、完全/前缀/子串/英文首字母/单次编辑距离匹配和最近/固定/收藏加权，并用 `MatchHint` 为别名、缩写或近似匹配生成短提示；`HomeGroups` 提供固定/最近/已打开窗口的分组数据，在没有固定项和最近项时给出常用命令建议。`ClipboardHistory` 通过 `OnClipboardChange` 监视纯文本复制，去重并把最近项保存在 `%LOCALAPPDATA%\Capslock2\clipboard-history.json`；运行期暂停只停止新增记录，历史仍可搜索。收藏条目与普通历史分开存储，不占普通上限、不被自动淘汰或清空，搜索评分优先；旧文件格式（顶层字符串数组）会在读取时自动迁移，首次保存写成带 `Version`/`Items`/`Favorites` 的对象。平台层 `ClipboardService.SuppressHistory` 让取词/片段粘贴的临时剪贴板操作不进入历史。`LauncherTools` 提供 UTF-8 人民币大写（字符串算术、四舍五入到分）、无 `eval` 的递归下降算式解析、长度/重量/温度/数据量/时间单位换算和显式网页前缀结果；网页 URL 模板来自 `[WebSearch]`，纯数字/算式/换算结果以 `Kind=tool` 位于普通结果之前，`Enter` 复制、`Ctrl+K` 提供额外复制动作，显式网页前缀则作为独占的 `direct` 项。`LauncherUi` 是获得焦点的搜索浮层（普通 `Edit`，IME 组合期间不拦截按键），隐藏模式供测试使用；它按来源窗口所在显示器定位、让最大面板中心位于工作区中线略上方，按结果数量收缩/展开窗口并在底部保持页脚，首页用不可选的分组标题行，搜索时改为统一列表。旧版 `classic` 渲染器按 `RowKey`/`StateKey` 缓存并逐控件重绘（包括图标 Picture）；选中行重绘也必须刷新图标，否则透明 HICON 会随高亮变化消失。默认（`auto` 且未检测到屏幕阅读器）使用 `canvas` 渲染器：在结果区域创建一个 `Text` 子控件，其 WndProc 由 `SetWindowLongPtr` 接管：`WM_PAINT` 走内存 DC + `BitBlt`，`WM_ERASEBKGND` 返回非零，`WM_LBUTTONDOWN` 按行高做命中并调用 `_ClickIndex`；`_RenderCanvas` 比较每个 slot 的 `StateKey`/`DisplaySubtitle`/图标状态，用 `InvalidateRect` 只失效变化行后 `UpdateWindow`，`GetUpdateRect` 把重绘限制在 clip 区域。整个启动器的子控件从 `classic` 的 73 个降到 `canvas` 的 18 个，结果行自身 0 个子控件；搜索框仍是原生 Edit，IME 组合保护不变。`[Palette] Renderer=auto|canvas|classic` 控制切换，其中 `auto`（默认）在 Windows 报告有屏幕阅读器运行时通过 `SystemParametersInfo(SPI_GETSCREENREADER)` 自动改用逐控件的 `classic` 渲染，让辅助技术能读取每行；显式 `canvas` 可强制新渲染，显示异常时可改 `classic` 重载脚本。`WM_KEYDOWN` 处理导航键；鼠标悬停由 `WM_MOUSEMOVE` 即时更新（90ms 焦点轮询只作兜底和失焦关闭），点击、滚轮与右键由消息/计时器路径处理，结果多时显示细滚动条。顶部空白和 Caps 键帽通过 `UiDragSet` 注册为原生标题拖动区；拖动结束后保存 `[Palette] Position`，下次打开校验仍在可用显示器后恢复；`resetLauncherPosition` 命令与托盘入口清除该值并恢复自动居中。`Ctrl+K` 进入动作子页，搜索框保持可编辑以过滤动作，固定项提供上移/下移项，窗口提供最大化/还原、移到显示器 N、关闭等动作，剪贴板提供收藏/取消收藏，`Esc` 或点击表头返回并恢复原查询、选中项和滚动位置；执行命令/自定义命令/AI/托管/键位/片段前关闭窗口、恢复来源窗口再调用原适配器；选择应用窗口/命名窗口/快速窗口则直接切换或启动。`LauncherUi.ActivateRow` 与 `ActivatePinnedSlot` 共用执行路径，`PalettePin(N)` 按当前可用固定项顺序执行第 N 项，缺失/越界/禁用只提示不执行。固定、最近和手动窗口位置保存在 `[Palette]` 并通知 App 同步 watcher。不改变 AI/翻译原取词逻辑，也不自动读取选中文本。本轮决定保留 classic：它既是屏幕阅读器自动回退（`Renderer=auto`），也是显示异常的兼容开关；在具备逐行 UIA/读屏实测之前不删除。
- **启动器快捷键、模板与管理页**：`LauncherActions` 统一执行片段/自定义命令；`LauncherSnippets.Expand` 展开 `{{date}}`/`{{time}}`/`{{datetime}}`/`{{clipboard}}` 及日期时间自定义格式，`RunCustomRow`/`RunCustomEntry` 在启动前对 `Arguments` 同样单次展开。`LauncherShortcuts` 管理基础层 `[Keymap]` 中指向某个 `Snippet(ID)`/`LauncherCommand(ID)` 的行：键列表、替换、清除和冲突检测；设置页列表显示快捷键列并提供捕获对话框，改动先进入 `_keymapPending` 再随正常保存落盘，应用覆盖层不变。`BuiltinAdapters` 还新增 `PalettePin(N)`；`LauncherUi.ActivatePinnedSlot` 按当前可用固定项顺序定位并复用 `_ActivateRow` 执行。设置窗口新增“启动器”页，由 `SettingsModel` 读取、验证并应用 `[Snippet.*]`、`[LauncherCommand.*]`、`[FileSearch]` 和 `[ClipboardHistory]`；创建后的动态段 ID 只读。设置窗口改为左侧 `ListView` 分类导航（`-Hdr`、`LV0x10000` 双缓冲）和右侧内容区：`_Add` 把页面控件的 x 坐标平移到内容区并记录到 `_pageControls`，`_SelectPage` 统一切换显隐，活动项带 `●` 标记；窗口设计尺寸为 760×500，右侧每页显示标题、说明和细线卡片框架（页面控件 x 偏移 170、y 偏移 20），标题以 `*` 标记未保存改动。启动器页用不与子控件关联的 `Tab3` 作为四个管理区的分段页签，由 `_ShowLauncherSection` 手动切换；文件索引状态和剪贴板收藏/暂停状态每 500ms 刷新；剪贴板收藏另有清空入口，清空历史保留收藏。`UiTheme` 提供统一的字号/间距/导航尺寸/对话框按钮 token；`UiSurface.Round` 在 Windows 11 走 DWM 圆角，旧系统回退 `WinSetRegion`；启动器 `_RedrawControl` 使用 `RDW_INVALIDATE | RDW_UPDATENOW`（去掉 `RDW_ERASE`）以减少 hover 重绘闪烁。全局 ListView 使用 `LVS_EX_DOUBLEBUFFER`。`LauncherUi.Show` 包住 `_Show`：显示过程中任何异常都会经 `_Close` 清理窗口、消息钩子、定时器与控件引用后重抛；`_Close` 在 `Destroy()` 前先清空 `_gui` 与其他控件引用，外部销毁 Gui/子控件的残留状态会被忽略并在下次 Show 重建。`CapsController._RunAction` 的 error.log context 记录 `e.File:e.Line` 以定位后续异常。
- 自绘浮窗拖动：翻译结果、动作菜单、输入提示词和 AI 结果/小助手通过 `UiDragSet` 注册顶部标题区矩形；全局 `WM_LBUTTONDOWN` 监视器用 `UiDragMouseDown` 找到顶层窗口，命中后发送 `WM_NCLBUTTONDOWN/HTCAPTION` 启动系统拖动。结果窗在布局时用当前位置校正锚点，手动拖动后的高度变化不会把窗口拉回旧光标位置。
- AI 结果窗防跳：窗口尺寸变化时用 `ai.popup.resize` 同时补间窗口、RichEdit、输入区和页脚，并逐帧重绘窗口及子控件，避免快速移动留下旧位置的控件残影；重新生成/重试、发送、停止、收起/展开原文、Esc 取消或聚焦输入区后，窗口从光标锚点切换为左上角固定锚点，后续高度变化不再挪动标题栏。未交互时仍围绕光标锚点做动画，拖动后继续以实际位置为锚点。
- `PythonService`：`Python` 空则 not_configured；`PythonTimeout` 1–300s；临时文件 `finally` 清理；输出封顶。
- `HttpClient` 用 WinHTTP，`BeginGet`/`BeginPost`/`Poll` 异步；POST 体按 UTF-8 字节发送，响应按 `ResponseBody` 原始字节解码（OpenAI 兼容服务的 `Content-Type` 没有 charset，`ResponseText` 会按 Latin-1 解出乱码）；代理模式只影响 Capslock2 自己的请求；安全通道握手失败（如 `0x80072F7D`）时自动改用 TLS 1.2 重试一次。

## 8. UI 与语言

- `Notifier` 实现 `Reporter`；Warn/Error 写日志、按消息去重、非模态 toast；诊断读取最近 WARN/ERROR。
- `TrayUi` 通过命令 `Map` 调用 App；UI 不持有 `App`。
- `SettingsModel` 负责读取/校验/应用；`SettingsGui` 只做视图；键位/窗口/托管对话框各自校验。
- `SettingsGui` 保存 = 校验 → `ConfigStore.Replace` → Save → `App.ReloadConfig`；导入/导出保留 `.bak`。AI 页的测试连接用表单当前值异步请求（不保存、不要求先启用），清空缓存清内存 LRU，清空提示词历史直接写盘并同步当前窗口的外部修改基线；AI 页的“最多轮数”校验 1–20 并写入 `[AI] MaxTurns`。AI 动作编辑可设提示词、单动作的模型/最大输出/温度及置顶，校验范围并保存到 `[AI.Action.*]`。
- `DiagnosticsUi` 接收 `Snapshot`；`ManagedPanelUi` 自带刷新定时器；`ResultPopup` 只负责翻译结果（DPI 感知、按需滚动条；关闭/取消时通知 adapter 取消在途请求）。AI 结果改用独立的 `AiChatPopup`：它在 RichEdit 控件里渲染整段对话，头部显示 `AI` 标记、动作名和“第 n/m 轮”，第二行工具栏为重新生成/重试、复制回答、复制全部，长原文可折叠；底部是与启动器一致的扁平输入区（`[Caps]` 徽标 + 输入文字，单行可见的 Edit，无发送/关闭/清除按钮）；独立结果窗仍使用自己窗口的原生 Edit，不用启动器的 HWND，只共用这套视觉与几何规则（36 逻辑像素高、1 行可见、文本/光标用 `UiText.CenterEditText` 垂直居中）。支持 Enter 发送、Shift+Enter 换行，输入超过一行显示滚动条；生成中按 Esc 取消，失败后可直接发送新内容丢弃失败轮次或重试，达到轮数上限时输入区显示“已达上限”。弹窗只接收 adapter 传来的视图（会话 id、轮次、状态、块列表）和回调，本身不发起请求；结果窗显示期间用临时 `$^Enter` 聚焦输入区，输入框获得焦点时通过回调结束 Caps 层，并暂停全局 `$Esc`、改由 Edit 的消息处理，页脚提示随焦点和状态切换；关闭且此前处于激活状态时把焦点还给来源窗口。 视图的 `Assistant` 模式会隐藏空对话的轮次徽标，把全部用户消息渲染为右对齐的 `ask` 块（标签“你”），并用“输入消息…”占位；`context` 块作为弱化样式的上下文摘要渲染，不进入复制全部。
- `AiChatPopup` 使用原生 `RICHEDIT50W`（Msftedit.dll），用 RTF 写入预换行的文本块以保留字体、颜色和段落对齐；64 位下 RichEdit 的 `EDITSTREAM` 结构按 4 字节布局（回调指针在 `A_PtrSize + 4`），回调逐段送出全局缓冲区并以 0 表示成功。窗口高度按与 RTF 一致的行距估算，超出时用 `EM_SETSCROLLPOS` 定位到最新回答/当前追问。
- `ActionMenu` 是 Caps+S 的非激活窗口（`WS_EX_NOACTIVATE`，点了不抢焦点），置顶动作优先显示并带 `★`，其余按文件顺序；顶部是 `AI` 标记、“动作”标题和关闭按钮，最多显示 9 行动作，超出时滚轮滚动并显示细位置条，底部固定“输入提示词…”行与键盘提示；方向键/Home/End/PageUp/PageDown/Enter 通过临时热键操作，鼠标一移动就切回鼠标悬停；关闭由 Esc、点击窗口外或 30s 超时触发。`PromptDialog` 是唯一会抢焦点的独立输入窗，现在用于菜单的“输入提示词…”行和自定义提示词；顶部显示标题与“将作为系统提示词发送给模型”的说明，选择在它打开前就已读出；Enter 经 Edit 自身的 `WM_KEYDOWN` 处理，避免干扰输入法；支持 `Ctrl+↑/↓` 翻阅 `[AI] PromptHistory`，并有“保存为动作”小窗。追问不再打开它，而是在结果窗底部内联输入。
- 启动器到 AI 小助手的同窗交接：`LauncherUi._RefreshResults` 在查询非空、无本地结果、不是文件过滤查询且 `ai.Enabled()` 时追加 `aiask:` 候选行（`AiPromptSend=true`）；普通 Enter 或 `Ctrl+Enter`（`_IsAskAiShortcut` 检测 Ctrl、非 Shift/Alt）都走 `_AskAiQuery`。生产 App 把同一个 `AiChatPopup` 作为可选参数注入 `LauncherUi`；`_StartLauncherChat` 不关闭窗口，而是保存搜索查询/选中/滚动，隐藏 Launcher 页面子控件（保留共享输入 Edit）并停止其滚轮绑定，然后 `AiChatPopup.AttachEmbedded` 把聊天控件创建到 Launcher 的 Gui（宽度 600 逻辑像素），再调用 `AiAssistant(query, "send")`。搜索 `Edit` 本身也通过布局的 `Edit`/`EditX`/`EditW`/`EditH`/`EditDY` 字段交给聊天，`AiChatPopup` 不再创建第二个 composer `Edit`；它保持多行样式但只显示一行，文本和光标用 `UiText.CenterEditText` 的 `EM_SETRECT` 垂直居中。Launcher 的 `Change`/`Focus`/`LoseFocus` 和消息回调按 `_mode` 路由给聊天，`_Dismiss` 跳过共享 `Edit`，因此退出聊天不会销毁搜索控件。搜索态不再创建清除/关闭按钮；嵌入聊天隐藏自己的边框、底色和发送按钮，直接沿用搜索框的边框、底色与 `Caps` 键帽，`_SyncSharedSearchChrome` 让这三者跟随共享 `Edit` 的 y 坐标。因此搜索和聊天是同一个输入栏样式（`Caps` 徽标 + 输入文字），没有额外的 × 或发送按钮；Enter 发送、Shift+Enter 换行、Esc 关闭/取消仍由现有键盘路径处理。`_StartLauncherChat` 把搜索输入框的屏幕顶部 `_chatInputTop`、边距和输入框高度通过 `AttachEmbedded` 的布局参数传给 `AiChatPopup`；后者在嵌入模式用与 Launcher 相同的 padding/高度布置 composer，`_ApplyLayout` 记录 `_composerY` 并通过 `OnAiChatLayout` 通知宿主。宿主令 `targetY := _chatInputTop - composerY`，让窗口直接处于最终几何，输入框的屏幕矩形保持不变。嵌入单行高度的 composer 通过 `EM_SETRECT` 设置上下 inset，使文本和光标在输入框内垂直居中。嵌入布局的 `InputTop` 还用于限制 RichEdit 高度（`_ApplyLayout` 按输入框上方可用高度上限裁 maxRichH，对话区内部滚动；空间不足时仍保留至少 20 逻辑像素的对话区，然后宿主把窗口顶边限制在工作区内）。因此保存位置太靠上时，先压缩对话区；若仍容不下聊天标题和输入栏，窗口会下移，输入框不再保持原位。没有保存位置时启动器让搜索输入框的中心对准工作区垂直中心（`placedY := Round(workTop + workHeight / 2 - topPad - headerH / 2)`，仅当最大结果列表会超出工作区时再上移），保存位置仍优先。嵌入模式下 `_Dismiss` 只销毁聊天控件并通知宿主，不销毁 Launcher 窗口；宿主收到通知后直接 `_Close(true)` 关闭整个 Launcher，不再退回搜索。Esc 先走聊天的 `_OnEsc`；生成中 Esc 仍先取消请求（取消后若无已确认回答，会话结束并直接关闭；否则留在对话中）。嵌入首次布局时，`AiChatPopup._NotifyEmbeddedLayout` 不再移动任何控件，只把 `Intro: true` 交给宿主；宿主把窗口一步移到最终几何，然后用 `UiSurface.ClipTop` 给顶层窗口设置带圆角的窗口 region，使其可见上边界逐帧从旧窗口顶移到最终顶边（`MorphMs := 260`，缓动由 `UiMotion.Tween` 做，经过时间改用 QPC），期间不移动任何原生子控件、不重排。后续布局变化才插值低位控件；每帧执行整窗重绘，附件失败或异常回退时才走 `_RestoreLauncherAfterChat` 恢复搜索视图。`LauncherUi._Close` 在聊天模式下调用聊天 `_Dismiss(true)` 结束会话。未注入聊天面板时保留旧的“关闭启动器后调用 `AiAssistant(query, "send")`”回退路径。`AiAssistant` 适配器还支持单参数 `AiAssistant(query)`，通过 `AiChatPopup.PrefillComposer` 只预填 composer 不发送（供手动调用；启动器候选行已改为直接发送）。两条启动器路径都不读选区/剪贴板/窗口上下文，也不使用缓存；AI 关闭时不显示候选行。
- 浮层共用 `UiTheme`（颜色/圆角/面板宽度/动画时长）、`UiPlacement`（光标与显示器、屏幕中上/上下翻转定位、对话框相对 owner 居中）、`UiText`（用控件实际字体的 GDI 文本测量）与 `UiMotion`（淡入、缓动 tween；通过 `TaskHost` 计时，并遵守系统“显示动画”设置）。`Notifier` 的 toast 最多 3 条，按光标所在显示器从右下角堆叠，滑入/滑出；悬停暂停该条倒计时、点击提前关闭；`ResultPopup` 与 `AiChatPopup` 宽度固定、高度围绕稳定锚点做动画；`PromptDialog` 也淡入；`SettingsGui` 的子对话框都带 owner 并居中，按 Esc 关闭、单行输入框中按 Enter 确认；设置窗首次按光标所在显示器居中，本次运行内记住上次位置，重载时在原位置用新配置重建窗口而不闪。
- 深色界面由 `UiDark` 和 `UiDialog` 负责：`App.Start` 初始化 uxtheme 的 `SetPreferredAppMode`/`FlushMenuThemes`，`UiDark.Apply`/`AfterShow` 再为每个窗口设置 DWM 深色标题栏、`SetWindowTheme` 控件主题、`ListView` 颜色消息和深色编辑框背景；这些非公开接口不可用时只保留深色背景的降级。Windows 11 23H2 的深色 `ListView` 表头只改背景不改字色，因此 `UiDark` 会子类化 ListView，在表头 `NM_CUSTOMDRAW` 的 item prepaint 阶段设置浅色文字。`UiDialog.Confirm`/`Input` 用 owner、禁用 owner 和 `WinWaitClose` 实现带返回值的模态确认/输入，替代设置流程与首次运行中的系统 `MsgBox`/`InputBox`。因 Windows 11 23H2 会为 `DarkMode_Explorer` 复选框画黑字，基础页复选框保留默认深色样式；需要显式深色框的 AI 启用项、AI 动作对话框和代理编辑窗复选框，使用窄深色框加独立可点击文字，避免标签遮挡或黑字。
- 主题：`[Basic] Theme=dark|light`（默认 dark）由 `App.Start`/`ReloadConfig` 调用 `UiTheme.Apply` 装载。`UiTheme` 的浅色/深色 token 供所有自绘浮层与设置窗口读取；`UiDark` 在浅色模式下切到 preferred mode 3、保留系统浅色控件主题、把标题栏的 DWM 属性设为 0，并不安装深色 ListView 表头子类化；`UiTheme.CurrentTheme` 仅供主题切换逻辑使用。设置页保存后若 Theme 变化会提示重载脚本，保证既有窗口一次性统一换色。
- 取窗口使用点击穿透的全屏遮罩、第二行显示目标窗口标题/进程名的提示窗，以及四条临时边框窗（优先用 `dwmapi\DwmGetWindowAttribute` 的真实外框）高亮将要选中的窗口；选择由临时鼠标热键（`HotkeyBinder.TempBind`）捕获，不隐藏设置窗。托管面板刷新只增删尾部行，诊断刷新通过 Edit 消息保留首个可见行。
- 启动时关闭了 AHK 默认的窗口/控件延迟（`SetWinDelay(-1)`、`SetControlDelay(-1)`），避免结果窗更新与对话框切换时自带 100ms/20ms 的停顿。
- `[Basic] Language=auto|zh|en`；中文是翻译 key，`Strings.T("...")` 返回英文映射或原文；INI 键名、适配器名、RegEx、路径和原始 Win32/COM 错误不翻译。适配器 help 在启动时注册，语言切换需重载脚本。

## 9. 并发、错误与告警

- `TaskHost` 是唯一 `SetTimer` 入口；`HotkeyBinder` 是唯一 `Hotkey`/`HotIf` 入口。
- 耗时/可重入工作走 `tasks.After(0, ...)` 或后台轮询；不在钩子回调里 `Sleep`。
- 全局 `OnError` → `Reporter.Error`；永不弹模态错误框。
- `#Warn All, StdOut`；runner 发现 `==> Warning:` 即失败。

## 10. 测试与发布

- `tests/run-tests.ps1`：`/validate` + 40 个单元/集成测试 + 4 个结构闸门 = 45 项。
- 单测在 `tests/unit/`，用 `tests/lib/harness.ahk` + `assert.ahk`；假 clock/hook/keymap/window/tasks/process/HTTP。
- 结构闸门：`TaskHost` 是唯一 `SetTimer`、`HotkeyBinder` 是唯一 `Hotkey`/`HotIf`、禁止 `RunWait`、裸 `DllCall` 必须能由 kernel32/user32/gdi32/comctl32 解析。
- UI/AI 回归：`adapters-test` 覆盖瞬时错误自动重试一次、重试耗尽后的错误视图、取消与上下文确认不重复、翻译窗 Esc/关闭取消；`platform-test` 覆盖可重试失败标记；`ui-smoke-test` 用隐藏窗口检查 AI 结果窗的锚点/高度动画和逐帧重绘调用（像素级残影仍在手工冒烟确认）。
- Markdown 回归：`markdown-test.ahk` 以注入的文本测量函数覆盖块解析、未闭合/转义回退、标题/列表/引用/规则/代码块/链接 RTF、表格单元格拆分/对齐/缺列补齐/宽表回退与换行高度；`ui-smoke-test.ahk` 用真实隐藏 RichEdit 装载含表格的 Markdown RTF，确认文本可见且源块仍保留原始 Markdown 供复制。
- 启动器回归：`launcher-test.ahk` 覆盖统一搜索/排序/缩写与轻微拼写错误、状态编解码、真实配置与键位服务下的隐藏窗口流程（应用与运行中窗口合并、键位/AI 搜索、命令执行、最近与固定持久化）；`launcher-tools-test.ahk` 覆盖人民币大写边界、算式优先级/函数/非法输入、单位换算、显式网页前缀与模板配置；`launcher-extras-test.ahk` 覆盖文本片段编码/解码、别名、格式化占位符与命令参数单次展开、配置解析、自定义命令解析、快捷键适配器提示、文件索引的排除规则/过滤器/最近排序/真实图标/旧快照重建和剪贴板历史的持久化/去重/上限/事件过滤/暂停/收藏/旧格式迁移；`settings-model-test.ahk` 覆盖启动器设置模型、快捷键替换/冲突/清除；`launcher-test.ahk` 覆盖窗口动作、PalettePin、文件过滤与图标、剪贴板收藏、设置页左侧导航与选中标记、ListView 双缓冲、快捷键列/清除与分页切换；`window-test.ahk` 覆盖显示器居中矩形与缺失窗口保护；`keymap-fixture-test.ahk` 断言 Palette/PalettePin/AiCustomPrompt/Snippet/LauncherCommand 适配器已注册。
- `tools/build-release.ps1` 生成脚本版 release zip 和独立 EXE；不自动 tag/push。脚本版含 `capslock2.ahk`、`lib/`、图标、文档与 `assets/`；EXE 用 Ahk2Exe 编译，内嵌 AutoHotkey 运行时和两个托盘图标，不需要 `lib/`/`icon/`。首次构建由 `tools/get-ahk2exe.ps1` 下载并校验固定版本 Ahk2Exe；`-SkipExe` 只打脚本 zip。`SHA256SUMS.txt` 同时列出两个产物。发布快照是 `main` 上新增的一个 release commit（tree 来自 `dev`），保留之前的 release 历史；细节见 `AGENTS.md`。
- 编译态用 `A_IsCompiled` 分支：`RuntimeLaunch.Command` 直接启动 EXE（不带脚本参数），自启快捷方式指向 EXE，跳过对 `lib/` 与入口脚本的监控；托盘图标由 `FileInstall` 从 EXE 内嵌资源提取到 `A_Temp\Capslock2`。同一配置下的脚本版自启快捷方式可迁移为 EXE 目标。源码态行为不变。

## 11. 手工冒烟

真实键盘行为无法由合成输入覆盖，发布前至少检查：

- 独立 EXE：在只放一个 EXE 的空目录启动；托盘出现活动/暂停两种图标；开机启动开关、退出/重载（重新启动 EXE）、以管理员身份重启和正常配置读取均正常。
- 首次运行提示、auto-start 询问和冲突检测。
- Caps 按下/松开、短按、双击锁定；锁定态 Esc 只解锁。
- Alt/Win 前缀，Caps+Esc 暂停/恢复。
- 未绑定键被吞掉且提示一次。
- 设置窗口及其子对话框、键位窗、诊断、托管面板和关于窗口的深色外观；设置窗打开/保存/原地重载、子对话框 Esc/Enter/初始焦点、取窗口高亮与点选、诊断滚动保持、托管面板刷新、翻译浮窗。
- 通知：多条堆叠、悬停暂停、点击关闭、超长文本截断；提示词窗淡入后输入法仍正常。
- 连续打开 Caps+S 动作菜单两次：顶部的 `AI` 标记/“动作”标题、底部提示与“输入提示词…”行位置正确，方向键/Home/End/PageUp/PageDown/Enter/滚轮/Esc 仍有效；连续使用两次取窗口：左键选择与 Esc/右键取消仍有效。
- AI 输入窗：标题/说明与“发送”按钮正常，`Ctrl+↑/↓` 翻阅最近 10 条历史；清空历史后不再出现；“保存为动作”校验标签/保留 ID/重复 ID 后，动作立即出现在菜单里且当前提示词不自动发送；结果窗“重新生成”绕过缓存且不写缓存。
- AI 结果窗：头部动作名、轮次徽标、重试/重新生成/复制回答/复制全部、折叠原文与页脚提示均可见；长原文默认折叠且复制全部仍包含完整原文；底部内联输入区可用鼠标聚焦输入，`Ctrl+Enter` 可在未聚焦时聚焦输入区，Enter 发送、Shift+Enter 换行；输入框聚焦时 Caps 层释放，Esc 关闭/取消；生成中没有发送/停止按钮，按 Esc 取消，失败后可直接输入新内容发送并丢弃失败轮次（首轮失败时替换原文），重试仍原样重发；输入超过一行显示滚动条，达到上限后输入区显示“已达上限”；关闭结果窗后再次使用从新会话开始，关闭时焦点回到来源窗口。
- AI 小助手与上下文：新默认键位不再绑定 `Caps+B`；`AiAssistant` 适配器仍可手动绑定。启动器无结果候选行按 Enter 或 `Ctrl+Enter` 直接进入小助手并发送首条消息，也可调用 `AiAssistant("文本")` 打开空对话并预填输入框。小助手不读取选区；首条消息后多轮、停止、重试和轮数上限正常；关闭后重开是空对话。动作使用 `{{app}}`/`{{window}}`/`{{clipboard}}` 时结果窗出现上下文摘要；使用非空 `{{clipboard}}` 且未命中缓存时先弹出确认，取消不发送，确认后请求继续；确认框归属来源窗口。
- 浮窗拖动：翻译结果、AI 结果/小助手、输入提示词、动作菜单都能按住顶部标题区拖动；拖到别处后请求返回、窗口高度变化时不会跳回原位置；标题里的按钮、文本选择区和动作行点击不受影响。
- 结果窗防跳：AI 结果窗点击重新生成/重试、发送或收起原文后标题位置不跳，等待回答及回答到达时窗口、正文和底部输入区平滑变化，动画结束后底部无旧控件残影；翻译结果窗高度变化仍平滑；动作菜单、输入提示词窗为固定尺寸。
- AI 自动重试：断网、HTTP 503/429 或超时后结果窗保持“正在生成…”并在约 1 秒后自动重试一次；第二次失败才出现错误与“重试”，等待重试期间 Esc/停止仍可取消；使用 `{{clipboard}}` 时重试不再弹出确认、不再重读剪贴板。
- Markdown 结果窗：标题/粗体/斜体/删除线/行内代码/围栏代码块/列表/引用/分隔线/链接显示正确；未闭合标记不丢字；GFM 表格有对齐、表头底色、细边框和单元格内行内格式，长单元格换行后行高正确，超过 5 列或过窄时整表回退为等宽原文块，图片只显示说明文字与 URL 且不联网；复制回答/复制全部仍是模型返回的原始 Markdown；代码块、列表和表格的窗口高度不裁切、不跳动。
- Caps 启动器：`Caps+Space` 打开并聚焦搜索框，中文输入法组字正常，直接输入不会触发 Caps 层绑定；空查询显示固定/最近/已打开窗口，首次没有固定/最近时显示常用命令建议；搜索应用（含 UWP/MSIX）、窗口、命令、AI、托管、当前键位与拼音首字母有效，别名/缩写/近似命中会在副标题给出提示；`1234.56` 等纯数字显示人民币大写、`2+3*4` 等算式给出结果、`10 km to mi` 等给出单位换算结果、`g 关键词` 仅在显式前缀下打开网页搜索；搜索文本片段可按别名命中，文件搜索在默认/配置目录中只匹配文件名，剪贴板历史可搜索并回填剪贴板，自定义命令可运行；运行中应用回车切到最近窗口，`Ctrl+K` 的固定/固定项上移下移/新窗口/管理员运行/打开位置/窗口置顶等动作可用；拖动顶部或 Caps 键帽可移动并记住位置，搜索或托盘“恢复启动器居中”可清除；执行 AI/键位/命令后来源窗口恢复且取词正常；旧配置 `space=WindowToggleOnTop` 不会自动变启动器；`Caps+Alt+Space` 窗口置顶仍正常；托盘入口也可打开；点击面板外或 Esc 关闭后焦点恢复。
- 设置 → AI：“测试连接”用表单当前值（未保存也可）得到成功或失败反馈；“清空缓存”清内存 LRU；“清空提示词历史”后直接保存设置不再被误判为外部修改；“最多轮数”超出 1–20 时保存被拦截；动作的模型/最大输出/温度校验和置顶排序正常。
- AI：设置 → AI 启用并保存、`Caps+S` 菜单（点击/`Esc`/点窗口外）、动作增删与排序、`Caps+S` 后取词、上下文占位符、长回答滚动、`Esc` 取消在途请求、401/额度不足的错误文案、缓存命中、关掉 AI 后的提示、启动器→小助手交接、上下文摘要与剪贴板确认。
- `Caps+Alt+S` Python 冒烟；`Caps+T` 取词/翻译（含密码框拒绝和翻译中 Esc/关闭取消请求）。
