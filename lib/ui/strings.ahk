; UI strings. Chinese text is the source key: T("设置...") returns the English
; mapping when [Basic] Language resolves to "en", and the Chinese text itself
; otherwise. A missing mapping therefore degrades to Chinese instead of a raw
; key name, and strings-test asserts that every literal passed to T() in lib/
; has an entry in the English map.
;
; Language resolution: [Basic] Language=auto|zh|en. "auto" follows the Windows
; UI language; Chinese LCIDs all end in 04 (0804 zh-CN, 0404 zh-TW, ...).
class Strings {
    static _lang := "zh"
    static _en := ""

    static Init(language) {
        this._en := this._English()
        this._lang := this.Resolve(language)
        return this._lang
    }

    static Resolve(language) {
        value := Trim(StrLower(language))
        if (value = "zh" or value = "en")
            return value
        return SubStr(A_Language, 3, 2) = "04" ? "zh" : "en"
    }

    static T(text) {
        if (Strings._lang != "en")
            return text
        if not IsObject(Strings._en)
            Strings._en := Strings._English()
        return Strings._en.Has(text) ? Strings._en[text] : text
    }

    static Has(text) {
        if not IsObject(Strings._en)
            Strings._en := Strings._English()
        return Strings._en.Has(text)
    }

    static English() => Strings._English()

    ; The message-level names double as tray radio labels and diagnostics text.
    static MsgLevelNames() {
        return [
            Strings.T("调试（全部）"), Strings.T("普通"),
            Strings.T("仅警告"), Strings.T("禁用")
        ]
    }

    static Layer(value) {
        switch value {
            case "-": return Strings.T("无")
            case "base": return Strings.T("基础")
            case "alt": return Strings.T("Alt")
            case "win": return Strings.T("Win")
        }
        return value
    }

    static LayerWithCode(value) {
        switch value {
            case "-": return Strings.T("无")
            case "base": return Strings.T("基础层 (BASE)")
            case "alt": return Strings.T("Alt 层 (ALT)")
            case "win": return Strings.T("Win 层 (WIN)")
        }
        return value
    }

    static Hook(value) {
        switch value {
            case "running": return Strings.T("运行中")
            case "stopped": return Strings.T("已停止")
            case "idle": return Strings.T("空闲")
            case "suspended": return Strings.T("已暂停")
        }
        return value
    }

    static _English() {
        merged := Strings._CoreEnglish()
        Strings._Merge(merged, SettingsEnglish())
        Strings._Merge(merged, PanelsEnglish())
        Strings._Merge(merged, AppEnglish())
        Strings._Merge(merged, ServicesEnglish())
        return merged
    }

    static _Merge(target, extra) {
        for key, value in extra
            target[key] := value
    }

    static _CoreEnglish() {
        return Map(
            ; Tray menu
            "设置...", "Settings...",
            "重载脚本", "Reload Script",
            "诊断...", "Diagnostics...",
            "更多", "More",
            "退出 Capslock2", "Exit Capslock2",
            "暂停 Capslock2", "Suspend Capslock2",
            "恢复 Capslock2", "Resume Capslock2",
            "打开后台托管面板...", "Open Managed Panel...",
            "（未配置）", "(not configured)",
            "全部启动", "Start All",
            "全部停止", "Stop All",
            "后台托管（{}/{}）", "Managed ({}/{})",
            "后台托管（{}/{}，{} 个错误）", "Managed ({}/{}, {} errors)",
            "重载配置", "Reload Config",
            "打开文件夹", "Open Folder",
            "配置文件夹", "Config folder",
            "脚本文件夹", "Script folder",
            "错误日志", "Error log",
            "消息级别", "Message level",
            "选项", "Options",
            "关于 Capslock2...", "About Capslock2...",
            "全屏时禁用", "Disable in fullscreen",
            "开机启动", "Run at login",
            "以管理员身份运行", "Run as administrator",
            "代理设置...", "Proxy settings...",
            ; Tray tooltip
            "Capslock2 - {}", "Capslock2 - {}",
            "配置：", "Config: ",
            "修饰层：{}", "Layer: {}",
            "钩子：{}", "Hook: {}",
            "后台托管：{}/{}", "Managed: {}/{}",
            "  错误：{}", "  Errors: {}",
            "运行中", "Running",
            "已暂停", "Suspended",
            "（锁定）", " (latched)",
            "无", "None",
            "基础", "Basic",
            "Alt", "Alt",
            "Win", "Win",
            "已停止", "Stopped",
            "空闲", "Idle",
            ; Message levels
            "调试（全部）", "Debug (all)",
            "普通", "Normal",
            "仅警告", "Warnings only",
            "禁用", "Off",
            ; Proxy dialog
            "编辑系统代理", "Edit system proxy",
            "ip:端口", "host:port",
            "启用系统代理", "Enable system proxy",
            "确定", "OK",
            "取消", "Cancel"
        )
    }
}
