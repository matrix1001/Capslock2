# Changelog

## v3.5.1 (2026-12-24)

### Changed

- 新配置默认绑定 `x=Screenshot`（`Caps+x`）打开截图；旧配置不会被自动改写，原有 `x` 绑定保持不变。首次引导与升级提示补充了该默认键，指南中的示例键位改用 `y`，避免与默认截图键混淆。

## v3.5.0 (2026-12-24)

### Added

- **Caps 状态 HUD**：按住 Caps 约 250ms（与短按阈值对齐，避免 250–280ms 空白带）后在当前活动窗口所在显示器的任务栏上方显示状态条（BASE/ALT/WIN、锁定、应用专用覆盖，以及当前层全部生效键位；自动换行并显示总数）；轻按不闪现。双击锁定时先显示完整提示条，约 2.8 秒后收缩为持续可见的小徽标，解锁/暂停时消失。HUD 不抢焦点、点击穿透、不进入 Alt+Tab；设置、截图、键位速查、全屏和暂停状态下隐藏。新增 `[Basic] ShowCapsHud=1`（默认开启），托盘“更多 → 选项 → 显示 Caps 状态提示”或 **设置 → 基础 → 显示 Caps 状态提示** 可切换；托盘 tooltip 随 Caps 层/锁定/暂停实时更新。HUD 使用简短名称：`Window(...)` 直接显示目标应用/条目名，常见动作使用短称，完整说明仍在速查中。HUD 可见时按到当前层未绑定的键，会短暂显示“当前层未绑定：X”，不依赖 Info toast；HUD 启用时不再重复播报“修饰层已解锁”toast。
- **键位速查与默认 `Caps+/`**：新增键位速查窗口，按当前应用生效的 BASE/ALT/WIN 分层显示按键、可读说明、应用覆盖和无效绑定，支持搜索与复制当前列表；顶部提供 Caps 层模型图例与空层占位，选中行可 **在设置中编辑**（定位到对应配置层并进入编辑对话框）。从设置入口打开时保留进入设置前的外部应用上下文。入口包括托盘、设置 → 键位、启动器命令和新的 `KeyHelp` 适配器；启动器“当前键位”结果也复用这里的可读名称，并支持按“光标左移”等动作名搜索。新配置默认 `slash=KeyHelp`（`Caps+/`），旧配置不会被静默改写；升级提示会在 `slash` 未占用时推荐添加，用户确认后生效（被占用时报告冲突，不覆盖）。
- **首次引导补充层模型**：首次引导新增了基础层 (BASE)、Alt/Win 层、双击锁定/解锁和未绑定键不透传的说明。
- **截图快捷键可见**：截图工具条按钮显示为 `OCR (O)` / `AI (A)`，选区状态下可直接按 `O` / `A`；OCR 结果卡新增 `Ctrl+Shift+C` 复制全文、`Ctrl+Enter` 问 AI，并在底部显示快捷键提示（`Ctrl+C` 在文本框中仍复制所选）。选区状态下按 `F1` 可打开当前截图会话的全部快捷键帮助（含 `Tab`/`C`/`Enter`/`Ctrl+S` 等），`Esc` 先关闭帮助。OCR/AI 按钮已加宽并保留足够内边距，200% DPI 下按钮标签不再被截断。
- **截图 OCR 默认仅本机**：新增 `[OCR]` 配置（`Engine=local|cloud`，默认 `local`；`Language=auto|zh-Hans-CN|en-US`，默认 `auto` 跟随界面语言），设置 → 翻译 → 截图 OCR 可独立选择引擎和本机识别语言。`Engine=local` 时不会发出任何 OCR 网络请求；只有显式选择 `cloud`、`[AI] BaseUrl` 为官方 `https://api.deepseek.com` 且配置 `[AI] ApiKey` 时才调用 DeepSeek OCR，失败/超时回退本机并在结果卡标明原因。
- **受保护粘贴服务**：新增 `ProtectedPasteService`，AI 写回、启动器片段和剪贴板粘贴共用来源 HWND/PID、窗口存在性和权限校验；失败时不发送 `Ctrl+V`，改为复制文本并给出原因。启动器记录的来源窗口还包含 PID，关闭时一并失效。
- **剪贴板历史隐私过滤**：遵守 Windows 的 `ExcludeClipboardContentFromMonitorProcessing` 和 `CanIncludeInClipboardHistory=0` 标记，带排除标记的复制不写入本地历史；同步更新 README、FAQ 和指南的说明（并非所有应用都会设置这些标记）。
- **空配置文件保护**：已存在但为 0 字节的 `Settings.ini` 视为不可读只读配置，不再被默认值覆盖；删除该文件后重启才重新生成默认配置。

### Changed

- Caps HUD 不再重复提示 `Caps+/`：当前层列表已经显示 KeyHelp 绑定时，底部只保留“共 N 项”；Alt/Win 等列表里没有该项的层仍显示速查提示。
- 英文界面 HUD 的 Home / End / PgUp / PgDn / 音量短名改用更短写法，避免被截断；首次引导的 HUD 说明改为“当前层全部键位”。
- 统一实际界面视觉语言：新增共享 `UiSkin`，在保留原生 Button / CheckBox 的键盘、焦点和无障碍行为的前提下改用圆角扁平皮肤；默认/主按钮使用强调色，补充深色与浅色的 `Brand`、`BrandText` 对比度测试。
- 设置窗口与弹窗统一：侧栏品牌字样使用品牌色；启动器子页签从原生 Tab3 改为 4 个共享圆角按钮；去掉列表白网格线和无必要的横向滚动条；设置“保存”等主操作有了明确的主次层级。
- 截图与 OCR 收回统一主题：选区框、标注工具条、OCR 结果卡改用 `UiTheme` 的深色表面、强调蓝、主题文字色与共享按钮皮肤；选区手柄和标注预览使用品牌黄。
- 统一 `Caps` 品牌键帽：启动器搜索框和 AI 输入栏的 Caps 徽标改为品牌黄底黑字；AI、状态等徽标继续使用蓝灰/蓝色角色。
- 新增 `docs/ui-design.md`，记录 token 清单、控件皮肤、品牌色职责、截图/OCR 主题和后续视觉回归约定。
- 设置保存改为先在全量校验的草稿 `ConfigStore` 上应用，全部通过并成功写入后再提交到运行中的配置；校验失败或放弃修改不再污染活配置。
- `CapsController` 的全屏策略成为持续状态：已锁定或按住时进入全屏会释放修饰层并恢复原生 CapsLock；按住/锁定期间按键解析跟随当前前台应用，Capslock2 自己的浮层不覆盖原应用层。

### Fixed

