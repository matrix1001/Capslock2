#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

UiDialogFocusState() {
    info := Buffer(72, 0)
    NumPut("UInt", info.Size, info, 0)
    if not DllCall("user32\GetGUIThreadInfo", "UInt", DllCall("GetCurrentThreadId", "UInt"),
        "Ptr", info.Ptr, "Int")
        return {Active: 0, Focus: 0}
    return {Active: NumGet(info, 8, "Ptr"), Focus: NumGet(info, 16, "Ptr")}
}
class UiDialogFocusCapture {
    SawDialog := false
    FocusText := ""
    FocusControl := 0
    Title := ""
    ExpectedText := ""
    Tasks := ""
    Attempts := 0
    Armed := false
    Inspect() {
        this.Attempts += 1
        state := UiDialogFocusState()
        if not state.Active or WinGetTitle("ahk_id " . state.Active) != this.Title {
            this.RetryOrClose(0)
            return
        }
        this.SawDialog := true
        if not state.Focus {
            this.RetryOrClose(state.Active)
            return
        }
        this.FocusControl := state.Focus
        this.FocusText := ControlGetText(state.Focus, "ahk_id " . state.Active)
        if (this.FocusText != this.ExpectedText) {
            this.RetryOrClose(state.Active)
            return
        }
        ; The timer can interrupt between Focus() and WinWaitClose(dialog.Hwnd).
        ; Let the main thread enter its wait loop before closing the window, so
        ; the following Gui.Hwnd access cannot hit an already destroyed window.
        if not this.Armed {
            this.Armed := true
            this.Tasks.After("ui.dialog.focus.probe", 80, this.CloseWhenWaiting.Bind(this))
        }
    }
    CloseWhenWaiting() {
        state := UiDialogFocusState()
        if state.Active and WinGetTitle("ahk_id " . state.Active) = this.Title
            PostMessage(0x0010, 0, 0, , "ahk_id " . state.Active)
    }
    RetryOrClose(activeHwnd) {
        if (this.Attempts < 30 and IsObject(this.Tasks)) {
            this.Tasks.After("ui.dialog.focus.probe", 50, this.Inspect.Bind(this))
            return
        }
        ; Never hang a blocking dialog if the expected window fails to appear.
        if activeHwnd {
            PostMessage(0x0010, 0, 0, , "ahk_id " . activeHwnd)
            return
        }
        for candidate in WinGetList("ahk_pid " . DllCall("GetCurrentProcessId", "UInt")) {
            if WinGetTitle("ahk_id " . candidate) = this.Title
                PostMessage(0x0010, 0, 0, , "ahk_id " . candidate)
        }
    }
}
UiDialogFocusInspect(tasks, capture, title, expectedText) {
    capture.Tasks := tasks
    capture.Title := title
    capture.ExpectedText := expectedText
    tasks.After("ui.dialog.focus.probe", 200, capture.Inspect.Bind(capture))
}
TestMain() {
    Assert.Begin()
    Strings.Init("zh")
    UiTheme.Apply("dark")
    focusTasks := TaskHost((msg) => FileAppend("UI dialog task failed: " . msg . "`n", "*"))

    ; Destructive confirmations choose No by default, so a stray Enter cannot
    ; discard or overwrite data.
    noCapture := UiDialogFocusCapture()
    UiDialogFocusInspect(focusTasks, noCapture, "默认否", Strings.T("否"))
    noResult := UiDialog.Confirm("危险操作测试", "默认否", 0, false)
    Assert.True(noCapture.SawDialog, "confirmation dialog opened")
    Assert.Equal(noCapture.FocusText, Strings.T("否"), "destructive confirmation defaults focus to No")
    Assert.False(noResult, "closing the default-No confirmation returns false")

    ; Ordinary confirmations retain the explicit Yes default.
    yesCapture := UiDialogFocusCapture()
    UiDialogFocusInspect(focusTasks, yesCapture, "默认是", Strings.T("是"))
    yesResult := UiDialog.Confirm("普通确认测试", "默认是", 0, true)
    Assert.True(yesCapture.SawDialog, "ordinary confirmation dialog opened")
    Assert.Equal(yesCapture.FocusText, Strings.T("是"), "ordinary confirmation defaults focus to Yes")
    Assert.False(yesResult, "closing the default-Yes confirmation still returns false")

    ; Input opens with focus in its value Edit and its initial text selected.
    inputCapture := UiDialogFocusCapture()
    UiDialogFocusInspect(focusTasks, inputCapture, "输入焦点", "初始文本")
    inputResult := UiDialog.Input("输入测试", "输入焦点", "初始文本", 0)
    Assert.True(inputCapture.SawDialog, "input dialog opened")
    Assert.Equal(inputCapture.FocusText, "初始文本", "input dialog focuses the value Edit")
    Assert.False(inputResult.Ok, "closing the input dialog returns Ok false")

    ; Switching back from a modal confirmation returns focus to the owner's
    ; exact control, so keyboard users do not lose their place.
    ownerGui := Gui("+AlwaysOnTop", "ui dialog owner focus")
    ownerEdit := ownerGui.Add("Edit", "x10 y10 w220", "owner text")
    ownerGui.Show("x80 y80 w260 h70")
    ownerEdit.Focus()
    beforeState := UiDialogFocusState()
    beforeFocus := beforeState.Focus
    Assert.True(beforeState.Active = ownerGui.Hwnd and beforeFocus != 0,
        "owner Edit is active before the confirmation")
    ownerCapture := UiDialogFocusCapture()
    UiDialogFocusInspect(focusTasks, ownerCapture, "owner", Strings.T("否"))
    ownerResult := UiDialog.Confirm("Owner 焦点测试", "owner", ownerGui.Hwnd, false)
    Sleep(60)
    afterState := UiDialogFocusState()
    Assert.Equal(ownerCapture.FocusText, Strings.T("否"), "owned confirmation also defaults to No")
    Assert.False(ownerResult, "owned confirmation closes without accepting")
    Assert.True(afterState.Active = ownerGui.Hwnd and afterState.Focus = beforeFocus,
        "focus returns to the owner's previous control")
    ownerGui.Destroy()

    focusTasks.CancelAll()
    Assert.Done()
}
TestMain()
