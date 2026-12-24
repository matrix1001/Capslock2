#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\text.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\core\keymap.ahk
#Include ..\..\lib\core\layers.ahk
#Include ..\..\lib\core\registry.ahk
#Include ..\..\lib\services\config_store.ahk
#Include ..\..\lib\services\keymap.ahk
#Include ..\..\lib\services\launcher_snippets.ahk
#Include ..\..\lib\services\launcher_shortcuts.ahk
#Include ..\..\lib\ui\settings_model.ahk
#Include ..\lib\assert.ahk

class FakeWindow {
    ActivateOrLaunch(path) {
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    dir := A_Temp . "\capslock2-settings-test-" . Random(100000, 999999)
    DirCreate(dir)
    path := dir . "\Settings.ini"

    config := ConfigStore({Path: path, Explicit: true}, NullReporter())
    config.Load()
    registry := AdapterRegistry()
    registry.Register("Send", (args) => args[1], 1, 1)
    model := SettingsModel(config, registry, FakeWindow())

    Assert.True(model.KeymapLayers().Length >= 1, "keymap layers")
    Assert.True(model.Basic().Has("DoubleTapLatch"), "basic values")
    Assert.True(model.Basic().Has("PythonTimeout"), "python timeout exposed")
    Assert.True(model.Basic().Has("Language"), "language exposed")
    Assert.True(model.Basic().Has("PanicHotkey"), "panic hotkey exposed")
    Assert.True(model.Basic().Has("ShowCapsHud"), "HUD toggle exposed")
    Assert.True(model.Trans().Has("SourceLanguage"), "trans values")
    Assert.True(model.Trans().Has("CacheSize"), "cache size exposed")
    Assert.True(model.Ai().Has("BaseUrl"), "AI values exposed")
    Assert.True(model.Ai().Has("MaxTurns"), "AI max turns exposed")
    aiRows := model.AiRows()
    Assert.Equal(aiRows.Length, 7, "AI actions seeded")
    Assert.Equal(aiRows[1][1], "Translate", "AI actions keep file order")
    Assert.Equal(aiRows[1].Length, 8, "AI action rows carry model, token, temperature and favorite fields")
    Assert.True(model.IsDefaultAiAction("Explain"), "seeded id has a default prompt")
    Assert.False(model.IsDefaultAiAction("custom"), "custom id has no default prompt")
    Assert.Equal(model.ValidateAi([["tag", "标签", 1, "请处理"]]).Length, 0, "valid AI action")
    Assert.True(model.ValidateAi([["", "", 1, "x"]]).Length > 0, "AI action name required")
    Assert.True(model.ValidateAi([["bad name", "", 1, "x"]]).Length > 0, "AI action name charset")
    Assert.True(model.ValidateAi([["mine", "", 1, ""]]).Length > 0, "custom AI action needs a prompt")
    Assert.True(model.ValidateAi([["translate", "", 1, ""], ["Translate", "", 1, ""]]).Length > 0, "duplicate AI action rejected")
    Assert.True(model.ValidateAi([["__prompt__", "", 1, "x"]]).Length > 0, "reserved AI action id rejected")
    Assert.Equal(model.ValidateAi([["tag", "tag", 1, "prompt", "deepseek-v4-pro", "512", "0.3", 1]]).Length, 0, "valid AI action overrides")
    Assert.True(model.ValidateAi([["tag", "tag", 1, "prompt", "", "10", "", 0]]).Length > 0, "AI action max tokens range")
    Assert.True(model.ValidateAi([["tag", "tag", 1, "prompt", "", "", "2.5", 0]]).Length > 0, "AI action temperature range")
    Assert.True(model.ValidateAi([["tag", "tag", 1, "prompt", "bad`nmodel", "", "", 0]]).Length > 0, "AI model cannot contain a newline")

    errors := model.ValidateKeymap(Map("Keymap", [["h", "Send({Left})"]]))
    Assert.Equal(errors.Length, 0, "valid keymap")
    errors := model.ValidateKeymap(Map("Keymap", [["h", "Nope()"]]))
    Assert.True(errors.Length > 0, "unknown adapter rejected")
    errors := model.ValidateKeymap(Map("Keymap", [["h", "Send({Left})"], ["H", "Send({Right})"]]))
    Assert.True(errors.Length > 0, "duplicate key rejected")
    errors := model.ValidateKeymap(Map("Keymap", [["Escape", "Send({Left})"], ["esc", "Send({Right})"]]))
    Assert.True(errors.Length > 0, "normalized duplicate key rejected")
    errors := model.ValidateKeymap(Map("Keymap", [["-", "Send({Left})"], ["minus", "Send({Right})"]]))
    Assert.True(errors.Length > 0, "punctuation alias duplicate rejected")

    model.ApplyKeymap("Keymap", [["h", "Send({Right})"]])
    basics := model.Basic()
    basics["Admin"] := 1
    basics["StartUp"] := 0
    basics["DisableOnFullScreen"] := 0
    basics["ScriptMonitor"] := 0
    basics["SettingMonitor"] := 0
    basics["DoubleTapLatch"] := 0
    basics["DoubleTapMs"] := 450
    basics["ShowCapsHud"] := 0
    basics["Python"] := "C:\Python\python.exe"
    basics["PythonTimeout"] := 20
    basics["Proxy"] := "force"
    basics["ShortPress"] := "Send(^{Space})"
    basics["PanicHotkey"] := "^!Esc"
    basics["Language"] := "en"
    basics["Theme"] := "light"
    basics["MsgLevel"] := 3
    model.ApplyBasic(basics)
    trans := model.Trans()
    trans["SourceLanguage"] := "ja"
    trans["TargetLanguage"] := "en"
    trans["MyMemoryKey"] := "test-key"
    trans["CacheSize"] := 25
    model.ApplyTrans(trans)
    model.ApplySwitch([["NotePad", "notepad.exe"]])
    ai := model.Ai()
    ai["Enabled"] := 1
    ai["BaseUrl"] := "http://127.0.0.1:11434/v1"
    ai["Model"] := "qwen"
    ai["ApiKey"] := "local"
    ai["Timeout"] := 30
    ai["MaxInputChars"] := 2000
    ai["MaxTokens"] := 400
    ai["MaxTurns"] := 7
    ai["CacheSize"] := 5
    ai["Stream"] := 0
    ai["WebSearch"] := 0
    model.ApplyAi(ai, [
        ["Review", "审查", 1, "", "deepseek-v4-pro", "1200", "0.2", 1],
        ["todo", "待办", 0, "请提取待办", "", "", "", 0]
    ])
    managed := [["Demo", "process", "demo.exe", "", "", "", "", ""]]
    Assert.Equal(model.ValidateManaged(managed).Length, 0, "valid managed entry")
    model.ApplyManaged(managed)
    launcherSettings := model.LauncherSettings()
    Assert.True(launcherSettings.Has("FileExclude"), "launcher settings expose file excludes")
    Assert.True(InStr(launcherSettings["FileExclude"], "node_modules") > 0, "default excludes include dev folders")
    Assert.Equal(launcherSettings["ClipLimit"], 100, "clipboard default limit exposed")
    Assert.Equal(model.SnippetRows().Length, 0, "no snippets by default")
    Assert.Equal(model.CustomCommandRows().Length, 0, "no custom commands by default")
    shortcutRows := [
        ["h", "Send({Left})"],
        ["alt_m", "Snippet(Mail)"],
        ["alt_old", "Snippet(mail)"],
        ["alt_n", "LauncherCommand(OpenDocs)"]
    ]
    shortcutKeys := LauncherShortcuts.Keys(shortcutRows, "Snippet", "MAIL")
    Assert.Equal(shortcutKeys.Length, 2, "shortcut lookup finds all matches case-insensitively")
    Assert.Equal(shortcutKeys[1], "alt_m", "shortcut lookup keeps keymap order")
    setShortcut := LauncherShortcuts.Set(shortcutRows, "Snippet", "Mail", "alt_7")
    Assert.True(setShortcut.Ok, "new shortcut can be set")
    Assert.Equal(LauncherShortcuts.Keys(setShortcut.Rows, "Snippet", "Mail")[1], "alt_7",
        "setting a shortcut replaces old base-layer bindings for that entry")
    Assert.True(LauncherShortcuts.Matches("Snippet(" . Chr(34) . "Mail" . Chr(34) . ")", "Snippet", "mail"),
        "quoted snippet shortcut expressions are recognized")
    conflict := LauncherShortcuts.Set(shortcutRows, "Snippet", "Mail", "ALT_N")
    Assert.False(conflict.Ok, "conflicting shortcut is rejected")
    Assert.Contains(conflict.Message, "LauncherCommand(OpenDocs)", "conflict message names the occupied binding")
    Assert.Equal(LauncherShortcuts.Keys(conflict.Rows, "Snippet", "Mail").Length, 2,
        "conflict leaves original rows untouched")
    commaShortcut := LauncherShortcuts.Set(shortcutRows, "Snippet", "A,B", "alt_c")
    Assert.True(commaShortcut.Ok, "comma in id produces a quoted expression")
    Assert.True(LauncherShortcuts.Matches(commaShortcut.Rows[commaShortcut.Rows.Length][2], "Snippet", "a,b"),
        "comma id round-trips through the keymap parser")
    cleared := LauncherShortcuts.Clear(setShortcut.Rows, "Snippet", "Mail")
    Assert.True(cleared.Ok and cleared.Removed = 1, "shortcut clear removes matching rows only")
    Assert.Equal(LauncherShortcuts.Keys(cleared.Rows, "Snippet", "Mail").Length, 0, "cleared shortcut is gone")
    Assert.Equal(LauncherShortcuts.Keys(cleared.Rows, "LauncherCommand", "OpenDocs").Length, 1,
        "other entries' shortcuts survive clearing")
    Assert.Equal(model.ValidateSnippets([["Mail", "我的邮箱", "mail", "hello`nworld", 1]]).Length, 0,
        "valid snippet row")
    Assert.True(model.ValidateSnippets([["", "", "", "text", 1]]).Length > 0, "snippet id required")
    Assert.True(model.ValidateSnippets([["bad[id]", "", "", "text", 1]]).Length > 0, "snippet id charset")
    Assert.True(model.ValidateSnippets([["Mail", "", "", "x", 1], ["mail", "", "", "y", 1]]).Length > 0,
        "duplicate snippet id rejected")
    Assert.True(model.ValidateSnippets([["Mail", "", "", "   ", 1]]).Length > 0, "snippet text required")
    Assert.Equal(model.ValidateCustomCommands([["OpenDocs", "打开文档", "doc", "notepad.exe", "", "", 0, 1]]).Length, 0,
        "valid custom command row")
    Assert.True(model.ValidateCustomCommands([["", "", "", "notepad.exe", "", "", 0, 1]]).Length > 0,
        "custom command id required")
    Assert.True(model.ValidateCustomCommands([["OpenDocs", "", "", "", "", "", 0, 1]]).Length > 0,
        "custom command program required")
    Assert.True(model.ValidateCustomCommands([
        ["OpenDocs", "", "", "notepad.exe", "", "", 0, 1],
        ["opendocs", "", "", "calc.exe", "", "", 0, 1]]).Length > 0, "duplicate custom command id rejected")
    model.ApplySnippets([
        ["Mail", "我的邮箱", "mail,email", "hello`nworld {{date}}", 1],
        ["Off", "", "", "hidden", 0]
    ])
    model.ApplyCustomCommands([
        ["OpenDocs", "打开文档", "doc", "notepad.exe", "C:\tmp\a b.txt", dir, 1, 1],
        ["Off", "", "", "calc.exe", "", "", 0, 0]
    ])
    model.ApplyFileSearch(Map("FileEnabled", 1, "FileDirs", dir, "FileExclude", "node_modules;keep"))
    model.ApplyClipboardHistory(Map("ClipEnabled", 0, "ClipLimit", 37))
    Assert.Equal(model.SnippetRows().Length, 2, "snippet rows updated")
    Assert.Equal(model.SnippetRows()[1][4], "hello`nworld {{date}}", "snippet text is decoded for editing")
    Assert.Equal(model.CustomCommandRows().Length, 2, "custom command rows updated")
    Assert.False(model.CustomCommandRows()[2][7], "custom command disabled state retained")
    Assert.True(model.ValidateManaged([["", "process", "x", "", "", "", "", ""]]).Length > 0, "managed name required")
    Assert.True(model.ValidateManaged([["A", "process", "x", "", "", "", "", ""], ["a", "service", "S", "", "", "", "", ""]]).Length > 0, "managed duplicate rejected")
    Assert.Equal(model.ValidateSwitch([["NotePad", "notepad.exe"]]).Length, 0, "valid switch row")
    Assert.True(model.ValidateSwitch([["NotePad", "a"], ["notepad", "b"]]).Length > 0, "duplicate switch name rejected")
    Assert.True(model.ValidateSwitch([["Bad=Name", "x"]]).Length > 0, "switch name with '=' rejected")
    Assert.True(model.ValidateSwitch([["NotePad", ""]]).Length > 0, "switch match required")
    saved := model.Save()
    Assert.True(saved.Ok, "settings save")

    store2 := ConfigStore({Path: path, Explicit: true}, NullReporter())
    store2.Load()
    Assert.Equal(store2.GetRaw("Keymap", "h"), "Send({Right})", "keymap persisted")
    Assert.Equal(store2.Get("Basic", "DoubleTapMs"), 450, "basic persisted")
    Assert.Equal(store2.Get("Basic", "ShowCapsHud"), 0, "HUD toggle persisted")
    Assert.Equal(store2.Get("Basic", "Proxy"), "force", "proxy persisted")
    Assert.Equal(store2.Get("Basic", "ShortPress"), "Send(^{Space})", "short press persisted")
    Assert.Equal(store2.Get("Basic", "PythonTimeout"), 20, "python timeout persisted")
    Assert.Equal(store2.Get("Basic", "Admin"), 1, "admin persisted")
    Assert.Equal(store2.Get("Basic", "StartUp"), 0, "startup persisted")
    Assert.Equal(store2.Get("Basic", "Language"), "en", "language persisted")
    Assert.Equal(store2.Get("Basic", "Theme"), "light", "theme persisted")
    Assert.Equal(store2.Get("Basic", "PanicHotkey"), "^!Esc", "panic hotkey persisted")
    Assert.Equal(store2.Get("Notify", "MsgLevel"), 3, "message level persisted")
    Assert.Equal(store2.Get("Trans", "SourceLanguage"), "ja", "source language persisted")
    Assert.Equal(store2.Get("Trans", "CacheSize"), 25, "cache size persisted")
    Assert.Equal(store2.Get("AI", "Model"), "qwen", "AI model persisted")
    Assert.Equal(store2.Get("AI", "MaxTurns"), 7, "AI max turns persisted")
    Assert.Equal(store2.Get("AI", "CacheSize"), 5, "AI cache persisted")
    Assert.Equal(store2.Get("AI", "Stream"), 0, "AI streaming preference persisted")
    Assert.Equal(store2.Get("AI", "WebSearch"), 0, "AI web-search preference persisted")
    aiEntries := store2.GetAiActions()
    Assert.Equal(aiEntries.Length, 2, "AI actions persisted")
    Assert.Equal(aiEntries[1]["Id"], "Review", "AI action order persisted")
    Assert.Equal(aiEntries[2]["Id"], "todo", "AI action id persisted")
    Assert.False(aiEntries[2]["Enabled"], "disabled AI action persisted")
    Assert.Equal(aiEntries[2]["Prompt"], "请提取待办", "AI action prompt persisted")
    Assert.Equal(aiEntries[1]["Model"], "deepseek-v4-pro", "AI action model override persisted")
    Assert.Equal(aiEntries[1]["MaxTokens"], "1200", "AI action max tokens persisted")
    Assert.Equal(aiEntries[1]["Temperature"], "0.2", "AI action temperature persisted")
    Assert.True(aiEntries[1]["Favorite"], "pinned AI action persisted")
    Assert.False(aiEntries[2]["Favorite"], "unpinned AI action persisted")
    Assert.Equal(store2.GetRaw("Switch", "NotePad"), "notepad.exe", "switch persisted")
    Assert.Equal(store2.Get("FileSearch", "Exclude"), "node_modules;keep", "file excludes persisted")
    Assert.Equal(store2.Get("FileSearch", "Dirs"), dir, "file index dirs persisted")
    Assert.Equal(store2.Get("ClipboardHistory", "Enabled"), 0, "clipboard feature switch persisted")
    Assert.Equal(store2.Get("ClipboardHistory", "Limit"), 37, "clipboard limit persisted")
    snippetEntries := store2.GetSnippets()
    Assert.Equal(snippetEntries.Length, 2, "snippets persisted")
    Assert.Equal(snippetEntries[1]["Id"], "Mail", "snippet order persisted")
    Assert.Equal(snippetEntries[1]["Text"], "hello\nworld {{date}}", "snippet newline encoded")
    Assert.False(snippetEntries[2]["Enabled"], "disabled snippet persisted")
    commandEntries := store2.GetCustomCommands()
    Assert.Equal(commandEntries.Length, 2, "custom commands persisted")
    Assert.Equal(commandEntries[1]["Program"], "notepad.exe", "custom command program persisted")
    Assert.Equal(commandEntries[1]["Arguments"], "C:\tmp\a b.txt", "custom command arguments persisted")
    Assert.True(commandEntries[1]["RunAsAdmin"], "custom command RunAsAdmin persisted")
    Assert.False(commandEntries[2]["Enabled"], "disabled custom command persisted")
    managedEntries := store2.GetManagedEntries()
    Assert.Equal(managedEntries.Length, 1, "managed entry persisted")
    Assert.Equal(managedEntries[1]["Name"], "Demo", "managed name persisted")

    exportPath := dir . "\export.ini"
    exported := model.Config().ExportTo(exportPath)
    Assert.True(exported.Ok, "export in-memory config")
    exportedText := FileRead(exportPath, "UTF-8")
    Assert.Contains(exportedText, "[Managed.Demo]", "export includes managed entry")
    Assert.Contains(exportedText, "DoubleTapMs=450", "export includes edited basic value")

    Assert.True(model.RemoveSection("Switch"), "remove section")
    Assert.True(model.Save().Ok, "save after remove")
    store3 := ConfigStore({Path: path, Explicit: true}, NullReporter())
    store3.Load()
    Assert.False(store3.GetSection("Switch").Has("NotePad"), "switch removed")

    try FileDelete(path)
    try FileDelete(exportPath)
    try DirDelete(dir, true)

    Assert.Done()
}
