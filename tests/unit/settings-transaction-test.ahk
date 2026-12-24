#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class SettingsTransactionDummyApp {
}

TestMain()
TestMain() {
    Assert.Begin()
    Strings.Init("zh")
    UiTheme.Apply("dark")

    tmpDir := A_Temp . "\capslock2-settings-tx-" . Random(100000, 999999)
    DirCreate(tmpDir)
    cfgPath := tmpDir . "\Settings.ini"
    store := ConfigStore({Path: cfgPath, Explicit: true}, NullReporter())
    store.Load()
    originalDoubleTap := store.Get("Basic", "DoubleTapMs")
    Assert.Equal(originalDoubleTap, 300, "transaction test starts with default threshold")

    ; A draft copy and the live store must not share editable maps.
    draft := store.Clone()
    draft.Set("Basic", "DoubleTapMs", 999)
    draft.Replace("Switch", Map("DraftOnly", "calc.exe"))
    Assert.Equal(store.Get("Basic", "DoubleTapMs"), originalDoubleTap,
        "draft change does not affect the live store")
    Assert.False(store.GetSection("Switch").Has("DraftOnly"),
        "draft section replacement does not affect the live store")

    registry := AdapterRegistry()
    RegisterBuiltinAdapters(registry, SettingsTransactionDummyApp())
    commands := Map("reload", (*) => true, "reloadScript", (*) => true)
    ui := SettingsGui(SettingsModel(store, registry, WindowService()), commands,
        NullReporter())
    ui.Show(true)
    ; Build the Switch page and make its validation fail after Basic would apply.
    ui._SelectPage(3)
    ui._switchList.Add(, "Duplicate", "notepad.exe")
    ui._switchList.Add(, "duplicate", "calc.exe")
    ui._basic.DoubleTap.Value := "350"
    beforeText := FileRead(cfgPath, "UTF-8-RAW")

    accepted := ui._OnSave()
    Assert.False(accepted, "invalid Switch rejects the save")
    Assert.Contains(ui._statusText.Value, "未保存", "failed validation is reported")
    Assert.Equal(store.Get("Basic", "DoubleTapMs"), originalDoubleTap,
        "failed validation leaves the live threshold unchanged")
    Assert.Equal(FileRead(cfgPath, "UTF-8-RAW"), beforeText,
        "failed validation leaves the config file unchanged")
    Assert.False(FileExist(cfgPath . ".bak"), "failed validation never starts a backup save")

    ; A later unrelated save (the tray does this for startup/message changes)
    ; must not carry the discarded Basic edit along with it.
    store.Set("Notify", "MsgLevel", 2)
    Assert.True(store.Save().Ok, "unrelated live save succeeds")
    Assert.Equal(store.Get("Basic", "DoubleTapMs"), originalDoubleTap,
        "unrelated live save keeps the old threshold in memory")
    Assert.False(InStr(FileRead(cfgPath, "UTF-8-RAW"), "DoubleTapMs=350") > 0,
        "unrelated live save does not persist discarded edits")
    try ui._gui.Destroy()

    ; A normal save commits the validated draft and leaves the live store in step
    ; even when the command layer does not re-read the file in this unit test.
    ui2 := SettingsGui(SettingsModel(store, registry, WindowService()), commands,
        NullReporter())
    ui2.Show(true)
    ui2._SelectPage(5)
    ui2._transControls.OcrEngine.Choose(2)
    ui2._transControls.OcrLanguage.Choose(3)
    ui2._basic.DoubleTap.Value := "350"
    Assert.True(IsObject(ui2._basic.Checkboxes["ShowCapsHud"]), "settings exposes the HUD checkbox")
    ui2._basic.Checkboxes["ShowCapsHud"].Value := 0
    Assert.True(ui2._OnSave(), "valid save succeeds")
    Assert.Equal(store.Get("Basic", "DoubleTapMs"), 350,
        "successful save adopts the draft into the live store")
    Assert.Contains(FileRead(cfgPath, "UTF-8-RAW"), "DoubleTapMs=350",
        "successful save writes the new value")
    Assert.Equal(store.Get("OCR", "Engine"), "cloud", "saved OCR engine reaches the live config")
    Assert.Equal(store.Get("OCR", "Language"), "en-US", "saved OCR language reaches the live config")
    Assert.Equal(store.Get("Basic", "ShowCapsHud"), 0, "saved HUD toggle reaches the live config")
    Assert.Contains(FileRead(cfgPath, "UTF-8-RAW"), "ShowCapsHud=0", "HUD toggle is written to the config")
    Assert.Equal(ui2._statusText.Value, "已保存", "successful save is reported")
    Assert.False(ui2._dirty, "successful save clears the dirty state")
    try ui2._gui.Destroy()

    try DirDelete(tmpDir, true)
    Assert.Done()
}
