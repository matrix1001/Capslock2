; Adapters are the only callable names available to keymap strings.
class BuiltinAdapters {
    _app := ""
    _translateRequest := ""
    _translateSource := ""
    _translateDeadline := 0

    __New(app) {
        this._app := app
    }

    SendKey(args) {
        Send(args[1])
    }

    Window(args) {
        path := this._app.config.GetRaw("Switch", args[1])
        if (path = "") {
            this._app.reporter.Warn(Strings.T("找不到窗口条目：") . args[1], "window")
            return
        }
        this._app.window.ActivateOrLaunch(path)
    }

    QWindow(args) {
        outcome := this._app.window.QWindowToggle(args[1])
        switch outcome {
            case "not_bound":
                this._app.reporter.Info(Format(Strings.T("QWindow {}：尚未绑定（先用 QWindowBind；绑定只在本次运行有效）"), args[1]))
            case "closed":
                this._app.reporter.Info(Format(Strings.T("QWindow {}：窗口已关闭，绑定已清除"), args[1]))
        }
    }

    QWindowBind(args) {
        title := this._app.window.QWindowBind(args[1])
        if (title != "")
            this._app.reporter.Info(Format(Strings.T("QWindow {} <- {}（仅本次运行）"), args[1], title))
        else
            this._app.reporter.Info(Format(Strings.T("QWindow {}：绑定失败"), args[1]))
    }

    WindowKill(args) {
        this._app.window.KillActive()
    }

    WindowToggleOnTop(args) {
        isTop := this._app.window.ToggleAlwaysOnTop()
        this._app.reporter.Info(isTop ? Strings.T("窗口已置顶") : Strings.T("已取消置顶"))
    }

    SameWindowSwitch(args) {
        this._app.window.SameProcessSwitch()
    }

    TranslateSelected(args) {
        this._CancelTranslate()
        this._app.popup.Dismiss()
        text := this._app.clipboard.GetSelectedText()
        if (Trim(text) = "") {
            if this._app.clipboard.BlockedByPassword
                this._app.reporter.Info(Strings.T("密码框不支持取词"))
            else
                this._app.reporter.Info(Strings.T("没有选中文本"))
            return
        }

        text := TextUtil.PunctTrim(text)
        ; A repeated selection should be instant and should not spend MyMemory
        ; quota; the cache is memory-only and keyed by language pair + text.
        cached := this._app.translate.Lookup(text)
        if (cached != "") {
            this._app.popup.Show(cached)
            return
        }

        built := this._app.translate.Build(text)
        if not built.Ok {
            this._app.ReportFailure(built.Failure, "translate")
            return
        }

        started := this._app.http.BeginGet(built.Value.Url, built.Value.Headers, 8000, built.Value.Proxy)
        if not started.Ok {
            this._app.ReportFailure(started.Failure, "translate")
            return
        }

        this._translateRequest := started.Value
        this._translateSource := text
        this._translateDeadline := A_TickCount + 12000
        this._app.popup.ShowBusy()
        this._app.tasks.Every("translate.poll", 80, () => this._PollTranslate())
    }

    _CancelTranslate() {
        this._app.tasks.Cancel("translate.poll")
        if IsObject(this._translateRequest) {
            this._translateRequest.Abort()
            this._translateRequest := ""
        }
    }

    _PollTranslate() {
        if not IsObject(this._translateRequest) {
            this._app.tasks.Cancel("translate.poll")
            return
        }

        outcome := this._translateRequest.Poll()
        if (outcome.State = "pending") {
            if (A_TickCount < this._translateDeadline)
                return
            this._CancelTranslate()
            this._app.popup.Dismiss()
            this._app.ReportFailure(Failure("timeout", Strings.T("翻译超时"), "translate"), "translate")
            return
        }

        this._translateRequest := ""
        this._app.tasks.Cancel("translate.poll")

        if (outcome.State = "error") {
            this._app.popup.Dismiss()
            this._app.ReportFailure(outcome.Failure, "translate")
            return
        }

        parsed := this._app.translate.Parse(outcome.Text)
        if not parsed.Ok {
            this._app.popup.Dismiss()
            this._app.ReportFailure(parsed.Failure, "translate")
            return
        }
        this._app.translate.Remember(this._translateSource, parsed.Value)
        this._app.popup.Show(parsed.Value)
    }

