; Composition root: builds the object graph and owns lifecycle.
class App {
    config := ""
    reporter := ""
    tasks := ""
    window := ""
    paste := ""
    clipboard := ""
    process := ""
    http := ""
    managed := ""
    translate := ""
    ai := ""
    ocr := ""
    aiApply := ""
    updateChecker := ""
    python := ""
    registry := ""
    keymap := ""
    hook := ""
    caps := ""
    capsHud := ""
    input := ""
    hotkeys := ""
    popup := ""
    aiPopup := ""
    promptDialog := ""
    actionMenu := ""
    launcher := ""
    fileIndex := ""
    clipboardHistory := ""
    tray := ""
    watcher := ""
    uiState := ""
    autostart := ""
    commands := ""
    panel := ""
    _skipAutostart := false
    _restarted := false
    _safeMode := false
    _userAdaptersLoaded := false
    _firstRun := false
    _startedAt := 0
    _lastReload := 0
    _configWarningCount := 0
    _lastExternalHwnd := 0
    _appCachePath := ""
    _test := ""
    _adapters := ""

    ; The optional third argument is a test-only seam: an object with
    ; Reporter, Hotkeys and DataDir keeps App tests off the real notification,
    ; hotkey and clipboard-history sides of the machine. Normal launches pass
    ; nothing and take the production path unchanged.
    __New(skipAutostart := false, safeMode := false, testOptions := "") {
        this._skipAutostart := skipAutostart
        this._safeMode := safeMode
        if safeMode
            this._skipAutostart := true
        if IsObject(testOptions) {
            this._test := testOptions
            if (testOptions.HasProp("Reporter") and IsObject(testOptions.Reporter))
                this.reporter := testOptions.Reporter
            if (testOptions.HasProp("Hotkeys") and IsObject(testOptions.Hotkeys))
                this.hotkeys := testOptions.Hotkeys
        }
    }

    _Hermetic() => IsObject(this._test)

