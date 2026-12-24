#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\version.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\text.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\core\layers.ahk
#Include ..\..\lib\core\keymap.ahk
#Include ..\..\lib\vendor\json.ahk
#Include ..\..\lib\core\json.ahk
#Include ..\..\lib\services\config_store.ahk
#Include ..\..\lib\services\config_compare.ahk
#Include ..\..\lib\services\ai.ahk
#Include ..\..\lib\services\launcher_shortcuts.ahk
#Include ..\..\lib\ui\ui_theme.ahk
#Include ..\..\lib\ui\ui_placement.ahk
#Include ..\..\lib\ui\ui_text.ahk
#Include ..\..\lib\ui\ui_motion.ahk
#Include ..\..\lib\ui\ui_skin.ahk
#Include ..\..\lib\ui\ui_dark.ahk
#Include ..\..\lib\ui\keymap_dialog.ahk
#Include ..\..\lib\ui\settings_gui.ahk
#Include ..\lib\assert.ahk

class FakeDdl {
    Text := ""
    Value := 0
    __New(textValue, indexValue := 1) {
        this.Text := textValue
        this.Value := indexValue
    }
}

class FakeStore {
    _refuse := false
    __New(refuse) {
        this._refuse := refuse
    }
    RefuseWrite() => this._refuse
}

