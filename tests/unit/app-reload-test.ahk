#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk
#Include ..\lib\app-test-doubles.ahk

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
    upgradeText := instance._UpgradeHighlightsText()
    Assert.Contains(upgradeText, "Ctrl+Shift+Enter", "upgrade highlights announce paste-back")
    Assert.Contains(upgradeText, "Caps+Alt+Space", "upgrade highlights announce the recommended keymap")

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
