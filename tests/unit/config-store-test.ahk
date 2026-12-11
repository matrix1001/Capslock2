#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\core\migrate.ahk
#Include ..\..\lib\services\config_store.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

    dir := A_Temp . "\capslock2-config-test-" . Random(100000, 999999)
    DirCreate(dir)
    path := dir . "\Settings.ini"

    store := ConfigStore({Path: path, Explicit: true}, NullReporter())
    res := store.Load()
    Assert.True(res.Created, "missing config is created")
    Assert.True(FileExist(path), "config file written")
    Assert.Equal(store.Get("Basic", "DoubleTapMs"), 300, "default int")
    Assert.Equal(store.Get("Basic", "Admin"), 0, "default bool")
    Assert.Equal(store.Get("Basic", "ShortPress"), "ToggleCapsLock", "default adapter")
    Assert.True(store.GetKeymapSections().Has("Keymap"), "default keymap present")

    res := store.Set("Basic", "Admin", 1)
    Assert.True(res.Ok, "set known key")
    Assert.True(store.Save().Ok, "save")

    store2 := ConfigStore({Path: path, Explicit: true}, NullReporter())
    store2.Load()
    Assert.Equal(store2.Get("Basic", "Admin"), 1, "value survives reload")

    ; Unknown keys are preserved and warned about.
    WriteText(path, StrReplace(FileRead(path, "UTF-8"), "[Basic]`n", "[Basic]`nFoo=bar`n"))
    store2.Load()
    warned := false
    for item in store2.Warnings()
        if (item.Code = "unknown_key" and item.Key = "Foo")
            warned := true
    Assert.True(warned, "unknown key warned")
    store2.Save()
    Assert.Contains(FileRead(path, "UTF-8"), "Foo=bar", "unknown key preserved")

    WriteText(path, FileRead(path, "UTF-8") . "`n[Custom]`nX=1`n")
    store2.Load()
    warned := false
    for item in store2.Warnings()
        if (item.Code = "unknown_section" and item.Section = "Custom")
            warned := true
    Assert.True(warned, "unknown section warned")
    store2.Save()
    Assert.Contains(FileRead(path, "UTF-8"), "[Custom]", "unknown section preserved")

    ; Invalid values fall back and warn.
    WriteText(path, StrReplace(FileRead(path, "UTF-8"), "DoubleTapMs=300", "DoubleTapMs=9999"))
    store2.Load()
    Assert.Equal(store2.Get("Basic", "DoubleTapMs"), 1000, "invalid int clamped")
    warned := false
    for item in store2.Warnings()
        if (item.Section = "Basic" and item.Key = "DoubleTapMs")
            warned := true
    Assert.True(warned, "invalid value warned")

    ; Managed entries are parsed from dynamic sections.
    FileAppend("`n[Managed.Test]`nKind=process`nProcess=notepad.exe`n", path, "UTF-8")
    store2.Load()
    entries := store2.GetManagedEntries()
    Assert.Equal(entries.Length, 1, "managed entry count")
    Assert.Equal(entries[1]["Name"], "Test", "managed entry name")
    Assert.Equal(entries[1]["Kind"], "process", "managed entry kind")

    ; v1 migration: legacy 4th-plane key removed, Meta version stamped, backup made.
    v1 := dir . "\v1.ini"
    FileAppend("[Basic]`nAdmin=0`n[Keymap]`nh=Send({Left})`nwin_alt_h=Send({Up})`n", v1, "UTF-8")
    migrated := ConfigStore({Path: v1, Explicit: true}, NullReporter())
    res := migrated.Load()
    Assert.True(res.Warnings.Length > 0, "migration warnings")
    text := FileRead(v1, "UTF-8")
    Assert.Contains(text, "[Meta]", "migration stamps Meta")
    Assert.False(InStr(text, "win_alt_h"), "legacy key removed")
    Assert.True(FileExist(v1 . ".bak"), "migration backup")

    ; Newer configs are read-only.
    newer := dir . "\newer.ini"
    WriteText(newer, "[Meta]`nVersion=3`n[Keymap]`nh=Send({Left})`n")
    future := ConfigStore({Path: newer, Explicit: true}, NullReporter())
    res := future.Load()
    Assert.True(res.Refused, "newer config refused")
    Assert.False(future.Save().Ok, "newer config not writable")

    ; Cleanup
    try FileDelete(path)
    try FileDelete(path . ".bak")
    try FileDelete(v1)
    try FileDelete(newer)
    try DirDelete(dir)

    Assert.Done()
}

WriteText(path, text) {
    handle := FileOpen(path, "w", "UTF-8-RAW")
    handle.Write(text)
    handle.Close()
}