TestMain()
TestMain() {
    Assert.Begin()

    ; Proxy/MsgLevel are DropDownLists filled with Choose(index), so the stored
    ; value comes from the 1-based index, never from the (translated) display
    ; text. LayerName stays a plain display helper.
    Assert.Equal(SettingsGui.ProxyMode(FakeDdl("不使用", 1)), "", "proxy off")
    Assert.Equal(SettingsGui.ProxyMode(FakeDdl("系统", 2)), "system", "proxy system")
    Assert.Equal(SettingsGui.ProxyMode(FakeDdl("强制", 3)), "force", "proxy force")
    Assert.Equal(SettingsGui.MsgLevel(FakeDdl("调试（全部）", 1)), 0, "level debug")
    Assert.Equal(SettingsGui.MsgLevel(FakeDdl("普通", 2)), 1, "level normal")
    Assert.Equal(SettingsGui.MsgLevel(FakeDdl("仅警告", 3)), 2, "level warn")
    Assert.Equal(SettingsGui.MsgLevel(FakeDdl("禁用", 4)), 3, "level disable")
    Assert.Equal(SettingsGui.LayerName(FakeDdl("Keymap_code")), "Keymap_code", "layer text")

    ; Regression: a language switch between Show() and Save() leaves the old
    ; labels in the controls. Reading the text would mis-map them (Proxy=force,
    ; MsgLevel=Normal); the index must win.
    Strings.Init("en")
    Assert.Equal(SettingsGui.ProxyMode(FakeDdl("系统", 2)), "system", "stale zh label still maps by index")
    Assert.Equal(SettingsGui.MsgLevel(FakeDdl("仅警告", 3)), 2, "stale zh level still maps by index")
    Strings.Init("zh")

    ; Language uses the same index rule so the translated labels cannot change
    ; the stored value.
    Assert.Equal(SettingsGui.LanguageMode(FakeDdl("跟随系统", 1)), "auto", "language auto")
    Assert.Equal(SettingsGui.LanguageMode(FakeDdl("中文", 2)), "zh", "language zh")
    Assert.Equal(SettingsGui.LanguageMode(FakeDdl("English", 3)), "en", "language en")
    Assert.Equal(SettingsGui.LanguageIndex("auto"), 1, "language index auto")
    Assert.Equal(SettingsGui.LanguageIndex("zh"), 2, "language index zh")
    Assert.Equal(SettingsGui.LanguageIndex("en"), 3, "language index en")
    Strings.Init("en")
    Assert.Equal(SettingsGui.LanguageMode(FakeDdl("中文", 3)), "en", "stale language label maps by index")
    Strings.Init("zh")

    ; OCR engine and language are translatable DropDownLists too; values are
    ; mapped by index so a language switch cannot change what gets saved.
    Assert.Equal(SettingsGui.OcrEngineMode(FakeDdl("仅本机（不上传）", 1)), "local", "OCR local engine")
    Assert.Equal(SettingsGui.OcrEngineMode(FakeDdl("DeepSeek 云端 OCR", 2)), "cloud", "OCR cloud engine")
    Assert.Equal(SettingsGui.OcrEngineIndex("local"), 1, "OCR local index")
    Assert.Equal(SettingsGui.OcrEngineIndex("cloud"), 2, "OCR cloud index")
    Assert.Equal(SettingsGui.OcrLanguageMode(FakeDdl("跟随界面语言", 1)), "auto", "OCR language auto")
    Assert.Equal(SettingsGui.OcrLanguageMode(FakeDdl("简体中文", 2)), "zh-Hans-CN", "OCR language zh")
    Assert.Equal(SettingsGui.OcrLanguageMode(FakeDdl("English", 3)), "en-US", "OCR language en")
    Assert.Equal(SettingsGui.OcrLanguageIndex("auto"), 1, "OCR language auto index")
    Assert.Equal(SettingsGui.OcrLanguageIndex("zh-Hans-CN"), 2, "OCR language zh index")
    Assert.Equal(SettingsGui.OcrLanguageIndex("en-US"), 3, "OCR language en index")
    Strings.Init("en")
    Assert.Equal(SettingsGui.OcrEngineMode(FakeDdl("DeepSeek 云端 OCR", 2)), "cloud",
        "stale OCR engine label still maps by index")
    Assert.Equal(SettingsGui.OcrLanguageMode(FakeDdl("简体中文", 2)), "zh-Hans-CN",
        "stale OCR language label still maps by index")
    Strings.Init("zh")

    ; Panic presets: index maps to a fixed hotkey string; a custom INI value has
    ; no preset index (the GUI appends it as an extra entry).
    Assert.Equal(SettingsGui.PanicIndex("^!+Esc"), 1, "panic default index")
    Assert.Equal(SettingsGui.PanicIndex("^!Esc"), 2, "panic alt index")
    Assert.Equal(SettingsGui.PanicIndex("^+Esc"), 3, "panic ctrl-shift index")
    Assert.Equal(SettingsGui.PanicIndex(""), 4, "panic disabled index")
    Assert.Equal(SettingsGui.PanicIndex("^!+F24"), 0, "custom panic key has no preset index")
    Assert.Equal(SettingsGui.PanicMode(FakeDdl("Ctrl+Alt+Esc", 2)), "^!Esc", "panic mode by index")
    Assert.Equal(SettingsGui.PanicMode(FakeDdl("禁用", 4)), "", "panic disabled")

    ; Import writes the file outside ConfigStore, so it must refuse when the
    ; active config is read-only for the same reasons Save() would.
    Assert.True(InStr(SettingsGui.ImportBlockedReason(FakeStore(true)), "只读") > 0, "read-only config blocks import")
    Assert.Equal(SettingsGui.ImportBlockedReason(FakeStore(false)), "", "writable config allows import")

    ; External-change detection compares file content, so it works while
    ; SettingMonitor is off and for same-second rewrites.
    changePath := A_Temp . "\capslock2-change-" . Random(100000, 999999) . ".ini"
    FileAppend("StartUp=0`n", changePath, "UTF-8-RAW")
    snapshot := FileRead(changePath, "UTF-8-RAW")
    Assert.False(SettingsGui.ConfigChanged(changePath, snapshot), "unchanged config is not external")
    try FileDelete(changePath)
    FileAppend("StartUp=1`n", changePath, "UTF-8-RAW")
    Assert.True(SettingsGui.ConfigChanged(changePath, snapshot), "same-second rewrite is detected")
    Assert.False(SettingsGui.ConfigChanged(changePath, FileRead(changePath, "UTF-8-RAW")), "fresh snapshot matches")
    try FileDelete(changePath)
    Assert.True(SettingsGui.ConfigChanged(changePath, snapshot), "deleted config counts as changed")
    Assert.False(SettingsGui.ConfigChanged(changePath, ""), "missing from the start is not a change")

    Assert.Done()
}
