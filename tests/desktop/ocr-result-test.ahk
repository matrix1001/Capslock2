#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class OcrResultSmokeHotkeys {
    Bound := Map()
    TempBind(key, fn) {
        this.Bound[StrLower(key)] := fn
    }
    TempUnbind(key) {
        if this.Bound.Has(StrLower(key))
            this.Bound.Delete(StrLower(key))
    }
}
class OcrResultSmokeReporter {
    Records := []
    Info(msg) {
        this.Records.Push("I:" . msg)
    }
    Warn(msg, context := "") {
        this.Records.Push("W:" . msg)
    }
    Log(level, msg, context := "") {
    }
}
class OcrResultSmokeService {
    Calls := 0
    Callback := ""
    CancelCalls := 0
    Recognize(image, onDone) {
        image.Destroy()
        this.Calls += 1
        this.Callback := onDone
        return true
    }
    Cancel() {
        this.CancelCalls += 1
    }
}
MakeOcrOutcome(text, source := "cloud", fallback := false) {
    return {Ok: true, Text: text, Source: source, Truncated: false,
        Fallback: fallback, CloudError: ""}
}
TestMain() {
    Assert.Begin()
    Strings.Init("zh")
    oldClip := ClipboardAll()
    A_Clipboard := "before-ocr-sentinel"
    hotkeysFake := OcrResultSmokeHotkeys()
    uiReporter := OcrResultSmokeReporter()
    ocrFake := OcrResultSmokeService()
    ScreenshotOverlay.Start(hotkeysFake, uiReporter, ocrFake)
    if not IsObject(ScreenshotOverlay._current)
        ExitApp(2)
    uiSmoke := ScreenshotOverlay._current
    Sleep(80)
    uiSmoke._selection := {X: 400, Y: 240, W: 420, H: 260}
    uiSmoke._hasSelection := true
    uiSmoke._UpdateVisual()
    uiSmoke._UpdateInfo()
    Sleep(80)

    ScreenshotOverlay._OnBaseClick("left", uiSmoke._ocrButton.Hwnd)
    Assert.True(uiSmoke._ocrBusy, "OCR click enters busy state")
    Assert.Equal(uiSmoke._infoHint.Value, "正在识别文字… · Esc 取消识别", "busy hint asks Esc to cancel OCR")
    uiSmoke._Escape()
    Assert.True(IsObject(ScreenshotOverlay._current) and not uiSmoke._closed, "Esc during OCR keeps the screenshot")
    Assert.False(uiSmoke._ocrBusy, "Esc aborts OCR busy state")
    Assert.Equal(ocrFake.CancelCalls, 1, "Esc cancels the OCR request")
    Assert.Equal(A_Clipboard, "before-ocr-sentinel", "cancelling OCR does not touch clipboard")
    ScreenshotOverlay._OnBaseClick("left", uiSmoke._ocrButton.Hwnd)
    ScreenshotOverlay._OnBaseClick("left", uiSmoke._cancelButton.Hwnd)
    Assert.False(uiSmoke._ocrBusy, "cancel button aborts OCR busy state")
    Assert.True(IsObject(ScreenshotOverlay._current) and not uiSmoke._closed,
        "cancel button during OCR keeps the screenshot selection")
    Assert.Equal(ocrFake.CancelCalls, 2, "cancel button also aborts the OCR request")

    ScreenshotOverlay._OnBaseClick("left", uiSmoke._ocrButton.Hwnd)
    ocrFake.Callback.Call(MakeOcrOutcome("第一行`n第二行"))
    Sleep(120)
    Assert.True(uiSmoke._ocrResultOpen, "successful OCR opens the result card")
    Assert.True(IsObject(ScreenshotOverlay._current) and not uiSmoke._closed,
        "successful OCR keeps the screenshot session")
    Assert.Equal(A_Clipboard, "before-ocr-sentinel", "showing OCR result does not copy anything")
    Assert.Equal(uiSmoke._ocrResultEdit.Value, "第一行`n第二行", "editable result holds recognized text")
    Assert.True(not uiSmoke._infoShown, "main toolbar is hidden while result card is open")
    Assert.True(InStr(uiSmoke._ocrResultStatus.Value, "尚未复制") > 0, "result starts as not copied")
    uiSmoke._ocrResultGui.GetPos(&shortResX, &shortResY, &shortResW, &shortResH)
    Assert.True(shortResH < Round(360 * (A_ScreenDPI / 96)),
        "short OCR text shrinks the result card height")
    Assert.True(hotkeysFake.Bound.Count = 3 and hotkeysFake.Bound.Has("$esc")
        and hotkeysFake.Bound.Has("$^+c") and hotkeysFake.Bound.Has("$^enter"),
        "OCR result shortcuts remain while editing the OCR result")
    uiSmoke._ocrResultEdit.Value := "改过的文字"
    if InStr(uiSmoke._ocrResultStatus.Value, "已修改") = 0
        uiSmoke._OnOcrResultEditChanged()
    Assert.True(InStr(uiSmoke._ocrResultStatus.Value, "已修改，尚未复制") > 0,
        "editing marks the text as modified and not copied")

    uiSmoke._ToggleOcrPreview()
    Assert.True(uiSmoke._ocrResultShowingImage, "view original shows the preview")
    Assert.True(not uiSmoke._ocrResultEdit.Visible, "text area is hidden while previewing original")
    Assert.Equal(uiSmoke._ocrResultViewButton.Text, "返回文字", "view button changes to back to text")
    uiSmoke._ToggleOcrPreview()
    Assert.False(uiSmoke._ocrResultShowingImage, "preview can be closed")

    probeReturn := ScreenshotOverlay._OnBaseClick("left", uiSmoke._ocrResultCopyAllButton.Hwnd)
    Assert.Equal(probeReturn, "", "result button click passes through the screenshot click hook")
    DllCall("user32\PostMessageW", "Ptr", uiSmoke._ocrResultCopyAllButton.Hwnd, "UInt", 0x00F5,
        "Ptr", 0, "Ptr", 0, "Ptr")
    Sleep(200)
    Assert.False(uiSmoke._ocrResultOpen, "copy all closes the result card")
    Assert.True(IsObject(ScreenshotOverlay._current) and not uiSmoke._closed,
        "copy all returns to the screenshot, not exit it")
    Assert.Equal(A_Clipboard, "改过的文字", "copy all copies the edited text")
    Assert.True(uiSmoke._infoShown, "main toolbar returns after the result card closes")
    Assert.True(hotkeysFake.Bound.Has("$enter") and hotkeysFake.Bound.Has("$^c"),
        "screenshot hotkeys are restored after the result card closes")
    uiSmoke._Escape()
    Assert.False(IsObject(ScreenshotOverlay._current), "Esc from selection still exits the screenshot")
    Assert.Equal(A_Clipboard, "改过的文字", "exiting screenshot preserves copied OCR text")

    ; Close result without copying; clipboard and screenshot must stay intact.
    ScreenshotOverlay.Start(hotkeysFake, uiReporter, ocrFake)
    uiSmoke := ScreenshotOverlay._current
    Sleep(50)
    uiSmoke._selection := {X: 400, Y: 240, W: 420, H: 260}
    uiSmoke._hasSelection := true
    uiSmoke._UpdateVisual()
    uiSmoke._UpdateInfo()
    ScreenshotOverlay._OnBaseClick("left", uiSmoke._ocrButton.Hwnd)
    ocrFake.Callback.Call(MakeOcrOutcome("关闭测试"))
    Sleep(100)
    uiSmoke._Escape()
    Assert.False(uiSmoke._ocrResultOpen, "Esc closes the OCR result card")
    Assert.True(IsObject(ScreenshotOverlay._current) and not uiSmoke._closed,
        "closing result returns to the screenshot")
    Assert.Equal(A_Clipboard, "改过的文字", "closing result does not touch clipboard")
    Assert.True(uiSmoke._infoShown, "toolbar returns after Esc closes the result card")

    ; Copy selection: select the first six ASCII characters of a mixed text.
    ScreenshotOverlay._OnBaseClick("left", uiSmoke._ocrButton.Hwnd)
    ocrFake.Callback.Call(MakeOcrOutcome("abcdef`n第二行"))
    Sleep(100)
    DllCall("user32\SendMessageW", "Ptr", uiSmoke._ocrResultEdit.Hwnd, "UInt", 0x00B1,
        "Ptr", 0, "Ptr", 6, "Ptr")
    uiSmoke._CopyOcrSelection()
    Assert.Equal(A_Clipboard, "abcdef", "copy selection copies only the selected range")
    Assert.True(IsObject(ScreenshotOverlay._current) and not uiSmoke._closed,
        "copy selection returns to the screenshot")
    uiSmoke.Cancel()
    Sleep(80)

    A_Clipboard := oldClip
    Assert.Done()
}
TestMain()