    Start(configOverride := "") {
        this._startedAt := A_TickCount
        if not IsObject(this.reporter)
            this.reporter := Notifier()
        ; In hermetic mode the test harness keeps its fail-fast OnError.
        if not this._Hermetic()
            OnError(this._OnError.Bind(this))
        OnExit(this._OnExit.Bind(this))
        loop A_Args.Length {
            if (A_Args[A_Index] = "--no-autostart")
                this._skipAutostart := true
            else if (A_Args[A_Index] = "--restarted")
                this._restarted := true
            else if (A_Args[A_Index] = "--safe-mode")
                this._safeMode := true
        }
        if this._safeMode
            this._skipAutostart := true
        localAppData := EnvGet("LOCALAPPDATA")
        if (localAppData = "")
            localAppData := A_AppData
        if (configOverride != "")
            paths := {Path: configOverride, Explicit: true}
        else
            paths := ConfigPaths.Resolve(A_Args, A_InitialWorkingDir, localAppData)
        this._firstRun := not FileExist(paths.Path)
        this.config := ConfigStore(paths, this.reporter)
        loaded := this.config.Load()
        this.reporter.Configure(this.config)
        UiTheme.Apply(this.config.Get("Basic", "Theme"))
        Strings.Init(this.config.Get("Basic", "Language"))
        UiDark.Init()

        this.tasks := TaskHost((msg) => this.reporter.Error(msg, "task"))
        this.reporter.SetTasks(this.tasks)
        stateDir := this._Hermetic() ? this._test.DataDir : localAppData . "\Capslock2"
        this.uiState := UiState(stateDir . "\ui-state.txt")
        this._appCachePath := stateDir . "\launcher-apps.json"

        if (not this._safeMode and this.config.Get("Basic", "Admin") = 1 and not A_IsAdmin) {
            if (this._restarted) {
                this.reporter.Warn(Strings.T("已请求管理员模式，但提权未获批准；继续以普通权限运行"), "admin")
            } else if (this._RelaunchAdmin()) {
                return
            } else {
                this.reporter.Warn(Strings.T("管理员模式不可用；继续以普通权限运行"), "admin")
            }
        }

        this.window := WindowService()
        this.paste := ProtectedPasteService(this.window)
        this.clipboard := ClipboardService()
        this.process := ProcessService()
        this.http := HttpClient()
        this.managed := ManagedService(this.config, this.process, this.reporter, this.tasks)
        this.translate := TranslateService(this.config, this.http)
        this.ai := AiService(this.config, this.http, this._TouchConfigWatcher.Bind(this))
        this.ocr := OcrService(this.config, this.http, this.tasks, this.reporter)
        this.aiApply := AiApplyService(this.window)
        this.updateChecker := UpdateChecker(this.http, this.tasks)
        this.python := PythonService(this.config, this.process)
        this.fileIndex := LauncherFileIndex(this.config, this.tasks, this.reporter)
        if this._Hermetic()
            this.clipboardHistory := ClipboardHistory(this.config, this.reporter, this._test.DataDir . "\clipboard-history.json", false)
        else
            this.clipboardHistory := ClipboardHistory(this.config, this.reporter)

        this.registry := AdapterRegistry()
        this._adapters := RegisterBuiltinAdapters(this.registry, this)
        if this._safeMode
            this.reporter.Info(Strings.T("安全模式：未加载用户适配器"))
        else {
            try {
                RegisterUserAdapters(this.registry, this)
                this._userAdaptersLoaded := true
            } catch as e {
                this.reporter.Error(Strings.T("user.ahk 加载失败：") . e.Message, "adapters")
            }
        }
        this.keymap := KeymapService(this.registry, this.config, this.reporter)
        this.hook := HookHost(
            (info) => this.input.OnKeyDown(info),
            (info) => this.input.OnKeyUp(info)
        )
        this.caps := CapsController(this.hook, this.keymap, this.window, this.tasks, this.reporter,
            this.config, "", () => this._OnCapsStateChanged(),
            (keyName) => this._OnCapsUnbound(keyName))
        this.input := InputService(this.caps)
        this.caps.StartSafety()
        if not IsObject(this.hotkeys)
            this.hotkeys := HotkeyBinder(this.input, this.reporter, () => this.ResumeIfSuspended(), () => this.Exit())
        this.popup := ResultPopup(this.tasks, this.hotkeys)
        this.aiPopup := AiChatPopup(this.tasks, this.hotkeys)
        this.promptDialog := PromptDialog(this.tasks, this.ai, this.reporter)

        this.commands := this._Commands()
        this.tray := TrayUi(this.commands, this.config, this.managed, this.input, this.reporter)
        this.managed.AddListener(() => this.tray.UpdateState())
        this.tray.Init()
        this.capsHud := CapsHudUi(this.tasks, this.config, this.keymap, this.window, this.input, this.reporter)
        this.capsHud.Configure()
        if this._safeMode {
            this.reporter.Info(Strings.T("安全模式：输入钩子和热键已禁用"))
        } else {
            this.hotkeys.BindAll()
        }
        this.hotkeys.BindPanic(this.config.Get("Basic", "PanicHotkey"))

        this.watcher := ConfigWatcher(
            this.config,
            this.tasks,
            () => this._OnSettingsChanged(),
            () => this._OnScriptChanged(),
            RuntimeLaunch.WatchDirs(A_IsCompiled, A_ScriptDir),
            RuntimeLaunch.WatchRoot(A_IsCompiled, A_ScriptFullPath)
        )
        this.watcher.Start()
        this.tasks.Every("managed.refresh", 3000, () => this.managed.Refresh())
        if not this._Hermetic()
            this.tasks.After("launcher.prewarm", 2500, () => this._PrewarmLauncher())

        autostartExe := A_IsCompiled ? A_ScriptFullPath : A_AhkPath
        autostartScript := A_IsCompiled ? "" : A_ScriptFullPath
        this.autostart := AutostartService(A_Startup, autostartExe, autostartScript)
        if this._firstRun {
            if not this._safeMode and not this._Hermetic() {
                this._ShowFirstRunGuide()
                if not this._skipAutostart
                    this._AskFirstRun()
                this._RememberSeenVersion()
            }
        } else if not this._safeMode and not this._Hermetic() {
            this._MaybeShowUpgradeNotice()
        }
        this._EnsureAutostart()

        this.reporter.Info(Strings.T("Capslock2 已启动。配置：") . this.config.Path())
        this._ReportConfigWarnings(loaded.Warnings)
        if not loaded.Ok
            this.reporter.Warn(Strings.T("无法读取配置；使用默认值（保存已禁用）"), "config")
        this._ReportKeymapWarnings()
        this._lastReload := A_Now
    }

