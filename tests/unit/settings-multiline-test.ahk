#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class SettingsMultilineTestReporter {
    Info(msg) => 0
    Warn(msg, context := "") => 0
    Log(level, msg, context := "") {
    }
}
SettingsMultilineFindDialog(title) {
    for hwnd in WinGetList("ahk_pid " . DllCall("GetCurrentProcessId", "UInt")) {
        if WinGetTitle("ahk_id " . hwnd) = title
            return hwnd
    }
    return 0
}
SettingsMultilineInspectDialog(title) {
    hwnd := SettingsMultilineFindDialog(title)
    Assert.True(hwnd != 0, title . " dialog opens")
    multilineCount := 0
    allWantReturn := true
    if hwnd {
        for ctrlHwnd in WinGetControlsHwnd("ahk_id " . hwnd) {
            if WinGetClass("ahk_id " . ctrlHwnd) != "Edit"
                continue
            style := DllCall("user32\GetWindowLongPtrW", "Ptr", ctrlHwnd, "Int", -16, "Ptr")
            if (style & 0x4) {
                multilineCount += 1
                if not (style & 0x1000)
                    allWantReturn := false
            }
        }
    }
    Assert.Equal(multilineCount, 1, title . " dialog has one multiline Edit")
    Assert.True(allWantReturn, title . " multiline Edit accepts Enter newlines")
    return hwnd
}
SettingsMultilineCloseDialog(hwnd) {
    if not hwnd
        return
    try PostMessage(0x0010, 0, 0, , "ahk_id " . hwnd)
    Sleep(80)
    if WinExist("ahk_id " . hwnd) {
        try GuiFromHwnd(hwnd).Destroy()
        Sleep(40)
    }
}
SettingsMultilineClickCancel(hwnd) {
    for ctrlHwnd in WinGetControlsHwnd("ahk_id " . hwnd) {
        if WinGetClass("ahk_id " . ctrlHwnd) = "Button"
            and ControlGetText(ctrlHwnd, "ahk_id " . hwnd) = Strings.T("取消") {
            PostMessage(0x00F5, 0, 0, , "ahk_id " . ctrlHwnd)
            Sleep(120)
            return true
        }
    }
    return false
}
TestMain() {
    Assert.Begin()
    Strings.Init("zh")
    UiTheme.Apply("dark")
    tempDir := EnvGet("TEMP") . "\capslock2-multiline-test-" . Random(100000, 999999)
    DirCreate(tempDir)
    store := ConfigStore({Path: tempDir . "\Settings.ini", Explicit: true},
        SettingsMultilineTestReporter())
    store.Load()
    ui := SettingsGui(SettingsModel(store, AdapterRegistry(), WindowService()),
        Map("reload", (*) => true, "reloadScript", (*) => true),
        SettingsMultilineTestReporter())
    ui.Show(true)
    Sleep(200)
    settingsHwnd := ui._gui.Hwnd

    ui._SelectPage(6)
    ui._AiDialog(0)
    Sleep(160)
    Assert.False(DllCall("user32\IsWindowEnabled", "Ptr", settingsHwnd, "Int"),
        "AI dialog disables the settings owner")
    aiDialog := SettingsMultilineInspectDialog(Strings.T("AI 动作"))
    Assert.True(SettingsMultilineClickCancel(aiDialog), "AI dialog Cancel button is clickable")
    Assert.False(WinExist("ahk_id " . aiDialog), "AI dialog closes from its Cancel button")
    Assert.True(DllCall("user32\IsWindowEnabled", "Ptr", settingsHwnd, "Int"),
        "closing the AI dialog re-enables the settings owner")

    ui._SelectPage(7)
    ui._SnippetDialog(0)
    Sleep(160)
    Assert.False(DllCall("user32\IsWindowEnabled", "Ptr", settingsHwnd, "Int"),
        "snippet dialog disables the settings owner")
    snippetDialog := SettingsMultilineInspectDialog(Strings.T("文本片段"))
    SettingsMultilineCloseDialog(snippetDialog)
    Assert.True(DllCall("user32\IsWindowEnabled", "Ptr", settingsHwnd, "Int"),
        "closing the snippet dialog re-enables the settings owner")

    ui._SwitchDialog("", "", "", (*) => 0)
    Sleep(160)
    Assert.False(DllCall("user32\IsWindowEnabled", "Ptr", settingsHwnd, "Int"),
        "switch dialog disables the settings owner")
    switchDialog := SettingsMultilineInspectDialog(Strings.T("编辑窗口条目"))
    SettingsMultilineCloseDialog(switchDialog)
    Assert.True(DllCall("user32\IsWindowEnabled", "Ptr", settingsHwnd, "Int"),
        "closing the switch dialog re-enables the settings owner")

    try ui._gui.Destroy()
    try DirDelete(tempDir, true)
    Assert.Done()
}
TestMain()
