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

    dir := A_Temp . "\capslock2-safe-mode-test-" . Random(100000, 999999)
    DirCreate(dir)
    configPath := dir . "\Settings.ini"
    FileAppend("[Meta]`nVersion=2`n[Basic]`nAdmin=0`nStartUp=1`nSettingMonitor=0`nScriptMonitor=0`n[FileSearch]`nEnabled=0`n[ClipboardHistory]`nEnabled=0`n", configPath, "UTF-8-RAW")

    ; Safe mode must not install Caps hooks, load user.ahk, retarget autostart,
    ; or relaunch for Admin. Start with StartUp=1 to prove the shortcut is left
    ; alone (the temporary config has StartUp=1 but skipAutostart is forced).
    capture := CaptureReporter()
    hotkeys := RecordingHotkeyBinder(capture)
    instance := App(true, true, {Reporter: capture, Hotkeys: hotkeys, DataDir: dir})
    instance.Start(configPath)
    InstallHarnessErrorHandler()

    Assert.True(instance._safeMode, "safe mode flag")
    Assert.False(instance._userAdaptersLoaded, "user adapters skipped")
    Assert.False(instance.input.IsCapturing, "no input capture in safe mode")
    Assert.Equal(instance.config.Path(), configPath, "safe mode config path")
    Assert.Equal(instance.hotkeys._keys.Length, 1, "only the panic hotkey is bound in safe mode")
    Assert.Equal(capture.Errors.Length, 0, "safe mode start reported no errors")

    snapshot := instance.Snapshot()
    Assert.True(snapshot["SafeMode"], "snapshot safe mode")
    Assert.Equal(snapshot["UserAdapters"], "skipped (safe mode)", "snapshot skipped adapters")
    Assert.True(snapshot.Has("Foreground"), "snapshot foreground present")
    Assert.True(IsObject(instance._DetectConflicts()), "conflict detection returns an array")
    instance._AskFirstRun("No")
    Assert.Equal(instance.config.Get("Basic", "StartUp"), 0, "first-run No disables autostart")

    Assert.Equal(capture.Errors.Length, 0, "safe mode reported no reporter errors")
    instance.watcher.Stop()
    instance.tasks.CancelAll()
    instance.hotkeys.UnbindAll()
    InstallHarnessErrorHandler()
    try DirDelete(dir, true)
    Assert.Done()
}
