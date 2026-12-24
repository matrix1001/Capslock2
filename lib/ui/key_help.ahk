; Shortcut reference. It snapshots the current foreground app's effective
; keymap (including app overrides) when opened; entries are grouped by
; BASE/ALT/WIN and filterable. Editing is delegated through a callback so the
; window keeps no App reference.
class KeyHelpUi {
    static _current := ""
    static WinW := 720
    static WinH := 520

    _gui := ""
    _list := ""
    _search := ""
    _status := ""
    _model := ""
    _reporter := ""
    _rows := []
    _filtered := []
    _visibleRows := []
    _hidden := false
    _editCallback := ""

    static Show(keymapSvc, windowSvc, reporter := "", hidden := false, contextHwnd := 0,
        editCallback := "") {
        if IsObject(KeyHelpUi._current)
            try KeyHelpUi._current._gui.Destroy()
        activeHwnd := 0
        activeTitle := ""
        activeExe := ""
        if (contextHwnd and WinExist("ahk_id " . contextHwnd))
            activeHwnd := contextHwnd
        else
            try activeHwnd := windowSvc.ActiveHwnd()
        if activeHwnd and WinExist("ahk_id " . activeHwnd) {
            try activeTitle := windowSvc.TitleOf(activeHwnd)
            try activeExe := windowSvc.ExeOf(activeHwnd)
        }
        if (activeExe = "") {
            try activeExe := windowSvc.ActiveExe()
        }
        model := KeyHelpModel.Build(keymapSvc, activeExe, activeTitle)
        ui := KeyHelpUi(model, reporter, hidden, editCallback)
        KeyHelpUi._current := ui
        ui.Build()
        if not hidden
            try ui._search.Focus()
        return ui
    }

    __New(model, reporter := "", hidden := false, editCallback := "") {
        this._model := model
        this._reporter := reporter
        this._hidden := hidden
        this._editCallback := editCallback
    }

    Build() {
        g := Gui(, Strings.T("键位速查 - Capslock2"))
        this._gui := g
        g.BackColor := "c" . UiTheme.Bg
        g.SetFont("s12 bold c" . UiTheme.TextPrimary, UiTheme.Font)

        appText := Trim("" . this._model["Title"])
        exeName := Trim("" . this._model["Exe"])
        if (appText = "")
            appText := exeName
        else if (exeName != "" and InStr(StrLower(appText), StrLower(exeName)) = 0)
            appText .= " (" . exeName . ")"
        if (appText = "")
            appText := Strings.T("未知应用")
        g.Add("Text", "x20 y16 w680 h24", Format(Strings.T("当前应用：{}"), appText))

        total := 0
        for layer in KeyHelpModel.LayerOrder()
            total += this._model["Layers"][layer].Length
        summary := Format(Strings.T("{} 个键位 · {} 个应用专用覆盖"), total,
            this._model["OverrideCount"])
        if (this._model["Warnings"].Length > 0)
            summary .= " · " . Format(Strings.T("{} 个失效绑定"), this._model["Warnings"].Length)
        g.SetFont("s9 c" . UiTheme.TextMuted, UiTheme.Font)
        g.Add("Text", "x20 y44 w680 h18", summary)

        g.SetFont("s9 c" . UiTheme.TextMuted, UiTheme.Font)
        g.Add("Text", "x20 y64 w680 h30 +Wrap",
            Strings.T("按住 Caps 进入基础层 (BASE)；按住 Caps 时再按 Alt 或 Win，进入对应层。双击 Caps 锁定，Esc 或再按 Caps 解锁。未绑定的键不会传给应用。"))

        g.SetFont("s9 c" . UiTheme.TextSecondary, UiTheme.Font)
        g.Add("Text", "x20 y102 w58 h22", Strings.T("搜索："))
        this._search := g.Add("Edit", "x82 y98 w330 h24", "")
        this._search.OnEvent("Change", (*) => this._RenderList())

        g.SetFont("s9 c" . UiTheme.TextPrimary, UiTheme.Font)
        this._list := g.Add("ListView", "x20 y132 w680 h308 -Multi LV0x10000",
            [Strings.T("层"), Strings.T("按键"), Strings.T("功能")])
        this._list.ModifyCol(1, 86)
        this._list.ModifyCol(2, 140)
        this._list.ModifyCol(3, 440)

        g.SetFont("s9 c" . UiTheme.TextMuted, UiTheme.Font)
        this._status := g.Add("Text", "x20 y448 w680 h20", "")
        g.SetFont("s9 c" . UiTheme.TextPrimary, UiTheme.Font)
        g.Add("Button", "x20 y480 w130 h28", Strings.T("复制当前列表")).OnEvent("Click",
            (*) => this._Copy())
        g.Add("Button", "x160 y480 w130 h28", Strings.T("在设置中编辑")).OnEvent("Click",
            (*) => this._EditSelected())
        g.Add("Button", "x600 y480 w100 h28", Strings.T("关闭")).OnEvent("Click",
            (*) => this._Close())

        g.OnEvent("Escape", (*) => this._Close())
        g.OnEvent("Close", (*) => this._Close())
        UiDark.Apply(g)

        this._CollectRows()
        this._RenderList()
        if this._hidden
            g.Show(Format("w{} h{} Hide", KeyHelpUi.WinW, KeyHelpUi.WinH))
        else
            g.Show(Format("w{} h{} Center", KeyHelpUi.WinW, KeyHelpUi.WinH))
        UiDark.AfterShow(g)
    }

