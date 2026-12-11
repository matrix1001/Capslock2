#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class CaptureReporter {
    Messages := []

    Configure(config) {
    }
    SetTasks(tasks) {
    }
    Debug(msg, context := "") {
    }
    Info(msg, context := "") {
    }
    Warn(msg, context := "") {
        this.Messages.Push(msg)
    }
    Error(msg, context := "") {
        this.Messages.Push("ERROR " . msg)
    }
    Log(level, msg, context := "") {
    }
    OpenLog() {
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    dir := A_Temp . "\capslock2-app-reload-test-" . Random(100000, 999999)
    DirCreate(dir)
    configPath := dir . "\Settings.ini"
    FileAppend("[Basic]`nStartUp=0`nAdmin=0`nSettingMonitor=1`nScriptMonitor=1`nPanicHotkey=^!+F24`n[Managed.Test]`nKind=process`nProcess=__capslock2_no_such_process__`n", configPath, "UTF-8-RAW")

    instance := App(true)
    instance.Start(configPath)
    capture := CaptureReporter()
    instance.reporter := capture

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

    instance.hotkeys._reporter := capture
    IniWrite("NoSuchKeyName", configPath, "Basic", "PanicHotkey")
    instance.ReloadConfig()
    Assert.Equal(instance.hotkeys._panicKey, "^!+F23", "invalid panic key keeps the working one")
    panicNeedle := Strings.T(" 注册失败：")
    Assert.True(InStr(capture.Messages[capture.Messages.Length], panicNeedle), "invalid panic key reported")

    IniWrite("", configPath, "Basic", "PanicHotkey")
    instance.ReloadConfig()
    Assert.Equal(instance.hotkeys._panicKey, "", "empty panic key disables it")
    Assert.False(HasItem(instance.hotkeys._keys, "^!+F23"), "disabled panic key released")

    ; Restart parameters: the explicit config path and --no-autostart survive a
    ; script reload/relaunch, while --safe-mode relies on its own flag.
    restartArgs := instance._RestartArgs()
    Assert.Contains(restartArgs, "--config", "restart keeps the explicit config")
    Assert.Contains(restartArgs, "--no-autostart", "restart keeps --no-autostart")
    instance._safeMode := true
    Assert.False(InStr(instance._RestartArgs(), "--no-autostart"), "safe mode does not duplicate no-autostart")
    instance._safeMode := false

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

    scriptDir := A_ScriptDir . "\script"
    DirCreate(scriptDir)
    probe := scriptDir . "\watch-probe.ahk"
    FileAppend("; probe`n", probe, "UTF-8")
    deadline := A_TickCount + 4000
    found := false
    scriptChanged := Strings.T("脚本已变更 — 请用托盘“重载脚本”生效")
    while (A_TickCount < deadline and not found) {
        for message in capture.Messages {
            if InStr(message, scriptChanged)
                found := true
        }
        if not found
            Sleep(100)
    }
    Assert.True(found, "script watcher callback fires")

    try FileDelete(probe)
    try DirDelete(scriptDir)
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
