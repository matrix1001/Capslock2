; Tray menu and tooltip. All actions go through the command map; every label
; comes from Strings, so switching the language only needs a Rebuild().
class TrayUi {
    _commands := ""
    _config := ""
    _managed := ""
    _input := ""
    _reporter := ""
    _managedMenu := ""
    _moreMenu := ""
    _folderMenu := ""
    _levelMenu := ""
    _optionsMenu := ""
    _ready := false
    _managedTopLabel := ""
    _managedLabels := Map()
    _suspendLabel := ""
    _capsHudItem := ""
    _iconPaths := Map()

    __New(commands, config, managed, input, reporter) {
        this._commands := commands
        this._config := config
        this._managed := managed
        this._input := input
        this._reporter := reporter
    }

    Init() {
        this._UpdateIcon()
        this.Rebuild()
    }

    _UpdateIcon() {
        name := this._input.IsSuspended() ? "capslock2-suspend.ico" : "capslock2.ico"
        path := this._IconPath(name)
        if (path != "")
            TraySetIcon(path)
    }

    _IconPath(name) {
        if not A_IsCompiled {
            sourcePath := A_ScriptDir . "\icon\" . name
            return FileExist(sourcePath) ? sourcePath : ""
        }
        if this._iconPaths.Has(name)
            return this._iconPaths[name]
        ; The EXE embeds both icons with FileInstall so it can be moved on its
        ; own. Extract them once per run, with the script-folder icons as a
        ; fallback for builds that ship next to an icon/ directory.
        dir := A_Temp . "\Capslock2"
        try {
            if not DirExist(dir)
                DirCreate(dir)
            path := dir . "\" . name
            if (name = "capslock2.ico")
                FileInstall("icon\capslock2.ico", path, 1)
            else if (name = "capslock2-suspend.ico")
                FileInstall("icon\capslock2-suspend.ico", path, 1)
            else
                return ""
            this._iconPaths[name] := path
            return path
        } catch {
            fallback := A_ScriptDir . "\icon\" . name
            return FileExist(fallback) ? fallback : ""
        }
    }

    Rebuild() {
        this._BuildMenu()
        this.UpdateState()
    }

    UpdateState() {
        if not this._ready
            return
        this._UpdateIcon()
        this._UpdateToolTip()
        this._SyncMenuState()
    }

    _BuildMenu() {
        this._ready := false
        A_TrayMenu.Delete()

        A_TrayMenu.Add(Strings.T("设置..."), (*) => this._Run("settings"))
        A_TrayMenu.Add(Strings.T("Caps 启动器..."), (*) => this._Run("launcher"))
        A_TrayMenu.Add(Strings.T("键位速查..."), (*) => this._Run("keyHelp"))
        A_TrayMenu.Add(Strings.T("截图..."), (*) => this._Run("screenshot"))
        A_TrayMenu.Add(Strings.T("恢复启动器居中"), (*) => this._Run("resetLauncherPosition"))
        this._BuildManagedMenu()
        A_TrayMenu.Add(this._managedTopLabel, this._managedMenu)
        A_TrayMenu.Add()

        this._suspendLabel := this._SuspendText()
        A_TrayMenu.Add(this._suspendLabel, (*) => this._Run("toggleSuspend"))
        A_TrayMenu.Add(Strings.T("重载脚本"), (*) => this._Run("reloadScript"))
        A_TrayMenu.Add(Strings.T("诊断..."), (*) => this._Run("diagnostics"))

        this._BuildMoreMenu()
        A_TrayMenu.Add(Strings.T("更多"), this._moreMenu)
        A_TrayMenu.Add()
        A_TrayMenu.Add(Strings.T("退出 Capslock2"), (*) => this._Run("exit"))

        A_TrayMenu.Default := Strings.T("设置...")
        this._ready := true
    }

    _BuildManagedMenu() {
        this._managedMenu := Menu()
        this._managedLabels := Map()

        this._managedMenu.Add(Strings.T("打开后台托管面板..."), (*) => this._Run("managedPanel"))
        this._managedMenu.Add()
        entries := this._managed.GetEntries()
        if (entries.Length = 0) {
            empty := Strings.T("（未配置）")
            this._managedMenu.Add(empty, (*) => 0)
            this._managedMenu.Disable(empty)
        } else {
            for entry in entries {
                label := this._ManagedLabel(entry)
                name := entry["Name"]
                this._managedMenu.Add(label, this._OnManagedEntry.Bind(this, name))
                this._managedLabels[name] := label
            }
        }
        this._managedMenu.Add()
        this._managedMenu.Add(Strings.T("全部启动"), (*) => this._Run("managedStartAll"))
        this._managedMenu.Add(Strings.T("全部停止"), (*) => this._Run("managedStopAll"))
        this._managedTopLabel := this._ManagedMenuText()
    }