    ToggleCapsLock(args) {
        this._app.input.ToggleCapsLock()
    }

    ToggleProxy(args) {
        ProxyRegistry.Toggle()
        this._app.reporter.Info(ProxyRegistry.Enabled() ? Strings.T("系统代理已启用") : Strings.T("系统代理已禁用"))
    }

    ToggleSuspend(args) {
        this._app.ToggleSuspend()
    }

    ReloadScript(args) {
        this._app.ReloadScript()
    }

    TestPython(args) {
        code := "import sys`nprint(f'Python {sys.version}')`nprint('Hello from Capslock2!')"
        outcome := this._app.python.Run(code)
        if not outcome.Ok {
            this._app.ReportFailure(outcome.Failure, "python")
            return
        }
        this._app.reporter.Info(outcome.Value != "" ? outcome.Value : Strings.T("没有输出（检查 Python 路径）"))
    }

    ToggleManaged(args) {
        outcome := this._app.managed.Toggle(args[1])
        if not outcome.Ok
            this._app.ReportFailure(outcome.Failure, "managed")
    }

    ManagedPanel(args) {
        this._app.ShowManagedPanel()
    }

    ManagedStatus(args) {
        status := this._app.managed.GetStatus(args[1])
        this._app.reporter.Info(Format(Strings.T("{}：{}（{}）"), args[1], status.State, status.Detail))
    }

    ShowDiagnostics(args) {
        this._app.ShowDiagnostics()
    }
}

RegisterBuiltinAdapters(registry, app) {
    adapters := BuiltinAdapters(app)
    registry.Register("Window", adapters.Window.Bind(adapters), 1, 1, Strings.T("激活或启动 [Switch] 条目"), "Window")
    registry.Register("QWindow", adapters.QWindow.Bind(adapters), 1, 1, Strings.T("切换到快速窗口 N"), "Window")
    registry.Register("QWindowBind", adapters.QWindowBind.Bind(adapters), 1, 1, Strings.T("把当前窗口绑定到 N"), "Window")
    registry.Register("WindowKill", adapters.WindowKill.Bind(adapters), 0, 0, Strings.T("关闭当前窗口"), "Window")
    registry.Register("WindowToggleOnTop", adapters.WindowToggleOnTop.Bind(adapters), 0, 0, Strings.T("切换窗口置顶"), "Window")
    registry.Register("SameWindowSwitch", adapters.SameWindowSwitch.Bind(adapters), 0, 0, Strings.T("在同应用窗口间循环"), "Window")

    registry.Register("TranslateSelected", adapters.TranslateSelected.Bind(adapters), 0, 0, Strings.T("翻译选中的文本"), "Translation")

    registry.Register("ToggleCapsLock", adapters.ToggleCapsLock.Bind(adapters), 0, 0, Strings.T("切换 CapsLock 状态"), "System")
    registry.Register("ToggleProxy", adapters.ToggleProxy.Bind(adapters), 0, 0, Strings.T("开关系统代理"), "System")
    registry.Register("ToggleSuspend", adapters.ToggleSuspend.Bind(adapters), 0, 0, Strings.T("暂停或恢复 Capslock2"), "System")
    registry.Register("ReloadScript", adapters.ReloadScript.Bind(adapters), 0, 0, Strings.T("重载脚本和配置"), "System")
    registry.Register("TestPython", adapters.TestPython.Bind(adapters), 0, 0, Strings.T("运行 Python 冒烟测试"), "System")

    registry.Register("ToggleManaged", adapters.ToggleManaged.Bind(adapters), 1, 1, Strings.T("启动或停止 [Managed] 条目"), "Managed")
    registry.Register("ManagedPanel", adapters.ManagedPanel.Bind(adapters), 0, 0, Strings.T("打开后台托管面板"), "Managed")
    registry.Register("ManagedStatus", adapters.ManagedStatus.Bind(adapters), 1, 1, Strings.T("显示后台托管条目状态"), "Managed")

    registry.Register("ShowDiagnostics", adapters.ShowDiagnostics.Bind(adapters), 0, 0, Strings.T("打开诊断面板"), "Diagnostics")

    registry.Register("Send", adapters.SendKey.Bind(adapters), 1, 1, Strings.T("发送按键"), "Built-in")
}