    _CollectRows() {
        this._rows := []
        for layer in KeyHelpModel.LayerOrder() {
            layerName := Strings.LayerWithCode(layer)
            items := this._model["Layers"][layer]
            if (items.Length = 0) {
                this._PushRow(layerName, "—", Strings.T("该层暂无绑定"), "empty " . layer,
                    "Keymap", "", true)
                continue
            }
            for item in items {
                title := item["Title"]
                if item["Override"]
                    title .= " · " . Strings.T("应用覆盖")
                this._PushRow(layerName, item["KeyLabel"], title,
                    item["Raw"] . " " . item["Section"] . " " . item["Adapter"],
                    item["Section"], item["FullKey"], true)
            }
        }
        for warning in this._model["Warnings"] {
            this._PushRow(Strings.T("警告"), warning.Section . "." . warning.Key,
                warning.Raw . " — " . warning.Failure.Message, "warning invalid",
                warning.Section, warning.Key, true)
        }
    }

    _PushRow(layerName, keyLabel, title, extra := "", editSection := "", editKey := "",
        canEdit := false) {
        this._rows.Push(Map(
            "LayerName", layerName,
            "KeyLabel", keyLabel,
            "Title", title,
            "EditSection", editSection,
            "EditKey", editKey,
            "CanEdit", canEdit,
            "Search", StrLower(layerName . " " . keyLabel . " " . title . " " . extra)
        ))
    }

    _RenderList() {
        if not IsObject(this._list)
            return
        this._list.Delete()
        tokens := LauncherSearch.Tokenize(this._search.Value)
        this._filtered := []
        this._visibleRows := []
        for row in this._rows {
            matched := true
            for token in tokens {
                if InStr(row["Search"], token, true) = 0 {
                    matched := false
                    break
                }
            }
            if not matched
                continue
            this._filtered.Push(row)
            this._visibleRows.Push(row)
            this._list.Add(, row["LayerName"], row["KeyLabel"], row["Title"])
        }
        if (tokens.Length = 0)
            this._status.Value := Format(Strings.T("共 {} 项"), this._rows.Length)
        else if (this._filtered.Length = 0)
            this._status.Value := Strings.T("未找到匹配的键位")
        else
            this._status.Value := Format(Strings.T("显示 {} / {} 项"),
                this._filtered.Length, this._rows.Length)
    }

    _Copy() {
        text := ""
        for row in this._filtered
            text .= row["LayerName"] . "`t" . row["KeyLabel"] . "`t" . row["Title"] . "`n"
        try A_Clipboard := text
        catch as err {
            this._status.Value := Strings.T("复制失败：") . err.Message
            return
        }
        if this._filtered.Length = 0
            this._status.Value := Strings.T("未找到匹配的键位")
        else
            this._status.Value := Strings.T("键位速查已复制")
        if IsObject(this._reporter)
            try this._reporter.Info(Strings.T("键位速查已复制"))
    }

    _EditSelected() {
        rowIndex := this._list.GetNext()
        if (rowIndex = 0 or rowIndex > this._visibleRows.Length) {
            this._status.Value := Strings.T("请先选择一个键位")
            return
        }
        row := this._visibleRows[rowIndex]
        if (not row["CanEdit"] or not IsObject(this._editCallback)) {
            this._status.Value := Strings.T("此处无法打开设置")
            return
        }
        editSection := row["EditSection"]
        editKey := row["EditKey"]
        callback := this._editCallback
        this._Close()
        try callback.Call(editSection, editKey)
        catch as err
            if IsObject(this._reporter)
                this._reporter.Warn(Strings.T("无法打开设置：") . err.Message, "keyhelp")
    }

    _Close() {
        try this._gui.Destroy()
        if (KeyHelpUi._current = this)
            KeyHelpUi._current := ""
    }
}