    _BuildMoreMenu() {
        this._moreMenu := Menu()
        this._moreMenu.Add(Strings.T("重载配置"), (*) => this._Run("reload"))
        this._BuildFolderMenu()
        this._moreMenu.Add(Strings.T("打开文件夹"), this._folderMenu)
        this._BuildLevelMenu()
        this._moreMenu.Add(Strings.T("消息级别"), this._levelMenu)
        this._BuildOptionsMenu()
        this._moreMenu.Add(Strings.T("选项"), this._optionsMenu)
        this._moreMenu.Add(Strings.T("关于 Capslock2..."), (*) => this._Run("about"))
    }

    _BuildFolderMenu() {
        this._folderMenu := Menu()
        this._folderMenu.Add(Strings.T("配置文件夹"), (*) => this._Run("configFolder"))
        this._folderMenu.Add(Strings.T("脚本文件夹"), (*) => this._Run("scriptFolder"))
        this._folderMenu.Add(Strings.T("错误日志"), (*) => this._Run("errorLog"))
    }

    _BuildLevelMenu() {
        this._levelMenu := Menu()
        for index, name in Strings.MsgLevelNames()
            this._levelMenu.Add(name, this._OnLevel.Bind(this, index - 1), "Radio")
    }

    _BuildOptionsMenu() {
        this._optionsMenu := Menu()
        this._optionsMenu.Add(Strings.T("全屏时禁用"), (*) => this._Run("toggleFullScreen"))
        this._capsHudItem := Strings.T("显示 Caps 状态提示")
        this._optionsMenu.Add(this._capsHudItem, (*) => this._Run("toggleCapsHud"))
        this._optionsMenu.Add(Strings.T("开机启动"), (*) => this._Run("toggleStartup"))
        this._optionsMenu.Add(Strings.T("以管理员身份运行"), (*) => this._Run("relaunchAdmin"))
        this._optionsMenu.Add()
        this._optionsMenu.Add(Strings.T("代理设置..."), this._OnProxy.Bind(this))
    }

    _ManagedLabel(entry) {
        marker := "?"
        switch entry["State"] {
            case "Running":
                marker := Chr(0x25CF)
            case "Stopped":
                marker := Chr(0x25CB)
            case "StartPending", "StopPending":
                marker := Chr(0x2026)
            case "Error":
                marker := "!"
            case "Disabled":
                marker := Chr(0x2013)
        }
        return marker . " " . entry["Name"]
    }

    _ManagedMenuText() {
        counts := this._managed.Counts()
        if (counts["Error"] = 0)
            return Format(Strings.T("后台托管（{}/{}）"), counts["Running"], counts["Total"])
        return Format(Strings.T("后台托管（{}/{}，{} 个错误）"), counts["Running"], counts["Total"], counts["Error"])
    }

    _SuspendText() {
        return this._input.IsSuspended() ? Strings.T("恢复 Capslock2") : Strings.T("暂停 Capslock2")
    }

    _Run(name, arg := "") {
        if (arg = "")
            this._commands[name].Call()
        else
            this._commands[name].Call(arg)
    }

    _OnManagedEntry(name, *) {
        this._Run("managedToggle", name)
    }

    _OnLevel(level, *) {
        this._commands["setMsgLevel"].Call(level)
    }

    _OnProxy(*) {
        this._ShowProxyGui()
    }

    _UpdateToolTip() {
        state := this._input.IsSuspended() ? Strings.T("已暂停") : Strings.T("运行中")
        content := Format(Strings.T("Capslock2 - {}"), state) . "`n"
        content .= Strings.T("配置：") . TrayUi.ShortPath(this._config.Path()) . "`n"
        layer := Strings.LayerWithCode(this._input.CurrentLayer())
        latch := this._input.IsLatched() ? Strings.T("（锁定）") : ""
        hook := Strings.Hook(this._input.HookStatus())
        content .= Format(Strings.T("修饰层：{}"), layer) . latch
        content .= "  " . Format(Strings.T("钩子：{}"), hook) . "`n"
        counts := this._managed.Counts()
        content .= Format(Strings.T("后台托管：{}/{}"), counts["Running"], counts["Total"])
        if (counts["Error"] > 0)
            content .= Format(Strings.T("  错误：{}"), counts["Error"])
        A_IconTip := content
    }

