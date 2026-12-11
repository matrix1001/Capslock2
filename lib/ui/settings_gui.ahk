; Settings view. Reads/applies through SettingsModel; never touches Engine.
class SettingsGui {
    static _current := ""

    _model := ""
    _commands := ""
    _reporter := ""
    _input := ""
    _gui := ""
    _tab := ""
    _statusText := ""
    _removedLayers := []
    _dirty := false
    _closing := false
    _openedContent := ""
    _managedRows := []
    _managedList := ""

    static Open(model, commands, reporter, input := "") {
        if IsObject(SettingsGui._current) {
            try {
                hwnd := SettingsGui._current._gui.Hwnd
                if (hwnd and WinExist("ahk_id " . hwnd)) {
                    WinActivate("ahk_id " . hwnd)
                    return
                }
            }
        }
        inst := SettingsGui(model, commands, reporter, input)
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

    __New(model, commands, reporter, input := "") {
        this._model := model
        this._commands := commands
        this._reporter := reporter
        this._input := input
    }

    Show() {
        this._gui := Gui(, Strings.T("Capslock2 设置"))
        this._gui.SetFont("s10", "Segoe UI")
        this._tab := this._gui.Add("Tab3", "x10 y10 w580 h400", [Strings.T("基础"), Strings.T("键位"), Strings.T("窗口"), Strings.T("后台托管"), Strings.T("翻译")])
        this._BuildBasic()
        this._BuildKeymap()
        this._BuildSwitch()
        this._BuildManaged()
        this._BuildTrans()
        this._tab.UseTab()
        this._openedContent := this._ConfigText()

        this._gui.Add("Button", "x10 y420 w80", Strings.T("保存")).OnEvent("Click", this._OnSave.Bind(this))
        this._gui.Add("Button", "x100 y420 w80", Strings.T("取消")).OnEvent("Click", (*) => this._RequestClose())
        this._gui.Add("Button", "x190 y420 w100", Strings.T("重载")).OnEvent("Click", (*) => this._ReloadFromDisk())
        this._gui.Add("Button", "x300 y420 w70", Strings.T("导出...")).OnEvent("Click", (*) => this._Export())
        this._gui.Add("Button", "x380 y420 w70", Strings.T("导入...")).OnEvent("Click", (*) => this._Import())
        this._statusText := this._gui.Add("Edit", "x10 y452 w580 h34 ReadOnly VScroll cC06060", "")
        this._gui.OnEvent("Close", this._OnClose.Bind(this))
        this._gui.Show("w600 h500")
    }

    _RequestClose() {
        if (this._dirty) {
            if (MsgBox(Strings.T("有未保存的修改，确定放弃？"), Strings.T("Capslock2 设置"), "YesNo") != "Yes")
                return
        }
        this._Destroy()
    }

    _OnClose(*) {
        if (this._closing)
            return 0
        if (this._dirty) {
            if (MsgBox(Strings.T("有未保存的修改，确定放弃？"), Strings.T("Capslock2 设置"), "YesNo") != "Yes")
                return 1
        }
        this._Destroy()
        return 0
    }

    _Destroy() {
        this._closing := true
        try this._gui.Destroy()
        SettingsGui._current := ""
    }

    _ReloadFromDisk() {
        if (this._dirty) {
            if (MsgBox(Strings.T("重载会丢弃未保存的修改，继续？"), Strings.T("Capslock2 设置"), "YesNo") != "Yes")
                return
        }
        this._commands["reload"].Call()
        this._Destroy()
        this._commands["settings"].Call()
    }

    _MarkDirty() {
        this._dirty := true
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
        this._tab.UseTab(1)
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
            checkbox := this._gui.Add("Checkbox", "x20 y" . y . " w300", label)
            checkbox.Value := values[key]
            checkbox.OnEvent("Click", (*) => this._MarkDirty())
            y += 25
            checkboxes[key] := checkbox
        }

        ; Language sits beside the first checkbox row so the tab keeps its
        ; height; the value is stored by index (see LanguageMode).
        this._gui.Add("Text", "x330 y40 w80", Strings.T("界面语言："))
        languageDDL := this._gui.Add("DropDownList", "x410 y36 w150", SettingsGui.LanguageNames())
        languageDDL.Choose(SettingsGui.LanguageIndex(values["Language"]))
        languageDDL.OnEvent("Change", (*) => this._MarkDirty())

        ; Panic hotkey presets sit beside the second checkbox row.
        this._gui.Add("Text", "x330 y65 w90", Strings.T("紧急退出键："))
        panicNames := SettingsGui.PanicNames()
        panicValues := SettingsGui.PanicValues()
        panicIndex := SettingsGui.PanicIndex(values["PanicHotkey"])
        if (panicIndex = 0) {
            panicNames.Push(values["PanicHotkey"])
            panicValues.Push(values["PanicHotkey"])
            panicIndex := panicNames.Length
        }
        panicDDL := this._gui.Add("DropDownList", "x425 y61 w135", panicNames)
        panicDDL.Choose(panicIndex)
        panicDDL.OnEvent("Change", (*) => this._MarkDirty())

        this._gui.Add("Text", "x20 y" . y . " w120", Strings.T("双击间隔 (ms)："))
        doubleTap := this._gui.Add("Edit", "x150 y" . (y - 4) . " w80", values["DoubleTapMs"])
        doubleTap.OnEvent("Change", (*) => this._MarkDirty())
        y += 30

        this._gui.Add("Text", "x20 y" . y . " w100", Strings.T("Python 路径："))
        pyEdit := this._gui.Add("Edit", "x125 y" . (y - 4) . " w275", values["Python"])
        pyEdit.OnEvent("Change", (*) => this._MarkDirty())
        pyBrowse := this._gui.Add("Button", "x410 y" . (y - 4) . " w90", Strings.T("浏览..."))
        pyBrowse.OnEvent("Click", (*) => this._BrowsePython())
        y += 30
        this._gui.Add("Text", "x20 y" . y . " w80", Strings.T("超时 (秒)："))
        pyTimeout := this._gui.Add("Edit", "x105 y" . (y - 4) . " w60", values["PythonTimeout"])
        pyTimeout.OnEvent("Change", (*) => this._MarkDirty())
        y += 30
        this._gui.Add("Text", "x20 y" . y . " w80", Strings.T("代理模式："))
        proxyDDL := this._gui.Add("DropDownList", "x105 y" . (y - 4) . " w150", SettingsGui.ProxyNames())
        proxyDDL.Choose(values["Proxy"] = "system" ? 2 : values["Proxy"] = "force" ? 3 : 1)
        proxyDDL.OnEvent("Change", (*) => this._MarkDirty())
        y += 28

        this._gui.Add("Text", "x20 y" . y . " w120", Strings.T("Caps 短按："))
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
        shortDDL := this._gui.Add("DropDownList", "x150 y" . (y - 4) . " w220", shortOptions)
        shortDDL.Choose(shortIndex)
        shortDDL.OnEvent("Change", (*) => this._MarkDirty())
        y += 28

        this._gui.Add("Text", "x20 y" . y . " w120", Strings.T("消息级别："))
        levelDDL := this._gui.Add("DropDownList", "x150 y" . (y - 4) . " w150", Strings.MsgLevelNames())
        levelDDL.Choose(values["MsgLevel"] + 1)
        levelDDL.OnEvent("Change", (*) => this._MarkDirty())
        y += 28
        this._gui.Add("Text", "x20 y" . y . " w540 c707070", Strings.T("管理员修改需重启；其他设置在保存后生效。"))

        this._basic := {Checkboxes: checkboxes, Python: pyEdit, PythonTimeout: pyTimeout, Proxy: proxyDDL, Short: shortDDL, Level: levelDDL, DoubleTap: doubleTap, Language: languageDDL, Panic: panicDDL, ShortValues: shortValues, ShortLabels: shortLabels}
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
        this._tab.UseTab(2)
        layers := this._model.KeymapLayers()
        this._layerSet := Map()
        for layer in layers
            this._layerSet[layer] := true
        this._layerNames := layers
        this._keymapPending := Map()
        this._keymapLayer := "Keymap"

        this._gui.Add("Text", "x20 y14 w60", Strings.T("键位层："))
        this._layerDDL := this._gui.Add("DropDownList", "x80 y10 w175", layers)
        this._layerDDL.Choose(1)
        this._layerDDL.OnEvent("Change", (*) => this._OnLayerChange(SettingsGui.LayerName(this._layerDDL)))
        this._gui.Add("Button", "x260 y8 w75", Strings.T("新建")).OnEvent("Click", (*) => this._NewLayer())
        this._gui.Add("Button", "x340 y8 w90", Strings.T("从窗口")).OnEvent("Click", (*) => this._NewLayerFromWindow())
        this._gui.Add("Button", "x435 y8 w65", Strings.T("重命名")).OnEvent("Click", (*) => this._RenameLayer())
        this._gui.Add("Button", "x505 y8 w60", Strings.T("删除")).OnEvent("Click", (*) => this._DeleteLayer())

        this._keymapList := this._gui.Add("ListView", "x20 y40 w560 h320 -Multi Grid", [Strings.T("按键"), Strings.T("功能")])
        this._keymapList.ModifyCol(1, 120)
        this._keymapList.ModifyCol(2, 420)
        this._FillKeymap("Keymap")

        this._gui.Add("Button", "x20 y370 w70", Strings.T("编辑")).OnEvent("Click", (*) => this._EditKeymap())
        this._gui.Add("Button", "x100 y370 w70", Strings.T("删除")).OnEvent("Click", (*) => this._DeleteKeymap())
        this._gui.Add("Button", "x180 y370 w70", Strings.T("添加")).OnEvent("Click", (*) => this._AddKeymap())
        this._find := this._gui.Add("Edit", "x260 y368 w170")
        this._gui.Add("Button", "x435 y366 w60", Strings.T("查找")).OnEvent("Click", (*) => this._FindKeymap())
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
        ib := InputBox(Strings.T("段名，例如 Keymap_code（进程名，不带 .exe）："), Strings.T("新建键位层"), "w470 h150", "Keymap_")
        if (ib.Result != "OK")
            return
        this._AddLayer(Trim(ib.Value))
    }

