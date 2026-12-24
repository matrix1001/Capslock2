#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk
#Include ..\lib\app-test-doubles.ahk

class AppContextWindow {
    Hwnd := 0
    ActiveHwnd() => this.Hwnd
    ExeOf(hwnd) => hwnd = this.Hwnd ? "notepad.exe" : ""
    IsOwnExe(exe) => exe = "AutoHotkey64.exe"
}

TestMain()
TestMain() {
    Assert.Begin()
    A_IconHidden := true

    dir := A_Temp . "\capslock2-app-reload-test-" . Random(100000, 999999)
    DirCreate(dir)
    configPath := dir . "\Settings.ini"
    FileAppend("[Basic]`nStartUp=0`nAdmin=0`nSettingMonitor=1`nScriptMonitor=1`nPanicHotkey=^!+F24`n[Managed.Test]`nKind=process`nProcess=__capslock2_no_such_process__`n[FileSearch]`nEnabled=0`n[ClipboardHistory]`nEnabled=0`n", configPath, "UTF-8-RAW")

    ; Hermetic App: capture reporter (no toast or error.log), recording hotkey
    ; binder (no real global hotkeys), and clipboard history inside the temp dir.
    capture := CaptureReporter()
    hotkeys := RecordingHotkeyBinder(capture)
    instance := App(true, false, {Reporter: capture, Hotkeys: hotkeys, DataDir: dir})
    instance.Start(configPath)
    InstallHarnessErrorHandler()
    Assert.Equal(capture.Errors.Length, 0, "start reported no errors")
    guideText := instance._FirstRunGuideText()
    Assert.Contains(guideText, "Caps + Space", "first-run guide introduces the launcher")
    Assert.Contains(guideText, "AI", "first-run guide explains optional AI")
    Assert.Contains(guideText, Strings.T("Caps + x：开始截图。"), "first-run guide introduces the screenshot shortcut")
    Assert.Contains(guideText, Strings.T("Caps 层怎么用：按住 Caps 进入基础层 (BASE)；按住 Caps 时再按 Alt 或 Win，分别进入 Alt 层或 Win 层。双击 Caps 锁定，Esc 或再按 Caps 解锁。当前层没有绑定的键不会传给应用。"),
        "first-run guide explains the layer model and latching")
    upgradeText := instance._UpgradeHighlightsText()
    Assert.Contains(upgradeText, "Ctrl+Shift+Enter", "upgrade highlights announce paste-back")
    Assert.Contains(upgradeText, "Caps+Alt+Space", "upgrade highlights announce the recommended keymap")
    Assert.Contains(upgradeText, Strings.T("按住 Caps 约 0.3 秒会显示状态条；键位速查可从托盘打开，新配置默认用 Caps+/（旧配置可在推荐键位中加入）。截图工具条的 OCR (O) / AI (A) 和 OCR 结果卡快捷键会直接显示在界面上。"),
        "upgrade highlights do not promise Caps+/ unconditionally to old configs")
    Assert.Contains(upgradeText, Strings.T("新配置默认用 Caps+x 开始截图；旧配置不会被自动改写，可在 设置 → 键位 添加 x=Screenshot。"),
        "upgrade highlights explain the new screenshot default")
    ; Settings keeps the last external window as the shortcut-reference context
    ; while the settings window itself is the foreground window.
    contextGui := Gui("-ToolWindow")
    contextGui.Show("Hide")
    oldDetectHidden := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    oldWindowSvc := instance.window
    fakeWindow := AppContextWindow()
    fakeWindow.Hwnd := contextGui.Hwnd
    instance.window := fakeWindow
    instance._CaptureExternalContext()
    fakeWindow.Hwnd := 0
    Assert.Equal(instance._KeyHelpContextHwnd(), contextGui.Hwnd,
        "stored external context survives while an own window is active")
    instance.window := oldWindowSvc
    contextGui.Destroy()
    DetectHiddenWindows(oldDetectHidden)

    Assert.Equal(instance.config.Get("Basic", "StartUp"), 0, "test config loaded")
    Assert.Equal(instance.config.Get("Basic", "SettingMonitor"), 1, "settings monitor on")
    Assert.Equal(instance.config.Get("Basic", "ScriptMonitor"), 1, "script monitor on")
    Assert.Equal(instance.config.Path(), configPath, "config path override")

    ; PanicHotkey follows ReloadConfig: the new key is registered before the
    ; old one is released, an invalid value keeps the working key, and an
    ; empty value disables it. A stale or missing emergency exit is worse than
    ; a reported error.
    Assert.Equal(instance.hotkeys._panicKey, "^!+F24", "panic key bound at start")
    IniWrite("^!+F23", configPath, "Basic", "PanicHotkey")
    instance.ReloadConfig()
    Assert.Equal(instance.hotkeys._panicKey, "^!+F23", "reload moves the panic key")
    Assert.False(HasItem(instance.hotkeys._keys, "^!+F24"), "old panic key released")
    Assert.True(HasItem(instance.hotkeys._keys, "^!+F23"), "new panic key registered")

    hotkeyCapture := CaptureReporter()
    instance.hotkeys._reporter := hotkeyCapture
    IniWrite("NoSuchKeyName", configPath, "Basic", "PanicHotkey")
    instance.ReloadConfig()
    Assert.Equal(instance.hotkeys._panicKey, "^!+F23", "invalid panic key keeps the working one")
    panicNeedle := Strings.T(" 注册失败：")
    Assert.Equal(hotkeyCapture.Errors.Length, 1, "invalid panic key reported once")
    Assert.True(InStr(hotkeyCapture.Errors[1], panicNeedle), "invalid panic key reported")
    instance.hotkeys._reporter := capture

    IniWrite("", configPath, "Basic", "PanicHotkey")
    instance.ReloadConfig()
    Assert.Equal(instance.hotkeys._panicKey, "", "empty panic key disables it")
    Assert.False(HasItem(instance.hotkeys._keys, "^!+F23"), "disabled panic key released")

    IniWrite("light", configPath, "Basic", "Theme")
    instance.ReloadConfig()
    Assert.Equal(UiTheme.CurrentTheme, "light", "ReloadConfig applies the light theme")
    IniWrite("dark", configPath, "Basic", "Theme")
    instance.ReloadConfig()
    Assert.Equal(UiTheme.CurrentTheme, "dark", "ReloadConfig restores the dark theme")

    ; Restart parameters: the explicit config path and --no-autostart survive a
    ; script reload/relaunch, while --safe-mode relies on its own flag.
    restartArgs := instance._RestartArgs()
    Assert.Contains(restartArgs, "--config", "restart keeps the explicit config")
    Assert.Contains(restartArgs, "--no-autostart", "restart keeps --no-autostart")
    instance._safeMode := true
    Assert.False(InStr(instance._RestartArgs(), "--no-autostart"), "safe mode does not duplicate no-autostart")
    instance._safeMode := false

    ; A compiled EXE relaunches itself; a script run keeps interpreter + script.
    scriptPath := "C:\Tools\Capslock2\capslock2.ahk"
    compiledPath := "C:\Tools\Capslock2\Capslock2.exe"
    interpreter := "C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe"
    extra := ' --config "C:\work\Settings.ini"'
    Assert.Equal(RuntimeLaunch.Command(false, interpreter, scriptPath, extra), '"' . interpreter . '" "' . scriptPath . '"' . extra, "script launch includes interpreter and script")
    Assert.Equal(RuntimeLaunch.Command(true, interpreter, compiledPath, extra), '"' . compiledPath . '"' . extra, "compiled launch runs the exe directly")
    Assert.Equal(RuntimeLaunch.Command(false, "", scriptPath), '"' . scriptPath . '" "' . scriptPath . '"', "script fallback keeps old target behavior")
    Assert.Equal(RuntimeLaunch.WatchDirs(false, "C:\Tools\Capslock2").Length, 1, "script mode watches lib once")
    Assert.Equal(RuntimeLaunch.WatchDirs(true, "C:\Tools\Capslock2").Length, 0, "compiled mode does not watch lib")
    Assert.Equal(RuntimeLaunch.WatchRoot(false, scriptPath), scriptPath, "script mode watches the script file")
    Assert.Equal(RuntimeLaunch.WatchRoot(true, compiledPath), "", "compiled mode does not self-watch the exe")

    ; Exercise the tray's dynamic Managed label/rename path.
    instance.managed.GetEntries()[1]["State"] := "Running"
    instance.tray.UpdateState()
    ; And the Suspend/Resume label rename path.
    instance.input.Suspend()
    instance.tray.UpdateState()
    instance.input.Resume()
    instance.tray.UpdateState()

    captureStarted := false
    try {
        instance.input.CaptureNext((key) => 0)
        instance.input.CancelCapture()
        captureStarted := true
    }
    Assert.True(captureStarted, "key capture starts and cancels")

    Sleep(1100)
    IniWrite(3, configPath, "Notify", "MsgLevel")
    deadline := A_TickCount + 4000
    while (instance.config.Get("Notify", "MsgLevel") != 3 and A_TickCount < deadline)
        Sleep(100)
    Assert.Equal(instance.config.Get("Notify", "MsgLevel"), 3, "config watcher reloads")

    Assert.Equal(capture.Errors.Length, 0, "reloads reported no reporter errors")
    instance.watcher.Stop()
    instance.tasks.CancelAll()
    instance.hotkeys.UnbindAll()
    InstallHarnessErrorHandler()
    try DirDelete(dir, true)

    Assert.Done()
}

HasItem(items, value) {
    for item in items {
        if (item = value)
            return true
    }
    return false
}