- 修复长按 Caps 期间原生 CapsLock 被意外打开的问题：Caps 抑制用的 `vk07` 从默认的 `SendInput` 改为 `SendEvent`，避免发送时临时移除键盘钩子，让自动重复的 Caps 事件漏过钩子或丢掉抬起事件；这也是此前长按后偶尔像 Caps 一直按住的根因之一。
- 修复 Caps+Win 无法进入 WIN 层：`BlockWinKeys` 的 `*LWin`/`*RWin` 钩子热键会抢在 InputHook 之前吞掉 Win 键，导致 `_winHeld` 不置位；现在阻止开始菜单的同时把 Win 按下/抬起转发给 `InputService`，并补回归测试。默认配置没有 `win_*` 绑定，WIN 层为空；需自行在设置 → 键位添加。
- 修复锁定态下长按 Caps 后松开仍保持锁定、看起来像 Caps 键一直按下的问题：锁定层内未同时按其他键的 Caps 松开（无论短按还是长按）都会解锁；InputHook 的 caps key-up 作为 CapsLock Up 热键漏事件的兜底，避免层一直保持捕获。
- 修复设置保存先修改基础/AI/键位等活配置、最后才校验 `[Switch]`，导致失败后“已放弃”的修改可能被后续托盘保存落盘的问题；新增 `settings-transaction-test.ahk` 覆盖失败回滚、后续无关保存和成功提交。
- 修复应用层覆盖条目拼写/适配器错误时静默回落基础层动作的安全隐患，改为阻止该键继承并保留告警；新增键位服务回归测试。
- 修复全屏时 Caps 既不能进入修饰层又被吞掉原生切换的问题，以及锁层切换到其他应用后仍使用旧应用层的问题。
- 修复启动器片段/剪贴板快贴在来源窗口关闭、PID 变化或激活失败时仍向当前前台窗口发送 `Ctrl+V` 的路径；新增 `protected-paste-test.ahk`。
- 修复现有 0 字节配置被初始化默认值覆盖的竞态窗口；`config-safety-test.ahk` 改为断言只读且不覆盖。
- 设置键位校验改用运行时相同的键名归一化，拦截 `Escape`/`esc`、`-`/`minus` 等同层冲突；`in:` 过滤器匹配路径段边界，不再让 `in:Downloads` 命中 `Downloads-old`。

## v3.4.0 (2026-12-22)

### Added

- **完整截图工作流**：托盘 **截图...** 或绑定 `Screenshot` 后冻结鼠标所在显示器；支持框选、八手柄缩放与移动、方向键微调、`Ctrl+方向键` 调整边界、`Tab` 窗口边界吸附、像素放大镜、坐标与颜色读数，以及按 DPI 缩放的 **复制 / 保存 / 标注 / OCR / AI / 贴图 / 取消** 工具条。保存为 PNG；没有标注时可用 `Backspace` 清除选区，`Esc` 或右键退出。
- **标注与贴图**：矩形、箭头、文字、模糊标注，支持拖动预览、撤销和完成标注；有标注后锁定选区，复制、保存和贴图输出都包含标注。贴图把选区（含标注）固定在最上层，可拖动、滚轮缩放、右键关闭，并可同时保留多张。
- **截图 OCR**：点击工具条 `OCR` 时，配置了 API Key 会先调用 DeepSeek OCR（`/v1/tools/ocr`）；无 Key、断网、失败或超时会自动回退 Windows 本机 OCR。结果进入可编辑结果卡，可查看原图、修改文字、复制全文或复制所选；不自动复制，也不退出截图。结果卡高度随内容调整，只有文本溢出时才显示滚动条。
- **截图 AI 与 OCR 问 AI**：工具条 `AI` 把当前选区合成图（含标注）作为图片上下文打开同一个 AI 对话窗，只在发送后上传；OCR 结果卡的 `问 AI` 只发送编辑后的文本，不附原图。关闭 AI 后回到之前的工具条或 OCR 结果卡；截图来源的会话不显示“粘贴到原窗口”。
- **AI 对话**：`Caps+S` 文字动作与启动器同窗聊天共享流式输出、Markdown 富文本、多轮追问、停止、重新生成和复制；官方 DeepSeek `deepseek-flash` 默认联网搜索并显示来源，可在设置或当前会话切换。没有本地结果时，启动器仍提供默认模式和相反模式两条 AI 候选。
- **写回原窗口**：结果窗的“粘贴到原窗口”或 `Ctrl+Shift+Enter` 会把最近一条最终回答以纯文本发回建立会话时的来源窗口，先校验原窗口与 PID，再恢复原剪贴板；失败时退化为复制并保留结果窗。
- **多轮回答复制**：有多条最终回答时，“复制回答…”打开按轮次选择的菜单，复制该轮原始 Markdown；只有一条回答时保持一键复制。
- **配置对比与恢复**：设置新增独立的“配置对比”页，与 `Settings.ini.example` 比较并按“示例新增 / 与示例不同 / 仅你的配置”分组，支持关键词搜索；确认后只恢复选中的一项。保存前自动保留 `.bak`，可从“更多 → 恢复上次配置...”恢复上一份快照。
- **引导与更新**：首次运行显示一屏快速引导，升级后只显示一次更新重点；可预览并确认推荐键位（把旧置顶绑定移到 `Caps+Alt+Space`，让 `Caps+Space` 打开启动器）；“关于 Capslock2”新增手动检查更新。
- **诊断**：新增“最近一次 AI 失败（本次运行）”，记录失败阶段、模型、重试与流式回退信息，不包含提示词、响应或凭据。
- **性能基线**：扩展 `tools/performance-baseline.ps1` 与 `docs/performance.md`，增加设置页切换、启动器子页、键位查询等样本。

### Changed

- 官方 DeepSeek 默认模型切到 `deepseek-flash` 并关闭思考模式；第三方兼容端点保留用户配置的模型名，不发送 DeepSeek 专用字段。
- 设置窗口改为按需创建页面和启动器子页，减少首次打开与切换时间；底部工具栏收为“保存”和“更多”，AI 动作列表与编辑按钮重新排布，各页在中英文界面和 192 DPI 下重新校准布局。
- 改进可访问性：新增 `UiTheme.OnAccent` 修复深色主题 Accent 背景上的文字对比度；AI 复制按钮和翻译复制短暂显示“已复制”再恢复；独立 AI 结果窗支持 `Tab` / `Shift+Tab` 焦点环与 `Enter` / `Space` 激活；设置弹窗改为模态并恢复原控件焦点。
- 启动器首次打开先显示内存或磁盘快照首帧，应用扫描移到后台分片执行，不再阻塞首次显示和首屏搜索。

### Fixed