    _NewLayerFromWindow() {
        hwnd := this._PickWindowTarget()
        if not hwnd
            return
        try exe := WinGetProcessName(hwnd)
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
        ib := InputBox(Format(Strings.T("为 {} 输入新的段名："), old), Strings.T("重命名键位层"), "w470 h140", old)
        if (ib.Result != "OK")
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
        if (MsgBox(Format(Strings.T("删除层 {}？"), layer), "Capslock2", "YesNo") != "Yes")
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
        KeymapDialog.Open(this._model, this._input, this._keymapLayer, key, value, onSave)
    }

    ; === Switch ===
    _BuildSwitch() {
        this._tab.UseTab(3)
        this._switchList := this._gui.Add("ListView", "x20 y40 w560 h280 -Multi Grid", [Strings.T("名称"), Strings.T("路径 / 匹配")])
        this._switchList.ModifyCol(1, 120)
        this._switchList.ModifyCol(2, 420)
        for row in this._model.SwitchRows()
            this._switchList.Add(, row[1], row[2])
        this._gui.Add("Button", "x20 y330 w80", Strings.T("选择窗口")).OnEvent("Click", (*) => this._PickWindow())
        this._gui.Add("Button", "x110 y330 w70", Strings.T("编辑")).OnEvent("Click", (*) => this._EditSwitch())
        this._gui.Add("Button", "x190 y330 w70", Strings.T("删除")).OnEvent("Click", (*) => this._DeleteSwitch())
        this._gui.Add("Button", "x270 y330 w70", Strings.T("测试")).OnEvent("Click", (*) => this._TestSwitch())
    }

