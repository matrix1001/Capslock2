; English strings for the app layer: lifecycle notifications, admin/autostart
; warnings, the first-run guide, config/keymap warning summaries, Diagnostics
; snapshot values and built-in adapter messages.
;
; Keys are the Chinese source text passed to Strings.T() and must stay
; byte-identical (full-width punctuation, {} placeholders). Strings merges this
; table into its English map; a missing key falls back to the Chinese source.
AppEnglish() {
    return Map(
        ; Lifecycle and admin
        "已请求管理员模式，但提权未获批准；继续以普通权限运行", "Administrator mode was requested, but elevation was not approved; continuing with normal permissions",
        "管理员模式不可用；继续以普通权限运行", "Administrator mode is unavailable; continuing with normal permissions",
        "管理员模式需要重启后生效", "Administrator mode takes effect after a restart",
        "安全模式下不允许重启管理员", "Cannot relaunch as administrator in safe mode",
        "Capslock2 已经以管理员身份运行", "Capslock2 is already running as administrator",
        "提权失败：", "Elevation failed: ",
        "安全模式：未加载用户适配器", "Safe mode: user adapters were not loaded",
        "安全模式：输入钩子和热键已禁用", "Safe mode: input hook and hotkeys are disabled",
        "user.ahk 加载失败：", "Failed to load user.ahk: ",
        "Capslock2 已启动。配置：", "Capslock2 started. Config: ",
        "配置已重载", "Configuration reloaded",
        "无法读取配置；使用默认值（保存已禁用）", "Cannot read the config; using defaults (saving disabled)",
        "保存设置失败：", "Failed to save settings: ",
        "重载失败：", "Reload failed: ",
        "运行时错误：", "Runtime error: ",
        "Capslock2 已暂停", "Capslock2 suspended",
        "Capslock2 已恢复", "Capslock2 resumed",
        "临时热键 ", "Temporary hotkey ",
        "热键 ", "Hotkey ",
        " 注册失败：", " failed: ",

        ; Config, keymap and script warnings
        "配置：{} 个警告 — 见诊断面板", "Config: {} warnings — see Diagnostics",
        "{} 个键位绑定被禁用 — 见诊断面板", "{} key bindings disabled — see Diagnostics",
        "{} 个按键无法被抑制 — 见诊断面板", "{} keys cannot be suppressed — see Diagnostics",
        "脚本已变更 — 请用托盘“重载脚本”生效", "Script files changed — use the tray `"Reload Script`" item to apply",

        ; First-run guide and startup shortcut
        "Caps + h/j/k/l  -  移动光标", "Caps + h/j/k/l  -  Move the cursor",
        "Caps + 1..5      -  跳到快速窗口", "Caps + 1..5      -  Jump to a quick window",
        "Caps + t         -  翻译选中的文本", "Caps + t         -  Translate selected text",
        "按住 Caps        -  在托盘提示里查看当前层", "Hold Caps        -  See the current layer in the tray tooltip",
        "检测到可能的冲突：", "Possible conflicts detected: ",
        "要随 Windows 启动 Capslock2 吗？", "Start Capslock2 with Windows?",
        "Capslock2 - 首次运行", "Capslock2 - First run",
        "Capslock2 - 快速上手", "Capslock2 - Quick start",
        "开始使用", "Get started",
        "按住 Caps，再按 h/j/k/l 移动光标；松开 Caps 后恢复正常输入。", "Hold Caps and press h/j/k/l to move the cursor; release Caps to return to normal typing.",
        "Caps + Space：打开启动器，搜索应用、文件和命令。", "Caps + Space: open the launcher to search apps, files and commands.",
        "Caps + t：翻译选中的文本。", "Caps + t: translate selected text.",
        "Caps + x：开始截图。", "Caps + x: start a screenshot.",
        "AI 是可选功能：选中文本后按 Caps + S；需要先在 设置 → AI 配置。不配置也不影响其他功能。", "AI is optional: select text and press Caps + S after configuring Settings → AI. Everything else works without it.",
        "全部快捷键都可以在 设置 → 键位 中修改。", "Every shortcut can be changed in Settings → Keymap.",
        "这次更新的重点：", "Highlights of this update:",
        "AI 回答可以直接粘贴回原窗口：结果窗里按 Ctrl+Shift+Enter，或点击“粘贴到原窗口”。", "Paste an AI answer straight back to its original window: press Ctrl+Shift+Enter in the result window or click “Paste to original window”.",
        "置顶可以移到 Caps+Alt+Space，让 Caps+Space 打开启动器；推荐只会替换仍是旧默认值的键位。", "Move always-on-top to Caps+Alt+Space so Caps+Space opens the launcher; the recommendation only replaces bindings that still have the old default.",
        "首次使用提示重新整理，更清楚地介绍启动器和可选的 AI。", "The first-run guide now explains the launcher and optional AI more clearly.",
        "你的其他自定义配置不会因这次更新被修改。", "Your other custom settings are not changed by this update.",
        "检测到旧默认的 space=WindowToggleOnTop，但 alt_space 已绑定为 {}；为避免覆盖，没有自动修改键位。", "The old default space=WindowToggleOnTop was found, but alt_space is bound to {}; no keymap change is suggested to avoid overwriting it.",
        "Capslock2 已更新到 {}", "Capslock2 updated to {}",
        "知道了", "Got it",
        "检测到一套适合新版的推荐键位：", "A recommended keymap change for this version is available:",
        "未绑定", "unbound",
        "只替换仍是旧默认值的条目，其他键不会改动。现在采纳吗？", "Only bindings that still have their old default will change; all other keys stay untouched. Apply now?",
        "推荐键位", "Recommended keymap",
        "推荐键位保存失败：", "Could not save the recommended keymap: ",
        "无法保存升级状态：", "Could not save the upgrade state: ",
        "Scancode Map 重映射", "Scancode Map remapping",
        "无法关闭开机启动：", "Failed to disable run at login: ",
        "开机启动已启用", "Run at login is now enabled",
        "开机启动已禁用", "Run at login is now disabled",
        "启动快捷方式指向另一份配置；要用 --config 启动一次才能改指向", "The startup shortcut points to a different config; launch once with --config to retarget it",
        "更新开机启动失败：", "Failed to update run at login: ",

        ; Diagnostics snapshot
        "开机启动", "Run at login",
        "（已启用）", " (enabled)",
        "（已提权）", " (elevated)",
        "已开启", "On",
        "已关闭", "Off",
        "（物理按下）", " (physical pressed)",
        "（物理松开）", " (physical released)",
        "代理", "Proxy",
        "前台", "Foreground",
        "{}不可用（{}）", "{} unavailable ({})",

        ; Built-in adapter messages
        "找不到窗口条目：", "Window entry not found: ",
        "QWindow {}：尚未绑定（先用 QWindowBind；绑定只在本次运行有效）", "QWindow {}: not bound yet (use QWindowBind first; the binding only lasts this session)",
        "QWindow {}：窗口已关闭，绑定已清除", "QWindow {}: the window was closed; the binding was cleared",
        "QWindow {} <- {}（仅本次运行）", "QWindow {} <- {} (this session only)",
        "QWindow {}：绑定失败", "QWindow {}: binding failed",
        "窗口已置顶", "Window pinned on top",
        "已取消置顶", "Window unpinned",
        "密码框不支持取词", "Text capture is not supported in password fields",
        "没有选中文本", "No text selected",
        "翻译超时", "Translation timed out",
        "没有输出（检查 Python 路径）", "No output (check the Python path)",
        "系统代理已启用", "System proxy enabled",
        "系统代理已禁用", "System proxy disabled",
        "{}：{}（{}）", "{}: {} ({})",

        ; Built-in adapter help, shown by the Settings keymap dialog
        "激活或启动 [Switch] 条目", "Activate or launch a [Switch] entry",
        "切换到快速窗口 N", "Switch to quick window N",
        "把当前窗口绑定到 N", "Bind the current window to N",
        "关闭当前窗口", "Close the current window",
        "切换窗口置顶", "Toggle always-on-top",
        "在同应用窗口间循环", "Cycle through windows of the same app",
        "翻译选中的文本", "Translate selected text",
        "切换 CapsLock 状态", "Toggle CapsLock state",
        "开关系统代理", "Enable or disable the system proxy",
        "暂停或恢复 Capslock2", "Suspend or resume Capslock2",
        "重载脚本和配置", "Reload the script and config",
        "运行 Python 冒烟测试", "Run a Python smoke test",
        "启动或停止 [Managed] 条目", "Start or stop a [Managed] entry",
        "打开后台托管面板", "Open the managed panel",
        "显示后台托管条目状态", "Show a managed entry's status",
        "打开诊断面板", "Open the Diagnostics panel",
        "发送按键", "Send keystrokes",

        ; AI action menu and AI adapters
        "打开 AI 动作菜单", "Open the AI action menu",
        "直接执行一个 AI 动作", "Run an AI action directly",
        "输入提示词…", "Enter a prompt…",
        "自定义", "Custom",
        "自定义提示词", "Custom prompt",
        "Enter 发送 · Shift+Enter 换行 · Ctrl+↑/↓ 历史 · Esc 取消", "Enter send · Shift+Enter newline · Ctrl+↑/↓ history · Esc cancel",
        "将作为系统提示词发送给模型", "Sent as the system prompt for this request",
        "发送", "Send",
        "重新生成", "Regenerate",
        "重试", "Retry",
        "小助手", "Assistant",
        "打开 AI 小助手", "Open the AI assistant",
        "输入消息…", "Type a message…",
        "你", "You",
        "你是一个通用 AI 助手。请直接、准确、简洁地回答用户的问题，使用用户使用的语言；如果不确定，请说明。", "You are a general-purpose AI assistant. Answer the user's questions directly, accurately and concisely in the language they use; say so when you are unsure.",
        "追问", "Follow up",
        "上下文", "Context",
        "应用：{}", "App: {}",
        "窗口：{}", "Window: {}",
        "剪贴板（{} 字）：", "Clipboard ({} chars): ",
        "（空）", "(empty)",
        "确认发送上下文", "Confirm context",
        "AI 动作「{}」会把以下上下文和选中文本一起发送给 AI 服务：", "AI action “{}” will send the selected text and the following context to the AI service:",
        "确认发送吗？", "Send anyway?",
        "原文", "Source",
        "第 {}/{} 轮", "Round {}/{}",
        "第 {} 轮", "Round {}",
        "复制回答", "Copy answer",
        "复制全部", "Copy all",
        "已复制", "Copied",
        "粘贴到原窗口", "Paste to original window",
        "Ctrl+Shift+Enter 粘贴到原窗口", "Ctrl+Shift+Enter paste to original window",
        "原窗口已关闭。", "The original window was closed. ",
        "原窗口已发生变化。", "The original window changed. ",
        "原窗口权限高于 Capslock2，无法写入。", "The original window runs with higher privileges than Capslock2, so it cannot be written to. ",
        "无法激活原窗口。", "Could not activate the original window. ",
        "无法写入剪贴板。", "Could not write to the clipboard. ",
        "写回时发生错误：", "Error while pasting back: ",
        "无法写回原窗口。", "Could not paste back to the original window. ",
        "回答已复制到剪贴板。", "The answer was copied to the clipboard instead.",
        "回答也未能写入剪贴板。", "The answer could not be copied to the clipboard either.",
        "展开原文", "Expand source",
        "收起原文", "Collapse source",
        "已达上限", "Limit reached",
        "Esc 关闭", "Esc close",
        "Esc 取消", "Esc cancel",
        "联网：开", "Web: on",
        "联网：关", "Web: off",
        "正在搜索…", "Searching…",
        "正在读取网页…", "Reading page…",
        "来源", "Sources",
        "问 AI（联网·默认）：{}", "Ask AI (web · default): {}",
        "问 AI（不联网·默认）：{}", "Ask AI (no web · default): {}",
        "问 AI（联网）：{}", "Ask AI (web): {}",
        "问 AI（不联网）：{}", "Ask AI (no web): {}",
        "输入追问…", "Type a follow-up…",
        "可重试，或输入新内容…", "Retry, or type a new message…",
        "Ctrl+Enter 输入", "Ctrl+Enter input",
        "Enter 发送 · Shift+Enter 换行 · Esc 关闭", "Enter send · Shift+Enter newline · Esc close",
        "会话仅保留在内存", "Conversation stays in memory",
        "动作", "Actions",
        "↑↓ 选择 · Enter 执行 · Esc 关闭", "↑↓ select · Enter run · Esc close",
        "保存为动作", "Save as action",
        "动作 ID：", "Action ID: ",
        "保存后立即启用，不会自动发送。", "Enabled immediately; the current prompt is not sent.",
        "已保存为动作：{}", "Saved as action: {}",
        "保存提示词历史失败：", "Could not save prompt history: ",
        "自定义动作", "Custom action",
        "AI 没有可用动作（设置 → AI）", "AI has no usable actions (Settings → AI)",
        "AI 动作不存在或没有提示词：{}", "AI action is missing or has no prompt: {}",
        "正在生成...", "Generating...",
        "（已达输出上限，回答可能被截断）", "Output limit reached; the answer may be truncated",
        "AI · 失败", "AI · Error",
        "AI 请求超时", "AI request timed out",
        "BaseUrl 使用明文 HTTP，API Key 会以明文发送", "BaseUrl uses plain HTTP; the API key is sent in clear text",

        ; Caps launcher
        "打开 Caps 启动器", "Open Caps launcher",
        "输入自定义提示词并执行 AI", "Enter a custom prompt and run AI",
        "问 AI：{}", "Ask AI: {}",
        "AI 小助手 · Enter 直接发送", "AI assistant · Enter sends immediately",
        "Ctrl+Enter 问 AI", "Ctrl+Enter ask AI",
        "启动器预加载失败：", "Launcher preload failed: ",
        "命名窗口", "Named window",
        "快速窗口", "Quick window",
        "应用", "Application",
        "应用程序", "Application",
        "应用 · {} 个窗口", "Application · {} windows",
        "命令", "Command",
        "AI 小助手", "AI assistant",
        "打开空白对话，直接提问", "Open a blank chat and ask directly",
        "AI 临时提示词…", "AI temporary prompt…",
        "打开动作菜单并输入自定义提示词", "Open the action menu and enter a custom prompt",
        "托管", "Managed",
        "打开", "Open",
        "打开网址", "Open URL",
        "打开路径", "Open path",
        "Capslock2 设置…", "Capslock2 Settings…",
        "修改 Capslock2 的配置", "Change Capslock2 settings",
        "Capslock2 诊断…", "Capslock2 Diagnostics…",
        "查看运行状态、配置警告和日志", "View runtime status, config warnings and logs",
        "后台托管面板…", "Managed services panel…",
        "查看并控制托管应用", "View and control managed applications",
        "打开配置文件夹", "Open config folder",
        "打开 Settings.ini 所在目录", "Open the folder containing Settings.ini",
        "打开脚本文件夹", "Open script folder",
        "打开 Capslock2 程序目录", "Open the Capslock2 program folder",
        "查看 Capslock2 错误日志", "View the Capslock2 error log",
        "切换全屏时禁用", "Toggle disable in fullscreen",
        "全屏应用中是否禁用 Caps 层", "Whether to disable the Caps layer in fullscreen apps",
        "切换开机启动", "Toggle run at startup",
        "是否随 Windows 启动", "Whether Capslock2 starts with Windows",
        "关于 Capslock2…", "About Capslock2…",
        "版本和项目信息", "Version and project information",
        "重新读取 Settings.ini", "Reload Settings.ini",
        "重载脚本（重启）", "Reload script (restart)",
        "重启 Capslock2 并加载代码改动", "Restart Capslock2 and load code changes",
        "暂时停用或恢复 Capslock2", "Temporarily suspend or resume Capslock2",
        "未知", "Unknown",
        "Caps 启动器", "Caps launcher",
        "Caps 启动器...", "Caps launcher...",
        "搜索应用、窗口、命令或动作…", "Search apps, windows, commands or actions…",
        "↑↓ 选择动作 · Enter 执行 · Esc 返回", "↑↓ select action · Enter run · Esc back",
        "↑↓ 选择 · Enter 执行 · Ctrl+K 更多 · Esc 关闭", "↑↓ select · Enter run · Ctrl+K more · Esc close",
        "输入以搜索应用、窗口和命令", "Type to search apps, windows and commands",
        "没有匹配项", "No matches",
        "这个条目没有更多动作", "No more actions for this item",
        "动作：", "Actions: ",
        "取消固定到首页", "Unpin from Home",
        "固定到首页", "Pin to Home",
        "打开新窗口", "Open new window",
        "打开文件所在位置", "Open file location",
        "最小化窗口", "Minimize window",
        "复制窗口标题", "Copy window title",
        "打开托管界面", "Open managed UI",
        "打开后台托管面板", "Open managed services panel",
        "启动器动作失败：{}", "Launcher action failed: {}",
        "启动失败：{}", "Launch failed: {}",
        "打开失败：{}", "Open failed: {}",
        "保存启动器状态失败：{}", "Could not save launcher state: {}",
        "复制窗口标题失败", "Could not copy window title",
        "已复制窗口标题", "Window title copied",
        "切换窗口失败：{}", "Could not switch window: {}"
        , "助手", "Assistant"
        , "提示词", "Prompt"
        , "全屏", "Fullscreen"
        , "游戏", "Game"
        , "开机", "Startup"
        , "启动", "Start"
        , "关于", "About"
        , "版本", "Version"
        , "重载", "Reload"
        , "刷新", "Refresh"
        , "重启", "Restart"
        , "暂停", "Suspend"
        , "恢复", "Resume"
        , "脚本", "Script"
        , "文件夹", "Folder"
        , "日志", "Log"
        , "错误", "Error"
        , "后台", "Background"
        , "诊断", "Diagnostics"
        , "配置", "Config"
        , "设置", "Settings"
        , "固定", "Pinned"
        , "最近使用", "Recent"
        , "已打开的窗口", "Open windows"
        , "{} 项", "{} items"
        , "没有匹配的动作", "No matching actions"
        , "换个关键词，或按 Esc 返回", "Try another keyword, or press Esc to go back"
        , "可以搜索应用、窗口、Capslock2 命令和 AI 动作", "Search apps, windows, Capslock2 commands and AI actions"
        , "试试更短的关键词、应用名，或输入 URL / 路径", "Try a shorter keyword or app name, or enter a URL / path"
        , "筛选动作…", "Filter actions…"
        , "从最近使用中移除", "Remove from recent"
        , "别名 {}", "via {}"
        , "缩写 {}", "acronym {}"
        , "别名匹配", "alias match"
        , "缩写匹配", "acronym match"
        , "首字母缩写", "initials match"
        , "近似匹配", "near match"
        , "近似 {}", "similar to {}"
        , "常用命令", "Common commands"
        , "恢复启动器居中", "Reset launcher position"
        , "清除记住的窗口位置，下次从屏幕中央打开", "Forget the saved window position and center the launcher next time"
        , "上移固定项", "Move pinned item up"
        , "下移固定项", "Move pinned item down"
        , "↑↓ 选择 · Enter 执行 · Ctrl+K 更多 · 拖动顶部移动 · Esc 关闭", "↑↓ select · Enter run · Ctrl+K more · Drag top to move · Esc close"
        , "启动器", "Launcher"
        , "居中", "Center"
        , "位置", "Position"
        , "搜索", "Search"
        , "在 {} 搜索：{}", "Search {} for {}"
        , "在默认浏览器中打开搜索", "Open search in the default browser"
        , "百度", "Baidu"
        , "人民币金额大写", "RMB uppercase amount"
        , "已四舍五入到分", "Rounded to cents"
        , "大写", "Uppercase"
        , "复制带人民币前缀", "Copy with RMB prefix"
        , "计算", "Calc"
        , "计算器 · Enter 复制结果", "Calculator · Enter copies result"
        , "复制为人民币大写", "Copy as RMB uppercase"
        , "换算", "Convert"
        , "单位换算", "Unit conversion"
        , "长度", "Length"
        , "重量", "Mass"
        , "温度", "Temperature"
        , "数据量（按 1024）", "Data size (1024)"
        , "时间", "Time"
        , "复制结果", "Copy result"
        , "已复制结果", "Result copied"
        , "复制结果失败：{}", "Could not copy result: {}"
        , "复制搜索链接", "Copy search URL"
        , "片段", "Snippet"
        , "复制片段", "Copy snippet"
        , "粘贴文本失败：{}", "Could not paste text: {}"
        , "未粘贴到来源窗口：", "Did not paste into the source window: "
        , "无法确认目标窗口。", "Could not confirm the target window. "
        , "内容已复制到剪贴板。", "The content was copied to the clipboard instead."
        , "内容也未能写入剪贴板。", "The content also could not be copied to the clipboard."
        , "重复的文本片段已忽略：", "Duplicate text snippet ignored: "
        , "文件", "File"
        , "文件夹", "Folder"
        , "打开所在位置", "Open location"
        , "复制路径", "Copy path"
        , "剪贴板", "Clipboard"
        , "剪贴", "Clip"
        , "剪贴板历史", "Clipboard history"
        , "保存剪贴板历史失败：{}", "Could not save clipboard history: {}"
        , "粘贴到来源窗口", "Paste into source window"
        , "粘贴", "Paste"
        , "删除此条", "Delete this entry"
        , "复制文本", "Copy text"
        , "清空剪贴板历史", "Clear clipboard history"
        , "删除已保存的全部剪贴板文本", "Delete all saved clipboard text"
        , "已清空剪贴板历史", "Clipboard history cleared"
        , "清空", "Clear"
        , "自定义命令", "Custom command"
        , "自定义命令运行失败：{}", "Could not run custom command: {}"
        , "重复的自定义命令已忽略：", "Duplicate custom command ignored: "
        , "找不到片段：{}", "Snippet not found: {}"
        , "片段已禁用：{}", "Snippet is disabled: {}"
        , "找不到自定义命令：{}", "Custom command not found: {}"
        , "自定义命令已禁用：{}", "Custom command is disabled: {}"
        , "直接粘贴文本片段（[Snippet.<ID>]）", "Paste a text snippet directly ([Snippet.<ID>])"
        , "直接运行自定义命令（[LauncherCommand.<ID>]）", "Run a custom command directly ([LauncherCommand.<ID>])"
        , "执行第 N 个当前固定项", "Run the Nth currently pinned item"
        , "PalettePin 的序号必须是正整数：{}", "PalettePin index must be a positive integer: {}"
        , "PalettePin 执行失败：{}", "PalettePin failed: {}"
        , "固定项 {} 不存在或当前不可用", "Pinned item {} does not exist or is currently unavailable"
        , "文件索引重建中（上一版结果）", "File index rebuilding (previous results)"
        , "最大化窗口", "Maximize window"
        , "还原窗口", "Restore window"
        , "移到显示器 {}", "Move to display {}"
        , "关闭窗口", "Close window"
        , "收藏", "Favorite"
        , "取消收藏", "Remove favorite"
        , "收藏 {} 条", "{} favorites"
        , "已清空剪贴板历史（收藏保留）", "Clipboard history cleared (favorites kept)"
        , "删除未收藏的剪贴板历史（收藏保留）", "Delete clipboard history except favorites (favorites are kept)"
        ; Shortcut reference and Caps HUD
        , "打开键位速查", "Open shortcut reference"
        , "键位速查", "Shortcuts"
        , "键位速查...", "Shortcuts..."
        , "键位速查…", "Shortcuts…"
        , "键位速查 - Capslock2", "Shortcuts - Capslock2"
        , "查看当前应用的全部 Caps 键位", "View all Caps shortcuts for the current app"
        , "当前应用：{}", "Current app: {}"
        , "未知应用", "Unknown app"
        , "{} 个键位 · {} 个应用专用覆盖", "{} shortcuts · {} app-specific overrides"
        , "{} 个失效绑定", "{} invalid bindings"
        , "层", "Layer"
        , "基础层", "Base layer"
        , "Alt 层", "Alt layer"
        , "Win 层", "Win layer"
        , "应用覆盖", "App override"
        , "警告", "Warning"
        , "未找到匹配的键位", "No matching shortcuts"
        , "共 {} 项", "{} items"
        , "显示 {} / {} 项", "Showing {} of {}"
        , "复制当前列表", "Copy current list"
        , "键位速查已复制", "Shortcuts copied"
        , "显示 Caps 状态提示", "Show Caps layer HUD"
        , "已锁定", "Latched"
        , "速查", "Shortcuts"
        , "该层暂无绑定", "No bindings in this layer"
        , "{} 专用", "{} only"
        , "左移", "Move left"
        , "右移", "Move right"
        , "置顶", "On top"
        , "同应用切换", "Same-app windows"
        , "AI 菜单", "AI menu"
        , "暂停/恢复", "Pause/resume"
        , "光标左移", "Move cursor left"
        , "光标右移", "Move cursor right"
        , "光标上移", "Move cursor up"
        , "光标下移", "Move cursor down"
        , "行首", "Line start"
        , "行尾", "Line end"
        , "上翻页", "Page up"
        , "下翻页", "Page down"
        , "上一个虚拟桌面", "Previous virtual desktop"
        , "下一个虚拟桌面", "Next virtual desktop"
        , "增大音量", "Volume up"
        , "减小音量", "Volume down"
        , "激活或启动窗口条目 {}", "Activate or launch window entry {}"
        , "切换到快速窗口 {}", "Switch to quick window {}"
        , "把当前窗口绑定到快速窗口 {}", "Bind this window to quick window {}"
        , "粘贴文本片段 {}", "Paste text snippet {}"
        , "运行自定义命令 {}", "Run custom command {}"
        , "执行 AI 动作 {}", "Run AI action {}"
        , "切换后台托管 {}", "Toggle managed entry {}"
        , "查看后台托管状态 {}", "Show managed entry status {}"
        , "快速窗口 {}", "Quick window {}"
        , "绑定窗口 {}", "Bind window {}"
        , "截图", "Screenshot"
        , "系统代理", "System proxy"
        , "测试 Python", "Test Python"
        , "上一桌面", "Previous desktop"
        , "下一桌面", "Next desktop"
        , "Ctrl+Shift+C 复制全文 · Ctrl+Enter 问 AI · Esc 关闭", "Ctrl+Shift+C copy all · Ctrl+Enter ask AI · Esc close"
        , "按住 Caps 约 0.3 秒会显示当前层全部键位；按 Caps+/ 打开当前应用的键位速查。", "Hold Caps for about 0.3 seconds to see all keys in the current layer; press Caps+/ for the current app's shortcut reference."
        , "按住 Caps 约 0.3 秒会显示状态条；按 Caps+/ 打开键位速查；截图工具条的 OCR (O) / AI (A) 和 OCR 结果卡快捷键会直接显示在界面上。", "Hold Caps for about 0.3 seconds to show the status strip; press Caps+/ for the shortcut reference; the screenshot OCR (O) / AI (A) labels and OCR result shortcuts are shown directly in the UI."
        , "托盘 → 键位速查", "Tray → Shortcuts"
        , "检测到推荐键位 slash=KeyHelp 已被占用为 {}；为避免覆盖，没有自动添加该快捷键。", "The recommended slash=KeyHelp binding is already used by {}; the shortcut was not added."
        , "只替换仍是旧默认值的条目，或添加尚未占用的新默认快捷键；其他键不会改动。现在采纳吗？", "Only untouched old defaults are replaced, or new default shortcuts are added when their slots are free. Other keys are not changed. Apply now?"
        , "按住 Caps 约 0.3 秒会显示状态条；键位速查可从托盘打开，新配置默认用 Caps+/（旧配置可在推荐键位中加入）。截图工具条的 OCR (O) / AI (A) 和 OCR 结果卡快捷键会直接显示在界面上。", "Hold Caps for about 0.3 seconds to show the status strip; the shortcut reference is in the tray and new configs use Caps+/ by default (old configs can add it through the keymap recommendation). The screenshot OCR (O) / AI (A) labels and OCR result shortcuts are visible in the UI."
        , "新配置默认用 Caps+x 开始截图；旧配置不会被自动改写，可在 设置 → 键位 添加 x=Screenshot。", "New configs use Caps+x to start screenshots; old configs are not rewritten and can add x=Screenshot in Settings → Keymap."
        , "基础层 (BASE)", "Base layer (BASE)"
        , "Alt 层 (ALT)", "Alt layer (ALT)"
        , "Win 层 (WIN)", "Win layer (WIN)"
        , "启动行为、界面语言、Python、代理与 Caps 状态提示。", "Startup behavior, UI language, Python, proxy and Caps HUD."
        , "按住 Caps 进入基础层 (BASE)；按住 Caps 时再按 Alt 或 Win，进入对应层。双击 Caps 锁定，Esc 或再按 Caps 解锁。未绑定的键不会传给应用。", "Hold Caps for the base layer (BASE); while holding Caps, press Alt or Win for the Alt or Win layer. Double-tap Caps to latch; press Esc or Caps again to unlock. Unbound keys are not passed to the app."
        , "在设置中编辑", "Edit in Settings"
        , "请先选择一个键位", "Select a binding first"
        , "此处无法打开设置", "Settings cannot be opened from this row"
        , "无法打开设置：{}", "Could not open Settings: {}"
        , "Caps 层怎么用：按住 Caps 进入基础层 (BASE)；按住 Caps 时再按 Alt 或 Win，分别进入 Alt 层或 Win 层。双击 Caps 锁定，Esc 或再按 Caps 解锁。当前层没有绑定的键不会传给应用。", "How the Caps layer works: hold Caps for the base layer (BASE); while holding Caps, press Alt or Win for the Alt or Win layer. Double-tap Caps to latch; press Esc or Caps again to unlock. Keys without a binding in the current layer are not passed to the app."
        , "截图快捷键", "Screenshot shortcuts"
        , "F1 显示或关闭本帮助", "F1 show or hide this help"
        , "方向键 微调选区     Tab 吸附窗口边界     C 复制光标处颜色", "Arrow keys nudge selection     Tab snap window edges     C copy color under cursor"
        , "Enter / Ctrl+C 复制     Ctrl+S 保存 PNG     Backspace 清除选区", "Enter / Ctrl+C copy     Ctrl+S save PNG     Backspace clear selection"
        , "O 识别文字     A 问 AI", "O recognize text     A ask AI"
        , "标注模式：Esc 或右键返回选区，Backspace 撤销当前标注", "Annotation mode: Esc or right-click returns to selection; Backspace undoes the last annotation"
        , "方向键微调 · F1 快捷键", "Arrow keys nudge · F1 shortcuts"
        , "Esc 取消 · F1 快捷键", "Esc cancel · F1 shortcuts"
        , "当前层未绑定：{}", "Not bound in this layer: {}"
        , "无法打开设置：", "Could not open Settings: "
    )
}
