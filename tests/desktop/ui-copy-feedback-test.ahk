#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class CopyFeedbackTestHotkeys {
    TempBind(key, fn) {
    }
    TempUnbind(key) {
    }
}
TestMain() {
    Assert.Begin()
    Strings.Init("zh")
    UiTheme.Apply("dark")
    oldClip := ClipboardAll()
    feedbackTasks := TaskHost((msg) => FileAppend("copy feedback task failed: " . msg . "`n", "*"))
    popup := ResultPopup(feedbackTasks, CopyFeedbackTestHotkeys())
    holder := Gui("-Caption")
    copyBtn := holder.Add("Text", "x0 y0 w100 h30", Strings.T("复制"))
    popup._text := "copy feedback probe"
    popup._Copy(copyBtn)
    Assert.Equal(copyBtn.Value, Strings.T("已复制"), "translation copy shows text feedback")
    Assert.True(feedbackTasks.Has("popup.copy"), "copy feedback schedules its reset")
    ResetDeadline := A_TickCount + 2000
    while (copyBtn.Value = Strings.T("已复制") and A_TickCount < ResetDeadline)
        Sleep(20)
    Assert.Equal(copyBtn.Value, Strings.T("复制"), "translation copy label resets")
    holder.Destroy()
    feedbackTasks.CancelAll()
    A_Clipboard := oldClip
    Assert.Done()
}
TestMain()