    _PickWindow() {
        hwnd := this._PickWindowTarget()
        if not hwnd
            return
        exe := WinGetProcessName(hwnd)
        path := WinGetProcessPath(hwnd)
        cls := WinGetClass(hwnd)
        name := Format("{:T}", StrReplace(StrLower(exe), ".exe", ""))
        match := path . " ahk_exe " . exe . " ahk_class " . cls
        this._SwitchDialog(name, match, WinGetTitle(hwnd), (newName, newValue) => this._AppendSwitchRow(newName, newValue))
    }

    ; Hides the settings window and waits for a click, Esc/right-click, or a
    ; 15s timeout. Returns 0 when the user changes their mind.
    _PickWindowTarget() {
        this._gui.Hide()
        Sleep(120)
        target := 0
        deadline := A_TickCount + 15000
        while (A_TickCount < deadline) {
            if GetKeyState("Esc", "P") or GetKeyState("RButton", "P")
                break
            if GetKeyState("LButton", "P") {
                MouseGetPos(, , &hwnd)
                target := hwnd
                break
            }
            Sleep(30)
        }
        this._gui.Show()
        if (target = 0)
            this._Status(Strings.T("已取消选择窗口（Esc、右键或超时）"))
        return target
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
        this._model.TestSwitch(this._switchList.GetText(row, 2))
    }