    _SyncMenuState() {
        if not this._ready
            return

        hudEnabled := true
        try hudEnabled := this._config.Get("Basic", "ShowCapsHud") ? true : false
        if IsObject(this._optionsMenu) and this._capsHudItem != "" {
            try {
                if hudEnabled
                    this._optionsMenu.Check(this._capsHudItem)
                else
                    this._optionsMenu.Uncheck(this._capsHudItem)
            }
        }

        suspendText := this._SuspendText()
        if (suspendText != this._suspendLabel) {
            try {
                A_TrayMenu.Rename(this._suspendLabel, suspendText)
                this._suspendLabel := suspendText
            }
        }

        managedTop := this._ManagedMenuText()
        if (managedTop != this._managedTopLabel) {
            try {
                A_TrayMenu.Rename(this._managedTopLabel, managedTop)
                this._managedTopLabel := managedTop
            }
        }

        for entry in this._managed.GetEntries() {
            entryName := entry["Name"]
            oldLabel := this._managedLabels.Get(entryName, "")
            newLabel := this._ManagedLabel(entry)
            if (oldLabel != "" and oldLabel != newLabel) {
                try {
                    this._managedMenu.Rename(oldLabel, newLabel)
                    this._managedLabels[entryName] := newLabel
                }
            }
        }

        counts := this._managed.Counts()
        if (counts["Startable"] > 0)
            this._managedMenu.Enable(Strings.T("全部启动"))
        else
            this._managedMenu.Disable(Strings.T("全部启动"))
        if (counts["Stoppable"] > 0)
            this._managedMenu.Enable(Strings.T("全部停止"))
        else
            this._managedMenu.Disable(Strings.T("全部停止"))

        levelNames := Strings.MsgLevelNames()
        for _, name in levelNames
            this._levelMenu.Uncheck(name)
        level := Integer(this._config.Get("Notify", "MsgLevel"))
        this._levelMenu.Check(levelNames[Min(Max(level + 1, 1), levelNames.Length)])

        this._optionsMenu.Uncheck(Strings.T("全屏时禁用"))
        if (this._config.Get("Basic", "DisableOnFullScreen") = 1)
            this._optionsMenu.Check(Strings.T("全屏时禁用"))

        this._optionsMenu.Uncheck(Strings.T("开机启动"))
        if (this._config.Get("Basic", "StartUp") = 1)
            this._optionsMenu.Check(Strings.T("开机启动"))

        this._optionsMenu.Uncheck(Strings.T("以管理员身份运行"))
        if A_IsAdmin {
            this._optionsMenu.Check(Strings.T("以管理员身份运行"))
            this._optionsMenu.Disable(Strings.T("以管理员身份运行"))
        } else {
            this._optionsMenu.Enable(Strings.T("以管理员身份运行"))
        }

        this._optionsMenu.Uncheck(Strings.T("代理设置..."))
        if ProxyRegistry.Enabled()
            this._optionsMenu.Check(Strings.T("代理设置..."))
    }

    static ShortPath(path, maxLen := 72) {
        if (path = "" or StrLen(path) <= maxLen)
            return path
        headLen := maxLen // 2 - 2
        tailLen := maxLen - headLen - 3
        return SubStr(path, 1, headLen) . "..." . SubStr(path, -tailLen)
    }

    _ShowProxyGui() {
        dialog := Gui(, Strings.T("编辑系统代理"))
        dialog.BackColor := "c" . UiTheme.Bg
        dialog.SetFont("s10 c" . UiTheme.TextPrimary, "Segoe UI")
        dialog.Add("Text", "x12 y14 w60", Strings.T("ip:端口"))
        dialog.Add("Edit", "vServer x78 y10 w230", ProxyRegistry.Server())
        ; Themed checkboxes draw black captions on Windows 11 23H2, so keep the
        ; caption in a separate Text control outside the narrow dark box.
        if ProxyRegistry.Enabled()
            enableBox := dialog.Add("Checkbox", "vEnable x12 y44 w32 Checked3", "")
        else
            enableBox := dialog.Add("Checkbox", "vEnable x12 y44 w32", "")
        UiDark.ThemeCheckBox(enableBox)
        enableLabel := dialog.Add("Text", "x52 y44 w220", Strings.T("启用系统代理"))
        enableLabel.OnEvent("Click", (*) => enableBox.Value := enableBox.Value ? 0 : 1)
        dialog.Add("Button", "x120 y86 w80 Default", Strings.T("确定")).OnEvent("Click", (*) => this._SubmitProxy(dialog))
        dialog.Add("Button", "x210 y86 w80", Strings.T("取消")).OnEvent("Click", (*) => dialog.Destroy())
        UiDark.Apply(dialog)
        dialog.Show("w330 h130")
        UiDark.AfterShow(dialog)
    }

    _SubmitProxy(dialog) {
        values := dialog.Submit()
        ProxyRegistry.Set(values.Enable, values.Server)
        dialog.Destroy()
        this.UpdateState()
    }
}
