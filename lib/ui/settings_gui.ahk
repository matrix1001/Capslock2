; Settings view. Reads/applies through SettingsModel; never touches App.
class SettingsGui {
    static _current := ""
    static _lastPos := ""

    _model := ""
    _commands := ""
    _reporter := ""
    _input := ""
    _tasks := ""
    _hotkeys := ""
    _ai := ""
    _launcherFileIndex := ""
    _clipboardHistory := ""
    _gui := ""
    _nav := ""
    _navLabels := []
    _activePage := 1
    _currentPage := 0
    _pageControls := []
    _contentOffsetX := 0
    _contentOffsetY := 0
    _baseTitle := ""
    _pageHeading := ""
    _pageDescription := ""
    _pageDescriptions := []
    _statusText := ""
    _removedLayers := []
    _dirty := false
    _closing := false
    _openedContent := ""
    _managedRows := []
    _managedList := ""
    _aiControls := ""
    _aiRows := []
    _aiList := ""
    _aiHistoryLabel := ""
    _aiTestRequest := ""
    _aiTestButton := ""
    _aiTestModel := ""
    _aiTestDeadline := 0
    _launcherSnippetRows := []
    _launcherSnippetList := ""
    _launcherCommandRows := []
    _launcherCommandList := ""
    _launcherFileControls := ""
    _launcherClipControls := ""
    _launcherFileStatus := ""
    _launcherClipStatus := ""
    _launcherClipPauseBtn := ""
    _launcherStatusKey := ""
    _launcherPageControls := []
    _launcherSectionSelect := ""
    _launcherShortcutsStale := false
    _picking := false
    _pickOverlay := ""
    _pickHint := ""
    _pickMode := ""
    _pickOverlayShow := ""
    _pickHintShow := ""
    _pickDetail := ""
    _pickBorders := []
    _pickFrameShown := false
    _pickHoverRoot := 0
    _pickHoverRect := ""
    _pickHoverBox := ""
    _pickScale := 1

    static Open(model, commands, reporter, input := "", tasks := "", hotkeys := "", ai := "", fileIndex := "", clipboardHistory := "") {
        if IsObject(SettingsGui._current) {
            try {
                hwnd := SettingsGui._current._gui.Hwnd
                if (hwnd and WinExist("ahk_id " . hwnd)) {
                    WinActivate("ahk_id " . hwnd)
                    return
                }
            }
        }
        inst := SettingsGui(model, commands, reporter, input, tasks, hotkeys, ai, fileIndex, clipboardHistory)
        SettingsGui._current := inst
        inst.Show()
    }

    ; DropDownList.Value is the 1-based index; the display string is .Text.
    static LayerName(control) => control.Text

    static ProxyNames() {
        return [Strings.T("不使用"), Strings.T("系统"), Strings.T("强制")]
    }

    ; The displayed strings are translated, so map the selection by index: a
    ; language switch between Show() and Save() must not change the value.
    static ProxyMode(control) {
        switch control.Value {
            case 2: return "system"
            case 3: return "force"
        }
        return ""
    }

    static MsgLevel(control) {
        index := control.Value
        return (index >= 1 and index <= 4) ? index - 1 : 1
    }

    static LanguageNames() {
        return [Strings.T("跟随系统"), Strings.T("中文"), "English"]
    }

    static LanguageIndex(value) {
        switch value {
            case "zh": return 2
            case "en": return 3
        }
        return 1
    }

    ; Same index rule as Proxy/MsgLevel: the labels are translated, the value
    ; is not.
    static LanguageMode(control) {
        switch control.Value {
            case 2: return "zh"
            case 3: return "en"
        }
        return "auto"
    }

    static ThemeNames() {
        return [Strings.T("深色"), Strings.T("浅色")]
    }

    static ThemeIndex(value) => value = "light" ? 2 : 1

    static ThemeMode(control) => control.Value = 2 ? "light" : "dark"

    ; Panic is a safety hotkey, so the UI only offers presets: an invalid
    ; custom value would fail to bind at the next start and leave the user with
    ; no emergency exit. A custom value from the INI is kept as an extra entry.
    static PanicNames() {
        return [
            Strings.T("Ctrl+Alt+Shift+Esc（默认）"),
            Strings.T("Ctrl+Alt+Esc"),
            Strings.T("Ctrl+Shift+Esc"),
            Strings.T("禁用")
        ]
    }

    static PanicValues() {
        return ["^!+Esc", "^!Esc", "^+Esc", ""]
    }

    static PanicIndex(value) {
        values := SettingsGui.PanicValues()
        loop values.Length {
            if (values[A_Index] = value)
                return A_Index
        }
        return 0
    }

    static PanicMode(control) {
        values := SettingsGui.PanicValues()
        index := control.Value
        return (index >= 1 and index <= values.Length) ? values[index] : ""
    }

    __New(model, commands, reporter, input := "", tasks := "", hotkeys := "", ai := "", fileIndex := "", clipboardHistory := "") {
        this._model := model
        this._commands := commands
        this._reporter := reporter
        this._input := input
        this._tasks := tasks
        this._hotkeys := hotkeys
        this._ai := ai
        this._launcherFileIndex := fileIndex
        this._clipboardHistory := clipboardHistory
    }

    Show(hidden := false) {
        this._baseTitle := Strings.T("Capslock2 设置")
        this._gui := Gui(, this._baseTitle)
        this._gui.BackColor := "c" . UiTheme.Bg
        this._gui.SetFont(UiTheme.FontBody . " c" . UiTheme.TextPrimary, UiTheme.Font)
        this._contentOffsetX := 0
        this._currentPage := 0
        this._activePage := 1
        this._pageControls := [[], [], [], [], [], [], []]
        this._Add("Text", "x14 y12 w146 c" . UiTheme.TextSecondary, "Capslock2")
        this._nav := this._Add("ListView", "x12 y40 w148 h" . (UiTheme.SettingsH - 64)
            . " -Multi -Hdr LV0x10000", [""])
        this._nav.ModifyCol(1, 142)
        this._navLabels := [Strings.T("基础"), Strings.T("键位"), Strings.T("窗口"),
            Strings.T("后台托管"), Strings.T("翻译"), "AI", Strings.T("启动器")]
        for label in this._navLabels
            this._nav.Add(, "  " . label)
        this._nav.OnEvent("ItemSelect", (*) => this._OnNavChange())
        this._Add("Text", "x172 y14 w1 h" . (UiTheme.SettingsH - 30) . " Background" . UiTheme.Divider, "")
        this._contentOffsetX := UiTheme.SettingsNavW
        this._pageHeading := this._Add("Text", "x20 y8 w560", "")
        this._pageHeading.SetFont(UiTheme.FontTitle . " bold c" . UiTheme.TextPrimary, UiTheme.Font)
        this._pageDescription := this._Add("Text", "x20 y30 w560 c" . UiTheme.TextMuted, "")
        this._pageDescriptions := [
            Strings.T("启动行为、界面语言、Python 与代理。"),
            Strings.T("管理基础层和按应用生效的 Caps 层按键。"),
            Strings.T("维护窗口名称、匹配规则与启动项。"),
            Strings.T("管理随 Capslock2 启动/停止的进程、计划任务和服务。"),
            Strings.T("配置翻译服务、语言与缓存。"),
            Strings.T("配置 AI 服务、动作和提示词历史。"),
            Strings.T("管理文本片段、自定义命令、文件搜索和剪贴板历史。")
        ]
        this._contentOffsetY := 20
        this._BuildBasic()
        this._BuildKeymap()
        this._BuildSwitch()
        this._BuildManaged()
        this._BuildTrans()
        this._BuildAi()
        this._EndPage()
        this._BuildLauncher()
        this._EndPage()
        this._contentOffsetY := 0
        this._openedContent := this._ConfigText()

        this._Add("Button", "x10 y420 w80", Strings.T("保存")).OnEvent("Click", this._OnSave.Bind(this))
        this._Add("Button", "x100 y420 w80", Strings.T("取消")).OnEvent("Click", (*) => this._RequestClose())
        this._Add("Button", "x190 y420 w100", Strings.T("重载")).OnEvent("Click", (*) => this._ReloadFromDisk())
        this._Add("Button", "x300 y420 w70", Strings.T("导出...")).OnEvent("Click", (*) => this._Export())
        this._Add("Button", "x380 y420 w70", Strings.T("导入...")).OnEvent("Click", (*) => this._Import())
        this._statusText := this._Add("Edit", "x10 y452 w580 h34 ReadOnly VScroll c" . UiTheme.TextError, "")
        this._gui.OnEvent("Close", this._OnClose.Bind(this))
        this._gui.OnEvent("Escape", (*) => this._RequestClose())
        this._SelectPage(1)
        UiDark.Apply(this._gui)
        if IsObject(this._tasks) and (IsObject(this._launcherFileIndex) or IsObject(this._clipboardHistory)) {
            this._launcherStatusKey := "settings.launcher.status." . ObjPtr(this)
            this._tasks.Every(this._launcherStatusKey, 500, () => this._RefreshLauncherStatus())
        }
        if hidden {
            this._gui.Show("w" . UiTheme.SettingsW . " h" . UiTheme.SettingsH . " Hide")
            UiDark.AfterShow(this._gui)
            return
        }
        this._ShowWindow()
    }

    _BeginPage(index) {
        this._currentPage := index
        this._AddPageCard()
    }

    _AddPageCard() {
        this._Add("Text", "x12 y34 w576 h1 Background" . UiTheme.CardBorder, "")
        this._Add("Text", "x12 y396 w576 h1 Background" . UiTheme.CardBorder, "")
        this._Add("Text", "x12 y34 w1 h363 Background" . UiTheme.CardBorder, "")
        this._Add("Text", "x588 y34 w1 h363 Background" . UiTheme.CardBorder, "")
    }

    _EndPage() {
        this._currentPage := 0
    }

    ; Adds a control to the main settings GUI, shifts its x coordinate into the
    ; content area after the navigation rail, and records it for page switching.
    _Add(ctrlType, options, text := "") {
        if (this._contentOffsetX != 0 and RegExMatch(options, "(^|\s)x(-?\d+)", &m)) {
            shiftedX := Integer(m[2]) + this._contentOffsetX
            replacement := (m[1] != "" ? m[1] : "") . "x" . shiftedX
            options := SubStr(options, 1, m.Pos - 1) . replacement . SubStr(options, m.Pos + m.Len)
        }
        if (this._contentOffsetY != 0 and RegExMatch(options, "(^|\s)y(-?\d+)", &my)) {
            shiftedY := Integer(my[2]) + this._contentOffsetY
            replacement := (my[1] != "" ? my[1] : "") . "y" . shiftedY
            options := SubStr(options, 1, my.Pos - 1) . replacement . SubStr(options, my.Pos + my.Len)
        }
        ctrl := this._gui.Add(ctrlType, options, text)
        if (this._currentPage >= 1 and this._currentPage <= this._pageControls.Length)
            this._pageControls[this._currentPage].Push(ctrl)
        return ctrl
    }

    _OnNavChange() {
        if not IsObject(this._nav)
            return
        row := this._nav.GetNext()
        if (row > 0 and row != this._activePage)
            this._SelectPage(row)
    }

    _SelectPage(index) {
        if not IsObject(this._pageControls) or this._pageControls.Length < 7
            return
        index := Integer(index)
        if (index < 1 or index > 7)
            return
        this._activePage := index
        if IsObject(this._pageHeading) and index <= this._navLabels.Length
            this._pageHeading.Value := this._navLabels[index]
        if IsObject(this._pageDescription) and index <= this._pageDescriptions.Length
            this._pageDescription.Value := this._pageDescriptions[index]
        if IsObject(this._nav) {
            for rowIndex, label in this._navLabels
                this._nav.Modify(rowIndex, "", (rowIndex = index ? "● " : "  ") . label)
            try this._nav.Modify(index, "Select Focus Vis")
        }
        for pageIndex, controls in this._pageControls {
            for ctrl in controls
                ctrl.Visible := pageIndex = index
        }
        if (index = 7)
            this._ShowLauncherSection(this._launcherSectionSelect.Value)
    }

