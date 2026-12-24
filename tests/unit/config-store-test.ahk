#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\services\config_store.ahk
#Include ..\..\lib\services\config_compare.ahk
#Include ..\..\lib\services\ui_state.ahk
#Include ..\..\lib\services\upgrade_advice.ahk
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
    Assert.Equal(aiStore.Get("AI", "Model"), "deepseek-flash", "AI default model")
    Assert.Equal(aiStore.Get("AI", "WebSearch"), 1, "AI web search on by default")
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

    ; The 3.4 keymap recommendation only moves untouched old defaults. It must
    ; preview both changes, avoid customized keys, and refuse a conflict.
    oldKeymapPath := dir . "\old-keymap.ini"
    WriteText(oldKeymapPath, "[Meta]`nVersion=2`n[Keymap]`nspace=WindowToggleOnTop`nt=TranslateSelected`n")
    oldStore := ConfigStore({Path: oldKeymapPath, Explicit: true}, NullReporter())
    oldStore.Load()
    oldAdvice := UpgradeAdvice.KeymapRecommendation(oldStore)
    Assert.True(oldAdvice.Available, "old default keymap has a recommendation")
    Assert.Equal(oldAdvice.Changes.Length, 3, "recommendation previews moved bindings and Caps+/")
    Assert.Equal(oldAdvice.Changes[1].Key, "alt_space", "unbind old default gets the moved binding first")
    Assert.Equal(oldAdvice.Changes[2].Key, "space", "launcher takes the old topmost slot second")
    Assert.Equal(oldAdvice.Changes[3].Key, "slash", "unbound slash gets the shortcut reference recommendation")
    applied := UpgradeAdvice.ApplyKeymap(oldStore)
    Assert.True(applied.Ok, "recommended keymap saves")
    Assert.Equal(oldStore.GetRaw("Keymap", "space"), "Palette", "space now opens the launcher")
    Assert.Equal(oldStore.GetRaw("Keymap", "alt_space"), "WindowToggleOnTop", "topmost moved to Alt+Space")
    Assert.Equal(oldStore.GetRaw("Keymap", "slash"), "KeyHelp", "recommended Caps+/ opens the shortcut reference")
    Assert.Equal(oldStore.GetRaw("Keymap", "t"), "TranslateSelected", "unrelated binding untouched")
    Assert.False(UpgradeAdvice.KeymapRecommendation(oldStore).Available, "accepted recommendation is not offered again")
    Assert.False(UpgradeAdvice.ApplyKeymap(oldStore).Ok, "stale recommendation cannot apply twice")

    conflictKeymapPath := dir . "\conflict-keymap.ini"
    WriteText(conflictKeymapPath, "[Meta]`nVersion=2`n[Keymap]`nspace=WindowToggleOnTop`nalt_space=WindowKill`n")
    conflictStore := ConfigStore({Path: conflictKeymapPath, Explicit: true}, NullReporter())
    conflictStore.Load()
    conflictAdvice := UpgradeAdvice.KeymapRecommendation(conflictStore)
    Assert.True(conflictAdvice.Available, "unrelated slash recommendation is still offered")
    Assert.Equal(conflictAdvice.Changes.Length, 1, "only the safe recommendation is offered")
    Assert.Equal(conflictAdvice.Changes[1].Key, "slash", "safe recommendation is Caps+/")
    Assert.True(conflictAdvice.Conflict, "occupied Alt+Space reports a conflict")
    Assert.True(conflictAdvice.SpaceConflict, "space migration conflict is reported separately")
    Assert.False(conflictAdvice.KeyHelpConflict, "free slash is not a conflict")
    Assert.Equal(conflictAdvice.AltValue, "WindowKill", "conflict preview names the existing binding")
    Assert.True(UpgradeAdvice.ApplyKeymap(conflictStore).Ok, "independent safe recommendation still applies")
    Assert.Equal(conflictStore.GetRaw("Keymap", "slash"), "KeyHelp", "conflict does not block the free Caps+/ key")
    Assert.Equal(conflictStore.GetRaw("Keymap", "space"), "WindowToggleOnTop", "conflicting space binding is untouched")
    Assert.Equal(conflictStore.GetRaw("Keymap", "alt_space"), "WindowKill", "conflicting binding stays intact")

    customKeymapPath := dir . "\custom-keymap.ini"
    WriteText(customKeymapPath, "[Meta]`nVersion=2`n[Keymap]`nspace=WindowKill`n")
    customStore := ConfigStore({Path: customKeymapPath, Explicit: true}, NullReporter())
    customStore.Load()
    customAdvice := UpgradeAdvice.KeymapRecommendation(customStore)
    Assert.True(customAdvice.Available, "free slash recommendation is independent of the custom Space binding")
    Assert.Equal(customAdvice.Changes.Length, 1, "custom Space is not included in recommendation")
    Assert.Equal(customAdvice.Changes[1].Key, "slash", "only Caps+/ is suggested for a custom Space config")
    Assert.False(UpgradeAdvice.KeymapRecommendation(customStore).SpaceConflict, "custom Space is not a conflict")

    slashConflictPath := dir . "\slash-conflict.ini"
    WriteText(slashConflictPath, "[Meta]`nVersion=2`n[Keymap]`nspace=WindowKill`n/=WindowKill`n")
    slashConflictStore := ConfigStore({Path: slashConflictPath, Explicit: true}, NullReporter())
    slashConflictStore.Load()
    slashConflictAdvice := UpgradeAdvice.KeymapRecommendation(slashConflictStore)
    Assert.False(slashConflictAdvice.Available, "occupied normalized slash key is not recommended")
    Assert.True(slashConflictAdvice.KeyHelpConflict, "custom slash reports a Caps+/ conflict")
    Assert.Equal(slashConflictAdvice.KeyHelpValue, "WindowKill", "slash conflict preview names existing value")
    Assert.False(UpgradeAdvice.ApplyKeymap(slashConflictStore).Ok, "slash conflict is not overwritten")
    Assert.Equal(slashConflictStore.GetRaw("Keymap", "/"), "WindowKill", "original slash spelling and value stay intact")

    slashReadyPath := dir . "\slash-ready.ini"
    WriteText(slashReadyPath, "[Meta]`nVersion=2`n[Keymap]`nspace=WindowKill`n/=KeyHelp`n")
    slashReadyStore := ConfigStore({Path: slashReadyPath, Explicit: true}, NullReporter())
    slashReadyStore.Load()
    slashReadyAdvice := UpgradeAdvice.KeymapRecommendation(slashReadyStore)
    Assert.False(slashReadyAdvice.Available, "already configured Caps+/ needs no recommendation")
    Assert.False(slashReadyAdvice.KeyHelpConflict, "existing KeyHelp binding is not a conflict")

    ; Upgrade state lives outside Settings.ini and survives a new UiState object.
    statePath := dir . "\ui-state.txt"
    upgradeMarker := UiState(statePath)
    Assert.Equal(upgradeMarker.GetLastSeenVersion(), "", "missing upgrade marker is empty")
    Assert.True(upgradeMarker.SetLastSeenVersion("3.4.0").Ok, "upgrade marker saves")
    Assert.Equal(UiState(statePath).GetLastSeenVersion(), "3.4.0", "upgrade marker reloads")

    ; Config comparison uses Settings.ini.example as a reference only. Missing
    ; schema keys whose default already matches the example are not noise;
    ; secrets and runtime state are excluded; one row can restore one value.
    examplePath := dir . "\example.ini"
    WriteText(examplePath, "[Meta]`nVersion=2`n[Basic]`nTheme=dark`nStartUp=1`n[AI]`nEnabled=0`nModel=deepseek-flash`nStream=1`nWebSearch=1`nApiKey=example-secret`nPromptHistory=example-history`n[Trans]`nMyMemoryKey=example-key`n[Keymap]`nh=Send({Blind}{Left})`nalt_s=TestPython`n[Palette]`nPinned=example`nRecent=example`nPosition=example`nRenderer=auto`n")
    compareUserPath := dir . "\compare-user.ini"
    WriteText(compareUserPath, "[Meta]`nVersion=2`n[Basic]`nTheme=light`nStartUp=1`n[AI]`nEnabled=1`nModel=deepseek-chat`nStream=0`nTimeout=5`nMaxTurns=5`nApiKey=user-secret`nPromptHistory=user-history`n[Trans]`nMyMemoryKey=user-key`n[Keymap]`nh=Send({Left})`n[Palette]`nPinned=user`nRecent=user`nPosition=user`nRenderer=auto`n[UserOnly]`nFoo=bar`n")
    exampleStore := ConfigStore({Path: examplePath, Explicit: true}, NullReporter())
    expectedExample := exampleStore.Load()
    Assert.True(expectedExample.Ok, "comparison example fixture loads")
    compareUser := ConfigStore({Path: compareUserPath, Explicit: true}, NullReporter())
    Assert.True(compareUser.Load().Ok, "comparison user fixture loads")
    diffRows := ConfigCompare.Compare(compareUser, exampleStore)
    Assert.Equal(diffRows.Length, 8, "comparison reports added, different and custom rows")
    Assert.Equal(ConfigCompare.Compare(compareUser, exampleStore).Length, 8, "comparison is deterministic")
    Assert.False(IsObject(FindCompareRow(diffRows, "ai.websearch")),
        "missing example key is ignored when the schema default already matches")
    Assert.False(IsObject(FindCompareRow(diffRows, "ai.maxturns")),
        "user-only schema key equal to its default is not noise when the example omits it")
    Assert.False(IsObject(FindCompareRow(diffRows, "ai.apikey")), "API key is excluded from comparison")
    Assert.False(IsObject(FindCompareRow(diffRows, "ai.prompthistory")), "prompt history is excluded from comparison")
    Assert.False(IsObject(FindCompareRow(diffRows, "trans.mymemorykey")), "translation key is excluded")
    Assert.False(IsObject(FindCompareRow(diffRows, "palette.pinned")), "palette runtime state is excluded")
    addedRow := FindCompareRow(diffRows, "keymap.alt_s")
    Assert.True(IsObject(addedRow) and addedRow["Kind"] = "added", "example-only key is classified as added")
    Assert.False(addedRow["CurrentPresent"], "added row is not present in the user config")
    Assert.True(addedRow["CanRestore"], "added row can be restored")
    differentRow := FindCompareRow(diffRows, "basic.theme")
    Assert.True(IsObject(differentRow) and differentRow["Kind"] = "different", "different value is classified")
    Assert.Equal(differentRow["CurrentValue"], "light", "different row keeps the current value")
    Assert.Equal(differentRow["ExampleValue"], "dark", "different row keeps the example value")
    defaultRow := FindCompareRow(diffRows, "ai.timeout")
    Assert.True(IsObject(defaultRow) and not defaultRow["ExamplePresent"],
        "user-only schema key is compared with the example's effective default")
    Assert.Equal(defaultRow["ExampleValue"], 60, "default value is shown as the example value")
    customRow := FindCompareRow(diffRows, "useronly.foo")
    Assert.True(IsObject(customRow) and customRow["Kind"] = "custom", "user-only dynamic section is custom")
    Assert.False(customRow["CanRestore"], "custom-only row cannot be restored")
    Assert.False(ConfigCompare.Restore(compareUser, customRow).Ok, "restoring a custom-only row is rejected")
    Assert.True(ConfigCompare.Restore(compareUser, differentRow).Ok, "different row restores")
    Assert.Equal(compareUser.Get("Basic", "Theme"), "dark", "different row restores the example value")
    Assert.True(ConfigCompare.Restore(compareUser, addedRow).Ok, "added row restores")
    Assert.Equal(compareUser.GetRaw("Keymap", "alt_s"), "TestPython", "added dynamic key is written")
    Assert.True(ConfigCompare.Restore(compareUser, defaultRow).Ok, "schema-default row restores")
    Assert.Equal(compareUser.Get("AI", "Timeout"), 60, "schema default replaces the user's value")
    Assert.True(compareUser.Save().Ok, "comparison restore saves the config")
    reloadedCompare := ConfigStore({Path: compareUserPath, Explicit: true}, NullReporter())
    reloadedCompare.Load()
    Assert.Equal(reloadedCompare.Get("Basic", "Theme"), "dark", "restored example value survives reload")
    Assert.Equal(reloadedCompare.GetRaw("Keymap", "alt_s"), "TestPython", "restored added key survives reload")
    Assert.Equal(reloadedCompare.Get("AI", "Timeout"), 60, "restored default survives reload")
    Assert.Equal(reloadedCompare.GetRaw("Keymap", "h"), "Send({Left})",
        "restoring one row leaves other user values untouched")
    shippedExample := ConfigCompare.LoadExampleFile(A_ScriptDir . "\..\..\Settings.ini.example")
    Assert.True(shippedExample.Ok, "shipped Settings.ini.example loads for comparison")
    shippedDefaultPath := dir . "\shipped-default.ini"
    shippedDefault := ConfigStore({Path: shippedDefaultPath, Explicit: true}, NullReporter())
    Assert.True(shippedDefault.Load().Ok, "fresh generated default loads")
    Assert.Equal(shippedExample.Value.GetRaw("AI", "Stream"), "1", "example includes the default streaming setting")
    missingExampleKeys := []
    for sectionName in shippedDefault.SectionNames() {
        defaultFields := shippedDefault.GetSection(sectionName)
        exampleFields := shippedExample.Value.GetSection(sectionName)
        for keyName, _ in defaultFields {
            if not RawKeyExists(exampleFields, keyName)
                missingExampleKeys.Push("[" . sectionName . "] " . keyName)
        }
    }
    Assert.Equal(missingExampleKeys.Length, 0, "shipped example includes every generated default key")
    Assert.Equal(ConfigCompare.Compare(shippedExample.Value, shippedDefault).Length, 0,
        "shipped example matches the generated default values")
    Assert.Equal(ConfigCompare.Compare(shippedExample.Value, shippedExample.Value).Length, 0,
        "the example has no differences from itself")
    missingExample := ConfigCompare.LoadExampleFile(dir . "\no-such-example.ini")
    Assert.False(missingExample.Ok, "a missing example file is reported")

    ; Cleanup
    try FileDelete(path)
    try FileDelete(path . ".bak")
    try FileDelete(legacy)
    try FileDelete(newer)
    try FileDelete(aiPath)
    try FileDelete(aiPath . ".bak")
    try FileDelete(keymapEdge)
    try FileDelete(keymapEdge . ".bak")
    try FileDelete(oldKeymapPath)
    try FileDelete(oldKeymapPath . ".bak")
    try FileDelete(conflictKeymapPath)
    try FileDelete(conflictKeymapPath . ".bak")
    try FileDelete(customKeymapPath)
    try FileDelete(customKeymapPath . ".bak")
    try FileDelete(statePath)
    try FileDelete(statePath . ".tmp")
    try FileDelete(examplePath)
    try FileDelete(compareUserPath)
    try FileDelete(compareUserPath . ".bak")
    try FileDelete(shippedDefaultPath)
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

FindCompareRow(rows, id) {
    for rowItem in rows {
        if (rowItem["Id"] = id)
            return rowItem
    }
    return ""
}

RawKeyExists(fields, keyName) {
    for existing, _ in fields {
        if (StrLower(existing) = StrLower(keyName))
            return true
    }
    return false
}
