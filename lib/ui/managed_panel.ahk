; Managed panel: a thin view over ManagedService. Owns its refresh timer.
class ManagedPanelUi {
    _managed := ""
    _tasks := ""
    _reporter := ""
    _commands := ""
    _gui := ""
    _list := ""

    __New(managed, tasks, reporter, commands) {
        this._managed := managed
        this._tasks := tasks
        this._reporter := reporter
        this._commands := commands
    }

    Show(hidden := false) {
        if IsObject(this._gui) {
            this._gui.Show()
            WinActivate("ahk_id " . this._gui.Hwnd)
            this._tasks.Every("managed.panel", 1000, this.Refresh.Bind(this))
            this.Refresh()
            return
        }

        g := Gui(, Strings.T("Capslock2 后台托管"))
        g.BackColor := "c" . UiTheme.Bg
        g.SetFont("s10 c" . UiTheme.TextPrimary, "Segoe UI")
    list := g.Add("ListView", "x10 y10 w580 h240 Grid -Multi LV0x10000", [Strings.T("名称"), Strings.T("状态"), Strings.T("详情")])
        list.ModifyCol(1, 120)
        list.ModifyCol(2, 110)
        list.ModifyCol(3, 340)
        g.Add("Button", "x10 y260 w70", Strings.T("启动")).OnEvent("Click", this._OnStart.Bind(this))
        g.Add("Button", "x90 y260 w70", Strings.T("停止")).OnEvent("Click", this._OnStop.Bind(this))
        g.Add("Button", "x170 y260 w80", Strings.T("全部启动")).OnEvent("Click", this._OnStartAll.Bind(this))
        g.Add("Button", "x260 y260 w80", Strings.T("全部停止")).OnEvent("Click", this._OnStopAll.Bind(this))
        g.Add("Button", "x350 y260 w80", Strings.T("打开界面")).OnEvent("Click", this._OnOpenUI.Bind(this))
        g.Add("Button", "x440 y260 w70", Strings.T("刷新")).OnEvent("Click", (*) => this.Refresh())
        g.Add("Button", "x520 y260 w70", Strings.T("关闭")).OnEvent("Click", (*) => this.Close())
        g.OnEvent("Close", this._OnClose.Bind(this))
        g.OnEvent("Escape", (*) => this.Close())

        this._gui := g
        this._list := list
        this._Fill()
        UiDark.Apply(g)
        ; Tests build the controls with a hidden window; production keeps the
        ; default visible path.
        if hidden
            g.Show("w600 h300 Hide")
        else
            g.Show("w600 h300")
        UiDark.AfterShow(g)
        this._tasks.Every("managed.panel", 1000, this.Refresh.Bind(this))
    }

    Refresh() {
        if not IsObject(this._list)
            return
        entries := this._managed.GetEntries()
        ; Grow/shrink at the end instead of clearing the whole list: the
        ; selection and scroll position survive a refresh.
        count := this._list.GetCount()
        while (count > entries.Length) {
            this._list.Delete(count)
            count -= 1
        }
        while (count < entries.Length) {
            this._list.Add(, "", "", "")
            count += 1
        }
        row := 1
        for entry in entries {
            this._list.Modify(row, , entry["Name"], this._StateLabel(entry["State"]), entry["Detail"])
            row++
        }
    }

    Close() {
        this._tasks.Cancel("managed.panel")
        if IsObject(this._gui)
            this._gui.Hide()
        this._gui := ""
        this._list := ""
    }

    _Fill() {
        this._list.Delete()
        for entry in this._managed.GetEntries()
            this._list.Add(, entry["Name"], this._StateLabel(entry["State"]), entry["Detail"])
    }

    _StateLabel(state) {
        switch state {
            case "Running":
                return "● " . Strings.T("运行中")
            case "Stopped":
                return "○ " . Strings.T("已停止")
            case "StartPending":
                return "… " . Strings.T("启动中")
            case "StopPending":
                return "… " . Strings.T("停止中")
            case "Error", "Disabled":
                return "! " . (state = "Error" ? Strings.T("错误") : Strings.T("已禁用"))
            default:
                return "· " . state
        }
    }

    _Selected() {
        row := this._list.GetNext()
        if (row = 0) {
            this._reporter.Warn(Strings.T("请先选择一个条目"))
            return ""
        }
        return this._list.GetText(row, 1)
    }

    _OnStart(*) {
        name := this._Selected()
        if (name != "")
            this._commands["managedStart"].Call(name)
    }

    _OnStop(*) {
        name := this._Selected()
        if (name != "")
            this._commands["managedStop"].Call(name)
    }

    _OnStartAll(*) {
        this._commands["managedStartAll"].Call()
    }

    _OnStopAll(*) {
        this._commands["managedStopAll"].Call()
    }

    _OnOpenUI(*) {
        name := this._Selected()
        if (name != "")
            this._commands["managedOpenUI"].Call(name)
    }

    _OnClose(*) {
        this.Close()
        return true
    }
}