    _Commands() {
        return Map(
            "launcher", () => this.ShowLauncher(),
            "resetLauncherPosition", () => this.ResetLauncherPosition(),
            "clearClipboardHistory", () => this.ClearClipboardHistory(),
            "rebuildFileIndex", () => this.RebuildFileIndex(),
            "toggleClipboardHistoryPause", () => this.ToggleClipboardHistoryPause(),
            "settings", () => this.ShowSettings(),
            "keyHelp", () => this.ShowKeyHelp(),
            "diagnostics", () => this.ShowDiagnostics(),
            "screenshot", () => this.RequestScreenshot(),
            "managedPanel", () => this.ShowManagedPanel(),
            "managedStartAll", () => this.managed.StartAll(),
            "managedStopAll", () => this.managed.StopAll(),
            "managedStart", (name) => this.ManagedAction("start", name),
            "managedStop", (name) => this.ManagedAction("stop", name),
            "managedToggle", (name) => this.ManagedAction("toggle", name),
            "managedOpenUI", (name) => this.ManagedAction("openUI", name),
            "configFolder", () => this.OpenConfigFolder(),
            "scriptFolder", () => this.OpenScriptFolder(),
            "errorLog", () => this.reporter.OpenLog(),
            "toggleFullScreen", () => this.ToggleFullScreen(),
            "toggleCapsHud", () => this.ToggleCapsHud(),
            "toggleStartup", () => this.ToggleStartup(),
            "setMsgLevel", (level) => this.SetMsgLevel(level),
            "about", () => this.ShowAbout(),
            "reload", () => this.ReloadConfig(),
            "reloadScript", () => this.ReloadScript(),
            "relaunchAdmin", () => this._RelaunchAdmin(),
            "exit", () => this.Exit(),
            "toggleSuspend", () => this.ToggleSuspend()
        )
    }

    ShowLauncher(hidden := false) {
        this._HideCapsHud()
        if not IsObject(this.launcher)
            this.launcher := LauncherUi(this.tasks, this.config, this.reporter, this.registry,
                this.keymap, this.window, this.managed, this.ai, this.commands, this.input,
                this.hotkeys, this._TouchConfigWatcher.Bind(this), this.fileIndex, this.clipboardHistory,
                this.aiPopup, this._appCachePath, this.paste)
        this.launcher.Show(hidden)
    }

    ResetLauncherPosition() {
        if IsObject(this.launcher) {
            this.launcher.ResetSavedPosition()
            return
        }
        this.config.Set("Palette", "Position", "")
        saved := this.config.Save()
        if not saved.Ok
            this.reporter.Warn(Format(Strings.T("保存启动器状态失败：{}"), saved.Failure.Message), "launcher")
    }

    ClearClipboardHistory() {
        if IsObject(this.clipboardHistory)
            this.clipboardHistory.Clear()
        this.reporter.Info(Strings.T("已清空剪贴板历史（收藏保留）"))
    }

    RebuildFileIndex() {
        if not this.config.Get("FileSearch", "Enabled") {
            this.reporter.Warn(Strings.T("文件搜索当前已关闭"), "launcher")
            return
        }
        this.fileIndex.Refresh()
        this.reporter.Info(Strings.T("已开始重建文件索引"))
    }

    ToggleClipboardHistoryPause() {
        if not IsObject(this.clipboardHistory)
            return
        if not this.config.Get("ClipboardHistory", "Enabled") {
            this.reporter.Warn(Strings.T("剪贴板历史当前已关闭"), "clipboard")
            return
        }
        paused := this.clipboardHistory.TogglePause()
        if paused
            this.reporter.Info(Strings.T("已暂停剪贴板记录（重启后恢复）"))
        else
            this.reporter.Info(Strings.T("已恢复剪贴板记录"))
    }

    _PrewarmLauncher() {
        launcherOpen := IsObject(this.launcher) and this.launcher.IsOpen()
        if LauncherUi.AppsNeedRefresh() and not launcherOpen {
            try LauncherUi.RefreshAppsAsync(this.tasks, this._appCachePath, this._OnPrewarmAppsDone.Bind(this))
            catch as e
                this.reporter.Error(Strings.T("启动器预加载失败：") . e.Message, "launcher")
        }
        try this.fileIndex.Warm()
        catch as e
            this.reporter.Error(Strings.T("启动器预加载失败：") . e.Message, "launcher")
    }

    _OnPrewarmAppsDone(ok, errorMessage) {
        if not ok
            this.reporter.Error(Strings.T("启动器预加载失败：") . errorMessage, "launcher")
    }

    ReloadConfig() {
        loaded := this.config.Load()
        this.reporter.Configure(this.config)
        this.translate.Configure(this.config)
        this.ai.Configure(this.config)
        this.managed.Reload()
        this.keymap.Reload()
        this.caps.ResetUnboundNotices()
        UiTheme.Apply(this.config.Get("Basic", "Theme"))
        Strings.Init(this.config.Get("Basic", "Language"))
        if IsObject(this.capsHud)
            this.capsHud.Configure()
        this.tray.Rebuild()
        ; Panic is registered even in safe mode, so a reload must be able to
        ; move or disable it without a full script reload.
        this.hotkeys.BindPanic(this.config.Get("Basic", "PanicHotkey"))
        this.watcher.Touch()
        this._EnsureAutostart()
        this._ReportConfigWarnings(loaded.Warnings)
        if not loaded.Ok
            this.reporter.Warn(Strings.T("无法读取配置；使用默认值（保存已禁用）"), "config")
        else
            this.reporter.Info(Strings.T("配置已重载"))
        this._ReportKeymapWarnings()
        if (this.config.Get("Basic", "Admin") = 1 and not A_IsAdmin)
            this.reporter.Warn(Strings.T("管理员模式需要重启后生效"), "config")
        if IsObject(this.fileIndex)
            try this.fileIndex.Warm()
        catch as e
            this.reporter.Error(Strings.T("启动器预加载失败：") . e.Message, "launcher")
        this._lastReload := A_Now
    }