- 修复截图和标注的首帧黑屏、工具切换闪屏、放大镜黑块或纯色、标注预览发黑、选区遮罩吞点击、放大镜显示错误等绘制问题；标注工具精简为矩形、箭头、文字和模糊。
- 修复设置窗口懒加载后的 ListView / Edit 仍使用亮色、切换时先露出旧页内容、快速切换导航残留多重高亮、ListView 闪烁，以及 192 DPI 下的中英文布局溢出。
- 修复 100% DPI / 英文系统字体回退时 AI 设置页“流式输出”复选框与下一行控件重叠，以及只读状态框被隐式当作多行 Edit 的问题。
- 修复启动器转内嵌 AI 小助手时窗口关闭或另开、每块流式数据导致整窗重绘闪烁、输入框位移，以及回答完成后按钮和占位提示残留；内嵌聊天使用固定高度，流式时只滚动对话区。
- 修复浅色主题下 AI 正文难读、流式请求中 `stream` 的 JSON 类型错误，以及兼容服务拒绝流式时的自动回退；错误消息会显示服务端返回的摘要。
- 修复设置窗多行编辑框按 Enter 被默认按钮截走、危险确认默认聚焦“是”、编辑弹窗未禁用设置窗 Owner、关闭后未恢复原控件焦点。
- 修复后台托管 `KillTree` 在 `taskkill` 拒绝访问时误报失败；现在会确认整棵进程树退出。

## v3.3.0 (2026-12-20)

### Added

