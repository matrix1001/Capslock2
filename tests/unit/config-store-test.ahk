#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\schema.ahk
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
    Assert.Equal(store.GetRaw("Keymap", "b"), "", "new configs do not reserve a separate Caps+B assistant key")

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

    ; Old configs are read as-is; a save stamps the current version.
    legacy := dir . "\legacy.ini"
    WriteText(legacy, "[Basic]`nAdmin=0`n")
    legacyStore := ConfigStore({Path: legacy, Explicit: true}, NullReporter())
    legacyLoaded := legacyStore.Load()
    Assert.True(legacyLoaded.Ok, "old config without Meta loads")
    Assert.True(legacyStore.Save().Ok, "old config saves")
    Assert.Contains(FileRead(legacy, "UTF-8"), "[Meta]", "save stamps Meta")

    ; Newer configs are read-only.
    newer := dir . "\newer.ini"
    WriteText(newer, "[Meta]`nVersion=3`n[Keymap]`nh=Send({Left})`n")
    future := ConfigStore({Path: newer, Explicit: true}, NullReporter())
    res := future.Load()
    Assert.True(res.Refused, "newer config refused")
    Assert.False(future.Save().Ok, "newer config not writable")

    ; [AI.Action.*] sections are dynamic: seeded for new configs, ordered by
    ; their position in the file, and order must survive a save/reload round trip.
    aiPath := dir . "\ai.ini"
    aiStore := ConfigStore({Path: aiPath, Explicit: true}, NullReporter())
    aiStore.Load()
    Assert.Equal(aiStore.Get("AI", "Model"), "deepseek-chat", "AI default model")
    Assert.Equal(aiStore.Get("AI", "Timeout"), 60, "AI default timeout")
    seeded := aiStore.GetAiActions()
    Assert.Equal(seeded.Length, 7, "seven AI actions seeded")
    Assert.Equal(seeded[1]["Id"], "Translate", "seed order starts with Translate")
    Assert.True(seeded[1]["Enabled"], "seeded action is enabled by default")

    for entry in seeded
        aiStore.RemoveSection("AI.Action." . entry["Id"])
    aiStore.Replace("AI.Action.Review", Map("Enabled", "1"))
    aiStore.Replace("AI.Action.Translate", Map("Enabled", "0", "Label", "译"))
    Assert.True(aiStore.Save().Ok, "AI actions save")
    aiStore.Load()
    reordered := aiStore.GetAiActions()
    Assert.Equal(reordered.Length, 2, "removed actions stay removed")
    Assert.Equal(reordered[1]["Id"], "Review", "action order survives save")
    Assert.Equal(reordered[2]["Id"], "Translate", "second action order survives save")
    Assert.False(reordered[2]["Enabled"], "disabled action is parsed")
    Assert.Equal(reordered[2]["Label"], "译", "custom label is parsed")

    ; A case-variant duplicate keeps the first and warns.
    FileAppend("`n[AI.Action.translate]`nEnabled=1`n", aiPath, "UTF-8")
    aiStore.Load()
    Assert.Equal(aiStore.GetAiActions().Length, 2, "duplicate action id is ignored")
    duplicateWarned := false
    for item in aiStore.Warnings()
        if (item.Code = "duplicate" and InStr(item.Section, "AI.Action."))
            duplicateWarned := true
    Assert.True(duplicateWarned, "duplicate action id warns")

    ; Unknown [KeymapX] is not a dynamic Keymap section. It is preserved by the
    ; generic unknown-section loop, so the Keymap writer must not emit it again.
    keymapEdge := dir . "\keymap-edge.ini"
    WriteText(keymapEdge, "[Meta]`nVersion=2`n[Keymap]`nh=Send({Left})`n[KeymapX]`nh=Send({Right})`n[Keymap_Custom]`n1=Send(x)`n")
    edgeStore := ConfigStore({Path: keymapEdge, Explicit: true}, NullReporter())
    edgeStore.Load()
    Assert.True(edgeStore.Save().Ok, "keymap edge config saves")
    edgeText := FileRead(keymapEdge, "UTF-8")
    Assert.Equal(CountOf(edgeText, "[KeymapX]"), 1, "unknown KeymapX section emitted once")
    Assert.Equal(CountOf(edgeText, "[Keymap]"), 1, "exact Keymap section emitted once")
    Assert.Equal(CountOf(edgeText, "[Keymap_Custom]"), 1, "Keymap_ dynamic section emitted once")

    ; Cleanup
    try FileDelete(path)
    try FileDelete(path . ".bak")
    try FileDelete(legacy)
    try FileDelete(newer)
    try FileDelete(aiPath)
    try FileDelete(aiPath . ".bak")
    try FileDelete(keymapEdge)
    try FileDelete(keymapEdge . ".bak")
    try DirDelete(dir)

    Assert.Done()
}

WriteText(path, text) {
    handle := FileOpen(path, "w", "UTF-8-RAW")
    handle.Write(text)
    handle.Close()
}

CountOf(haystack, needle) {
    count := 0
    pos := 1
    while (found := InStr(haystack, needle, true, pos)) {
        count += 1
        pos := found + StrLen(needle)
    }
    return count
}
