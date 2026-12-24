#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class ScreenshotAiTestHotkeys {
    Bound := Map()
    TempBind(key, fn) {
        this.Bound[StrLower(key)] := fn
    }
    TempUnbind(key) {
        if this.Bound.Has(StrLower(key))
            this.Bound.Delete(StrLower(key))
    }
}
class ScreenshotAiTestReporter {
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
class ScreenshotAiTestOcr {
    Callback := ""
    Recognize(image, onDone) {
        image.Destroy()
        this.Callback := onDone
        return true
    }
    Cancel() {
    }
}
class ScreenshotAiTestStub {
    Calls := 0
    Context := ""
    Closed := ""
    Start(context, onClosed) {
        this.Calls += 1
        this.Context := context
        this.Closed := onClosed
        return true
    }
}
class ScreenshotAiTestFailStub {
    Calls := 0
    Start(context, onClosed) {
        this.Calls += 1
        return false
    }
}
ScreenshotAiWindowVisible(hwnd) {
    return DllCall("user32\IsWindowVisible", "Ptr", hwnd, "Int")
}
TestMain() {
    Assert.Begin()
    Strings.Init("zh")
    oldClip := ClipboardAll()

    ; Image context from the screenshot toolbar.
    hotkeys := ScreenshotAiTestHotkeys()
    shotReporter := ScreenshotAiTestReporter()
    shotOcrService := ScreenshotAiTestOcr()
    aiStub := ScreenshotAiTestStub()
    ScreenshotOverlay.Start(hotkeys, shotReporter, shotOcrService, aiStub.Start.Bind(aiStub))
    if not IsObject(ScreenshotOverlay._current)
        ExitApp(2)
    ui := ScreenshotOverlay._current
    Sleep(60)
    ui._selection := {X: 400, Y: 240, W: 420, H: 260}
    ui._hasSelection := true
    ui._UpdateVisual()
    ui._UpdateInfo()
    Sleep(60)
    Assert.True(ui._aiButton.Enabled, "toolbar AI is enabled with a selection")
    ScreenshotOverlay._OnBaseClick("left", ui._aiButton.Hwnd)
    Assert.Equal(aiStub.Calls, 1, "toolbar AI calls the AI start entry")
    Assert.Equal(aiStub.Context["Kind"], "image", "toolbar AI uses image context")
    Assert.Equal(aiStub.Context["Width"], 420, "image context carries crop width")
    Assert.Equal(aiStub.Context["Height"], 260, "image context carries crop height")
    Assert.Equal(SubStr(aiStub.Context["DataUrl"], 1, 22), "data:image/png;base64,",
        "image context uses a PNG data URL")
    Assert.True(ui._aiOpen, "screenshot AI marks its overlay state")
    Assert.Equal(ui._aiReturnLayer, "selection", "toolbar AI remembers the selection layer")
    Assert.False(ui._infoShown, "toolbar hides while AI is open")
    Assert.Equal(hotkeys.Bound.Count, 0, "screenshot hotkeys are released while AI is open")
    Assert.False(ScreenshotAiWindowVisible(ui._handleGuis[1].Hwnd), "selection handles hide during AI")
    aiStub.Closed.Call()
    Assert.False(ui._aiOpen, "closing AI clears overlay AI state")
    Assert.True(IsObject(ScreenshotOverlay._current) and not ui._closed,
        "closing AI returns to the live screenshot")
    Assert.True(ui._infoShown, "toolbar returns after screenshot AI closes")
    Assert.True(hotkeys.Bound.Has("$enter") and hotkeys.Bound.Has("$esc"),
        "screenshot hotkeys return after AI closes")
    Assert.True(ScreenshotAiWindowVisible(ui._handleGuis[1].Hwnd), "handles return after AI closes")
    ui.Cancel()
    Sleep(60)

    ; Failed AI start restores the selection layer.
    failHotkeys := ScreenshotAiTestHotkeys()
    failStub := ScreenshotAiTestFailStub()
    ScreenshotOverlay.Start(failHotkeys, ScreenshotAiTestReporter(), ScreenshotAiTestOcr(),
        failStub.Start.Bind(failStub))
    ui := ScreenshotOverlay._current
    Sleep(50)
    ui._selection := {X: 300, Y: 200, W: 240, H: 160}
    ui._hasSelection := true
    ui._UpdateVisual()
    ui._UpdateInfo()
    ScreenshotOverlay._OnBaseClick("left", ui._aiButton.Hwnd)
    Assert.Equal(failStub.Calls, 1, "failed AI entry was called")
    Assert.False(ui._aiOpen, "failed AI start does not leave AI state open")
    Assert.True(IsObject(ScreenshotOverlay._current) and ui._infoShown,
        "failed AI start restores the screenshot toolbar")
    Assert.True(failHotkeys.Bound.Has("$enter"), "failed AI start restores screenshot hotkeys")
    ui.Cancel()
    Sleep(60)

    ; OCR result context from the result card's Ask AI button.
    ocrHotkeys := ScreenshotAiTestHotkeys()
    ocrReporter := ScreenshotAiTestReporter()
    ocrFake := ScreenshotAiTestOcr()
    ocrAiStub := ScreenshotAiTestStub()
    ScreenshotOverlay.Start(ocrHotkeys, ocrReporter, ocrFake, ocrAiStub.Start.Bind(ocrAiStub))
    ui := ScreenshotOverlay._current
    Sleep(50)
    ui._selection := {X: 400, Y: 240, W: 420, H: 260}
    ui._hasSelection := true
    ui._UpdateVisual()
    ui._UpdateInfo()
    ScreenshotOverlay._OnBaseClick("left", ui._ocrButton.Hwnd)
    ocrFake.Callback.Call({Ok: true, Text: "第一版 OCR 文本", Source: "cloud",
        Truncated: false, Fallback: false, CloudError: ""})
    Sleep(100)
    Assert.True(ui._ocrResultOpen, "OCR result card is open before Ask AI")
    Assert.True(ui._ocrResultAskAiButton.Enabled, "Ask AI is enabled inside an OCR result")
    ui._ocrResultEdit.Value := "编辑后的文字"
    if not ui._ocrResultDirty
        ui._OnOcrResultEditChanged()
    Assert.True(ui._ocrResultDirty, "test editing marks OCR text as edited")
    DllCall("user32\PostMessageW", "Ptr", ui._ocrResultAskAiButton.Hwnd, "UInt", 0x00F5,
        "Ptr", 0, "Ptr", 0, "Ptr")
    Sleep(120)
    Assert.Equal(ocrAiStub.Calls, 1, "Ask AI button actually starts the AI entry")
    Assert.Equal(ocrAiStub.Context["Kind"], "ocr", "OCR result AI uses text context")
    Assert.Equal(ocrAiStub.Context["Text"], "编辑后的文字", "Ask AI sends the edited text")
    Assert.True(ocrAiStub.Context["Edited"], "OCR context marks edited text")
    Assert.True(ui._aiOpen and ui._ocrResultOpen, "OCR result and AI states are both tracked")
    Assert.False(ScreenshotAiWindowVisible(ui._ocrResultGui.Hwnd), "OCR result card hides while AI is open")
    Assert.False(ui._infoShown, "toolbar stays hidden behind OCR AI")
    Assert.Equal(ocrHotkeys.Bound.Count, 0, "no screenshot hotkeys while OCR AI is open")
    ocrAiStub.Closed.Call()
    Assert.False(ui._aiOpen, "closing OCR AI clears AI state")
    Assert.True(ui._ocrResultOpen, "closing OCR AI returns to the OCR result card")
    Assert.True(ScreenshotAiWindowVisible(ui._ocrResultGui.Hwnd), "OCR result card is visible again")
    Assert.Equal(ui._ocrResultEdit.Value, "编辑后的文字", "edited OCR text survives the AI round trip")
    Assert.True(ui._ocrResultDirty, "OCR edited marker survives the AI round trip")
    Assert.True(ocrHotkeys.Bound.Count = 3 and ocrHotkeys.Bound.Has("$esc")
        and ocrHotkeys.Bound.Has("$^+c") and ocrHotkeys.Bound.Has("$^enter"),
        "OCR result shortcuts are bound again while OCR result card is active")
    Assert.False(ui._infoShown, "toolbar remains hidden with OCR result card")
    ui._Escape()
    Assert.False(ui._ocrResultOpen, "Esc closes the restored OCR result card")
    Assert.True(IsObject(ScreenshotOverlay._current) and ui._infoShown,
        "closing restored OCR result returns to the screenshot toolbar")
    ui.Cancel()
    Sleep(80)

    A_Clipboard := oldClip
    Assert.Done()
}
TestMain()