- Standalone portable EXE release, compiled with the official Ahk2Exe from AutoHotkey v2.0.33. It embeds the AutoHotkey runtime and both tray icons, needs no AutoHotkey installation, and is launched directly for reload and restart-as-admin. A script-edition startup shortcut for the same config is migrated to the EXE target. Script-change monitoring applies only to the script edition.
- `tools/build-release.ps1` now builds `Capslock2-v<version>.exe` alongside the script zip and writes both hashes to `SHA256SUMS.txt`. New options: `-SkipExe`, `-OutDir`, `-Ahk2ExePath`, `-BaseExe`. `tools/get-ahk2exe.ps1` downloads and SHA-256-verifies the pinned official compiler into `.tools/ahk2exe` when needed.
- EXE version information carries the Capslock2 product name and the release version. README, FAQ and guides now describe the EXE and script editions.
- AI answers now render common Markdown in the result window: headings, bold/italic/strikethrough, inline code, fenced code blocks, lists, quotes, rules and `http(s)` links shown with their URL. GFM pipe tables render as real RTF tables with `:` alignment, a shaded header, subtle cell borders and inline formatting inside cells; columns are content-sized and long cells wrap. Tables wider than five columns, or too narrow for the window, fall back to monospaced source text. Images show only alt text and URL and are never fetched; raw HTML is not executed. Only finalized AI answers are rendered—the source, follow-up and error blocks stay plain text—and Copy answer / Copy all still copy the original Markdown. The renderer is a dependency-free RTF module with layout-aware height calculation and a dedicated test.
- Caps+Space opens the new **Caps launcher** (`Palette` adapter). It searches installed applications from Start-menu/desktop shortcuts plus UWP/MSIX entries from `shell:AppsFolder` (with App Paths aliases), all visible top-level windows, named and quick windows, safe Capslock2 commands, enabled AI actions, managed entries, effective keymap bindings and typed URLs/paths. A running application merges its windows into its primary result (Enter switches to the most recent one; `Ctrl+K` can open a new window). Pins, recent history, `Ctrl+K` secondary actions, pinyin initials for built-in commands/AI actions, hidden-window tests and full focus restoration are included; state is persisted in `[Palette]`. The launcher is centered on the active window's display with adaptive result height, grouped Home headings (with first-run Common commands suggestions), mouse hover/right-click/scroll support, a searchable action subpage that restores the previous query/selection, consistent rounded search/icon styling and empty-state guidance. Search results explain matches that come from an alias, acronym or near spelling, and pinned items can be moved up/down from `Ctrl+K`. Dragging the top strip or Caps chip remembers the position in `[Palette] Position`; the Reset launcher position command or tray item clears it and restores auto-centering. Row rendering reuses unchanged rows, selection changes repaint only the affected rows, and the window layout is untouched when its height is stable, so typing and pointer movement stay flicker-free. The default keymap is now `space=Palette` and `alt_space=WindowToggleOnTop`; existing configs are not migrated. A tray entry opens the launcher without a binding.
- The launcher now embeds local quick tools. Typing an amount shows its Chinese financial uppercase form (thousands separators, ¥/￥ and a trailing yuan character are accepted; more than two decimals round to cents, up to about 999.9 billion). A safe recursive-descent calculator handles arithmetic, parentheses, powers, postfix percent and common math functions without evaluating script code; unit conversion covers length, mass, temperature, data size (1024) and time. Amount, calculation and conversion results are primary tool items whose Enter copies the result, with extra copy actions in Ctrl+K where useful. Explicit web-search prefixes (g/b/bd/gh by default) open encoded search URLs in the default browser; templates live in the new `[WebSearch]` section and are never triggered without a prefix. These tools are local and add no network calls or shortcut bindings.
- Launcher text snippets can be declared in `[Snippet.<name>]` sections with Label, Alias, Text and Enabled. Text supports `\n`/`\t`/`\\` escapes and `{{date}}`, `{{time}}`, `{{datetime}}`, `{{clipboard}}` placeholders; date/time accept custom formats such as `{{date:yyyy-MM-dd}}` and `{{datetime:yyyy-MM-dd HH:mm}}`. Selecting a snippet restores the source window and pastes the expanded text, while Ctrl+K can copy it. Snippets can be managed in the Settings Launcher page, and `Snippet(ID)` in [Keymap] pastes one directly.
- Launcher file-name search indexes Desktop, Documents and Downloads by default (or `[FileSearch] Dirs`, semicolon/pipe separated, with `%VAR%` expansion). Only file and folder names plus parent paths are stored, up to about 30,000 entries, skipping hidden/system items, directory reparse points and inaccessible paths. Scanning is chunked through TaskHost and yields between directories; the previous snapshot stays searchable during a rebuild, with status/count exposed in Settings. `Exclude` skips common development directories by name or absolute path prefix. Search accepts `ext:pdf,docx` and `in:Downloads` filters (quoted values may contain spaces); files/folders now use real Shell icons, files opened in this session get a ranking boost, and the launcher footer notes when the previous index snapshot is in use during a rebuild. Files and folders open with Enter, while Ctrl+K reveals the location or copies the path, and Rebuild file index is a searchable command.
- Launcher clipboard history is enabled by default and stores plain text only in a separate local JSON file (not `Settings.ini`), with a configurable limit (default 100, range 5–500). Recent entries are searchable, duplicates move to the top, internal capture/paste clipboard changes are suppressed, `Enter` copies an entry back, and Ctrl+K offers favorite/unfavorite, copy/paste/delete. Favorites are stored separately, do not count toward the normal limit, are not evicted and survive Clear clipboard history while getting search priority; the Settings page also offers Clear favorites. Pause/resume clipboard recording only affects this run (existing history stays searchable), and the Settings Launcher page exposes the switches, limit, pause and clear actions. The local history file automatically migrates from the old top-level array format.
- Launcher custom commands can be declared in `[LauncherCommand.<name>]` sections with Label, Alias, Program, Arguments, WorkingDir, RunAsAdmin and Enabled. Arguments are appended verbatim without a shell wrapper, but date/time and `{{clipboard}}` placeholders are expanded once before launch (the user supplies quotes for values containing spaces). Selecting a command restores the source window and runs the executable, with pin/recent support. No script or plugin execution is added. They can be managed in the Settings Launcher page, and `LauncherCommand(ID)` in [Keymap] runs one directly.
- Settings now includes a **Launcher** page with a selector for four management panels: Text snippets and Custom commands (add/edit/delete with validation, shortcut columns with a key-capture dialog, ID read-only after creation), File search (`Enabled`, `Dirs`, `Exclude`, status/count/refresh/rebuild) and Clipboard history (`Enabled`, `Limit`, pause/resume, clear, favorites count and clear favorites). The shortcut dialog writes base-layer `[Keymap]` entries targeting the selected snippet or command, replaces that entry's previous base binding, rejects chords already used by another action without overwriting, and leaves app-specific layers untouched. Invalid or disabled shortcut targets show a non-modal notice; no default shortcuts are added.
- Launcher window actions now include maximize/restore, move to each display and close. `PalettePin(N)` in `[Keymap]` runs the Nth currently available pinned item by current pin order (missing, out-of-range or disabled targets produce a notice); it shares the launcher row execution path and records recent use. Clipboard result actions can toggle favorites.
- UI polish pass: the Settings window now uses a left-hand ListView navigation rail (760×500 design size, active-page marker, unsaved `*` title) and the Launcher page uses tabbed sections instead of a drop-down. Shared `UiTheme` tokens cover typography, spacing, navigation and dialog-button sizing. All ListViews use `LVS_EX_DOUBLEBUFFER`. The launcher uses DWM rounded corners on Windows 11 (with a `WinSetRegion` fallback on older Windows), its per-control hover repaint no longer forces a background erase, and the search field has a stronger focus border. The settings content area now shows a title, one-line description and subtle card frame per section, with page-specific descriptions in Chinese and English. The WebView2 settings layout mockup and findings live under `tools/ui-poc/` (not included in the shipped app). The full suite remains green.
- Added a light UI theme alongside the existing dark theme. `[Basic] Theme=dark|light` (default `dark`) is selectable in Settings → Basic → UI theme; saving prompts for Reload Script so existing windows are recreated consistently. `UiTheme.Apply` switches the full semantic palette (overlay surfaces, launcher, settings, dialogs, notifications, ListView colours), and `UiDark` follows light preferred mode, default control themes outside dark mode, light DWM title bars, and skips the dark-only ListView header subclassing. Dark remains the default and unchanged.
- Launcher result rows now use a single self-drawn canvas child by default: `[Palette] Renderer=auto` resolves to `canvas` normally and automatically uses the per-control `classic` renderer when Windows reports a running screen reader, so the whole canvas does not hide rows from assistive technology. The search field remains a native Edit; action pages, mouse hover/click, keyboard navigation, wheel and scrollbar keep their existing behavior. The canvas WndProc handles paint/erase and row hit-testing; selection changes invalidate only affected rows and clip paint to the update rectangle; canvas HICONs are cached per window and destroyed on close; canvas badge corners match the classic rounded badges. Same-data comparison against the real LauncherUi: 73→18 child windows; across repeated runs full-repaint median 8.1→6.1 ms and selection-flip median 1.5→1.3 ms (timings are noisy). `[Palette] Renderer=classic` forces the previous per-control renderer as a rollback switch (and `canvas` forces the new one). The classic renderer stays supported as the assistive-technology and compatibility fallback; it is not planned for removal until a real row-level UIA provider is implemented and tested with screen readers.
- Launcher can now hand its typed query to the AI assistant. When AI is enabled and no local result matches a non-empty query, the launcher shows an “Ask AI: query” fallback row; Enter sends the original query as the assistant's first user message directly, and Ctrl+Enter does the same for any non-empty query. The handoff goes through `AiAssistant`'s optional initial-text and `send` arguments, uses the existing assistant conversation view and does not read the selection, clipboard or active-window context. The footer advertises Ctrl+Enter when AI is available; with AI disabled the old empty state remains. The default keymap no longer binds `b=AiAssistant`; the adapter (including its single-argument prefill form) remains available for manual bindings and existing configs.
- Launcher-to-assistant handoff now happens in the same window. `AiChatPopup` can attach embedded to an existing host Gui; the launcher injects its instance, hides the search page and reuses the AI title/toolbar/RichEdit transcript/composer at 600 logical width. The search input is now literally the same native Edit control as the chat composer: Launcher hands that control and its on-screen x/width/height/inset to the embedded chat (no second Edit is created), Change/Focus/LoseFocus events are routed to the active view, and Dismiss leaves the shared control alive. In the embedded view the field is now only the Caps chip plus text in both modes: the launcher no longer creates clear/close buttons, and the embedded chat hides its own border, background and send button and reuses the search field's chrome, so the input decoration does not morph; Enter still sends, Shift+Enter inserts a newline, and Esc closes/cancels. Its on-screen rectangle stays fixed while the visible reveal grows upward without relayouting the launcher. On the first embedded layout the window jumps straight to its final geometry and no native child moves: a rounded top window region moves upward over the already-laid-out chat, reveal-tweened over 260 ms with QPC-based elapsed time (still scheduled through TaskHost). The input bar stays visible in every intermediate frame, and `UiSurface.ClipTop`/`ClearRegion` restore DWM rounding when the reveal ends. `UiText.CenterEditText` applies an `EM_SETRECT` top/bottom inset to the shared single-line-height Edit so its text and caret are vertically centered in both launcher search and chat composer instead of sitting on the top edge. The same transition also works for busy/ready updates via the existing bottom-anchored child-motion path. Without a saved position the search field is centered vertically in the work area (shifted upward only if the maximum result list would otherwise overflow); saved positions still win, and when space above is insufficient the RichEdit height is capped for internal scrolling instead of moving the input. Pressing Esc in chat closes the whole launcher directly (while generating it still cancels the request first). Later height tweens interpolate controls and repaint the whole frame each step; the search-screen restore path now only runs on attach fallback. The standalone `AiChatPopup` and its `AiAssistant` adapter path remain supported. A real 1200×1043 screenshot of the completed chat mode is in `tools/ui-poc/launcher-real-chat.png`.
- The standalone AI result window now uses the same flat composer as the launcher: a `Caps` badge plus the typed text in a 36-logical-pixel-high field, with no Send/Stop/Close buttons. Enter sends, Shift+Enter starts a newline, Esc cancels/closes, and the composer centers its text and caret; standalone windows still own a separate native Edit and only share the visual/geometry rules.
- The developer-only launcher row GDI prototype now runs a 31-row interactive self-test with a native search Edit (filter, no-match state, IME composition guard), mouse hit-testing, hover/selection, right-click action page, keyboard navigation, wheel and draggable scrollbar, pin toggling, dark/light theme switching and real HICON loading. A same-data comparison against the real hidden LauncherUi measured 5.3–5.4 ms full repaint with 73 child controls versus roughly 2.0–4.4 ms for the self-drawn 8-row surface (only one Edit child in the whole window); a 300-cycle hover/selection stress run left GDI/User counts flat. It lives under `tools/ui-poc`, is not included in the shipped app; its findings informed the production canvas renderer above.

