; Read-only health panel. The snapshot comes from App; this class only formats.
class DiagnosticsUi {
    static _current := ""

    _snapshot := ""
    _reporter := ""
    _openLog := ""
    _openConfig := ""
    _gui := ""
    _edit := ""

    __New(snapshotFn, reporter, openLogFn, openConfigFn := "") {
        this._snapshot := snapshotFn
        this._reporter := reporter
        this._openLog := openLogFn
        this._openConfig := openConfigFn
    }

    static Show(snapshotFn, reporter, openLogFn, openConfigFn := "") {
        if IsObject(DiagnosticsUi._current) {
            try {
                hwnd := DiagnosticsUi._current._gui.Hwnd
                if (hwnd and WinExist("ahk_id " . hwnd)) {
                    WinActivate("ahk_id " . hwnd)
                    DiagnosticsUi._current.Refresh()
                    return
                }
            }
        }
        ui := DiagnosticsUi(snapshotFn, reporter, openLogFn, openConfigFn)
        DiagnosticsUi._current := ui
        ui.Build()
    }

    Build() {
        this._gui := Gui(, Strings.T("Capslock2 诊断"))
        this._gui.BackColor := "c" . UiTheme.Bg
        this._gui.SetFont("s9 c" . UiTheme.TextPrimary, "Consolas")
        this._edit := this._gui.Add("Edit", "x10 y10 w600 h380 ReadOnly VScroll", this._Format())
        this._gui.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        this._gui.Add("Button", "x10 y400 w90", Strings.T("复制")).OnEvent("Click", (*) => this._Copy())
        this._gui.Add("Button", "x110 y400 w120", Strings.T("打开错误日志")).OnEvent("Click", (*) => this._openLog.Call())
        this._gui.Add("Button", "x240 y400 w90", Strings.T("刷新")).OnEvent("Click", (*) => this.Refresh())
        if (this._openConfig != "")
            this._gui.Add("Button", "x450 y400 w100", Strings.T("打开配置")).OnEvent("Click", (*) => this._openConfig.Call())
        this._gui.Add("Button", "x560 y400 w60", Strings.T("关闭")).OnEvent("Click", (*) => this.Close())
        this._gui.OnEvent("Close", (*) => this.Close())
        this._gui.OnEvent("Escape", (*) => this.Close())
        UiDark.Apply(this._gui)
        this._gui.Show("w630 h440")
        UiDark.AfterShow(this._gui)
    }

    Refresh() {
        if not IsObject(this._edit)
            return
        hEdit := this._edit.Hwnd
        ; Keep the reader's place: replacing the text scrolls a multiline Edit
        ; back to the top, so restore the previous first visible line.
        firstLine := DllCall("SendMessageW", "Ptr", hEdit, "UInt", 0xCE, "Ptr", 0, "Ptr", 0, "Ptr")
        this._edit.Value := this._Format()
        if (firstLine > 0)
            DllCall("SendMessageW", "Ptr", hEdit, "UInt", 0xB6, "Ptr", 0, "Ptr", firstLine, "Ptr")
    }

    Close() {
        try this._gui.Destroy()
        DiagnosticsUi._current := ""
    }

    _Copy() {
        A_Clipboard := this._edit.Value
        this._reporter.Info(Strings.T("诊断信息已复制"))
    }