    ToggleSuspend() {
        if this.input.IsSuspended() {
            this.input.Resume()
            this.reporter.Info(Strings.T("Capslock2 已恢复"))
        } else {
            this.input.Suspend()
            this.reporter.Info(Strings.T("Capslock2 已暂停"))
        }
        this.tray.UpdateState()
    }

    ResumeIfSuspended() {
        if not this.input.IsSuspended()
            return
        this.input.Resume()
        this.reporter.Info(Strings.T("Capslock2 已恢复"))
        this.tray.UpdateState()
    }

    ; Full script reload: needed after editing lib/*.ahk. ReloadConfig only
    ; re-reads Settings.ini and does not replace the running code. Do not use
    ; the built-in Reload(): it does not preserve this app's --config argument.
    ReloadScript() {
        reloadArgs := this._RestartArgs()
        if this._safeMode
            reloadArgs .= ' --safe-mode'
        command := RuntimeLaunch.Command(A_IsCompiled, A_AhkPath, A_ScriptFullPath, reloadArgs)
        try Run(command)
        catch as e {
            this.reporter.Error(Strings.T("重载失败：") . e.Message, "reload")
            return
        }
        this.tasks.CancelAll()
        this.hotkeys.UnbindAll()
        ExitApp()
    }

    ; Parameters that must survive a restart of this same script. --safe-mode
    ; is added by the caller; it already implies --no-autostart, so that flag is
    ; only carried when the user asked for it without safe mode. --config is
    ; only carried when the user pinned a path, so a default-path launch cannot
    ; become "pinned" by relaunching as administrator.
    _RestartArgs() {
        args := ""
        if this.config.Explicit()
            args .= ' --config "' . this.config.Path() . '"'
        if this._skipAutostart and not this._safeMode
            args .= " --no-autostart"
        return args
    }

    Exit() {
        this.tasks.CancelAll()
        this.hotkeys.UnbindAll()
        ExitApp()
    }

    ShowSettings() {
        this._CaptureExternalContext()
        this._HideCapsHud()
        SettingsGui.Open(SettingsModel(this.config, this.registry, this.window), this.commands, this.reporter,
            this.input, this.tasks, this.hotkeys, this.ai, this.fileIndex, this.clipboardHistory)
    }

    ShowKeyHelp() {
        this._HideCapsHud()
        try this.input.ReleaseForInput()
        contextHwnd := this._KeyHelpContextHwnd()
        KeyHelpUi.Show(this.keymap, this.window, this.reporter, false, contextHwnd,
            (section, key) => this.ShowSettingsForKey(section, key))
    }

    ShowSettingsForKey(section, key := "") {
        this.ShowSettings()
        if IsObject(SettingsGui._current)
            try SettingsGui._current.FocusKeymap(section, key)
    }

    _CaptureExternalContext() {
        try {
            hwnd := this.window.ActiveHwnd()
            if (not hwnd or not WinExist("ahk_id " . hwnd))
                return
            exe := this.window.ExeOf(hwnd)
            if (exe = "" or this.window.IsOwnExe(exe))
                return
            this._lastExternalHwnd := hwnd
        } catch {
        }
    }

    _KeyHelpContextHwnd() {
        active := 0
        try active := this.window.ActiveHwnd()
        if (active and WinExist("ahk_id " . active)) {
            try {
                exe := this.window.ExeOf(active)
                if (exe != "" and not this.window.IsOwnExe(exe)) {
                    this._lastExternalHwnd := active
                    return active
                }
            } catch {
            }
        }
        if (this._lastExternalHwnd and WinExist("ahk_id " . this._lastExternalHwnd))
            return this._lastExternalHwnd
        return 0
    }

    ShowDiagnostics() {
        this._HideCapsHud()
        DiagnosticsUi.Show(() => this.Snapshot(), this.reporter, () => this.reporter.OpenLog(), () => this.OpenConfigFolder())
    }

    RequestScreenshot() {
        this._HideCapsHud()
        if IsObject(ScreenshotOverlay._current) {
            ScreenshotOverlay._current.Cancel()
            return
        }
        ; A tray click still has its popup menu on screen when the callback runs.
        ; Let the menu close and the previous frame settle before freezing it.
        this.tasks.After("screenshot.open", 120, () => this.ShowScreenshot())
    }

    ShowScreenshot() {
        this._HideCapsHud()
        if IsObject(ScreenshotOverlay._current) {
            ScreenshotOverlay._current.Cancel()
            return
        }
        ScreenshotOverlay.Start(this.hotkeys, this.reporter, this.ocr,
            this.StartScreenshotAi.Bind(this))
    }

    StartScreenshotAi(context, onClosed := "") {
        if not IsObject(this._adapters)
            return false
        return this._adapters.StartScreenshotAi(context, onClosed)
    }

    ShowManagedPanel() {
        this._HideCapsHud()
        if not IsObject(this.panel)
            this.panel := ManagedPanelUi(this.managed, this.tasks, this.reporter, this.commands)
        this.panel.Show()
    }

    ; The AI menu is created lazily: it needs the hotkey binder and TaskHost,
    ; which exist after Start() has built the input graph.
    ShowAiMenu(onChoose) {
        if not IsObject(this.actionMenu)
            this.actionMenu := ActionMenu(this.hotkeys, this.tasks)
        this.actionMenu.Show(this.ai.Actions(), onChoose)
    }

    ; A pre-send check for context that is about to leave the machine. The
    ; caller owns the wording; this method only provides the modal surface.
    ConfirmAiContext(message, title, ownerHwnd := 0) {
        return UiDialog.Confirm(message, title, ownerHwnd, false)
    }

    ManagedAction(action, name) {
        switch action {
            case "start":
                outcome := this.managed.Start(name)
            case "stop":
                outcome := this.managed.Stop(name)
            case "openUI":
                outcome := this.managed.OpenUI(name)
            default:
                outcome := this.managed.Toggle(name)
        }
        if not outcome.Ok
            this.ReportFailure(outcome.Failure, "managed")
        return outcome
    }

    OpenConfigFolder() {
        SplitPath(this.config.Path(), , &dir)
        if (dir != "")
            Run(dir)
    }

    OpenScriptFolder() {
        Run(A_ScriptDir)
    }

    ToggleFullScreen() {
        current := this.config.Get("Basic", "DisableOnFullScreen")
        this.config.Set("Basic", "DisableOnFullScreen", current = 0 ? 1 : 0)
        saved := this.config.Save()
        if not saved.Ok {
            this.config.Reload()
            this.reporter.Warn(Strings.T("保存设置失败：") . saved.Failure.Message, "settings")
            return
        }
        this.ReloadConfig()
    }

    ToggleCapsHud() {
        current := this.config.Get("Basic", "ShowCapsHud")
        this.config.Set("Basic", "ShowCapsHud", current = 0 ? 1 : 0)
        saved := this.config.Save()
        if not saved.Ok {
            this.config.Reload()
            this.reporter.Warn(Strings.T("保存设置失败：") . saved.Failure.Message, "settings")
            return
        }
        this.ReloadConfig()
    }

    _OnCapsStateChanged() {
        if not IsObject(this.tasks)
            return
        this.tasks.After("caps.uiRefresh", 1, () => this._RefreshCapsUi())
    }

    _OnCapsUnbound(keyName) {
        if not IsObject(this.tasks)
            return
        this.tasks.After("caps.unboundUi", 1, () => this._ShowCapsUnbound(keyName))
    }

    _ShowCapsUnbound(keyName) {
        if IsObject(this.capsHud)
            try this.capsHud.ShowUnbound(keyName)
    }

    _RefreshCapsUi() {
        this._CaptureExternalContext()
        if IsObject(this.tray)
            try this.tray.UpdateState()
        if IsObject(this.capsHud) {
            try {
                if this._CapsHudSuppressed()
                    this.capsHud.Hide()
                else
                    this.capsHud.Sync()
            }
        }
    }

    _CapsHudSuppressed() {
        return IsObject(ScreenshotOverlay._current) or IsObject(SettingsGui._current)
            or IsObject(KeyHelpUi._current) or IsObject(DiagnosticsUi._current)
    }

    _HideCapsHud() {
        if IsObject(this.capsHud)
            try this.capsHud.Hide()
    }

    ToggleStartup() {
        current := this.config.Get("Basic", "StartUp")
        this.config.Set("Basic", "StartUp", current = 0 ? 1 : 0)
        saved := this.config.Save()
        if not saved.Ok {
            this.config.Reload()
            this.reporter.Warn(Strings.T("保存设置失败：") . saved.Failure.Message, "settings")
            return
        }
        this._EnsureAutostart()
        this.tray.UpdateState()
        this.reporter.Info(current = 0 ? Strings.T("开机启动已启用") : Strings.T("开机启动已禁用"))
    }

    SetMsgLevel(level) {
        this.config.Set("Notify", "MsgLevel", level)
        saved := this.config.Save()
        if not saved.Ok {
            this.config.Reload()
            this.reporter.Warn(Strings.T("保存设置失败：") . saved.Failure.Message, "settings")
            return
        }
        this.reporter.Configure(this.config)
        this.tray.UpdateState()
    }

    ShowAbout() {
        this._HideCapsHud()
        AboutUi.Show(Map(
            "Version", AppVersion.Value,
            "AhkVersion", A_AhkVersion,
            "Script", A_ScriptFullPath,
            "Config", this.config.Path(),
            "Repo", "https://github.com/matrix1001/capslock2"
        ), this._CheckForUpdates.Bind(this))
    }

    _CheckForUpdates(onDone) {
        this.updateChecker.Check(AppVersion.Value, this.config.Get("Basic", "Proxy"), onDone)
    }

    ReportFailure(failure, context) {
        switch failure.Code {
            case "no_selection", "cancelled":
                this.reporter.Info(failure.Message)
            case "not_configured", "not_found", "access_denied", "timeout", "disabled", "network", "http_status", "api_limit", "empty", "bad_config", "too_long", "auth", "provider":
                this.reporter.Warn(failure.Message, context)
            default:
                this.reporter.Error(failure.Message, context)
        }
    }

    Snapshot() {
        return Map(
            "AppVersion", AppVersion.Value,
            "AhkVersion", A_AhkVersion,
            "Bits", A_PtrSize * 8,
            "Uptime", Round((A_TickCount - this._startedAt) / 1000),
            "LastReload", this._lastReload = 0 ? "-" : FormatTime(this._lastReload, "HH:mm:ss"),
            "SafeMode", this._safeMode,
            "Script", A_ScriptFullPath,
            "WorkingDir", A_WorkingDir,
            "Config", this.config.Path(),
            "Pinned", this.config.Explicit(),
            "ConfigReadOnly", this.config.RefuseWrite(),
            "ConfigReadFailed", this.config.ReadFailed(),
            "ConfigWarnings", this._configWarningCount,
            "UserAdapters", this._safeMode ? "skipped (safe mode)" : (this._userAdaptersLoaded ? "loaded" : "failed"),
            "MsgLevel", this.config.Get("Notify", "MsgLevel"),
            "Proxy", this._Probe(() => ProxyRegistry.Server() . (ProxyRegistry.Enabled() ? Strings.T("（已启用）") : ""), Strings.T("代理")),
            "Suspended", this.input.IsSuspended(),
            "Latched", this.input.IsLatched(),
            "Capturing", this.input.IsCapturing,
            "Hook", this.input.HookStatus(),
            "HookRestarts", this.input.HookRestarts(),
            "Admin", A_IsAdmin,
            "Layer", this.input.CurrentLayer(),
            "CapsLock", (GetKeyState("CapsLock", "T") = 1 ? Strings.T("已开启") : Strings.T("已关闭")) . (GetKeyState("CapsLock", "P") ? Strings.T("（物理按下）") : Strings.T("（物理松开）")),
            "Foreground", this._Probe(() => this.window.ActiveExe() . (this.window.ActiveElevated() ? Strings.T("（已提权）") : ""), Strings.T("前台")),
            "Autostart", this._Probe(() => this._AutostartState(), Strings.T("开机启动")),
            "KeymapDisabled", this.keymap.Warnings().Length,
            "KeymapAdvisories", this.keymap.Advisories().Length,
            "Managed", this.managed.Snapshot(),
            "Warnings", this.reporter.RecentWarnings(),
            "Errors", this.reporter.RecentErrors(),
            "LogPath", this.reporter.LogPath(),
            "LastAiFailure", IsObject(this._adapters) ? this._adapters.LastAiFailure() : ""
        )
    }

    ; One failing probe (missing export, locked registry key, COM hiccup) must
    ; degrade that row, not blank the whole Diagnostics window.
    _Probe(fn, label) {
        try
            return fn.Call()
        catch Error as e
            return Format(Strings.T("{}不可用（{}）"), label, e.Message)
    }

    _AutostartState() {
        if not IsObject(this.autostart)
            return "not initialized"
        link := this.autostart.LinkPath()
        if not FileExist(link)
            return "not installed"
        return this.autostart.Matches(link, this.config.Path()) ? "installed (this config)" : "installed (different config)"
    }

    _ShowFirstRunGuide() {
        UiDialog.Message(this._FirstRunGuideText(), Strings.T("Capslock2 - 快速上手"), 0, Strings.T("开始使用"))
    }

    _FirstRunGuideText() {
        guide := Strings.T("按住 Caps，再按 h/j/k/l 移动光标；松开 Caps 后恢复正常输入。") . "`n`n"
        guide .= Strings.T("Caps 层怎么用：按住 Caps 进入基础层 (BASE)；按住 Caps 时再按 Alt 或 Win，分别进入 Alt 层或 Win 层。双击 Caps 锁定，Esc 或再按 Caps 解锁。当前层没有绑定的键不会传给应用。") . "`n`n"
        guide .= Strings.T("Caps + Space：打开启动器，搜索应用、文件和命令。") . "`n`n"
        guide .= Strings.T("Caps + t：翻译选中的文本。") . "`n`n"
        guide .= Strings.T("Caps + x：开始截图。") . "`n`n"
        guide .= Strings.T("按住 Caps 约 0.3 秒会显示当前层全部键位；按 Caps+/ 打开当前应用的键位速查。") . "`n`n"
        guide .= Strings.T("AI 是可选功能：选中文本后按 Caps + S；需要先在 设置 → AI 配置。不配置也不影响其他功能。") . "`n`n"
        guide .= Strings.T("全部快捷键都可以在 设置 → 键位 中修改。")
        return guide
    }

    _RememberSeenVersion() {
        outcome := this.uiState.SetLastSeenVersion(AppVersion.Value)
        if not outcome.Ok
            this.reporter.Warn(Strings.T("无法保存升级状态：") . outcome.Failure.Message, "upgrade")
    }

    _MaybeShowUpgradeNotice() {
        seen := Trim(this.uiState.GetLastSeenVersion())
        if (seen = AppVersion.Value)
            return
        notes := this._UpgradeHighlightsText()
        recommendation := ""
        if not this.config.RefuseWrite()
            recommendation := UpgradeAdvice.KeymapRecommendation(this.config)
        if IsObject(recommendation) {
            if recommendation.SpaceConflict
                notes .= "`n`n" . Format(Strings.T("检测到旧默认的 space=WindowToggleOnTop，但 alt_space 已绑定为 {}；为避免覆盖，没有自动修改键位。"),
                    recommendation.AltValue)
            if recommendation.KeyHelpConflict
                notes .= "`n`n" . Format(Strings.T("检测到推荐键位 slash=KeyHelp 已被占用为 {}；为避免覆盖，没有自动添加该快捷键。"),
                    recommendation.KeyHelpValue)
        }
        try {
            if not UiDialog.Message(notes, Format(Strings.T("Capslock2 已更新到 {}"), AppVersion.Value), 0, Strings.T("知道了"))
                return
            if IsObject(recommendation) and recommendation.Available {
                prompt := Strings.T("检测到一套适合新版的推荐键位：") . "`n`n"
                for change in recommendation.Changes {
                    oldValue := change.Old = "" ? Strings.T("未绑定") : change.Old
                    prompt .= "  " . change.Key . "：" . oldValue . " → " . change.New . "`n"
                }
                prompt .= "`n" . Strings.T("只替换仍是旧默认值的条目，或添加尚未占用的新默认快捷键；其他键不会改动。现在采纳吗？")
                if UiDialog.Confirm(prompt, Strings.T("推荐键位"), 0, false) {
                    applied := UpgradeAdvice.ApplyKeymap(this.config)
                    if applied.Ok
                        this.ReloadConfig()
                    else
                        this.reporter.Warn(Strings.T("推荐键位保存失败：") . applied.Failure.Message, "upgrade")
                }
            }
        } finally {
            this._RememberSeenVersion()
        }
    }

    _UpgradeHighlightsText() {
        notes := Strings.T("这次更新的重点：") . "`n`n"
        notes .= "• " . Strings.T("AI 回答可以直接粘贴回原窗口：结果窗里按 Ctrl+Shift+Enter，或点击“粘贴到原窗口”。") . "`n"
        notes .= "• " . Strings.T("置顶可以移到 Caps+Alt+Space，让 Caps+Space 打开启动器；推荐只会替换仍是旧默认值的键位。") . "`n"
        notes .= "• " . Strings.T("按住 Caps 约 0.3 秒会显示状态条；键位速查可从托盘打开，新配置默认用 Caps+/（旧配置可在推荐键位中加入）。截图工具条的 OCR (O) / AI (A) 和 OCR 结果卡快捷键会直接显示在界面上。") . "`n"
        notes .= "• " . Strings.T("新配置默认用 Caps+x 开始截图；旧配置不会被自动改写，可在 设置 → 键位 添加 x=Screenshot。") . "`n"
        notes .= "• " . Strings.T("首次使用提示重新整理，更清楚地介绍启动器和可选的 AI。") . "`n`n"
        notes .= Strings.T("你的其他自定义配置不会因这次更新被修改。")
        return notes
    }

    _AskFirstRun(answer := "") {
        prompt := ""
        conflicts := this._DetectConflicts()
        if (conflicts.Length > 0)
            prompt .= Strings.T("检测到可能的冲突：") . this._JoinConflicts(conflicts) . "`n`n"
        prompt .= Strings.T("要随 Windows 启动 Capslock2 吗？")
        if (answer = "")
            answer := UiDialog.Confirm(prompt, Strings.T("Capslock2 - 首次运行")) ? "Yes" : "No"
        if (answer = "No") {
            this.config.Set("Basic", "StartUp", 0)
            saved := this.config.Save()
            if not saved.Ok
                this.reporter.Warn(Strings.T("无法关闭开机启动：") . saved.Failure.Message, "startup")
        }
    }

    _DetectConflicts() {
        conflicts := []
        if ProcessExist("PowerToys.exe") or ProcessExist("PowerToys.KeyboardManagerEngine.exe")
            conflicts.Push("PowerToys Keyboard Manager")
        if ProcessExist("CapsLockX.exe")
            conflicts.Push("CapsLockX")
        try {
            RegRead("HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Keyboard Layout", "Scancode Map")
            conflicts.Push(Strings.T("Scancode Map 重映射"))
        } catch {
        }
        return conflicts
    }

    _JoinConflicts(conflicts) {
        out := ""
        for item in conflicts
            out .= (out = "" ? "" : ", ") . item
        return out
    }

    _EnsureAutostart() {
        if this._skipAutostart
            return
        enabled := this.config.Get("Basic", "StartUp") = 1
        linkPath := this.autostart.LinkPath()
        linkExists := FileExist(linkPath) != ""
        sameConfig := linkExists and this.autostart.TargetsConfig(linkPath, this.config.Path())
        if (enabled and not this.config.Explicit()
            and linkExists
            and not this.autostart.Matches(linkPath, this.config.Path())
            and not sameConfig) {
            this.reporter.Warn(Strings.T("启动快捷方式指向另一份配置；要用 --config 启动一次才能改指向"), "startup")
            return
        }
        outcome := this.autostart.Ensure(this.config.Path(), enabled, this.config.Explicit() or sameConfig)
        if not outcome.Ok
            this.reporter.Warn(Strings.T("更新开机启动失败：") . outcome.Failure.Message, "startup")
    }

    _OnSettingsChanged() {
        this.tasks.After("reload", 300, () => this.ReloadConfig())
    }

    _OnScriptChanged() {
        this.reporter.Warn(Strings.T("脚本已变更 — 请用托盘“重载脚本”生效"), "script")
    }

    ; AI prompt history/actions save through ConfigStore themselves. Advance the
    ; watcher baseline so our own write does not trigger an unnecessary reload.
    _TouchConfigWatcher() {
        if IsObject(this.watcher)
            this.watcher.Touch()
    }

    _ReportConfigWarnings(warnings) {
        this._configWarningCount := warnings.Length
        if (warnings.Length = 0)
            return
        for item in warnings
            this.reporter.Log("WARN", item.Message, "config")
        this.reporter.Warn(Format(Strings.T("配置：{} 个警告 — 见诊断面板"), warnings.Length), "config")
    }

    _ReportKeymapWarnings() {
        warnings := this.keymap.Warnings()
        for item in warnings
            this.reporter.Log("WARN", item.Failure.Message, "keymap " . item.Section . "." . item.Key)
        if (warnings.Length > 0)
            this.reporter.Warn(Format(Strings.T("{} 个键位绑定被禁用 — 见诊断面板"), warnings.Length), "keymap")

        advisories := this.keymap.Advisories()
        for item in advisories
            this.reporter.Log("WARN", item.Failure.Message, "keymap " . item.Section . "." . item.Key)
        if (advisories.Length > 0)
            this.reporter.Warn(Format(Strings.T("{} 个按键无法被抑制 — 见诊断面板"), advisories.Length), "keymap")
    }

    _OnError(err, mode) {
        try this.reporter.Error(Strings.T("运行时错误：") . err.Message . " @ " . err.File . ":" . err.Line, "runtime")
        return true
    }

    _OnExit(reason, code) {
        if IsObject(this.ocr)
            try this.ocr.Cancel()
        try this.tasks.CancelAll()
        return 0
    }

    _RelaunchAdmin() {
        if this._safeMode {
            this.reporter.Warn(Strings.T("安全模式下不允许重启管理员"), "admin")
            return false
        }
        if A_IsAdmin {
            this.reporter.Info(Strings.T("Capslock2 已经以管理员身份运行"))
            return false
        }
        try Run('*RunAs ' . RuntimeLaunch.Command(A_IsCompiled, A_AhkPath, A_ScriptFullPath, this._RestartArgs() . ' --restarted'))
        catch as e {
            this.reporter.Error(Strings.T("提权失败：") . e.Message, "admin")
            return false
        }
        ExitApp()
        return true
    }
}