### Fixed

- Launcher right-click hit-testing now derives the clicked point from `WM_RBUTTONUP`'s client coordinates (`ClientToScreen`) instead of sampling the current cursor position. Regression tests now cover right-click action flow, canvas click hit-testing after scrolling, canvas painting under the light theme, screen-reader automatic classic fallback, and 30 repeated Show/Close cycles with GDI/User handle and WndProc/HICON-release assertions.
- Fixed left-click in the self-drawn launcher rows after the canvas switch: the canvas now carries `SS_NOTIFY` (`+0x100`) so Windows routes real mouse clicks to its WndProc instead of treating the static control as transparent. The action-page back row (breadcrumb header) now shows the hover background and left accent bar; its hover state is kept separate from keyboard selection, so Enter still activates the selected action, and the hover is cleared when the pointer leaves, keys move the selection, the action filter changes or action mode is left.
- Launcher window creation is now failsafe: an exception after the window appears tears down the partially built window, message handlers, timers and control references so it cannot remain stuck on screen. Rebuilding also ignores stale Gui/control references after an external destroy. Caps action errors now include the source file and line in the error-log context.
- Launcher rows whose icon changes or appears after scrolling now repaint the icon Picture control as part of the per-control row refresh; selection repaints include the visible icon too, so hovering between rows cannot leave a blank icon slot. Hidden controls are skipped.
- Launcher mouse hover now updates the highlighted row immediately from `WM_MOUSEMOVE` messages. The 90 ms focus poll remains only for focus-loss closing and as a fallback, removing the visible gap when moving the pointer from one row to the next.

### 3.3.0 hardening

- Guarded Enter and Esc in the AI composer with the IME composition state, so confirming a Chinese/Japanese candidate no longer submits a partial message or closes the chat. The guard is shared by the embedded launcher chat and the standalone result window.
- Made test failures fail closed: App-launching tests now keep the harness error handler and use injected reporter/hotkeys/data-dir seams so they cannot install real global hotkeys, toast windows or write the real error log; `Assert` counts executed assertions and writes `DONE <count>`; the runner requires a fresh result with exactly one terminal `DONE`, drains redirected output and kills the whole process tree on timeout. Added a real hidden `LauncherUi` + `AiChatPopup` integration test for the shared Edit, intro geometry, Change routing, follow-up send and Esc close.
- Hardened Managed operations against config reload races and removed the Sleep-based waits, replacing them with TaskHost polling. KillTree now confirms process exit before callers delete temp files. LControl/RControl normalize as modifiers, CapsLock hook events are ignored for dispatch, and the audit fixes for AI truncation/loopback/cache, clipboard-history corruption backup, exact autostart arguments, hotkey ownership, finer config file fingerprints and `[KeymapX]` save duplication are covered by regression tests.
- Replaced the oversized "top saved launcher position always keeps the input fixed" claim with the actual fallback: the transcript is capped first, then the window is moved into the work area when even the chat chrome cannot fit. Window work-area bounds are refreshed after dragging an AI result window or the embedded chat to another monitor; dialogs can now be dismissed before their first Show without stranding an attached popup.

## v3.2.0 (2026-12-17)

### Added

- **AI actions**: `Caps+S` opens a non-activating action menu; the selected text is sent to an OpenAI-compatible endpoint and the answer appears in the result popup. Seven actions are seeded (translate, translate to English, explain, summarize, polish, reply, review) and can be added, removed, renamed and reordered.
- `[AI]` section with DeepSeek defaults (`BaseUrl`, `Model`, `ApiKey`, `Timeout`, `MaxInputChars`, `MaxTokens`, `MaxTurns`, `CacheSize`); disabled until explicitly enabled in Settings → AI.
- Dynamic `[AI.Action.<name>]` sections (`Enabled`, `Label`, `Prompt`, optional `Model`, `MaxTokens`, `Temperature`, `Favorite`); the menu shows pinned actions first and the rest in file order, and an empty `Prompt` uses the localized built-in default.
- `AiMenu`, `AiAssistant` and `AiAction(name)` adapters; the default keymap now binds `s=AiMenu` and `b=AiAssistant`.
- Settings: new **AI** tab (endpoint, key, limits, action list) and a one-time confirmation when AI is first enabled.
- `HttpClient.Post`/`BeginPost`, and `Json.Stringify`/`Json.Quote`.
- AI answers are cached in memory (`[AI] CacheSize`); a truncated answer (`finish_reason=length`) is labelled.
- The result popup is DPI-aware, so long answers are no longer clipped at 200% scaling.
- The AI action menu highlights the row under the pointer (filled background plus a 3px left indicator) and makes the whole row clickable; only the affected rows repaint on a hover change, so moving the mouse does not flicker; the busy popup updates in place when the answer arrives instead of closing and reopening.
- The AI action menu scrolls with the mouse wheel (a thin position bar appears when rows are hidden) and keeps the `输入提示词…` row fixed at the bottom. That row opens a focused prompt window for a one-off custom prompt; the selection is captured before the window takes focus. Enter sends, Shift+Enter inserts a newline and Esc cancels.
- The custom-prompt window now keeps the last 10 submitted prompts in `[AI] PromptHistory` (single-line JSON): `Ctrl+↑`/`Ctrl+↓` walks the history, and Settings → AI shows the count and can clear it. The same window can **save the current prompt as an action** with a prefilled label and editable action ID; the action is enabled immediately and the prompt is not sent. The AI result popup gained **Regenerate**, which reuses the original selection and action while bypassing the memory cache; Esc still cancels an in-flight request.
- Multi-turn AI follow-ups: the result window keeps the whole conversation (source, every follow-up and every answer) and offers follow-ups through an inline composer at the bottom. A follow-up resends the full history, is not written to `[AI] PromptHistory` and cannot be saved as an action; the conversation stays in memory until the window closes or another action starts. `[AI] MaxTurns` (default 5, range 1–20, Settings → AI → **Max turns**) caps a conversation; at the cap the composer shows “Limit reached”. Failed rounds stay in the transcript with **Retry**; Esc during a follow-up or regeneration cancels only that request and restores the previous answer.
- Caps+S interface redesign: the action menu and prompt dialog share an `AI` chip/title header and a compact keyboard-hint footer; the prompt dialog shows a subtitle and an accented **Send** button. AI results moved to a dedicated rich-text `AiChatPopup` with an action name, round badge, a toolbar for **Regenerate** / **Retry** / **Copy answer** / **Copy all**, a collapse toggle for long source text, and a compact inline chat composer at the bottom for follow-ups. The whole conversation stays visible while generating, on failure and at the turn cap; the composer supports Enter send, Shift+Enter newline, and shows “Limit reached” at the cap.
- AI result window keyboard and recovery flow: while the result window is shown, `Ctrl+Enter` focuses the inline composer and the footer hint switches with focus; during generation the send button becomes **Stop**; after a failed round, new input can be sent to discard the failed round and continue (an initial failure is replaced by the new text), while **Retry** still resends the failed request unchanged; the composer shows an error-specific hint and gets a vertical scrollbar once its text exceeds two lines.
- AI action context and per-action controls: prompts accept explicit `{{app}}`, `{{window}}` and `{{clipboard}}` placeholders (each value is read only when its placeholder is present and is clipped by `MaxInputChars`); each action can override the model, max output tokens and temperature, and can be pinned to the top of the Caps+S menu with a ★. The Settings action editor exposes and validates these fields.
- Dedicated general AI assistant: the default `b=AiAssistant` binding opens an empty chat, focuses its composer, never reads the selection, uses a built-in general-purpose system prompt and does not use the response cache; it reuses the follow-up, stop, failure-recovery and turn-cap flow and labels user messages as “You”.
- Context transparency: the result window shows a `context` block summarizing the app, window title and clipboard values used by the prompt. A nonempty `{{clipboard}}` context that misses the cache requires a source-owned confirmation before sending; cancelling sends nothing, and a cache hit does not prompt.
- Transient AI failures retry once: timeouts, network errors and HTTP 408/425/429/5xx are retried after about a second; only a second failure shows the error and the existing Retry button. Retries keep the resolved prompt/context and can be cancelled with Stop/Esc.
- Borderless overlay dragging: the translation result, AI result/assistant, prompt input and action menu now use their header region to start the native window move on mouse-down; the old click-time drag handlers were removed. Result popups rebase their height anchor after a manual move so later content changes keep the new position.
- Settings → AI can **test the connection** with the values currently in the form (without saving or enabling AI), clear the AI memory cache, and clear the prompt history. Test results and failures appear in the Settings status area; the request runs asynchronously and is cancelled when the window closes.
- The Settings window and its child dialogs, the keymap editor, Diagnostics, the Managed panel, About, the system-proxy editor and the prompt-save dialog now use a shared dark appearance: DWM dark title bars plus Win32/uxtheme control themes and ListView colours, with a dark-background fallback. ListView column headers are custom-drawn with light text so they stay readable on Windows 11 23H2. Confirmations and text inputs in Settings flows (including the first-run prompt) are custom dark modal dialogs instead of system MsgBox/InputBox.
- UI smoothness pass: overlays fade in briefly, the result popup keeps a fixed width and animates its height around a stable anchor (real GDI text measurement instead of a character-count guess), toasts stack up to three and slide/fade in and out, and the action menu supports keyboard navigation (arrows, Home/End, PageUp/PageDown, Enter) without taking focus.
- Settings child dialogs are owned by and centred on the Settings window. Picking a window is now a dim click-through overlay with a hint instead of hiding the Settings window; the target window never receives the selection click.
- Settings finish and picker feedback: the Settings window opens on the monitor under the pointer and remembers its position for the rest of the run; Reload rebuilds it in place at the same position without a close/reopen flash; Esc closes it and child dialogs (Esc cancels, Enter confirms from single-line fields, the first field gets focus). The window picker outlines the window under the pointer and shows its title and process name.
- Detail polish: hovering a toast pauses its countdown and clicking it dismisses early; the custom-prompt window fades in like the other overlays; the action menu footer carries the keyboard hint; Managed-panel refreshes edit rows in place and Diagnostics keeps its first visible line.
- `tests/unit/ui-kit-test.ahk` checks UiText measurement, UiPlacement monitor lookup/owner centring, UiDark COLORREF conversion and the easing endpoints (full suite: 39 checks).