    _Format() {
        try
            snapshot := this._snapshot.Call()
        catch Error as e {
            ; A broken snapshot must still open the panel: without this the whole
            ; window fails to build and the user gets an error dialog instead.
            text := Strings.T("Capslock2 诊断  ") . FormatTime(, "yyyy-MM-dd HH:mm:ss")
            text .= "`n`n" . Strings.T("快照失败：") . e.Message
            text .= "`n" . e.Stack
            return text
        }
        lines := []
        lines.Push(Strings.T("Capslock2 诊断  ") . FormatTime(, "yyyy-MM-dd HH:mm:ss"))
        lines.Push("------------------------------------------------------------")
        lines.Push(Strings.T("版本        ") . snapshot["AppVersion"])
        lines.Push("AHK         " . snapshot["AhkVersion"] . "  (" . snapshot["Bits"] . "-bit)")
        lines.Push(Strings.T("脚本        ") . snapshot["Script"])
        lines.Push(Strings.T("工作目录    ") . snapshot["WorkingDir"])
        lines.Push("")
        lines.Push(Strings.T("配置        ") . snapshot["Config"])
        lines.Push(Strings.T("固定配置    ") . (snapshot["Pinned"] ? Strings.T("是（--config）") : Strings.T("否（默认）")))
        if (snapshot["ConfigReadOnly"] or snapshot["ConfigReadFailed"])
            lines.Push(Strings.T("配置状态    只读") . (snapshot["ConfigReadFailed"] ? Strings.T("（读取失败）") : ""))
        lines.Push(Format(Strings.T("配置告警    {}  （用户适配器：{}）"), snapshot["ConfigWarnings"], this._UserAdapters(snapshot["UserAdapters"])))
        lines.Push(Format(Strings.T("运行时长    {} 秒  （上次重载 {}）"), snapshot["Uptime"], snapshot["LastReload"]))
        if snapshot["SafeMode"]
            lines.Push(Strings.T("安全模式    是（钩子和热键已关闭）"))
        lines.Push(Strings.T("开机启动    ") . this._Autostart(snapshot["Autostart"]))
        lines.Push(Strings.T("消息级别    ") . this._MsgLevel(snapshot["MsgLevel"]))
        lines.Push(Strings.T("代理        ") . snapshot["Proxy"])
        lines.Push("")
        lines.Push(Strings.T("暂停        ") . (snapshot["Suspended"] ? Strings.T("是") : Strings.T("否")))
        lines.Push(Strings.T("修饰层锁定  ") . (snapshot["Latched"] ? Strings.T("是") : Strings.T("否")))
        lines.Push(Strings.T("捕获中      ") . (snapshot["Capturing"] ? Strings.T("是") : Strings.T("否")))
        lines.Push(Format(Strings.T("钩子        {}  （重启 {} 次）"), this._Hook(snapshot["Hook"]), snapshot["HookRestarts"]))
        lines.Push(Strings.T("管理员      ") . (snapshot["Admin"] ? Strings.T("是") : Strings.T("否")))
        lines.Push(Strings.T("当前修饰层  ") . this._Layer(snapshot["Layer"]))
        lines.Push("CapsLock    " . snapshot["CapsLock"])
        lines.Push(Strings.T("前台        ") . snapshot["Foreground"])
        lines.Push(Format(Strings.T("键位        {} 个禁用，{} 个不可抑制"), snapshot["KeymapDisabled"], snapshot["KeymapAdvisories"]))
        lines.Push("")
        lines.Push(Strings.T("后台托管"))
        managed := snapshot["Managed"]
        if (managed.Length = 0)
            lines.Push("  " . Strings.T("（未配置）"))
        else
            for entry in managed
                lines.Push("  " . entry["Name"] . "  [" . this._ManagedState(entry["State"]) . "]  " . entry["Detail"])
        lines.Push("")
        lines.Push(Strings.T("最近一次 AI 失败（本次运行）"))
        failureInfo := snapshot.Has("LastAiFailure") ? snapshot["LastAiFailure"] : ""
        if not IsObject(failureInfo) or not failureInfo.Has("Stage")
            lines.Push("  " . Strings.T("（本次运行无）"))
        else {
            lines.Push("  " . Strings.T("时间    ") . failureInfo["Time"])
            lines.Push("  " . Strings.T("动作    ") . failureInfo["Action"])
            lines.Push("  " . Strings.T("模型    ") . failureInfo["Model"])
            lines.Push("  " . Format(Strings.T("请求    {} · {} · 第 {} 轮"),
                failureInfo["Stream"] ? Strings.T("流式") : Strings.T("非流式"),
                failureInfo["Web"] ? Strings.T("联网") : Strings.T("不联网"), failureInfo["Round"]))
            lines.Push("  " . Strings.T("阶段    ") . this._AiFailureStage(failureInfo["Stage"]))
            lines.Push("  " . Strings.T("重试    ") . (failureInfo["AutoRetried"] ? Strings.T("已自动重试") : Strings.T("未自动重试")))
            if failureInfo["StreamFallback"]
                lines.Push("  " . Strings.T("已回退到非流式"))
            lines.Push("  " . Strings.T("摘要    ") . StrReplace(StrReplace("" . failureInfo["Message"], "`r", ""), "`n", " | "))
        }
        lines.Push("")
        warnings := snapshot["Warnings"]
        lines.Push(Format(Strings.T("最近警告（{}/20）"), warnings.Length))
        if (warnings.Length = 0)
            lines.Push("  " . Strings.T("（本次运行无）"))
        else
            for item in warnings
                lines.Push("  " . item["Time"] . "  " . StrReplace(item["Msg"], "`n", " | "))
        lines.Push("")
        errors := snapshot["Errors"]
        lines.Push(Format(Strings.T("最近错误（{}/20）"), errors.Length))
        if (errors.Length = 0)
            lines.Push("  " . Strings.T("（本次运行无）"))
        else
            for item in errors
                lines.Push("  " . item["Time"] . "  " . StrReplace(item["Msg"], "`n", " | "))
        lines.Push("")
        lines.Push(Strings.T("错误日志    ") . snapshot["LogPath"])
        return DiagnosticsUi.Join(lines)
    }

    _MsgLevel(level) {
        names := Strings.MsgLevelNames()
        index := Min(Max(Integer(level) + 1, 1), names.Length)
        return names[index] . " (" . level . ")"
    }

    _UserAdapters(text) {
        if (text = "loaded")
            return Strings.T("已加载")
        if (text = "failed")
            return Strings.T("加载失败")
        if InStr(text, "skipped")
            return Strings.T("安全模式跳过")
        return text
    }

    _Autostart(text) {
        switch text {
            case "not installed":
                return Strings.T("未安装")
            case "installed (this config)":
                return Strings.T("已安装（当前配置）")
            case "installed (different config)":
                return Strings.T("已安装（其他配置）")
            case "not initialized":
                return Strings.T("未初始化")
            default:
                return text
        }
    }

    _Hook(text) {
        return Strings.Hook(text)
    }

    _AiFailureStage(stage) {
        switch stage {
            case "build": return Strings.T("构建请求")
            case "connect": return Strings.T("连接服务")
            case "timeout": return Strings.T("请求超时")
            case "parse": return Strings.T("解析响应")
            case "stream": return Strings.T("读取流式响应")
            default: return Strings.T("请求服务")
        }
    }

    _Layer(text) {
        return Strings.Layer(text)
    }

    _ManagedState(text) {
        switch text {
            case "Running":
                return Strings.T("运行中")
            case "Stopped":
                return Strings.T("已停止")
            case "StartPending":
                return Strings.T("启动中")
            case "StopPending":
                return Strings.T("停止中")
            case "Error":
                return Strings.T("错误")
            case "Disabled":
                return Strings.T("已禁用")
            default:
                return text
        }
    }

    static Join(lines) {
        out := ""
        for line in lines
            out .= line . "`n"
        return RTrim(out, "`n")
    }
}