    _SwitchDialog(name, match, title, onSave) {
        dialog := Gui(, Strings.T("编辑窗口条目"))
        dialog.SetFont("s9", "Segoe UI")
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
        dialog.Add("Button", "x260 y" . y . " w70", Strings.T("确定")).OnEvent("Click", (*) => (onSave(nameEdit.Value, matchEdit.Value), dialog.Destroy()))
        dialog.Add("Button", "x340 y" . y . " w70", Strings.T("取消")).OnEvent("Click", (*) => dialog.Destroy())
        dialog.Show("w640 h" . (y + 35))
    }

    ; === Managed ===
    _BuildManaged() {
        this._tab.UseTab(4)
        this._managedRows := this._model.ManagedRows()
        this._managedList := this._gui.Add("ListView", "x20 y40 w560 h280 -Multi Grid", [Strings.T("名称"), Strings.T("类型"), Strings.T("详情")])
        this._managedList.ModifyCol(1, 140)
        this._managedList.ModifyCol(2, 90)
        this._managedList.ModifyCol(3, 320)
        this._FillManaged()
        this._gui.Add("Button", "x20 y330 w70", Strings.T("添加")).OnEvent("Click", (*) => this._ManagedDialog(0))
        this._gui.Add("Button", "x100 y330 w70", Strings.T("编辑")).OnEvent("Click", (*) => this._ManagedDialog(this._SelectedManagedIndex()))
        this._gui.Add("Button", "x180 y330 w70", Strings.T("删除")).OnEvent("Click", (*) => this._DeleteManaged())
        this._gui.Add("Button", "x270 y330 w100", Strings.T("打开面板")).OnEvent("Click", (*) => this._commands["managedPanel"].Call())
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
        dialog := Gui(, index > 0 ? Strings.T("编辑后台托管条目") : Strings.T("添加后台托管条目"))
        dialog.SetFont("s9", "Segoe UI")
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
        dialog.Add("Button", "x250 y" . y . " w70", Strings.T("确定")).OnEvent("Click", (*) => this._SaveManagedDialog(dialog, index, [nameEdit.Value, kindValues[kindDDL.Value], processEdit.Value, taskEdit.Value, serviceEdit.Value, startEdit.Value, stopEdit.Value, openEdit.Value]))
        dialog.Add("Button", "x330 y" . y . " w70", Strings.T("取消")).OnEvent("Click", (*) => dialog.Destroy())
        dialog.Show("w600 h" . (y + 45))
    }

    _SaveManagedDialog(dialog, index, candidate) {
        test := []
        for row in this._managedRows
            test.Push(row.Clone())
        if (index > 0)
            test[index] := candidate
        else
            test.Push(candidate)
        errors := this._model.ValidateManaged(test)
        if (errors.Length > 0) {
            MsgBox(errors[1], Strings.T("后台托管条目"), "Icon!")
            return
        }
        this._managedRows := test
        this._FillManaged()
        this._MarkDirty()
        dialog.Destroy()
    }