### Changed

- `TranslatePopup` is now `ResultPopup` for translation (optional scrollbar, user-dismiss callback, same dark style). AI results moved to a dedicated `AiChatPopup` RichEdit window with a header toolbar, source folding, copy actions and view-model rendering.
- The translation `ResultPopup` no longer carries the unused AI follow-up/regenerate toolbar controls and callbacks; those actions exist only in `AiChatPopup`.
- **Regenerate** now replays only the current round with the full history; it bypasses the cache and no longer writes the regenerated answer back into it. The cache remains first-round only.
- `PromptDialog` remains the custom-prompt window and keeps its options (title, save-as-action visibility, prompt-history recording, close callback, prefill and focus target). Follow-ups now use the inline composer instead and are not written to `[AI] PromptHistory`.
- Focusing the inline composer releases the Caps layer and suspends the result window's global Esc (Edit messages handle Esc so IME/editing keys work normally); closing the result window while it was active returns focus to the source window.
- AI cache keys now include the effective model, max output tokens and temperature. The Caps+S action menu lists pinned actions first; the Settings action list continues to show file order.
- The default keymap adds `b=AiAssistant`; existing configs keep their keymap and must add the binding themselves. The AI settings hint now mentions both defaults.
- Pre-conversation AI errors (an unknown action or a configuration with no actions) are reported as warning toasts instead of reusing the result window.
- `Settings.ini` is parsed as UTF-8 in file order instead of through `IniRead`.
- The settings window has six tabs.
- Removed the v1→v2 config migration. `[Meta] Version` now only protects against a newer config; old configs load as-is and save with the current schema.
- README is now a concise feature overview with a bilingual GIF gallery; the detailed settings, keymap, configuration, AI and development reference moved to `docs/guide.md` and `docs/guide-en.md`, which now ship with the release zip.

### Fixed
- Closing the translation popup with Esc or the close button now cancels the in-flight MyMemory request; a late response no longer reopens the window.
- AI result window resizing no longer snaps: the frame, transcript, composer and footer animate together when a view changes. Regenerate/retry, send, stop/cancel, source collapse and composer focus keep the current top-left so later height changes do not move the header. Each tween frame repaints the window and its children so a moved control cannot leave stale Send-button pixels over the footer.

- The keymap tab's layer picker and New / From window / Rename / Delete row were positioned above the visible Tab page, leaving clipped button edges above the list; the row now sits below the tab header and the list is shorter to fit.
- Settings → AI's "Enable AI" checkbox was hidden behind the tab header and the model/timeout labels wrapped in Chinese; the AI page now starts below the header, fits its controls, and draws the checkbox as a narrow themed box with a separate, non-overlapping clickable caption so the label remains readable.
- The AI action dialog's "Show in menu" checkbox and the tray proxy editor's "Enable system proxy" checkbox rendered with a light checkbox and dark caption; both now use a narrow dark box with a separate clickable light caption.
- The custom-prompt window could not receive typing while the Caps layer was held or locked, because the layer's input hook suppressed every key; opening the prompt now ends the layer first.
- Toasts that arrive together no longer replace each other, and long notification text no longer stretches a single toast across the screen.
- The AI action menu and window picker only kept their temporary hotkeys on the first use after a script start: the menu's arrows/Home/End/PageUp/PageDown/Enter/wheel/Esc and the picker's mouse buttons/Esc stopped working when opened again. Disabling a hotkey and later registering a callback again does not re-enable it; temporary (and panic/regular) bindings now pass `On`.
- HTTPS requests (AI actions and translation) failed with WinHTTP `0x80072F7D` (“安全频道支持出错”); after a secure-channel failure the request is retried once with TLS 1.2 pinned as a defensive WinHTTP handshake fallback. Only secure-channel failures use this fallback.
- Non-ASCII INI values (Chinese prompts, paths) were read back as mojibake because `IniRead` decodes UTF-8 files with the ANSI code page.
- OpenAI-compatible servers reply with `Content-Type: application/json` and no charset; WinHTTP then decodes `ResponseText` as Latin-1, so Chinese answers arrived garbled. Responses are now decoded as UTF-8 bytes.
- Overlay placement now falls back to `(0, 0)`/the primary monitor when the cursor position cannot be read, instead of failing with an unassigned local variable.