    ; Open at the position last used in this session, otherwise centred on the
    ; monitor under the pointer. x/y are physical screen pixels; the design
    ; size is logical and Gui scales it with the DPI.
    _ShowWindow(x := "", y := "") {
        scale := A_ScreenDPI / 96
        physicalW := Round(UiTheme.SettingsW * scale)
        physicalH := Round(UiTheme.SettingsH * scale)
        if (x = "" or y = "") {
            if IsObject(SettingsGui._lastPos) {
                x := SettingsGui._lastPos.X
                y := SettingsGui._lastPos.Y
            } else {
                UiPlacement.Cursor(&cursorX, &cursorY)
                mon := UiPlacement.MonitorAt(cursorX, cursorY)
                MonitorGetWorkArea(mon, &left, &top, &right, &bottom)
                x := left + (right - left - physicalW) // 2
                y := top + (bottom - top - physicalH) // 2
            }
        }
        mon := UiPlacement.MonitorAt(x + physicalW // 2, y + physicalH // 2)
        MonitorGetWorkArea(mon, &left, &top, &right, &bottom)
        x := Max(left, Min(x, right - physicalW))
        y := Max(top, Min(y, bottom - physicalH))
        this._gui.Show(Format("x{} y{} w{} h{}", x, y, UiTheme.SettingsW, UiTheme.SettingsH))
        UiDark.AfterShow(this._gui)
    }

    _RequestClose() {
        this._PickCleanup()
        if (this._dirty) {
            if not UiDialog.Confirm(Strings.T("有未保存的修改，确定放弃？"), Strings.T("Capslock2 设置"), this._gui.Hwnd)
                return
        }
        this._Destroy()
    }

    _OnClose(*) {
        if (this._closing)
            return 0
        this._PickCleanup()
        if (this._dirty) {
            if not UiDialog.Confirm(Strings.T("有未保存的修改，确定放弃？"), Strings.T("Capslock2 设置"), this._gui.Hwnd)
                return 1
        }
        this._Destroy()
        return 0
    }

    _Destroy() {
        this._closing := true
        this._CancelAiTest()
        if (this._launcherStatusKey != "" and IsObject(this._tasks)) {
            this._tasks.Cancel(this._launcherStatusKey)
            this._launcherStatusKey := ""
        }
        this._PickCleanup()
        if IsObject(this._input)
            try this._input.CancelCapture()
        if IsObject(this._gui) {
            try {
                WinGetPos(&x, &y, , , "ahk_id " . this._gui.Hwnd)
                if (x > -30000 and y > -30000)
                    SettingsGui._lastPos := {X: x, Y: y}
            } catch {
            }
        }
        try this._gui.Destroy()
        if (SettingsGui._current = this)
            SettingsGui._current := ""
    }

    _ReloadFromDisk() {
        if (this._dirty) {
            if not UiDialog.Confirm(Strings.T("重载会丢弃未保存的修改，继续？"), Strings.T("Capslock2 设置"), this._gui.Hwnd)
                return
        }
        if IsObject(this._input)
            try this._input.CancelCapture()
        WinGetPos(&x, &y, , , "ahk_id " . this._gui.Hwnd)
        if (x > -30000 and y > -30000)
            SettingsGui._lastPos := {X: x, Y: y}
        activePage := this._activePage
        this._commands["reload"].Call()
        ; Rebuild from the reloaded config and show the replacement at the same
        ; position before destroying the old window, so the values and strings
        ; refresh without a close/reopen flash.
        replacement := SettingsGui(this._model.CloneWith(this._model.Config()), this._commands, this._reporter, this._input, this._tasks, this._hotkeys, this._ai, this._launcherFileIndex, this._clipboardHistory)
        replacement.Show(true)
        replacement._SelectPage(activePage)
        SettingsGui._current := replacement
        replacement._ShowWindow()
        this._Destroy()
    }

    _MarkDirty() {
        this._dirty := true
        this._launcherShortcutsStale := true
        if IsObject(this._gui) and this._baseTitle != ""
            try WinSetTitle(this._baseTitle . " *", "ahk_id " . this._gui.Hwnd)
    }

    ; Compare the file content itself, not ConfigStore's cached mtime: the
    ; cache only moves when the store loads or saves, so an external edit was
    ; invisible while SettingMonitor was off, and a store write (tray) looked
    ; like an external change. A content snapshot also catches same-second
    ; edits that a second-resolution timestamp cannot distinguish.
    _HasExternalChange() {
        return SettingsGui.ConfigChanged(this._model.Config().Path(), this._openedContent)
    }

    static ConfigChanged(path, openedContent) {
        try current := FileRead(path, "UTF-8-RAW")
        catch
            return openedContent != ""
        return current != openedContent
    }

    _ConfigText() {
        try {
            return FileRead(this._model.Config().Path(), "UTF-8-RAW")
        } catch {
            return ""
        }
    }

    ; === Basic ===
    _BuildBasic() {
        this._BeginPage(1)
        values := this._model.Basic()
        y := 40
        checkboxes := Map()
        labels := Map(
            "Admin", Strings.T("以管理员身份运行"),
            "StartUp", Strings.T("开机启动"),
            "DisableOnFullScreen", Strings.T("全屏时禁用"),
            "ScriptMonitor", Strings.T("监控脚本变更"),
            "SettingMonitor", Strings.T("监控配置变更"),
            "DoubleTapLatch", Strings.T("双击 Caps 锁定层")
        )
        for key, label in labels {
            checkbox := this._Add("Checkbox", "x20 y" . y . " w300", label)
            checkbox.Value := values[key]
            checkbox.OnEvent("Click", (*) => this._MarkDirty())
            y += 25
            checkboxes[key] := checkbox
        }

        ; Language sits beside the first checkbox row so the tab keeps its
        ; height; the value is stored by index (see LanguageMode).
        this._Add("Text", "x330 y40 w80", Strings.T("界面语言："))
        languageDDL := this._Add("DropDownList", "x410 y36 w150", SettingsGui.LanguageNames())
        languageDDL.Choose(SettingsGui.LanguageIndex(values["Language"]))
        languageDDL.OnEvent("Change", (*) => this._MarkDirty())

        ; Panic hotkey presets sit beside the second checkbox row.
        this._Add("Text", "x330 y65 w90", Strings.T("紧急退出键："))
        panicNames := SettingsGui.PanicNames()
        panicValues := SettingsGui.PanicValues()
        panicIndex := SettingsGui.PanicIndex(values["PanicHotkey"])
        if (panicIndex = 0) {
            panicNames.Push(values["PanicHotkey"])
            panicValues.Push(values["PanicHotkey"])
            panicIndex := panicNames.Length
        }
        panicDDL := this._Add("DropDownList", "x425 y61 w135", panicNames)
        panicDDL.Choose(panicIndex)
        panicDDL.OnEvent("Change", (*) => this._MarkDirty())

        this._Add("Text", "x330 y90 w80", Strings.T("界面主题："))
        themeDDL := this._Add("DropDownList", "x410 y86 w150", SettingsGui.ThemeNames())
        themeDDL.Choose(SettingsGui.ThemeIndex(values["Theme"]))
        themeDDL.OnEvent("Change", (*) => this._MarkDirty())

        this._Add("Text", "x20 y" . y . " w120", Strings.T("双击间隔 (ms)："))
        doubleTap := this._Add("Edit", "x150 y" . (y - 4) . " w80", values["DoubleTapMs"])
        doubleTap.OnEvent("Change", (*) => this._MarkDirty())
        y += 30

        this._Add("Text", "x20 y" . y . " w100", Strings.T("Python 路径："))
        pyEdit := this._Add("Edit", "x125 y" . (y - 4) . " w275", values["Python"])
        pyEdit.OnEvent("Change", (*) => this._MarkDirty())
        pyBrowse := this._Add("Button", "x410 y" . (y - 4) . " w90", Strings.T("浏览..."))
        pyBrowse.OnEvent("Click", (*) => this._BrowsePython())
        y += 30
        this._Add("Text", "x20 y" . y . " w80", Strings.T("超时 (秒)："))
        pyTimeout := this._Add("Edit", "x105 y" . (y - 4) . " w60", values["PythonTimeout"])
        pyTimeout.OnEvent("Change", (*) => this._MarkDirty())
        y += 30
        this._Add("Text", "x20 y" . y . " w80", Strings.T("代理模式："))
        proxyDDL := this._Add("DropDownList", "x105 y" . (y - 4) . " w150", SettingsGui.ProxyNames())
        proxyDDL.Choose(values["Proxy"] = "system" ? 2 : values["Proxy"] = "force" ? 3 : 1)
        proxyDDL.OnEvent("Change", (*) => this._MarkDirty())
        y += 28

        this._Add("Text", "x20 y" . y . " w120", Strings.T("Caps 短按："))
        shortLabels := [Strings.T("切换 CapsLock"), Strings.T("切换输入法 (Ctrl+Space)"), "Esc"]
        shortValues := ["ToggleCapsLock", "Send(^{Space})", "Send({Esc})"]
        shortOptions := shortLabels.Clone()
        shortIndex := 1
        loop shortValues.Length {
            if (shortValues[A_Index] = values["ShortPress"])
                shortIndex := A_Index
        }
        if (shortIndex = 1 and values["ShortPress"] != "ToggleCapsLock") {
            shortOptions.Push(values["ShortPress"])
            shortValues.Push(values["ShortPress"])
            shortIndex := shortOptions.Length
        }
        shortDDL := this._Add("DropDownList", "x150 y" . (y - 4) . " w220", shortOptions)
        shortDDL.Choose(shortIndex)
        shortDDL.OnEvent("Change", (*) => this._MarkDirty())
        y += 28

        this._Add("Text", "x20 y" . y . " w120", Strings.T("消息级别："))
        levelDDL := this._Add("DropDownList", "x150 y" . (y - 4) . " w150", Strings.MsgLevelNames())
        levelDDL.Choose(values["MsgLevel"] + 1)
        levelDDL.OnEvent("Change", (*) => this._MarkDirty())
        y += 28
        this._Add("Text", "x20 y" . y . " w540 c" . UiTheme.TextMuted, Strings.T("管理员修改需重启；其他设置在保存后生效。"))

        this._basic := {Checkboxes: checkboxes, Python: pyEdit, PythonTimeout: pyTimeout, Proxy: proxyDDL, Short: shortDDL, Level: levelDDL, DoubleTap: doubleTap, Language: languageDDL, Theme: themeDDL, Panic: panicDDL, ShortValues: shortValues, ShortLabels: shortLabels}
    }

    _BrowsePython() {
        path := FileSelect("", this._basic.Python.Value, Strings.T("选择 python.exe"), Strings.T("可执行文件 (*.exe)"))
        if (path != "") {
            this._basic.Python.Value := path
            this._MarkDirty()
        }
    }

    ; === Keymap ===
    _BuildKeymap() {
        this._BeginPage(2)
        layers := this._model.KeymapLayers()
        this._layerSet := Map()
        for layer in layers
            this._layerSet[layer] := true
        this._layerNames := layers
        this._keymapPending := Map()
        this._keymapLayer := "Keymap"

        ; Keep this row below the tab header, like the other pages. At y8 the
        ; controls sat behind the Tab3 header and their edges showed through.
        this._Add("Text", "x20 y40 w60", Strings.T("键位层："))
        this._layerDDL := this._Add("DropDownList", "x80 y36 w175", layers)
        this._layerDDL.Choose(1)
        this._layerDDL.OnEvent("Change", (*) => this._OnLayerChange(SettingsGui.LayerName(this._layerDDL)))
        this._Add("Button", "x260 y36 w75", Strings.T("新建")).OnEvent("Click", (*) => this._NewLayer())
        this._Add("Button", "x340 y36 w90", Strings.T("从窗口")).OnEvent("Click", (*) => this._NewLayerFromWindow())
        this._Add("Button", "x435 y36 w65", Strings.T("重命名")).OnEvent("Click", (*) => this._RenameLayer())
        this._Add("Button", "x505 y36 w60", Strings.T("删除")).OnEvent("Click", (*) => this._DeleteLayer())

        this._keymapList := this._Add("ListView", "x20 y68 w560 h292 -Multi Grid LV0x10000", [Strings.T("按键"), Strings.T("功能")])
        this._keymapList.ModifyCol(1, 120)
        this._keymapList.ModifyCol(2, 420)
        this._FillKeymap("Keymap")

        this._Add("Button", "x20 y370 w70", Strings.T("编辑")).OnEvent("Click", (*) => this._EditKeymap())
        this._Add("Button", "x100 y370 w70", Strings.T("删除")).OnEvent("Click", (*) => this._DeleteKeymap())
        this._Add("Button", "x180 y370 w70", Strings.T("添加")).OnEvent("Click", (*) => this._AddKeymap())
        this._find := this._Add("Edit", "x260 y368 w170")
        this._Add("Button", "x435 y366 w60", Strings.T("查找")).OnEvent("Click", (*) => this._FindKeymap())
        this._removedLayers := []
    }

    _FillKeymap(layer) {
        this._keymapList.Delete()
        if this._keymapPending.Has(layer) {
            for row in this._keymapPending[layer]
                this._keymapList.Add(, row[1], row[2])
            return
        }
        for row in this._model.KeymapRows(layer)
            this._keymapList.Add(, row[1], row[2])
    }

    _ReadKeymap() {
        rows := []
        loop this._keymapList.GetCount() {
            key := this._keymapList.GetText(A_Index, 1)
            if (key != "")
                rows.Push([key, this._keymapList.GetText(A_Index, 2)])
        }
        return rows
    }

    _OnLayerChange(layer) {
        if (layer = "" or layer = this._keymapLayer)
            return
        this._keymapPending[this._keymapLayer] := this._ReadKeymap()
        this._keymapLayer := layer
        this._FillKeymap(layer)
    }

    _NewLayer() {
        ib := UiDialog.Input(Strings.T("段名，例如 Keymap_code（进程名，不带 .exe）："), Strings.T("新建键位层"), "Keymap_", this._gui.Hwnd)
        if not ib.Ok
            return
        this._AddLayer(Trim(ib.Value))
    }

    _NewLayerFromWindow() {
        this._BeginPick("layer")
    }

    _AddLayer(layer) {
        if not RegExMatch(layer, "i)^Keymap_[A-Za-z0-9_.+ -]+$") {
            this._Status(Strings.T("层名必须形如 Keymap_<进程名>"))
            return
        }
        if this._layerSet.Has(layer) {
            this._layerDDL.Choose(this._IndexOf(layer))
            this._OnLayerChange(layer)
            return
        }
        this._keymapPending[this._keymapLayer] := this._ReadKeymap()
        this._layerNames.Push(layer)
        this._layerSet[layer] := true
        this._layerDDL.Add([layer])
        this._layerDDL.Choose(this._layerNames.Length)
        this._keymapLayer := layer
        this._keymapList.Delete()
        this._MarkDirty()
    }

    _IndexOf(name) {
        loop this._layerNames.Length {
            if (this._layerNames[A_Index] = name)
                return A_Index
        }
        return 1
    }

    _RebuildLayerDDL() {
        this._layerDDL.Delete()
        for layer in this._layerNames
            this._layerDDL.Add([layer])
        this._layerDDL.Choose(this._IndexOf(this._keymapLayer))
    }

    _RenameLayer() {
        old := this._keymapLayer
        if (old = "Keymap") {
            this._Status(Strings.T("基础层不能重命名"))
            return
        }
        ib := UiDialog.Input(Format(Strings.T("为 {} 输入新的段名："), old), Strings.T("重命名键位层"), old, this._gui.Hwnd)
        if not ib.Ok
            return
        newName := Trim(ib.Value)
        if (newName = old)
            return
        if not RegExMatch(newName, "i)^Keymap_[A-Za-z0-9_.+ -]+$") {
            this._Status(Strings.T("层名必须形如 Keymap_<进程名>"))
            return
        }
        if this._layerSet.Has(newName) {
            this._Status(Strings.T("该层已存在"))
            return
        }
        rows := this._ReadKeymap()
        this._keymapPending[newName] := rows
        this._keymapPending.Delete(old)
        this._layerSet.Delete(old)
        this._layerSet[newName] := true
        loop this._layerNames.Length {
            if (this._layerNames[A_Index] = old) {
                this._layerNames[A_Index] := newName
                break
            }
        }
        this._removedLayers.Push(old)
        this._keymapLayer := newName
        this._RebuildLayerDDL()
        this._FillKeymap(newName)
        this._MarkDirty()
    }

    _DeleteLayer() {
        layer := this._keymapLayer
        if (layer = "Keymap") {
            this._Status(Strings.T("基础层不能删除"))
            return
        }
        if not UiDialog.Confirm(Format(Strings.T("删除层 {}？"), layer), "Capslock2", this._gui.Hwnd)
            return
        this._keymapPending.Delete(layer)
        this._layerSet.Delete(layer)
        loop this._layerNames.Length {
            if (this._layerNames[A_Index] = layer) {
                this._layerNames.RemoveAt(A_Index)
                break
            }
        }
        this._removedLayers.Push(layer)
        this._keymapLayer := "Keymap"
        this._RebuildLayerDDL()
        this._FillKeymap("Keymap")
        this._MarkDirty()
    }

    _FindKeymap() {
        needle := Trim(this._find.Value)
        if (needle = "")
            return
        loop this._keymapList.GetCount() {
            if (InStr(this._keymapList.GetText(A_Index, 1), needle, false) or InStr(this._keymapList.GetText(A_Index, 2), needle, false)) {
                this._keymapList.Modify(A_Index, "Select Vis")
                return
            }
        }
        this._Status(Strings.T("没有匹配的绑定"))
    }

    _EditKeymap() {
        row := this._keymapList.GetNext()
        if (row = 0)
            return
        this._KeymapDialog(this._keymapList.GetText(row, 1), this._keymapList.GetText(row, 2), (key, value) => this._UpdateKeymapRow(row, key, value))
    }

    _UpdateKeymapRow(row, key, value) {
        this._keymapList.Modify(row, , key, value)
        this._MarkDirty()
    }

    _AppendKeymapRow(key, value) {
        this._keymapList.Add(, key, value)
        this._MarkDirty()
    }

    _DeleteKeymap() {
        row := this._keymapList.GetNext()
        if (row != 0) {
            this._keymapList.Delete(row)
            this._MarkDirty()
        }
    }

    _AddKeymap() {
        this._KeymapDialog("", "", (key, value) => this._AppendKeymapRow(key, value))
    }

    _KeymapDialog(key, value, onSave) {
        KeymapDialog.Open(this._model, this._input, this._keymapLayer, key, value, onSave, this._gui.Hwnd)
    }

    ; === Switch ===
    _BuildSwitch() {
        this._BeginPage(3)
        this._switchList := this._Add("ListView", "x20 y40 w560 h280 -Multi Grid LV0x10000", [Strings.T("名称"), Strings.T("路径 / 匹配")])
        this._switchList.ModifyCol(1, 120)
        this._switchList.ModifyCol(2, 420)
        for row in this._model.SwitchRows()
            this._switchList.Add(, row[1], row[2])
        this._Add("Button", "x20 y330 w80", Strings.T("选择窗口")).OnEvent("Click", (*) => this._PickWindow())
        this._Add("Button", "x110 y330 w70", Strings.T("编辑")).OnEvent("Click", (*) => this._EditSwitch())
        this._Add("Button", "x190 y330 w70", Strings.T("删除")).OnEvent("Click", (*) => this._DeleteSwitch())
        this._Add("Button", "x270 y330 w70", Strings.T("测试")).OnEvent("Click", (*) => this._TestSwitch())
    }

    _PickWindow() {
        this._BeginPick("switch")
    }

    _BeginPick(mode) {
        if this._picking or not IsObject(this._hotkeys) or not IsObject(this._gui)
            return
        this._pickMode := mode
        scale := A_ScreenDPI / 96
        this._pickScale := scale
        ; A click-through dim overlay over the whole virtual screen. The
        ; settings window stays visible; the click is captured by a temporary
        ; mouse hotkey so it never reaches the target window.
        vx := SysGet(76), vy := SysGet(77), vw := SysGet(78), vh := SysGet(79)
        WinGetPos(&ownerX, &ownerY, &ownerW, &ownerH, "ahk_id " . this._gui.Hwnd)
        mon := UiPlacement.MonitorAt(ownerX + ownerW // 2, ownerY + ownerH // 2)
        MonitorGet(mon, &monLeft, &monTop, &monRight, &monBottom)
        hintW := Max(Round(260 * scale), Min(monRight - monLeft - Round(40 * scale), Round(420 * scale)))
        hintH := Round(64 * scale)
        hintX := monLeft + (monRight - monLeft - hintW) // 2
        hintY := monTop + Round(48 * scale)
        overlay := Gui(, "Capslock2 Window Picker")
        ; WS_EX_NOACTIVATE | WS_EX_TRANSPARENT: no focus, clicks pass through.
        overlay.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale +E0x08000020")
        overlay.BackColor := "c000000"
        overlay.MarginX := 0
        overlay.MarginY := 0
        this._pickOverlayShow := Format("NoActivate x{} y{} w{} h{}", vx, vy, vw, vh)
        overlay.Show(this._pickOverlayShow)
        WinSetTransparent(120, overlay.Hwnd)
        ; The hint is a second click-through window so the dimming alpha does
        ; not also dim the instruction text.
        hint := Gui(, "Capslock2 Window Picker Hint")
        hint.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale +E0x08000020")
        hint.BackColor := "c" . UiTheme.Bg
        hint.MarginX := 0
        hint.MarginY := 0
        hint.SetFont("s11 c" . UiTheme.TextPrimary, UiTheme.Font)
        hint.Add("Text", Format("x0 y{} w{} h{} Center +0x200", Round(8 * scale), hintW, Round(28 * scale)), Strings.T("点击要选择的窗口 · Esc / 右键取消"))
        hint.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        this._pickDetail := hint.Add("Text", Format("x{} y{} w{} h{} Center +0x200 +0x80", Round(8 * scale), Round(36 * scale), hintW - Round(16 * scale), Round(22 * scale)), "")
        this._pickHintShow := Format("NoActivate x{} y{} w{} h{}", hintX, hintY, hintW, hintH)
        hint.Show(this._pickHintShow)
        WinSetRegion("0-0 w" . hintW . " h" . hintH . " r" . Round(UiTheme.Radius * scale) . "-" . Round(UiTheme.Radius * scale), hint.Hwnd)
        this._pickOverlay := overlay
        this._pickHint := hint
        ; Four thin click-through windows draw the hover frame around the
        ; window that a click would select.
        this._pickBorders := []
        loop 4 {
            border := Gui()
            border.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale +E0x08000020")
            border.BackColor := "c" . UiTheme.Accent
            border.Show("NoActivate x0 y0 w1 h1 Hide")
            this._pickBorders.Push(border)
        }
        this._pickFrameShown := false
        this._pickHoverRoot := 0
        this._pickHoverRect := ""
        this._pickHoverBox := ""
        this._picking := true
        this._hotkeys.TempBind("LButton", this._OnPickClick.Bind(this))
        this._hotkeys.TempBind("RButton", this._PickCancel.Bind(this))
        this._hotkeys.TempBind("$Esc", this._PickCancel.Bind(this))
        if IsObject(this._tasks) {
            this._tasks.Every("settings.pick.hover", 40, this._OnPickHover.Bind(this))
            this._OnPickHover()
        }
    }

    _OnPickClick(*) {
        if not this._picking
            return
        UiPlacement.Cursor(&cursorX, &cursorY)
        root := this._PickRootAt(cursorX, cursorY)
        if this._IsPickChrome(root) {
            ; Safety net for systems where WindowFromPoint still reports our
            ; click-through chrome: hide it for the query, then put it back.
            this._PickToggle(false)
            root := this._PickRootAt(cursorX, cursorY)
            if this._picking
                this._PickToggle(true)
        }
        if not root {
            this._Status(Strings.T("请选择一个应用窗口"))
            return
        }
        if root = this._gui.Hwnd {
            this._Status(Strings.T("请选择一个应用窗口"))
            return
        }
        cls := WinGetClass(root)
        if (cls = "Progman" or cls = "WorkerW") {
            this._Status(Strings.T("请选择一个应用窗口"))
            return
        }
        mode := this._pickMode
        this._PickCleanup()
        if (mode = "layer")
            this._NewLayerFromRoot(root)
        else
            this._OpenSwitchDialogFor(root)
    }

    _IsPickChrome(root) {
        if not root
            return false
        if (IsObject(this._pickOverlay) and root = this._pickOverlay.Hwnd)
            return true
        if (IsObject(this._pickHint) and root = this._pickHint.Hwnd)
            return true
        for border in this._pickBorders {
            if (root = border.Hwnd)
                return true
        }
        return false
    }

    _OnPickHover(*) {
        if not this._picking
            return
        try {
            UiPlacement.Cursor(&cursorX, &cursorY)
            root := this._PickRootAt(cursorX, cursorY)
            if this._IsPickChrome(root)
                return
            this._PickSetHoverTarget(root)
        } catch {
            this._PickHideFrame()
            if IsObject(this._pickDetail)
                this._pickDetail.Value := ""
        }
    }

    _PickSetHoverTarget(root) {
        valid := root != 0 and root != this._gui.Hwnd
        if valid {
            cls := WinGetClass(root)
            if (cls = "Progman" or cls = "WorkerW")
                valid := false
        }
        if valid {
            WinGetPos(&x, &y, &w, &h, "ahk_id " . root)
            if (w <= 0 or h <= 0 or x <= -30000 or y <= -30000)
                valid := false
        }
        if valid {
            cover := this._PickVisibleBounds(root)
            if (cover.W <= 0 or cover.H <= 0)
                valid := false
        }
        if not valid {
            this._PickHideFrame()
            if IsObject(this._pickDetail)
                this._pickDetail.Value := ""
            return
        }
        key := root . ":" . cover.X . "," . cover.Y . "," . cover.W . "," . cover.H
        if (key = this._pickHoverRect)
            return
        this._pickHoverRoot := root
        this._pickHoverRect := key
        this._pickHoverBox := cover
        this._DrawPickFrame(cover)
        try {
            exe := WinGetProcessName(root)
            title := WinGetTitle(root)
        } catch {
            exe := "", title := ""
        }
        if (StrLen(title) > 40)
            title := SubStr(title, 1, 40) . "…"
        detail := title
        if (exe != "")
            detail := (detail = "" ? "" : detail . " · ") . exe
        if IsObject(this._pickDetail)
            this._pickDetail.Value := detail
    }

    ; DWM's extended frame bounds exclude the invisible resize border, so the
    ; frame hugs what the user actually sees. Fall back to WinGetPos on failure.
    _PickVisibleBounds(root) {
        rect := Buffer(16, 0)
        hr := DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", root, "UInt", 9, "Ptr", rect, "UInt", 16, "Int")
        left := NumGet(rect, 0, "Int")
        top := NumGet(rect, 4, "Int")
        right := NumGet(rect, 8, "Int")
        bottom := NumGet(rect, 12, "Int")
        if (hr = 0 and right > left and bottom > top)
            return {X: left, Y: top, W: right - left, H: bottom - top}
        WinGetPos(&x, &y, &w, &h, "ahk_id " . root)
        return {X: x, Y: y, W: w, H: h}
    }

    _DrawPickFrame(cover) {
        t := Max(2, Round(3 * this._pickScale))
        x := cover.X, y := cover.Y, w := cover.W, h := cover.H
        bounds := [
            [x - t, y - t, w + 2 * t, t],
            [x - t, y + h, w + 2 * t, t],
            [x - t, y, t, h],
            [x + w, y, t, h]
        ]
        for index, border in this._pickBorders {
            if (index > bounds.Length)
                break
            r := bounds[index]
            border.Show(Format("NoActivate x{} y{} w{} h{}", r[1], r[2], r[3], r[4]))
        }
        this._pickFrameShown := true
    }

    _PickHideFrame() {
        if this._pickFrameShown {
            for border in this._pickBorders {
                try border.Hide()
            }
        }
        this._pickFrameShown := false
        this._pickHoverRoot := 0
        this._pickHoverRect := ""
        this._pickHoverBox := ""
    }

    _OpenSwitchDialogFor(root) {
        exe := WinGetProcessName(root)
        path := WinGetProcessPath(root)
        cls := WinGetClass(root)
        name := Format("{:T}", StrReplace(StrLower(exe), ".exe", ""))
        match := path . " ahk_exe " . exe . " ahk_class " . cls
        this._SwitchDialog(name, match, WinGetTitle(root), (newName, newValue) => this._AppendSwitchRow(newName, newValue))
    }

    _NewLayerFromRoot(root) {
        try exe := WinGetProcessName(root)
        catch
            return
        if (exe = "")
            return
        ; Use the same naming rule as the runtime layer resolver. Sanitizing
        ; here (e.g. replacing '+' with '_') produced a section the runtime
        ; could never match for names like notepad++.exe.
        process := LayerResolver.ForExe(exe)
        this._AddLayer("Keymap_" . process)
    }

    _PickRootAt(x, y) {
        pt := (y << 32) | (x & 0xFFFFFFFF)
        under := DllCall("WindowFromPoint", "Int64", pt, "Ptr")
        return under ? DllCall("GetAncestor", "Ptr", under, "UInt", 2, "Ptr") : 0
    }

    _PickToggle(show) {
        if IsObject(this._pickOverlay) {
            if show {
                try this._pickOverlay.Show(this._pickOverlayShow)
            } else {
                try this._pickOverlay.Hide()
            }
        }
        if IsObject(this._pickHint) {
            if show {
                try this._pickHint.Show(this._pickHintShow)
            } else {
                try this._pickHint.Hide()
            }
        }
        if show {
            if (this._pickFrameShown and IsObject(this._pickHoverBox))
                this._DrawPickFrame(this._pickHoverBox)
        } else {
            for border in this._pickBorders {
                try border.Hide()
            }
        }
    }

    _PickCancel(*) {
        if not this._picking
            return
        this._PickCleanup()
        this._Status(Strings.T("已取消选择窗口"))
    }

    _PickCleanup() {
        this._picking := false
        if IsObject(this._tasks)
            this._tasks.Cancel("settings.pick.hover")
        this._pickMode := ""
        this._pickOverlayShow := ""
        this._pickHintShow := ""
        this._PickHideFrame()
        if IsObject(this._hotkeys) {
            this._hotkeys.TempUnbind("LButton")
            this._hotkeys.TempUnbind("RButton")
            this._hotkeys.TempUnbind("$Esc")
        }
        if IsObject(this._pickOverlay) {
            try this._pickOverlay.Destroy()
            this._pickOverlay := ""
        }
        if IsObject(this._pickHint) {
            try this._pickHint.Destroy()
            this._pickHint := ""
        }
        for border in this._pickBorders {
            try border.Destroy()
        }
        this._pickBorders := []
        this._pickDetail := ""
        this._pickHoverRoot := 0
        this._pickHoverRect := ""
        this._pickHoverBox := ""
        this._pickFrameShown := false
    }

    _EditSwitch() {
        row := this._switchList.GetNext()
        if (row = 0)
            return
        this._SwitchDialog(this._switchList.GetText(row, 1), this._switchList.GetText(row, 2), "", (name, value) => this._UpdateSwitchRow(row, name, value))
    }

    _UpdateSwitchRow(row, name, value) {
        this._switchList.Modify(row, , name, value)
        this._MarkDirty()
    }

    _AppendSwitchRow(name, value) {
        this._switchList.Add(, name, value)
        this._MarkDirty()
    }

    _DeleteSwitch() {
        row := this._switchList.GetNext()
        if (row != 0) {
            this._switchList.Delete(row)
            this._MarkDirty()
        }
    }

    _TestSwitch() {
        row := this._switchList.GetNext()
        if (row = 0)
            return
        name := this._switchList.GetText(row, 1)
        match := this._switchList.GetText(row, 2)
        if (Trim(match) = "") {
            this._Status(Format(Strings.T("窗口匹配不能为空：{}"), name))
            return
        }
        this._model.TestSwitch(match)
    }

    _OwnedDialog(title) {
        dialog := Gui("+Owner" . this._gui.Hwnd, title)
        dialog.BackColor := "c" . UiTheme.Bg
        return dialog
    }

    ; Show a dialog centred on the settings window. Width/height stay logical
    ; (the dialog keeps Gui DPIScale); x/y are physical screen coordinates.
    _ShowOwned(dialog, logicalW, logicalH) {
        placed := UiPlacement.OwnerCenter(this._gui.Hwnd, logicalW, logicalH)
        UiDark.Apply(dialog)
        dialog.Show("x" . placed.X . " y" . placed.Y . " w" . logicalW . " h" . logicalH)
        UiDark.AfterShow(dialog)
    }

    _SwitchDialog(name, match, title, onSave) {
        dialog := this._OwnedDialog(Strings.T("编辑窗口条目"))
        dialog.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        y := 10
        if (title != "") {
            dialog.Add("Text", "x10 y" . y . " w610", Strings.T("窗口：") . title)
            y += 22
        }
        dialog.Add("Text", "x10 y" . y . " w60", Strings.T("名称："))
        nameEdit := dialog.Add("Edit", "x70 y" . (y - 2) . " w560", name)
        y += 28
        dialog.Add("Text", "x10 y" . y . " w60", Strings.T("匹配："))
        matchEdit := dialog.Add("Edit", "x70 y" . (y - 2) . " w560 h48 Multi")
        matchEdit.Value := match
        y += 56
        dialog.Add("Button", "x260 y" . y . " w70 Default", Strings.T("确定")).OnEvent("Click", (*) => (onSave(nameEdit.Value, matchEdit.Value), dialog.Destroy()))
        dialog.Add("Button", "x340 y" . y . " w70", Strings.T("取消")).OnEvent("Click", (*) => dialog.Destroy())
        dialog.OnEvent("Escape", (*) => dialog.Destroy())
        this._ShowOwned(dialog, 640, y + 35)
        nameEdit.Focus()
    }

    ; === Managed ===
    _BuildManaged() {
        this._BeginPage(4)
        this._managedRows := this._model.ManagedRows()
        this._managedList := this._Add("ListView", "x20 y40 w560 h280 -Multi Grid LV0x10000", [Strings.T("名称"), Strings.T("类型"), Strings.T("详情")])
        this._managedList.ModifyCol(1, 140)
        this._managedList.ModifyCol(2, 90)
        this._managedList.ModifyCol(3, 320)
        this._FillManaged()
        this._Add("Button", "x20 y330 w70", Strings.T("添加")).OnEvent("Click", (*) => this._ManagedDialog(0))
        this._Add("Button", "x100 y330 w70", Strings.T("编辑")).OnEvent("Click", (*) => this._ManagedDialog(this._SelectedManagedIndex()))
        this._Add("Button", "x180 y330 w70", Strings.T("删除")).OnEvent("Click", (*) => this._DeleteManaged())
        this._Add("Button", "x270 y330 w100", Strings.T("打开面板")).OnEvent("Click", (*) => this._commands["managedPanel"].Call())
    }

    _FillManaged() {
        this._managedList.Delete()
        for row in this._managedRows
            this._managedList.Add(, row[1], row[2], this._ManagedDetail(row))
    }

    _ManagedDetail(row) {
        kind := StrLower(row[2])
        if (kind = "process")
            return row[3] . (Trim(row[6]) != "" ? Strings.T("  启动：") . row[6] : "")
        if (kind = "task")
            return row[4]
        if (kind = "service")
            return row[5]
        return ""
    }

    _SelectedManagedIndex() {
        return this._managedList.GetNext()
    }

    _DeleteManaged() {
        index := this._SelectedManagedIndex()
        if (index = 0)
            return
        this._managedRows.RemoveAt(index)
        this._FillManaged()
        this._MarkDirty()
    }

    _ManagedDialog(index) {
        row := index > 0 ? this._managedRows[index].Clone() : ["", "process", "", "", "", "", "", ""]
        dialog := this._OwnedDialog(index > 0 ? Strings.T("编辑后台托管条目") : Strings.T("添加后台托管条目"))
        dialog.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        y := 12
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("名称："))
        nameEdit := dialog.Add("Edit", "x90 y" . (y - 2) . " w500", row[1])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("类型："))
        kindLabels := [Strings.T("进程"), Strings.T("计划任务"), Strings.T("服务")]
        kindValues := ["process", "task", "service"]
        kindDDL := dialog.Add("DropDownList", "x90 y" . (y - 2) . " w120", kindLabels)
        kindIndex := 1
        loop kindValues.Length {
            if (kindValues[A_Index] = StrLower(row[2]))
                kindIndex := A_Index
        }
        kindDDL.Choose(kindIndex)
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("进程："))
        processEdit := dialog.Add("Edit", "x90 y" . (y - 2) . " w500", row[3])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("计划任务："))
        taskEdit := dialog.Add("Edit", "x90 y" . (y - 2) . " w500", row[4])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("服务名："))
        serviceEdit := dialog.Add("Edit", "x90 y" . (y - 2) . " w500", row[5])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("启动命令："))
        startEdit := dialog.Add("Edit", "x90 y" . (y - 2) . " w500", row[6])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("停止命令："))
        stopEdit := dialog.Add("Edit", "x90 y" . (y - 2) . " w500", row[7])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("打开界面："))
        openEdit := dialog.Add("Edit", "x90 y" . (y - 2) . " w500", row[8])
        y += 32
        status := dialog.Add("Edit", "x10 y" . (y + 32) . " w580 h32 ReadOnly VScroll c" . UiTheme.TextError, "")
        dialog.Add("Button", "x250 y" . y . " w70 Default", Strings.T("确定")).OnEvent("Click", (*) => this._SaveManagedDialog(dialog, index, [nameEdit.Value, kindValues[kindDDL.Value], processEdit.Value, taskEdit.Value, serviceEdit.Value, startEdit.Value, stopEdit.Value, openEdit.Value], status))
        dialog.Add("Button", "x330 y" . y . " w70", Strings.T("取消")).OnEvent("Click", (*) => dialog.Destroy())
        dialog.OnEvent("Escape", (*) => dialog.Destroy())
        this._ShowOwned(dialog, 600, y + 76)
        nameEdit.Focus()
    }

    _SaveManagedDialog(dialog, index, candidate, status) {
        test := []
        for row in this._managedRows
            test.Push(row.Clone())
        if (index > 0)
            test[index] := candidate
        else
            test.Push(candidate)
        errors := this._model.ValidateManaged(test)
        if (errors.Length > 0) {
            status.Value := errors[1]
            return
        }
        this._managedRows := test
        this._FillManaged()
        this._MarkDirty()
        dialog.Destroy()
    }

    ; === Trans ===
    _BuildTrans() {
        this._BeginPage(5)
        values := this._model.Trans()
        y := 40
        this._Add("Text", "x20 y" . y . " w120", Strings.T("源语言："))
        srcEdit := this._Add("Edit", "x150 y" . (y - 4) . " w100", values["SourceLanguage"])
        srcEdit.OnEvent("Change", (*) => this._MarkDirty())
        y += 30
        this._Add("Text", "x20 y" . y . " w120", Strings.T("目标语言："))
        dstEdit := this._Add("Edit", "x150 y" . (y - 4) . " w100", values["TargetLanguage"])
        dstEdit.OnEvent("Change", (*) => this._MarkDirty())
        y += 30
        this._Add("Text", "x20 y" . y . " w120", Strings.T("MyMemory Key："))
        keyEdit := this._Add("Edit", "x150 y" . (y - 4) . " w250", values["MyMemoryKey"])
        keyEdit.OnEvent("Change", (*) => this._MarkDirty())
        y += 30
        this._Add("Text", "x20 y" . y . " w120", Strings.T("缓存条数 (0 关闭)："))
        cacheEdit := this._Add("Edit", "x150 y" . (y - 4) . " w60", values["CacheSize"])
        cacheEdit.OnEvent("Change", (*) => this._MarkDirty())
        y += 30
        this._Add("Text", "x20 y" . y . " w560", Strings.T("填邮箱可提高到 50000 字符/天；API key 在 mymemory.translated.net 申请。"))
        this._transControls := {Source: srcEdit, Target: dstEdit, KeyEdit: keyEdit, Cache: cacheEdit}
    }

    ; === AI ===
    _BuildAi() {
        this._BeginPage(6)
        values := this._model.Ai()
        this._aiRows := this._model.AiRows()
        ; Keep the first row below the tab header, like the other pages.
        y := 40

        ; The tab page is hidden while the window is first themed, where the
        ; implicit dark checkbox style is not picked up. Draw this one as a dark
        ; box with a separate themed caption so it stays readable and consistent.
        ; The empty-caption box needs width for its glyph; keep the caption
        ; outside that box so the two controls never overlap.
        enabled := this._Add("CheckBox", "x20 y" . y . " w32", "")
        enabled.Value := values["Enabled"] ? 1 : 0
        enabled.OnEvent("Click", (*) => this._MarkDirty())
        UiDark.ThemeCheckBox(enabled)
        enabledText := this._Add("Text", "x60 y" . y . " w500", Strings.T("启用 AI（选中文本会发送到下面配置的服务）"))
        enabledText.OnEvent("Click", (*) => (enabled.Value := enabled.Value ? 0 : 1, this._MarkDirty()))

        y += 32
        this._Add("Text", "x20 y" . y . " w70", "BaseUrl:")
        baseEdit := this._Add("Edit", "x95 y" . (y - 4) . " w300", values["BaseUrl"])
        baseEdit.OnEvent("Change", (*) => this._MarkDirty())
        this._Add("Text", "x400 y" . y . " w50", Strings.T("模型："))
        modelEdit := this._Add("Edit", "x452 y" . (y - 4) . " w118", values["Model"])
        modelEdit.OnEvent("Change", (*) => this._MarkDirty())

        y += 30
        this._Add("Text", "x20 y" . y . " w70", "API Key:")
        keyEdit := this._Add("Edit", "x95 y" . (y - 4) . " w300", values["ApiKey"])
        keyEdit.OnEvent("Change", (*) => this._MarkDirty())
        this._Add("Text", "x410 y" . y . " w150 c" . UiTheme.TextMuted, Strings.T("只保存在本机 INI"))

        y += 30
        this._Add("Text", "x20 y" . y . " w48", Strings.T("超时："))
        timeoutEdit := this._Add("Edit", "x70 y" . (y - 4) . " w45", values["Timeout"])
        timeoutEdit.OnEvent("Change", (*) => this._MarkDirty())
        this._Add("Text", "x120 y" . y . " w20", Strings.T("秒"))
        this._Add("Text", "x160 y" . y . " w70", Strings.T("最大输入："))
        inputEdit := this._Add("Edit", "x235 y" . (y - 4) . " w60", values["MaxInputChars"])
        inputEdit.OnEvent("Change", (*) => this._MarkDirty())
        this._Add("Text", "x300 y" . y . " w30", Strings.T("字符"))
        this._Add("Text", "x345 y" . y . " w70", Strings.T("最大输出："))
        tokensEdit := this._Add("Edit", "x420 y" . (y - 4) . " w60", values["MaxTokens"])
        tokensEdit.OnEvent("Change", (*) => this._MarkDirty())
        this._Add("Text", "x485 y" . y . " w40", "tokens")

        y += 30
        this._Add("Text", "x20 y" . y . " w70", Strings.T("缓存条数："))
        cacheEdit := this._Add("Edit", "x95 y" . (y - 4) . " w50", values["CacheSize"])
        cacheEdit.OnEvent("Change", (*) => this._MarkDirty())
        this._Add("Text", "x155 y" . y . " w100 c" . UiTheme.TextMuted, Strings.T("0 = 关闭"))
        testBtn := this._Add("Button", "x270 y" . (y - 4) . " w110", Strings.T("测试连接"))
        testBtn.OnEvent("Click", (*) => this._AiTestConnection())
        this._aiTestButton := testBtn
        this._Add("Button", "x390 y" . (y - 4) . " w100", Strings.T("清空缓存")).OnEvent("Click", (*) => this._ClearAiCache())

        y += 30
        historyCount := 0
        if IsObject(this._ai) {
            try historyCount := this._ai.PromptHistory().Length
            catch {
                historyCount := 0
            }
        }
        this._aiHistoryLabel := this._Add("Text", "x20 y" . y . " w180", Format(Strings.T("提示词历史：{} 条"), historyCount))
        this._Add("Button", "x210 y" . (y - 4) . " w140", Strings.T("清空提示词历史")).OnEvent("Click", (*) => this._ClearPromptHistory())
        this._Add("Text", "x370 y" . y . " w70", Strings.T("最多轮数："))
        turnsEdit := this._Add("Edit", "x442 y" . (y - 4) . " w42", values["MaxTurns"])
        turnsEdit.OnEvent("Change", (*) => this._MarkDirty())
        this._Add("Text", "x490 y" . y . " w40 c" . UiTheme.TextMuted, "1-20")
        y += 30
        this._Add("Text", "x20 y" . y . " w540", Strings.T("动作（收藏优先，其余按文件顺序显示在 Caps+S 菜单）："))
        y += 22
        listH := 80
        this._aiList := this._Add("ListView", "x20 y" . y . " w560 h" . listH . " -Multi Grid LV0x10000", [Strings.T("名称"), Strings.T("标签"), Strings.T("提示词")])
        this._aiList.ModifyCol(1, 110)
        this._aiList.ModifyCol(2, 90)
        this._aiList.ModifyCol(3, 350)
        this._FillAi()

        y += listH + 8
        this._Add("Button", "x20 y" . y . " w70", Strings.T("添加")).OnEvent("Click", (*) => this._AiDialog(0))
        this._Add("Button", "x100 y" . y . " w70", Strings.T("编辑")).OnEvent("Click", (*) => this._AiDialog(this._SelectedAiIndex()))
        this._Add("Button", "x180 y" . y . " w70", Strings.T("删除")).OnEvent("Click", (*) => this._DeleteAi())
        this._Add("Button", "x270 y" . y . " w60", Strings.T("上移")).OnEvent("Click", (*) => this._MoveAi(-1))
        this._Add("Button", "x340 y" . y . " w60", Strings.T("下移")).OnEvent("Click", (*) => this._MoveAi(1))

        y += 32
        this._Add("Text", "x20 y" . y . " w560 c" . UiTheme.TextMuted, Strings.T("Caps+S 打开菜单；在启动器里输入问题后按 Ctrl+Enter 直接问小助手，或选择“问 AI”候选行。"))

        this._aiControls := Map(
            "Enabled", enabled, "BaseUrl", baseEdit, "Model", modelEdit, "ApiKey", keyEdit,
            "Timeout", timeoutEdit, "MaxInputChars", inputEdit, "MaxTokens", tokensEdit, "MaxTurns", turnsEdit,
            "CacheSize", cacheEdit
        )
    }

    _FillAi() {
        this._aiList.Delete()
        for row in this._aiRows {
            label := row[2]
            if (label = "")
                label := AiService.DefaultLabel(row[1])
            promptText := row[4]
            if (promptText = "")
                promptText := AiService.DefaultPrompt(row[1])
            preview := TextUtil.Truncate(StrReplace(promptText, "`n", " "), 60)
            this._aiList.Add(, row[1], label, preview)
        }
    }

    _AiRowsCopy() {
        copy := []
        for row in this._aiRows
            copy.Push(row.Clone())
        return copy
    }

    _SelectedAiIndex() {
        return IsObject(this._aiList) ? this._aiList.GetNext() : 0
    }

    _DeleteAi() {
        row := this._SelectedAiIndex()
        if (row = 0)
            return
        this._aiRows.RemoveAt(row)
        this._FillAi()
        this._MarkDirty()
    }

    _MoveAi(delta) {
        row := this._SelectedAiIndex()
        target := row + delta
        if (row = 0 or target < 1 or target > this._aiRows.Length)
            return
        item := this._aiRows[row]
        this._aiRows[row] := this._aiRows[target]
        this._aiRows[target] := item
        this._FillAi()
        this._aiList.Modify(target, "Select Focus")
        this._MarkDirty()
    }

    _AiTestConnection() {
        if not IsObject(this._ai) or not IsObject(this._tasks) or not IsObject(this._aiTestButton)
            return
        if IsObject(this._aiTestRequest)
            return
        timeoutRaw := Trim(this._aiControls["Timeout"].Value)
        if not RegExMatch(timeoutRaw, "^\d+$") or Integer(timeoutRaw) < 5 or Integer(timeoutRaw) > 300 {
            this._Status(Strings.T("AI 超时必须是 5-300 秒"))
            return
        }
        timeoutMs := Integer(timeoutRaw) * 1000
        started := this._ai.StartTest(
            this._aiControls["BaseUrl"].Value,
            this._aiControls["ApiKey"].Value,
            this._aiControls["Model"].Value,
            SettingsGui.ProxyMode(this._basic.Proxy),
            timeoutMs
        )
        if not started.Ok {
            this._Status(Strings.T("测试连接失败：") . started.Failure.Message)
            return
        }
        if not IsObject(started.Value.Request) {
            this._Status(Strings.T("测试连接失败：") . Strings.T("HTTP 不可用"))
            return
        }
        this._aiTestRequest := started.Value.Request
        this._aiTestModel := started.Value.Model
        this._aiTestDeadline := A_TickCount + timeoutMs + 10000
        this._aiTestButton.Enabled := false
        if started.Value.PlainHttpWarning and IsObject(this._reporter)
            this._reporter.Warn(Strings.T("BaseUrl 使用明文 HTTP，API Key 会以明文发送"), "ai")
        this._Status(Strings.T("正在测试连接..."))
        this._tasks.Every("settings.ai.test", 80, () => this._PollAiTest())
    }

    _PollAiTest() {
        if not IsObject(this._aiTestRequest) {
            if IsObject(this._tasks)
                this._tasks.Cancel("settings.ai.test")
            return
        }
        outcome := this._aiTestRequest.Poll()
        if (outcome.State = "pending") {
            if (A_TickCount < this._aiTestDeadline)
                return
            this._CancelAiTest()
            this._Status(Strings.T("测试连接超时"))
            return
        }
        this._aiTestRequest := ""
        if IsObject(this._tasks)
            this._tasks.Cancel("settings.ai.test")
        if IsObject(this._aiTestButton)
            this._aiTestButton.Enabled := true
        if (outcome.State = "error") {
            this._Status(Strings.T("测试连接失败：") . outcome.Failure.Message)
            return
        }
        parsed := AiService.ParseTest(outcome.Text)
        if not parsed.Ok {
            this._Status(Strings.T("测试连接失败：") . parsed.Failure.Message)
            return
        }
        this._Status(Format(Strings.T("测试连接成功（{}）"), this._aiTestModel))
    }

    _CancelAiTest() {
        if IsObject(this._tasks)
            this._tasks.Cancel("settings.ai.test")
        if IsObject(this._aiTestRequest) {
            try this._aiTestRequest.Abort()
            this._aiTestRequest := ""
        }
        this._aiTestDeadline := 0
        if IsObject(this._aiTestButton)
            this._aiTestButton.Enabled := true
    }

    _ClearAiCache() {
        if not IsObject(this._ai)
            return
        count := this._ai.ClearCache()
        this._Status(Format(Strings.T("已清空 AI 缓存（{} 条）"), count))
    }

    _ClearPromptHistory() {
        if not IsObject(this._ai)
            return
        cleared := this._ai.ClearPromptHistory()
        if not cleared.Ok {
            this._Status(Strings.T("清空失败：") . cleared.Failure.Message)
            return
        }
        ; The history was written to the config file now; move the external-change
        ; baseline so a later Save does not mistake our own write for a foreign edit.
        this._openedContent := this._ConfigText()
        if IsObject(this._aiHistoryLabel)
            this._aiHistoryLabel.Value := Format(Strings.T("提示词历史：{} 条"), 0)
        this._Status(Format(Strings.T("已清空 {} 条提示词历史"), cleared.Value))
    }

    _AiDialog(index) {
        isNew := (index = 0)
        row := isNew ? ["", "", 1, "", "", "", "", 0] : this._aiRows[index]
        label := row[2]
        if (label = "")
            label := AiService.DefaultLabel(row[1])
        promptText := row[4]
        if (promptText = "")
            promptText := AiService.DefaultPrompt(row[1])

        dialog := this._OwnedDialog(Strings.T("AI 动作"))
        dialog.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        y := 10
        dialog.Add("Text", "x10 y" . y . " w60", Strings.T("名称："))
        nameEdit := dialog.Add("Edit", "x80 y" . (y - 2) . " w540", row[1])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w60", Strings.T("标签："))
        labelEdit := dialog.Add("Edit", "x80 y" . (y - 2) . " w540", label)
        y += 28
        dialog.Add("Text", "x10 y" . y . " w60", Strings.T("提示词："))
        promptEdit := dialog.Add("Edit", "x80 y" . (y - 2) . " w540 h100 Multi")
        promptEdit.Value := promptText
        y += 108
        dialog.Add("Text", "x80 y" . y . " w540 c" . UiTheme.TextMuted,
            Strings.T("提示词可使用 {{app}}、{{window}}、{{clipboard}}"))
        y += 22
        ; Same split-caption workaround as the AI page's Enable checkbox.
        enabledBox := dialog.Add("CheckBox", "x80 y" . y . " w32", "")
        enabledBox.Value := row[3] ? 1 : 0
        UiDark.ThemeCheckBox(enabledBox)
        enabledLabel := dialog.Add("Text", "x120 y" . y . " w160", Strings.T("出现在菜单里"))
        enabledLabel.OnEvent("Click", (*) => enabledBox.Value := enabledBox.Value ? 0 : 1)
        favoriteBox := dialog.Add("CheckBox", "x300 y" . y . " w32", "")
        favoriteBox.Value := row[8] ? 1 : 0
        UiDark.ThemeCheckBox(favoriteBox)
        favoriteLabel := dialog.Add("Text", "x340 y" . y . " w220", Strings.T("置顶到菜单"))
        favoriteLabel.OnEvent("Click", (*) => favoriteBox.Value := favoriteBox.Value ? 0 : 1)
        y += 26
        dialog.Add("Text", "x10 y" . y . " w190", Strings.T("模型（留空用全局）："))
        modelEdit := dialog.Add("Edit", "x210 y" . (y - 2) . " w410", row[5])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w260", Strings.T("最大输出（留空用全局）："))
        maxTokensEdit := dialog.Add("Edit", "x290 y" . (y - 2) . " w90", row[6])
        dialog.Add("Text", "x390 y" . y . " w100 c" . UiTheme.TextMuted, "64-8192")
        y += 28
        dialog.Add("Text", "x10 y" . y . " w260", Strings.T("温度（留空用默认）："))
        temperatureEdit := dialog.Add("Edit", "x290 y" . (y - 2) . " w90", row[7])
        dialog.Add("Text", "x390 y" . y . " w100 c" . UiTheme.TextMuted, "0-2")
        y += 28
        status := dialog.Add("Edit", "x10 y" . y . " w610 h32 ReadOnly c" . UiTheme.TextError, "")
        y += 42
        dialog.Add("Button", "x400 y" . y . " w70 Default", Strings.T("确定")).OnEvent("Click",
            (*) => this._SaveAiDialog(dialog, index, [nameEdit.Value, labelEdit.Value, enabledBox.Value, promptEdit.Value,
                modelEdit.Value, maxTokensEdit.Value, temperatureEdit.Value, favoriteBox.Value], status))
        dialog.Add("Button", "x480 y" . y . " w70", Strings.T("取消")).OnEvent("Click", (*) => dialog.Destroy())
        dialog.OnEvent("Escape", (*) => dialog.Destroy())
        this._ShowOwned(dialog, 630, y + 30)
        nameEdit.Focus()
    }

    _SaveAiDialog(dialog, index, candidate, status) {
        id := Trim(candidate[1])
        label := Trim(candidate[2])
        promptText := Trim(candidate[4])
        ; Store the empty value when the text still matches the localized
        ; default, so switching the UI language keeps the built-in prompt.
        if (label = AiService.DefaultLabel(id))
            label := ""
        if (promptText = AiService.DefaultPrompt(id))
            promptText := ""
        normalized := [
            id, label, candidate[3], promptText,
            Trim(candidate[5]), Trim(candidate[6]), Trim(candidate[7]), candidate[8]
        ]

        test := this._AiRowsCopy()
        if (index > 0)
            test[index] := normalized
        else
            test.Push(normalized)
        errors := this._model.ValidateAi(test)
        if (errors.Length > 0) {
            status.Value := errors[1]
            return
        }
        this._aiRows := test
        this._FillAi()
        this._MarkDirty()
        dialog.Destroy()
    }

    _CollectAi() {
        values := Map()
        values["Enabled"] := this._aiControls["Enabled"].Value ? 1 : 0
        values["BaseUrl"] := this._aiControls["BaseUrl"].Value
        values["Model"] := this._aiControls["Model"].Value
        values["ApiKey"] := this._aiControls["ApiKey"].Value
        numeric := [
            ["Timeout", Strings.T("AI 超时必须是 5-300 秒"), 5, 300],
            ["MaxInputChars", Strings.T("AI 最大输入必须是 100-20000 字符"), 100, 20000],
            ["MaxTokens", Strings.T("AI 最大输出必须是 64-8192 tokens"), 64, 8192],
            ["MaxTurns", Strings.T("AI 最多轮数必须是 1-20"), 1, 20],
            ["CacheSize", Strings.T("AI 缓存条数必须是 0-200"), 0, 200]
        ]
        for item in numeric {
            raw := Trim(this._aiControls[item[1]].Value)
            if not RegExMatch(raw, "^\d+$")
                return {Ok: false, Message: item[2]}
            parsedInt := Integer(raw)
            if (parsedInt < item[3] or parsedInt > item[4])
                return {Ok: false, Message: item[2]}
            values[item[1]] := parsedInt
        }
        rows := this._AiRowsCopy()
        ; First enable seeds the default actions so Caps+S works immediately.
        if (values["Enabled"] = 1 and rows.Length = 0)
            rows := this._model.DefaultAiRows()
        return {Ok: true, Message: "", Value: values, Rows: rows}
    }

    ; === Launcher extensions ===
    _BuildLauncher() {
        this._BeginPage(7)
        this._launcherSnippetRows := this._model.SnippetRows()
        this._launcherCommandRows := this._model.CustomCommandRows()
        values := this._model.LauncherSettings()
        pages := [[], [], [], []]
        this._launcherSectionSelect := this._Add("Tab3", "x30 y44 w540 h34",
            [Strings.T("文本片段"), Strings.T("自定义命令"), Strings.T("文件搜索"), Strings.T("剪贴板历史")])
        this._launcherSectionSelect.UseTab()
        this._launcherSectionSelect.OnEvent("Change", (*) => this._ShowLauncherSection(this._launcherSectionSelect.Value))

        this._launcherSnippetList := this._Add("ListView", "x30 y80 w540 h188 -Multi Grid LV0x10000",
            [Strings.T("ID"), Strings.T("标签"), Strings.T("别名"), Strings.T("正文"), Strings.T("快捷键"), Strings.T("状态")])
        this._launcherSnippetList.ModifyCol(1, 72)
        this._launcherSnippetList.ModifyCol(2, 100)
        this._launcherSnippetList.ModifyCol(3, 112)
        this._launcherSnippetList.ModifyCol(4, 120)
        this._launcherSnippetList.ModifyCol(5, 88)
        this._launcherSnippetList.ModifyCol(6, 48)
        pages[1].Push(this._launcherSnippetList)
        this._FillLauncherSnippets()
        button := this._Add("Button", "x30 y278 w70", Strings.T("添加"))
        button.OnEvent("Click", (*) => this._SnippetDialog(0))
        pages[1].Push(button)
        button := this._Add("Button", "x110 y278 w70", Strings.T("编辑"))
        button.OnEvent("Click", (*) => this._EditSelectedSnippet())
        pages[1].Push(button)
        button := this._Add("Button", "x190 y278 w70", Strings.T("删除"))
        button.OnEvent("Click", (*) => this._DeleteSelectedSnippet())
        pages[1].Push(button)
        button := this._Add("Button", "x270 y278 w105", Strings.T("设置快捷键"))
        button.OnEvent("Click", (*) => this._LauncherShortcutDialogFor("Snippet"))
        pages[1].Push(button)
        button := this._Add("Button", "x385 y278 w105", Strings.T("清除快捷键"))
        button.OnEvent("Click", (*) => this._ClearLauncherShortcut("Snippet"))
        pages[1].Push(button)
        pages[1].Push(this._Add("Text", "x30 y310 w540 c" . UiTheme.TextMuted, Strings.T("快捷键写法：Snippet(ID)。")))
        pages[1].Push(this._Add("Text", "x30 y332 w540 c" . UiTheme.TextMuted,
            Strings.T("正文支持多行及 {{date:格式}}、{{time:格式}}、{{datetime:格式}}、{{clipboard}}。")))

        this._launcherCommandList := this._Add("ListView", "x30 y80 w540 h188 -Multi Grid LV0x10000",
            [Strings.T("ID"), Strings.T("标签"), Strings.T("程序"), Strings.T("快捷键"), Strings.T("状态")])
        this._launcherCommandList.ModifyCol(1, 72)
        this._launcherCommandList.ModifyCol(2, 100)
        this._launcherCommandList.ModifyCol(3, 200)
        this._launcherCommandList.ModifyCol(4, 100)
        this._launcherCommandList.ModifyCol(5, 68)
        pages[2].Push(this._launcherCommandList)
        this._FillLauncherCommands()
        button := this._Add("Button", "x30 y278 w70", Strings.T("添加"))
        button.OnEvent("Click", (*) => this._CommandDialog(0))
        pages[2].Push(button)
        button := this._Add("Button", "x110 y278 w70", Strings.T("编辑"))
        button.OnEvent("Click", (*) => this._EditSelectedCommand())
        pages[2].Push(button)
        button := this._Add("Button", "x190 y278 w70", Strings.T("删除"))
        button.OnEvent("Click", (*) => this._DeleteSelectedCommand())
        pages[2].Push(button)
        button := this._Add("Button", "x270 y278 w105", Strings.T("设置快捷键"))
        button.OnEvent("Click", (*) => this._LauncherShortcutDialogFor("LauncherCommand"))
        pages[2].Push(button)
        button := this._Add("Button", "x385 y278 w105", Strings.T("清除快捷键"))
        button.OnEvent("Click", (*) => this._ClearLauncherShortcut("LauncherCommand"))
        pages[2].Push(button)
        pages[2].Push(this._Add("Text", "x30 y310 w540 c" . UiTheme.TextMuted, Strings.T("快捷键写法：LauncherCommand(ID)。")))
        pages[2].Push(this._Add("Text", "x30 y332 w540 c" . UiTheme.TextMuted,
            Strings.T("参数支持 {{date:格式}}、{{time:格式}}、{{datetime:格式}}、{{clipboard}}，不经过 shell。")))

        fileEnabled := this._Add("CheckBox", "x30 y80 w32", "")
        fileEnabled.Value := values["FileEnabled"] ? 1 : 0
        fileEnabled.OnEvent("Click", (*) => this._MarkDirty())
        UiDark.ThemeCheckBox(fileEnabled)
        pages[3].Push(fileEnabled)
        fileEnabledLabel := this._Add("Text", "x70 y80 w480", Strings.T("启用文件名搜索"))
        fileEnabledLabel.OnEvent("Click", (*) => (fileEnabled.Value := fileEnabled.Value ? 0 : 1, this._MarkDirty()))
        pages[3].Push(fileEnabledLabel)
        y := 112
        pages[3].Push(this._Add("Text", "x30 y" . y . " w540", Strings.T("索引目录（; 分隔；留空 = 桌面、文档、下载）：")))
        y += 22
        dirsEdit := this._Add("Edit", "x30 y" . y . " w540 -Multi -Wrap", values["FileDirs"])
        dirsEdit.OnEvent("Change", (*) => this._MarkDirty())
        pages[3].Push(dirsEdit)
        y += 38
        pages[3].Push(this._Add("Text", "x30 y" . y . " w540", Strings.T("排除目录（; 分隔；可写目录名或完整路径）：")))
        y += 22
        excludeEdit := this._Add("Edit", "x30 y" . y . " w540 -Multi -Wrap", values["FileExclude"])
        excludeEdit.OnEvent("Change", (*) => this._MarkDirty())
        pages[3].Push(excludeEdit)
        y += 36
        this._launcherFileStatus := this._Add("Text", "x30 y" . y . " w540", "")
        pages[3].Push(this._launcherFileStatus)
        y += 30
        button := this._Add("Button", "x30 y" . y . " w90", Strings.T("重建索引"))
        button.OnEvent("Click", (*) => this._OnRebuildFileIndex())
        pages[3].Push(button)
        button := this._Add("Button", "x130 y" . y . " w90", Strings.T("刷新状态"))
        button.OnEvent("Click", (*) => this._RefreshLauncherStatus())
        pages[3].Push(button)
        y += 32
        pages[3].Push(this._Add("Text", "x30 y" . y . " w540 c" . UiTheme.TextMuted, Strings.T("重建期间仍可搜索上一版索引；重建前会保存当前设置。")))
        y += 22
        pages[3].Push(this._Add("Text", "x30 y" . y . " w540 c" . UiTheme.TextMuted,
            Strings.T("文件名搜索支持 ext:pdf,docx 和 in:Downloads 过滤器；带空格的值可用引号。")))
        this._launcherFileControls := {Enabled: fileEnabled, Dirs: dirsEdit, Exclude: excludeEdit}

        clipEnabled := this._Add("CheckBox", "x30 y80 w32", "")
        clipEnabled.Value := values["ClipEnabled"] ? 1 : 0
        clipEnabled.OnEvent("Click", (*) => this._MarkDirty())
        UiDark.ThemeCheckBox(clipEnabled)
        pages[4].Push(clipEnabled)
        clipEnabledLabel := this._Add("Text", "x70 y80 w480", Strings.T("启用剪贴板历史记录"))
        clipEnabledLabel.OnEvent("Click", (*) => (clipEnabled.Value := clipEnabled.Value ? 0 : 1, this._MarkDirty()))
        pages[4].Push(clipEnabledLabel)
        y := 112
        pages[4].Push(this._Add("Text", "x30 y" . y . " w100", Strings.T("最多保留：")))
        clipLimit := this._Add("Edit", "x130 y" . (y - 4) . " w60", values["ClipLimit"])
        clipLimit.OnEvent("Change", (*) => this._MarkDirty())
        pages[4].Push(clipLimit)
        pages[4].Push(this._Add("Text", "x200 y" . y . " w90 c" . UiTheme.TextMuted, "5-500"))
        y += 32
        this._launcherClipStatus := this._Add("Text", "x30 y" . y . " w540", "")
        pages[4].Push(this._launcherClipStatus)
        y += 32
        this._launcherClipPauseBtn := this._Add("Button", "x30 y" . y . " w100", Strings.T("暂停记录"))
        this._launcherClipPauseBtn.OnEvent("Click", (*) => this._ToggleClipboardHistoryPause())
        pages[4].Push(this._launcherClipPauseBtn)
        button := this._Add("Button", "x140 y" . y . " w100", Strings.T("清空历史"))
        button.OnEvent("Click", (*) => this._ClearClipboardFromSettings())
        pages[4].Push(button)
        button := this._Add("Button", "x250 y" . y . " w100", Strings.T("清空收藏"))
        button.OnEvent("Click", (*) => this._ClearClipboardFavoritesFromSettings())
        pages[4].Push(button)
        y += 34
        pages[4].Push(this._Add("Text", "x30 y" . y . " w540 c" . UiTheme.TextMuted,
            Strings.T("暂停只停止新增记录（重启后恢复）；收藏不占普通上限，清空历史时保留。")))
        this._launcherClipControls := {Enabled: clipEnabled, Limit: clipLimit}

        this._launcherPageControls := pages
        this._ShowLauncherSection(this._launcherSectionSelect.Value)
        this._RefreshLauncherStatus()
    }

    _ShowLauncherSection(index) {
        if not IsObject(this._launcherPageControls)
            return
        if (this._activePage = 7 and this._launcherShortcutsStale)
            this._RefreshLauncherShortcutColumns()
        active := this._activePage = 7
        for pageIndex, controls in this._launcherPageControls {
            for ctrl in controls
                ctrl.Visible := active and pageIndex = index
        }
    }

    _UpdateLauncherVisibility() {
        if not IsObject(this._launcherPageControls) or not IsObject(this._launcherSectionSelect)
            return
        this._ShowLauncherSection(this._launcherSectionSelect.Value)
    }

    _FillLauncherSnippets() {
        this._launcherSnippetList.Delete()
        for row in this._launcherSnippetRows {
            preview := TextUtil.Truncate(RegExReplace(row[4], "\s+", " "), 36)
            this._launcherSnippetList.Add(, row[1], row[2], row[3], preview,
                this._LauncherShortcutLabel("Snippet", row[1]),
                row[5] ? Strings.T("启用") : Strings.T("停用"))
        }
    }

    _FillLauncherCommands() {
        this._launcherCommandList.Delete()
        for row in this._launcherCommandRows {
            program := TextUtil.Truncate(row[4], 38)
            this._launcherCommandList.Add(, row[1], row[2], program,
                this._LauncherShortcutLabel("LauncherCommand", row[1]),
                row[8] ? Strings.T("启用") : Strings.T("停用"))
        }
    }

    _LauncherBaseKeymapRows() {
        if (this._keymapLayer = "Keymap")
            this._keymapPending["Keymap"] := this._ReadKeymap()
        if not this._keymapPending.Has("Keymap")
            this._keymapPending["Keymap"] := this._model.KeymapRows("Keymap")
        return this._keymapPending["Keymap"]
    }

    _LauncherShortcutLabel(adapter, id) {
        keys := LauncherShortcuts.Keys(this._LauncherBaseKeymapRows(), adapter, id)
        if (keys.Length = 0)
            return Strings.T("未设置")
        label := ""
        for key in keys {
            if (label != "")
                label .= " / "
            label .= key
        }
        return label
    }

    _SetLauncherBaseKeymapRows(rows) {
        this._keymapPending["Keymap"] := rows
        if (this._keymapLayer = "Keymap")
            this._FillKeymap("Keymap")
    }

    _RefreshLauncherShortcutColumns() {
        this._launcherShortcutsStale := false
        if not IsObject(this._launcherSnippetList) or not IsObject(this._launcherCommandList)
            return
        si := this._SelectedLauncherSnippetIndex()
        ci := this._SelectedLauncherCommandIndex()
        this._FillLauncherSnippets()
        this._FillLauncherCommands()
        if (si > 0 and si <= this._launcherSnippetRows.Length)
            this._launcherSnippetList.Modify(si, "Select Vis")
        if (ci > 0 and ci <= this._launcherCommandRows.Length)
            this._launcherCommandList.Modify(ci, "Select Vis")
    }

    _LauncherShortcutDialogFor(adapter) {
        isSnippet := adapter = "Snippet"
        index := isSnippet ? this._SelectedLauncherSnippetIndex() : this._SelectedLauncherCommandIndex()
        if (index = 0) {
            this._Status(Strings.T("请先选择一个条目"))
            return
        }
        row := isSnippet ? this._launcherSnippetRows[index] : this._launcherCommandRows[index]
        id := row[1]
        title := row[2] != "" ? row[2] : id
        keys := LauncherShortcuts.Keys(this._LauncherBaseKeymapRows(), adapter, id)
        initial := keys.Length > 0 ? keys[1] : ""
        dialog := this._OwnedDialog(Strings.T("设置快捷键"))
        dialog.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        dialog.Add("Text", "x10 y10 w460", Format(Strings.T("为“{}”设置基础层快捷键："), title))
        dialog.Add("Text", "x10 y42 w70", Strings.T("快捷键："))
        keyEdit := dialog.Add("Edit", "x85 y40 w240", initial)
        capture := dialog.Add("Button", "x335 y38 w110", Strings.T("按键捕获"))
        capture.OnEvent("Click", (*) => this._CaptureShortcutKey(keyEdit, capture))
        dialog.Add("Text", "x10 y74 w460 c" . UiTheme.TextMuted,
            Strings.T("会替换该条目在基础层 [Keymap] 的快捷键；应用专用覆盖和其他动作不受影响。"))
        status := dialog.Add("Edit", "x10 y116 w460 h32 ReadOnly c" . UiTheme.TextError, "")
        dialog.Add("Button", "x310 y158 w70 Default", Strings.T("确定")).OnEvent("Click",
            (*) => this._SaveShortcutDialog(dialog, adapter, id, keyEdit.Value, status))
        dialog.Add("Button", "x390 y158 w70", Strings.T("取消")).OnEvent("Click",
            (*) => (this._CancelShortcutCapture(), dialog.Destroy()))
        dialog.OnEvent("Escape", (*) => (this._CancelShortcutCapture(), dialog.Destroy()))
        dialog.OnEvent("Close", (*) => this._CancelShortcutCapture())
        this._ShowOwned(dialog, 480, 210)
        keyEdit.Focus()
    }

    _CaptureShortcutKey(edit, button) {
        if not IsObject(this._input) {
            button.Text := Strings.T("不可用")
            return
        }
        button.Text := Strings.T("请按键...")
        this._input.CaptureNext(this._OnShortcutKeyCaptured.Bind(this, edit, button))
    }

    _OnShortcutKeyCaptured(edit, button, key) {
        edit.Value := key
        button.Text := Strings.T("按键捕获")
    }

    _CancelShortcutCapture() {
        if IsObject(this._input)
            try this._input.CancelCapture()
    }

    _SaveShortcutDialog(dialog, adapter, id, key, status) {
        outcome := LauncherShortcuts.Set(this._LauncherBaseKeymapRows(), adapter, id, key)
        if not outcome.Ok {
            status.Value := outcome.Message
            return
        }
        errors := this._model.ValidateKeymap(Map("Keymap", outcome.Rows))
        if (errors.Length > 0) {
            status.Value := errors[1]
            return
        }
        this._SetLauncherBaseKeymapRows(outcome.Rows)
        this._CancelShortcutCapture()
        dialog.Destroy()
        this._MarkDirty()
        this._RefreshLauncherShortcutColumns()
    }

    _ClearLauncherShortcut(adapter) {
        isSnippet := adapter = "Snippet"
        index := isSnippet ? this._SelectedLauncherSnippetIndex() : this._SelectedLauncherCommandIndex()
        if (index = 0) {
            this._Status(Strings.T("请先选择一个条目"))
            return
        }
        row := isSnippet ? this._launcherSnippetRows[index] : this._launcherCommandRows[index]
        outcome := LauncherShortcuts.Clear(this._LauncherBaseKeymapRows(), adapter, row[1])
        if (outcome.Removed = 0) {
            this._Status(Strings.T("该条目没有基础层快捷键"))
            return
        }
        this._SetLauncherBaseKeymapRows(outcome.Rows)
        this._MarkDirty()
        this._RefreshLauncherShortcutColumns()
        this._Status(Strings.T("已清除快捷键（保存设置后生效）"))
    }

    _CloneLauncherRows(rows) {
        copy := []
        for row in rows
            copy.Push(row.Clone())
        return copy
    }

    _SelectedLauncherSnippetIndex() {
        return IsObject(this._launcherSnippetList) ? this._launcherSnippetList.GetNext() : 0
    }

    _SelectedLauncherCommandIndex() {
        return IsObject(this._launcherCommandList) ? this._launcherCommandList.GetNext() : 0
    }

    _EditSelectedSnippet() {
        index := this._SelectedLauncherSnippetIndex()
        if (index > 0)
            this._SnippetDialog(index)
    }

    _DeleteSelectedSnippet() {
        index := this._SelectedLauncherSnippetIndex()
        if (index = 0)
            return
        this._launcherSnippetRows.RemoveAt(index)
        this._FillLauncherSnippets()
        this._MarkDirty()
    }

    _EditSelectedCommand() {
        index := this._SelectedLauncherCommandIndex()
        if (index > 0)
            this._CommandDialog(index)
    }

    _DeleteSelectedCommand() {
        index := this._SelectedLauncherCommandIndex()
        if (index = 0)
            return
        this._launcherCommandRows.RemoveAt(index)
        this._FillLauncherCommands()
        this._MarkDirty()
    }

    _SnippetDialog(index) {
        isNew := index = 0
        row := isNew ? ["", "", "", "", 1] : this._launcherSnippetRows[index]
        dialog := this._OwnedDialog(Strings.T("文本片段"))
        dialog.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        y := 10
        dialog.Add("Text", "x10 y" . y . " w70", "ID:")
        idEdit := dialog.Add("Edit", "x85 y" . (y - 2) . " w545", row[1])
        if not isNew
            idEdit.Opt("+ReadOnly")
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("标签："))
        labelEdit := dialog.Add("Edit", "x85 y" . (y - 2) . " w545", row[2])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("别名："))
        aliasEdit := dialog.Add("Edit", "x85 y" . (y - 2) . " w545", row[3])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("正文："))
        textEdit := dialog.Add("Edit", "x85 y" . (y - 2) . " w545 h124 Multi VScroll")
        textEdit.Value := row[4]
        y += 132
        dialog.Add("Text", "x85 y" . y . " w545 c" . UiTheme.TextMuted,
            Strings.T("支持多行、\n \t \\ 转义，以及 {{date:格式}}、{{time:格式}}、{{datetime:格式}}、{{clipboard}}。"))
        y += 22
        enabledBox := dialog.Add("CheckBox", "x85 y" . y . " w32", "")
        enabledBox.Value := row[5] ? 1 : 0
        UiDark.ThemeCheckBox(enabledBox)
        enabledLabel := dialog.Add("Text", "x125 y" . y . " w200", Strings.T("启用"))
        enabledLabel.OnEvent("Click", (*) => enabledBox.Value := enabledBox.Value ? 0 : 1)
        y += 28
        status := dialog.Add("Edit", "x10 y" . y . " w620 h32 ReadOnly c" . UiTheme.TextError, "")
        y += 40
        dialog.Add("Button", "x470 y" . y . " w70 Default", Strings.T("确定")).OnEvent("Click",
            (*) => this._SaveSnippetDialog(dialog, index,
                [idEdit.Value, labelEdit.Value, aliasEdit.Value, textEdit.Value, enabledBox.Value], status))
        dialog.Add("Button", "x550 y" . y . " w70", Strings.T("取消")).OnEvent("Click", (*) => dialog.Destroy())
        dialog.OnEvent("Escape", (*) => dialog.Destroy())
        this._ShowOwned(dialog, 640, y + 34)
        if isNew
            idEdit.Focus()
        else
            labelEdit.Focus()
    }

    _SaveSnippetDialog(dialog, index, candidate, status) {
        normalized := [Trim(candidate[1]), Trim(candidate[2]), Trim(candidate[3]),
            candidate[4], candidate[5] ? 1 : 0]
        test := this._CloneLauncherRows(this._launcherSnippetRows)
        if (index > 0)
            test[index] := normalized
        else
            test.Push(normalized)
        errors := this._model.ValidateSnippets(test)
        if (errors.Length > 0) {
            status.Value := errors[1]
            return
        }
        this._launcherSnippetRows := test
        this._FillLauncherSnippets()
        this._MarkDirty()
        dialog.Destroy()
    }

    _CommandDialog(index) {
        isNew := index = 0
        row := isNew ? ["", "", "", "", "", "", 0, 1] : this._launcherCommandRows[index]
        dialog := this._OwnedDialog(Strings.T("自定义命令"))
        dialog.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        y := 10
        dialog.Add("Text", "x10 y" . y . " w70", "ID:")
        idEdit := dialog.Add("Edit", "x85 y" . (y - 2) . " w545", row[1])
        if not isNew
            idEdit.Opt("+ReadOnly")
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("标签："))
        labelEdit := dialog.Add("Edit", "x85 y" . (y - 2) . " w545", row[2])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("别名："))
        aliasEdit := dialog.Add("Edit", "x85 y" . (y - 2) . " w545", row[3])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("程序："))
        programEdit := dialog.Add("Edit", "x85 y" . (y - 2) . " w545", row[4])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("参数："))
        argsEdit := dialog.Add("Edit", "x85 y" . (y - 2) . " w545", row[5])
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("工作目录："))
        dirEdit := dialog.Add("Edit", "x85 y" . (y - 2) . " w545", row[6])
        y += 28
        dialog.Add("Text", "x85 y" . y . " w545 c" . UiTheme.TextMuted,
            Strings.T("程序名或完整路径；参数支持日期时间与 {{clipboard}} 占位符，不经过 shell。"))
        y += 24
        runAsBox := dialog.Add("CheckBox", "x85 y" . y . " w32", "")
        runAsBox.Value := row[7] ? 1 : 0
        UiDark.ThemeCheckBox(runAsBox)
        runAsLabel := dialog.Add("Text", "x125 y" . y . " w180", Strings.T("以管理员身份运行"))
        runAsLabel.OnEvent("Click", (*) => runAsBox.Value := runAsBox.Value ? 0 : 1)
        enabledBox := dialog.Add("CheckBox", "x320 y" . y . " w32", "")
        enabledBox.Value := row[8] ? 1 : 0
        UiDark.ThemeCheckBox(enabledBox)
        enabledLabel := dialog.Add("Text", "x360 y" . y . " w150", Strings.T("启用"))
        enabledLabel.OnEvent("Click", (*) => enabledBox.Value := enabledBox.Value ? 0 : 1)
        y += 28
        status := dialog.Add("Edit", "x10 y" . y . " w620 h32 ReadOnly c" . UiTheme.TextError, "")
        y += 40
        dialog.Add("Button", "x470 y" . y . " w70 Default", Strings.T("确定")).OnEvent("Click",
            (*) => this._SaveCommandDialog(dialog, index,
                [idEdit.Value, labelEdit.Value, aliasEdit.Value, programEdit.Value,
                    argsEdit.Value, dirEdit.Value, runAsBox.Value, enabledBox.Value], status))
        dialog.Add("Button", "x550 y" . y . " w70", Strings.T("取消")).OnEvent("Click", (*) => dialog.Destroy())
        dialog.OnEvent("Escape", (*) => dialog.Destroy())
        this._ShowOwned(dialog, 640, y + 34)
        if isNew
            idEdit.Focus()
        else
            labelEdit.Focus()
    }

    _SaveCommandDialog(dialog, index, candidate, status) {
        normalized := [Trim(candidate[1]), Trim(candidate[2]), Trim(candidate[3]),
            Trim(candidate[4]), Trim(candidate[5]), Trim(candidate[6]),
            candidate[7] ? 1 : 0, candidate[8] ? 1 : 0]
        test := this._CloneLauncherRows(this._launcherCommandRows)
        if (index > 0)
            test[index] := normalized
        else
            test.Push(normalized)
        errors := this._model.ValidateCustomCommands(test)
        if (errors.Length > 0) {
            status.Value := errors[1]
            return
        }
        this._launcherCommandRows := test
        this._FillLauncherCommands()
        this._MarkDirty()
        dialog.Destroy()
    }

    _CollectLauncherFile() {
        return Map(
            "FileEnabled", this._launcherFileControls.Enabled.Value ? 1 : 0,
            "FileDirs", this._launcherFileControls.Dirs.Value,
            "FileExclude", this._launcherFileControls.Exclude.Value
        )
    }

    _CollectLauncherClipboard() {
        raw := Trim(this._launcherClipControls.Limit.Value)
        if not RegExMatch(raw, "^\d+$") or Integer(raw) < 5 or Integer(raw) > 500
            return {Ok: false, Message: Strings.T("剪贴板历史条数必须是 5-500")}
        return {Ok: true, Message: "", Value: Map(
            "ClipEnabled", this._launcherClipControls.Enabled.Value ? 1 : 0,
            "ClipLimit", Integer(raw)
        )}
    }

    _RefreshLauncherStatus() {
        if IsObject(this._launcherFileStatus) {
            text := this._LauncherFileStatusText()
            if (this._launcherFileStatus.Value != text)
                this._launcherFileStatus.Value := text
        }
        if IsObject(this._launcherClipStatus) {
            text := this._LauncherClipStatusText()
            if (this._launcherClipStatus.Value != text)
                this._launcherClipStatus.Value := text
        }
        if IsObject(this._launcherClipPauseBtn) {
            paused := IsObject(this._clipboardHistory) and this._clipboardHistory.Paused()
            label := paused ? Strings.T("恢复记录") : Strings.T("暂停记录")
            if (this._launcherClipPauseBtn.Text != label)
                this._launcherClipPauseBtn.Text := label
        }
    }

    _LauncherFileStatusText() {
        if not IsObject(this._launcherFileIndex)
            return Strings.T("文件索引不可用")
        if not this._model.Config().Get("FileSearch", "Enabled")
            return Strings.T("文件搜索已关闭")
        state := this._launcherFileIndex.State()
        if (state = "scanning")
            return Format(Strings.T("正在建立索引：已扫描 {} 项；目前可搜索 {} 项"),
                this._launcherFileIndex.PendingCount(), this._launcherFileIndex.EntryCount())
        if (state = "ready") {
            text := Format(Strings.T("索引已就绪：{} 项"), this._launcherFileIndex.EntryCount())
            stamp := this._launcherFileIndex.LastReadyText()
            if (stamp != "")
                text .= " · " . Format(Strings.T("更新于 {}"), stamp)
            return text
        }
        return Strings.T("索引尚未建立")
    }

    _LauncherClipStatusText() {
        if not IsObject(this._clipboardHistory)
            return Strings.T("剪贴板历史不可用")
        if not this._model.Config().Get("ClipboardHistory", "Enabled")
            return Strings.T("剪贴板历史已关闭")
        if this._clipboardHistory.Paused()
            text := Format(Strings.T("记录已暂停（重启后恢复）：{} 条"), this._clipboardHistory.Count())
        else
            text := Format(Strings.T("正在记录：{} 条（上限 {} 条）"), this._clipboardHistory.Count(),
                this._model.Config().Get("ClipboardHistory", "Limit"))
        if this._clipboardHistory.FavoriteCount() > 0
            text .= " · " . Format(Strings.T("收藏 {} 条"), this._clipboardHistory.FavoriteCount())
        return text
    }

    _ToggleClipboardHistoryPause() {
        if not IsObject(this._clipboardHistory)
            return
        paused := this._clipboardHistory.TogglePause()
        this._RefreshLauncherStatus()
        if paused
            this._Status(Strings.T("已暂停剪贴板记录（重启后恢复）"))
        else
            this._Status(Strings.T("已恢复剪贴板记录"))
    }

    _ClearClipboardFromSettings() {
        if not IsObject(this._clipboardHistory)
            return
        this._clipboardHistory.Clear()
        this._RefreshLauncherStatus()
        this._Status(Strings.T("已清空剪贴板历史（收藏保留）"))
    }

    _ClearClipboardFavoritesFromSettings() {
        if not IsObject(this._clipboardHistory)
            return
        this._clipboardHistory.ClearFavorites()
        this._RefreshLauncherStatus()
        this._Status(Strings.T("已清空收藏的剪贴板文本"))
    }

    _OnRebuildFileIndex() {
        if not IsObject(this._launcherFileIndex)
            return
        if not this._OnSave()
            return
        if this._commands.Has("rebuildFileIndex")
            this._commands["rebuildFileIndex"].Call()
        this._RefreshLauncherStatus()
    }

    ; === Save / import / export ===
    _OnSave(*) {
        oldLanguage := this._model.Config().Get("Basic", "Language")
        oldTheme := this._model.Config().Get("Basic", "Theme")
        if (this._HasExternalChange()) {
            if not UiDialog.Confirm(Strings.T("Settings.ini 在窗口打开后已被外部修改。") . "`n`n" . Strings.T("要用本窗口的值覆盖它吗？"), Strings.T("Capslock2 设置"), this._gui.Hwnd) {
                this._Status(Strings.T("保存已取消：请重载或重开窗口读取外部修改"))
                return false
            }
        }
        ; AI is opt-in and sends the selection to a third-party service, so the
        ; first switch-on is confirmed explicitly.
        if (this._aiControls["Enabled"].Value and this._model.Config().Get("AI", "Enabled") = 0) {
            message := Strings.T("启用后，选中的文本会通过 HTTPS 发送到 BaseUrl 指向的服务。确定启用 AI 吗？")
            if not UiDialog.Confirm(message, Strings.T("Capslock2 设置"), this._gui.Hwnd) {
                this._aiControls["Enabled"].Value := 0
                this._Status(Strings.T("已取消启用 AI"))
                this._MarkDirty()
                return false
            }
            ; Show the seeded actions immediately instead of an empty list.
            if (this._aiRows.Length = 0) {
                this._aiRows := this._model.DefaultAiRows()
                this._FillAi()
            }
        }
        message := this._ApplyPending(this._model)
        if (message != "") {
            this._Status(Strings.T("未保存：") . message)
            return false
        }

        saved := this._model.Save()
        if not saved.Ok {
            ; Do not leave the in-memory store diverged from disk after a
            ; failed save; reload the old values before showing the error.
            this._model.Config().Reload()
            this._Status(Strings.T("保存失败：") . saved.Failure.Message)
            return false
        }
        this._dirty := false
        if IsObject(this._gui) and this._baseTitle != ""
            try WinSetTitle(this._baseTitle, "ahk_id " . this._gui.Hwnd)
        this._commands["reload"].Call()
        this._RefreshLauncherStatus()
        this._openedContent := this._ConfigText()
        this._reporter.Info(Strings.T("设置已保存"))
        this._Status(Strings.T("已保存"))
        ; ReloadConfig already switched Strings, but this window and the
        ; adapter help texts (translated at registration) still hold the old
        ; language until the script restarts.
        if (this._model.Config().Get("Basic", "Language") != oldLanguage) {
            this._Status(Strings.T("界面语言已切换：重载脚本后适配器帮助等文本才会完全更新。"))
            if UiDialog.Confirm(Strings.T("界面语言已切换。现在重载脚本以完全生效？"), Strings.T("Capslock2 设置"), this._gui.Hwnd) {
                this._commands["reloadScript"].Call()
                return true
            }
        }
        if (this._model.Config().Get("Basic", "Theme") != oldTheme) {
            this._Status(Strings.T("界面主题已切换：重载脚本后全部窗口才会统一使用新主题。"))
            if UiDialog.Confirm(Strings.T("界面主题已切换。现在重载脚本以完全生效？"), Strings.T("Capslock2 设置"), this._gui.Hwnd) {
                this._commands["reloadScript"].Call()
                return true
            }
        }
        return true
    }

    ; Validates the controls and applies them to the given model. Returns ""
    ; on success or the first human-readable error.
    _ApplyPending(model) {
        this._keymapPending[this._keymapLayer] := this._ReadKeymap()
        errors := this._model.ValidateKeymap(this._keymapPending)
        if (errors.Length > 0)
            return errors[1]

        collected := this._CollectBasics()
        if not collected.Ok
            return collected.Message

        managedErrors := this._model.ValidateManaged(this._managedRows)
        if (managedErrors.Length > 0)
            return managedErrors[1]

        cacheRaw := Trim(this._transControls.Cache.Value)
        if (not RegExMatch(cacheRaw, "^\d+$") or Integer(cacheRaw) > 500)
            return Strings.T("缓存条数必须是 0-500")

        ai := this._CollectAi()
        if not ai.Ok
            return ai.Message
        aiErrors := this._model.ValidateAi(ai.Rows)
        if (aiErrors.Length > 0)
            return aiErrors[1]

        launcherClip := this._CollectLauncherClipboard()
        if not launcherClip.Ok
            return launcherClip.Message
        snippetErrors := this._model.ValidateSnippets(this._launcherSnippetRows)
        if (snippetErrors.Length > 0)
            return snippetErrors[1]
        commandErrors := this._model.ValidateCustomCommands(this._launcherCommandRows)
        if (commandErrors.Length > 0)
            return commandErrors[1]
        launcherFile := this._CollectLauncherFile()

        model.ApplyBasic(collected.Value)
        model.ApplyTrans(Map(
            "SourceLanguage", this._transControls.Source.Value,
            "TargetLanguage", this._transControls.Target.Value,
            "MyMemoryKey", this._transControls.KeyEdit.Value,
            "CacheSize", Integer(cacheRaw)
        ))
        model.ApplyAi(ai.Value, ai.Rows)
        model.ApplySnippets(this._launcherSnippetRows)
        model.ApplyCustomCommands(this._launcherCommandRows)
        model.ApplyFileSearch(launcherFile)
        model.ApplyClipboardHistory(launcherClip.Value)
        for layer, rows in this._keymapPending
            model.ApplyKeymap(layer, rows)

        for section in this._removedLayers {
            if not this._layerSet.Has(section)
                model.RemoveSection(section)
        }

        switchRows := []
        loop this._switchList.GetCount() {
            key := this._switchList.GetText(A_Index, 1)
            if (key != "")
                switchRows.Push([key, this._switchList.GetText(A_Index, 2)])
        }
        switchErrors := this._model.ValidateSwitch(switchRows)
        if (switchErrors.Length > 0)
            return switchErrors[1]
        model.ApplySwitch(switchRows)
        model.ApplyManaged(this._managedRows)
        return ""
    }

    _CollectBasics() {
        basics := Map()
        for key, checkbox in this._basic.Checkboxes
            basics[key] := checkbox.Value ? 1 : 0
        basics["Python"] := this._basic.Python.Value
        pyTimeoutRaw := Trim(this._basic.PythonTimeout.Value)
        if not RegExMatch(pyTimeoutRaw, "^\d+$")
            return {Ok: false, Message: Strings.T("Python 超时必须是 1-300 秒")}
        basics["PythonTimeout"] := Integer(pyTimeoutRaw)
        if (basics["PythonTimeout"] < 1 or basics["PythonTimeout"] > 300)
            return {Ok: false, Message: Strings.T("Python 超时必须是 1-300 秒")}
        basics["Proxy"] := SettingsGui.ProxyMode(this._basic.Proxy)
        shortIndex := this._basic.Short.Value  ; DropDownList.Value is the 1-based index
        shortValue := (shortIndex >= 1 and shortIndex <= this._basic.ShortValues.Length) ? this._basic.ShortValues[shortIndex] : "ToggleCapsLock"
        shortMap := Map("Basic", [["ShortPress", shortValue]])
        shortErrors := this._model.ValidateKeymap(shortMap)
        if (shortErrors.Length > 0)
            return {Ok: false, Message: Strings.T("短按动作：") . shortErrors[1]}
        dtRaw := Trim(this._basic.DoubleTap.Value)
        if not RegExMatch(dtRaw, "^\d+$")
            return {Ok: false, Message: Strings.T("双击间隔必须是 100-1000 ms")}
        basics["DoubleTapMs"] := Integer(dtRaw)
        if (basics["DoubleTapMs"] < 100 or basics["DoubleTapMs"] > 1000)
            return {Ok: false, Message: Strings.T("双击间隔必须是 100-1000 ms")}
        basics["ShortPress"] := shortValue
        basics["PanicHotkey"] := SettingsGui.PanicMode(this._basic.Panic)
        basics["Language"] := SettingsGui.LanguageMode(this._basic.Language)
        basics["Theme"] := SettingsGui.ThemeMode(this._basic.Theme)
        basics["MsgLevel"] := SettingsGui.MsgLevel(this._basic.Level)
        return {Ok: true, Message: "", Value: basics}
    }

    _Status(msg) {
        if IsObject(this._statusText)
            this._statusText.Value := msg
    }

    _Export() {
        path := this._model.Config().Path()
        target := FileSelect("S", path, Strings.T("导出 Capslock2 设置"), "INI (*.ini)")
        if (target = "")
            return
        if (target = path) {
            ; Exporting over the active file is just Save.
            this._OnSave()
            return
        }

        temp := A_Temp . "\capslock2-export-" . Random(100000, 999999) . ".ini"
        try {
            base := this._model.Config().ExportTo(temp)
            if not base.Ok {
                this._Status(Strings.T("导出失败：") . base.Failure.Message)
                return
            }
            tempStore := ConfigStore({Path: temp, Explicit: true}, this._reporter)
            loaded := tempStore.Load()
            if not loaded.Ok {
                this._Status(Strings.T("导出失败：无法暂存当前配置"))
                return
            }
            message := this._ApplyPending(this._model.CloneWith(tempStore))
            if (message != "") {
                this._Status(Strings.T("导出被阻止：") . message)
                return
            }
            outcome := tempStore.ExportTo(target)
            if not outcome.Ok {
                this._Status(Strings.T("导出失败：") . outcome.Failure.Message)
                return
            }
            this._Status(Strings.T("已导出当前设置（包括未保存的修改）"))
        } finally {
            try FileDelete(temp)
        }
    }

    ; Import replaces the file outside ConfigStore, so it must honour the same
    ; read-only rule Save() applies (newer version or unreadable config).
    static ImportBlockedReason(store) {
        if store.RefuseWrite()
            return Strings.T("导入被拒绝：当前配置只读（版本更新或读取失败）")
        return ""
    }

    _Import() {
        blocked := SettingsGui.ImportBlockedReason(this._model.Config())
        if (blocked != "") {
            this._Status(blocked)
            return
        }
        source := FileSelect("O", , Strings.T("导入 Capslock2 设置"), "INI (*.ini)")
        if (source = "")
            return
        path := this._model.Config().Path()
        if (source = path) {
            this._Status(Strings.T("导入被拒绝：这就是当前配置文件"))
            return
        }
        temp := A_Temp . "\capslock2-import-" . Random(100000, 999999) . ".ini"
        try {
            if (FileGetSize(source) = 0) {
                this._Status(Strings.T("导入被拒绝：文件为空"))
                return
            }
            FileCopy(source, temp, 1)
            importStore := ConfigStore({Path: temp, Explicit: true}, this._reporter)
            loaded := importStore.Load()
            if (not loaded.Ok or importStore.RefuseWrite()) {
                this._Status(Strings.T("导入被拒绝：无法读取或版本更新"))
                return
            }

            warnings := importStore.Warnings()
            message := Strings.T("从以下文件导入设置：") . "`n" . source . "`n`n"
            if (warnings.Length > 0) {
                message .= Format(Strings.T("{} 个警告："), warnings.Length) . "`n"
                limit := Min(warnings.Length, 5)
                loop limit
                    message .= "  - " . TextUtil.Truncate(warnings[A_Index].Message, 100) . "`n"
                if (warnings.Length > limit)
                    message .= "  ...`n"
                message .= "`n"
            }
            message .= Strings.T("这会替换当前的 Settings.ini；覆盖前会把现有内容写入 .bak，已有的 .bak 会先改名为带时间戳的副本。")
            if not UiDialog.Confirm(message, Strings.T("导入设置"), this._gui.Hwnd) {
                this._Status(Strings.T("已取消导入"))
                return
            }

            backup := this._model.Config().Backup()
            if not backup.Ok {
                this._Status(Strings.T("导入失败：无法备份当前配置 — ") . backup.Failure.Message)
                return
            }
            FileCopy(source, path, 1)
        } catch as e {
            this._Status(Strings.T("导入失败：") . e.Message)
            return
        } finally {
            try FileDelete(temp)
        }

        this._dirty := false
        this._model.Config().Reload()
        this._commands["reload"].Call()
        this._Destroy()
        this._reporter.Info(Strings.T("配置已导入"))
    }
}
