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
        "发送按键", "Send keystrokes"
    )
}