## v3.1.0 (2026-12-10)

### Added

- `Diagnostics...` health panel: config, hooks, layer, Managed entries, recent warnings/errors, copy button.
- `[Basic] ShortPress=` — configurable Caps short-press action (`ToggleCapsLock`, `Send(^{Space})`, `Send({Esc})`).
- Double-tap Caps enters a latched layer (`DoubleTapLatch`, `DoubleTapMs`).
- Settings editor: `[Keymap_<app>]` layers, import/export with `.bak`, validation against the adapter registry.
- Adapter registry: keymap strings must resolve to a registered adapter; `lib/user.ahk` is the single extension point.
- Managed `onChanged` callback and a bounded process/service runner.
- Tray menu reorganized: Settings / Managed / Suspend / Reload Script / Diagnostics / More / Exit; double-click opens Settings. Managed submenu shows live status markers, Open Managed Panel, Start All and Stop All; low-frequency tools and options moved under More.
- About Capslock2 window with version, AHK version, config/script paths and GitHub link; `AppVersion` is now a single constant.
- Managed service exposes `Counts()`, `StartAll()` and `StopAll()` for the tray/panel.
- Warning channel: `[WARN]`/`[ERROR]` entries in `%LOCALAPPDATA%\Capslock2\error.log`, deduplicated non-modal toasts, Diagnostics shows both.
- Config `[Meta] Version=2` with one-time migration (backup written first).
- Unit/integration test harness (`tests/`), warning-capturing runner and a Windows CI workflow.
- `Settings.ini.example`, `tools/build-release.ps1` and a local release zip.
- Settings editor: "Press key" capture, adapter picker with arity/help, inline validation, find, and app-layer add/rename/delete/from-window.
- Basic tab: Python browse button, editable double-tap threshold, restart hint for Admin.
- Tray tooltip shows the current layer/latch state; Diagnostics can open the config folder.
- Test runner structural gates, App-level reload integration test, real service/task mapping tests and config edge matrix.
- Managed panel: Start All/Stop All and ●/○/…/! status markers.
- Startup notification with the resolved config path (also after reload).
- `--safe-mode` (no input hooks/hotkeys, no `user.ahk`, no autostart changes) and `[Basic] PanicHotkey` (default `Ctrl+Alt+Shift+Esc`) for recovery when the Caps hook or config is broken.
- Input-hook suppression now covers NumPad, PrintScreen/Pause/Apps/ScrollLock, media/volume/browser/launch keys and F13–F24; bindings on keys the hook cannot suppress produce a load-time advisory.
- Translation requests are asynchronous: the Caps layer stays responsive while MyMemory responds, with a "Translating..." state, a 12s deadline, cancellation on a new request, and a 500-UTF-8-byte cap.
- Diagnostics now shows uptime, last reload, config warning count, user-adapter status, autostart state, foreground process/elevation, keymap disabled/advisory counts and safe mode.
- Settings editor: first-run prompt with a 30-second guide, autostart consent and PowerToys/CapsLockX/Scancode Map conflict detection; a **Managed** tab for `[Managed.*]` entries (kind, process/task/service, Start/Stop commands, Open UI); Export now includes unsaved edits and Import previews validation warnings before replacing the file.
- `[Basic] Language=auto|zh|en`: the whole UI is translatable; `auto` (default) follows the Windows UI language. English coverage includes the tray, Settings, Keymap/Switch/Managed dialogs, Diagnostics, About, Managed panel, translate popup and notifications. INI keys and adapter names stay English; switching the language needs **Reload Script** because adapter help is translated at registration.
- Settings now exposes the UI language picker (follow Windows / Chinese / English) on the Basic tab, the emergency exit hotkey as presets (default `Ctrl+Alt+Shift+Esc`, two alternates, disabled) and the translation cache size on the Translation tab; a language change offers an immediate Reload Script from the status message. A custom `PanicHotkey` value in the INI is kept as an extra entry, so saving the window never silently replaces it.
- Translation results are cached in memory, so re-selecting the same text skips the MyMemory request instead of spending quota again.
- Managed actions from the tray and panel go through `App` commands (`managedStart`/`managedStop`/`managedToggle`/`managedOpenUI`), so expected failures are reported uniformly.
- README now has Chinese and English UI screenshots and illustrative GIFs, a 30-second quick start and a dedicated [FAQ.md](FAQ.md) for UIPI/conflicts/translation limits/safe mode/logs; the release zip includes both.

### Changed

- Runtime requirement is now **AutoHotkey v2.0.33+** (tested/installed 2.0.33).
- `--config` is the only way to pin a config; the launch-directory fallback was removed.
- `lib/` is now split into `core/`, `platform/`, `services/`, `ui/`, `app/`.
- `Engine.Instance` and global adapter functions are gone; hotkeys are registered dynamically.
- All timers go through `TaskHost`; all slow process/service waits are bounded.
- Managed failures are classified (`access_denied`, `not_found`, `disabled`, `timeout`, `cancelled`, ...).
- JSON is still vendored (`lib/vendor/json.ahk`), now behind `Json.Parse`/`Json.Stringify`.
- `QWindow`/`QWindowBind` bindings are explicitly session-only (documented in both READMEs and the adapter notices).
- Double-tapping into the latched layer no longer replays a custom short-press action; `ToggleCapsLock` is replayed once so CapsLock state stays unchanged.
- Python scripts are invoked through `call` so a non-zero interpreter exit code is reported as a failure with the captured output.
- Settings window: closing with unsaved changes asks first, X destroys the window instead of hiding it, Save warns when `Settings.ini` changed on disk, **Reload** reopens from disk, and the status bar is a copyable multi-line field.
- UI text is bilingual: Chinese remains the source language (and the translation key), English is a full table, and `[Basic] Language=auto` picks the language from Windows. Tray, Settings tabs/labels/buttons/status, Keymap/Switch/Managed dialogs, Diagnostics, About, Managed panel, translate popup, first-run prompt and common notifications are covered. INI keys and adapter names stay English; low-level Win32/COM error text is passed through unchanged.
- Selection now has a native fast path for classic Win32 `Edit` controls (`EM_GETSEL` + `WM_GETTEXT`): Caps+T reads the selection without touching the clipboard. Password fields are refused with a specific “密码框不支持取词” notice, and all other controls still use the clipboard fallback.
- The translation popup now positions itself on the monitor under the cursor and stays inside that monitor's work area; it prefers the space above the cursor and flips below when needed.
- Startup shows one “Capslock2 已启动” notice with the current config path again; the duplicate English debug “Capslock2 started” toast stays removed.
- The project is now **MIT licensed** (previously MIT with a no-commercial-use Commons Clause); `lib/vendor/json.ahk` keeps its original license.
- Unbound keys inside a capturing Caps layer no longer leak into the foreground app: the hook swallows every non-modifier key, and any key without a binding in the current layer shows a one-time “按键 X 没有绑定” notice. There is no unbound pass-through, including keys bound only in another alt_/win_ layer.
- Latch `Caps+Esc` is documented and tested as unlock-only; suspending remains the non-latched `Caps+Esc` action.
- Pick Window / From Win can be cancelled with Esc or right-click and times out after 15 seconds.

