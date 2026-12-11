; English strings for the panel views: Diagnostics, About, the Managed panel, the
; translate popup and the notifier's own toasts.
;
; Keys are the Chinese source text passed to Strings.T() and must stay
; byte-identical (full-width punctuation, padding spaces and {} placeholders).
; Padded keys end where the 12-column Diagnostics label column ends, so the
; English values are padded to the same width.
;
; Entries that also exist in the base table repeat the same translation so this
; table is self-contained when merged into Strings' English map.
PanelsEnglish() {
    return Map(
        ; Diagnostics window
        "Capslock2 诊断", "Capslock2 Diagnostics",
        "复制", "Copy",
        "打开错误日志", "Open Error Log",
        "刷新", "Refresh",
        "打开配置", "Open Config",
        "关闭", "Close",
        "诊断信息已复制", "Diagnostics copied",
        "Capslock2 诊断  ", "Capslock2 Diagnostics  ",
        "快照失败：", "Snapshot failed: ",

        ; Diagnostics rows: labels padded to 12 columns
        "版本        ", "Version     ",
        "脚本        ", "Script      ",
        "工作目录    ", "Working dir ",
        "配置        ", "Config      ",
        "固定配置    ", "Pinned      ",
        "是（--config）", "Yes (--config)",
        "否（默认）", "No (default)",
        "配置状态    只读", "Config state  Read-only",
        "（读取失败）", " (read failed)",
        "配置告警    {}  （用户适配器：{}）", "Warnings    {}  (user adapters: {})",
        "运行时长    {} 秒  （上次重载 {}）", "Uptime      {} s  (last reload {})",
        "安全模式    是（钩子和热键已关闭）", "Safe mode   Yes (hooks and hotkeys off)",
        "开机启动    ", "Autostart   ",
        "消息级别    ", "Msg level   ",
        "代理        ", "Proxy       ",
        "暂停        ", "Suspended   ",
        "修饰层锁定  ", "Latched     ",
        "捕获中      ", "Capturing   ",
        "钩子        {}  （重启 {} 次）", "Hook        {}  (restarted {} times)",
        "管理员      ", "Admin       ",
        "当前修饰层  ", "Layer       ",
        "前台        ", "Foreground  ",
        "键位        {} 个禁用，{} 个不可抑制", "Keymap      {} disabled, {} unsuppressible",
        "后台托管", "Managed",
        "（未配置）", "(not configured)",
        "（本次运行无）", "(none this run)",
        "最近警告（{}/20）", "Recent warnings ({}/20)",
        "最近错误（{}/20）", "Recent errors ({}/20)",
        "错误日志    ", "Error log   ",

        ; Diagnostics states, adapter/autostart/level labels
        "是", "Yes",
        "否", "No",
        "已加载", "Loaded",
        "加载失败", "Load failed",
        "安全模式跳过", "Skipped in safe mode",
        "未安装", "Not installed",
        "已安装（当前配置）", "Installed (current config)",
        "已安装（其他配置）", "Installed (other config)",
        "未初始化", "Not initialized",
        "运行中", "Running",
        "已停止", "Stopped",
        "启动中", "Starting",
        "停止中", "Stopping",
        "错误", "Error",
        "已禁用", "Disabled",

        ; About window
        "关于 Capslock2", "About Capslock2",
        "版本 {}   ·   AutoHotkey {}", "Version {}   ·   AutoHotkey {}",
        "配置文件", "Config file",
        "脚本", "Script",

        ; Managed panel
        "Capslock2 后台托管", "Capslock2 Managed",
        "名称", "Name",
        "状态", "State",
        "详情", "Details",
        "启动", "Start",
        "停止", "Stop",
        "全部启动", "Start All",
        "全部停止", "Stop All",
        "打开界面", "Open UI",
        "请先选择一个条目", "Select an entry first",

        ; Translate popup
        "翻译", "Translate",
        "Capslock2 翻译", "Capslock2 Translation",
        "正在翻译...", "Translating...",
        "翻译中", "Translating",

        ; Notifier toasts
        "还没有错误记录", "No errors recorded yet"
    )
}