    ; === Trans ===
    _BuildTrans() {
        this._tab.UseTab(5)
        values := this._model.Trans()
        y := 40
        this._gui.Add("Text", "x20 y" . y . " w120", Strings.T("源语言："))
        srcEdit := this._gui.Add("Edit", "x150 y" . (y - 4) . " w100", values["SourceLanguage"])
        srcEdit.OnEvent("Change", (*) => this._MarkDirty())
        y += 30
        this._gui.Add("Text", "x20 y" . y . " w120", Strings.T("目标语言："))
        dstEdit := this._gui.Add("Edit", "x150 y" . (y - 4) . " w100", values["TargetLanguage"])
        dstEdit.OnEvent("Change", (*) => this._MarkDirty())
        y += 30
        this._gui.Add("Text", "x20 y" . y . " w120", Strings.T("MyMemory Key："))
        keyEdit := this._gui.Add("Edit", "x150 y" . (y - 4) . " w250", values["MyMemoryKey"])
        keyEdit.OnEvent("Change", (*) => this._MarkDirty())
        y += 30
        this._gui.Add("Text", "x20 y" . y . " w120", Strings.T("缓存条数 (0 关闭)："))
        cacheEdit := this._gui.Add("Edit", "x150 y" . (y - 4) . " w60", values["CacheSize"])
        cacheEdit.OnEvent("Change", (*) => this._MarkDirty())
        y += 30
        this._gui.Add("Text", "x20 y" . y . " w560", Strings.T("填邮箱可提高到 50000 字符/天；API key 在 mymemory.translated.net 申请。"))
        this._transControls := {Source: srcEdit, Target: dstEdit, KeyEdit: keyEdit, Cache: cacheEdit}
    }

    ; === Save / import / export ===
    _OnSave(*) {
        oldLanguage := this._model.Config().Get("Basic", "Language")
        if (this._HasExternalChange()) {
            if (MsgBox(Strings.T("Settings.ini 在窗口打开后已被外部修改。") . "`n`n" . Strings.T("要用本窗口的值覆盖它吗？"), Strings.T("Capslock2 设置"), "YesNo") != "Yes") {
                this._Status(Strings.T("保存已取消：请重载或重开窗口读取外部修改"))
                return
            }
        }
        message := this._ApplyPending(this._model)
        if (message != "") {
            this._Status(Strings.T("未保存：") . message)
            return
        }

        saved := this._model.Save()
        if not saved.Ok {
            ; Do not leave the in-memory store diverged from disk after a
            ; failed save; reload the old values before showing the error.
            this._model.Config().Reload()
            this._Status(Strings.T("保存失败：") . saved.Failure.Message)
            return
        }
        this._dirty := false
        this._commands["reload"].Call()
        this._openedContent := this._ConfigText()
        this._reporter.Info(Strings.T("设置已保存"))
        this._Status(Strings.T("已保存"))
        ; ReloadConfig already switched Strings, but this window and the
        ; adapter help texts (translated at registration) still hold the old
        ; language until the script restarts.
        if (this._model.Config().Get("Basic", "Language") != oldLanguage) {
            this._Status(Strings.T("界面语言已切换：重载脚本后适配器帮助等文本才会完全更新。"))
            if (MsgBox(Strings.T("界面语言已切换。现在重载脚本以完全生效？"), Strings.T("Capslock2 设置"), "YesNo") = "Yes") {
                this._commands["reloadScript"].Call()
                return
            }
        }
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

        model.ApplyBasic(collected.Value)
        model.ApplyTrans(Map(
            "SourceLanguage", this._transControls.Source.Value,
            "TargetLanguage", this._transControls.Target.Value,
            "MyMemoryKey", this._transControls.KeyEdit.Value,
            "CacheSize", Integer(cacheRaw)
        ))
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
            if (MsgBox(message, Strings.T("导入设置"), "YesNo") != "Yes") {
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