### Removed

- Legacy `Settings.ini` in the launch directory.
- Any `lib/*.ahk` extension via manual `#Include`; use `lib/user.ahk`.
- Global AHK built-ins other than `Send` as keymap targets (register extras in `user.ahk`).
- Fourth modifier plane and its migration keys.

### Fixed

- Default Caps short press failed because `CapsController` lacked `ToggleCapsLock`.
- Script-change monitoring threw `Too many parameters passed to function`; callbacks are now invoked explicitly.
- Managed Panel lost the selected row on every one-second refresh.
- `ProcessService.WaitForExit` misreported an already-exited process as a timeout after stop.
- MyMemory HTTP 429 is classified as `api_limit` instead of a generic HTTP failure.
- Unknown config sections are now warned about and preserved.
- Settings status text still referenced the old read-only field, so save/export notices could throw.
- Keymap dialog split into `lib/ui/keymap_dialog.ahk`; settings_gui is back under 550 lines.
- Diagnostics crashed when recent warnings existed because Notifier stored objects while the panel indexed them as Maps.
- The Basic tab saved the DropDownList index (`ShortPress=1`) instead of the adapter string, which disabled the short press and produced an invalid-adapter warning.
- `Caps+Esc` could suspend but not resume: the tray now has Suspend/Resume and pressing `Caps+Esc` again resumes; a plain Caps press while suspended now behaves like native CapsLock instead of resuming.
- Settings read `DropDownList.Value` (the 1-based index) instead of `.Text` for Proxy, MsgLevel, keymap layers and adapter help, which forced `Proxy=force`, reset MsgLevel to Normal and wrote `[2]` sections.
- Default `Caps+r`/`Caps+s` no longer pass through when they have no binding; every key without a current-layer binding is swallowed with a one-time notice.
- A failed/empty config read could be treated as a new install and overwrite the user config and `.bak`; non-empty unreadable configs are now read-only, and backups rotate.
- `[switch]`/`[meta]` (and `[Switch]`/`[Meta]`) are normalized case-insensitively; `[meta] Version=3` is no longer downgraded.
- Cancelling the Admin UAC prompt no longer exits the running instance; `--restarted` prevents a relaunch loop.
- The InputHook now has a generation guard, `InProgress` health check, watchdog restart and Diagnostics fields.
- `SameProcessSwitch` cycles through all windows instead of toggling two, and `SplitSwitchEntry` no longer misreads `ahk_` in a launch path.
- Python output is read as UTF-8 (`PYTHONIOENCODING`/`chcp 65001`); Managed cancellation is classified correctly and Start All skips Disabled entries.
- A one-off launch without `--config` no longer retargets an existing Startup shortcut to the default config (which could make `[Managed.*]` entries appear empty); only an explicit `--config` launch retargets it.
- Legacy `ShortPress=1/2/3` values (saved by the old settings GUI) are migrated to `ToggleCapsLock`/`Send(^{Space})`/`Send({Esc})` on load.
- `Reload Script` (tray or `Caps+Alt+R`) relaunches with the same explicit `--config` path instead of losing it and falling back to the default config; startup now always shows the resolved config path.
- Clipboard selection capture restores the previous clipboard in a `finally` block and falls back to `Ctrl+C` outside consoles.
- Translation no longer blocks the AHK thread/hook for up to 45s; slow or failed requests end with a timeout/network warning instead of a frozen Caps layer.
- Closing the Settings window with X no longer leaves a hidden GUI behind; reopening creates a fresh window.
- `WheelUp`/`WheelDown` bindings no longer trigger a false "key cannot be suppressed" advisory; they are served by hotkeys, not the InputHook.
- The translation popup sizes mixed Chinese/Latin text with a CJK-aware character width, so long lines are no longer clipped.
- The stuck-key safety timer now belongs to `CapsController`, so it pauses while suspended and restarts on resume instead of firing against a suspended layer.
- `ConfigWatcher` no longer reads the config and rescans `lib/` twice per second; each timer now does half the work.
- Settings → Basic: the Proxy and message-level drop-downs store the selected index, so switching the UI language while the window is open no longer rewrites them as `force`/`Normal`.
- Import is refused when the active config is read-only (newer version or unreadable) and aborts when the pre-import backup cannot be written; a failed migration backup now leaves the config untouched and read-only instead of overwriting the only copy.
- Managed: reloading the config while an action is in flight keeps that entry locked (no second process) and the result lands in the reloaded entry; `sc.exe` exit codes are mapped to access denied/not found/disabled instead of a generic "failed to start: stopped".
- Key names are normalized like the hook's names, so `Escape`, `-`, `=` (and prefixed forms such as `alt_=`) bind and suppress as expected instead of never firing and producing a false advisory.
- Text capture restores the clipboard without throwing when another process holds it; hotkey registration failures and the resume notice are translated.
- Settings detects external `Settings.ini` edits by comparing file content instead of a cached timestamp, so the warning also works with `SettingMonitor=0` and for same-second rewrites; a tray write while the window is open is still reported because saving the window would overwrite it.
- The Windows tab rejects duplicate names (case-insensitive) and names containing `=` or line breaks before saving, instead of silently collapsing two rows into one INI entry.
- Reload Script and Run as administrator keep an explicit `--no-autostart` and only pass `--config` when the path was pinned, so relaunching as admin no longer pins the default config.
- `TestPython`/`PythonService.Run` reads at most `maxOutput + 1` characters from the output file before truncating, so a runaway print loop no longer spikes memory.
- Selection capture falls back to the clipboard for classic `Edit` documents longer than 65535 characters, where 16-bit `EM_GETSEL` offsets would otherwise return the wrong slice.
- `[Basic] PanicHotkey` now follows **Reload Config**: the new key is registered before the old one is released, an invalid value keeps the working key and reports an error, and an empty value disables the emergency exit.
- Settings → Basic: longer English labels no longer wrap and overlap; the labels are `Double-tap (ms)`, `Python path` and `Panic key`.
