#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class ScreenshotLayoutTestHotkeys {
    TempBind(key, fn) {
    }
    TempUnbind(key) {
    }
}
class ScreenshotLayoutTestReporter {
    Info(msg) => 0
    Warn(msg, context := "") => 0
    Log(level, msg, context := "") {
    }
}
class ScreenshotLayoutTestOcr {
    Callback := ""
    Recognize(image, onDone) {
        image.Destroy()
        this.Callback := onDone
        return true
    }
    Cancel() {
    }
}
ScreenshotLayoutControlFits(ctrl, label) {
    ctrl.GetPos(&cx, &cy, &cw, &ch)
    measure := Buffer(8, 0)
    hdc := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
    oldFont := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", UiText.FontOf(ctrl), "Ptr")
    DllCall("gdi32\GetTextExtentPoint32W", "Ptr", hdc, "WStr", ctrl.Text,
        "Int", StrLen(ctrl.Text), "Ptr", measure.Ptr, "Int")
    DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldFont, "Ptr")
    DllCall("gdi32\DeleteDC", "Ptr", hdc)
    textW := NumGet(measure, 0, "Int")
    textH := NumGet(measure, 4, "Int")
    Assert.True(textW <= cw - 2 and textH <= ch - 2,
        Format("{} text fits ({}x{} in {}x{})", label, textW, textH, cw, ch))
}
ScreenshotLayoutControlsSeparated(controls, label) {
    previousRight := -99999
    for i, ctrl in controls {
        ctrl.GetPos(&cx, &cy, &cw, &ch)
        Assert.True(cx >= previousRight, Format("{} control {} does not overlap the previous one", label, i))
        previousRight := cx + cw
    }
}
TestMain() {
    Assert.Begin()
    Strings.Init("zh")
    layoutOcr := ScreenshotLayoutTestOcr()
    ScreenshotOverlay.Start(ScreenshotLayoutTestHotkeys(), ScreenshotLayoutTestReporter(), layoutOcr, "")
    uiLayout := ScreenshotOverlay._current
    Sleep(60)
    Assert.False(uiLayout._annotateButton.Enabled, "annotate is disabled without a selection")
    Assert.Equal(uiLayout._annotateButton.Text, Strings.T("标注"), "annotation button stays compact")
    uiLayout._selection := {X: 400, Y: 240, W: 420, H: 260}
    uiLayout._hasSelection := true
    uiLayout._UpdateVisual()
    uiLayout._UpdateInfo()
    Sleep(80)

    for label in ["_infoSize", "_infoLabel", "_infoHint"]
        ScreenshotLayoutControlFits(uiLayout.%label%, "toolbar " . label)
    toolbarButtons := []
    for label in ["_copyButton", "_saveButton", "_annotateButton", "_ocrButton",
        "_aiButton", "_pinButton", "_cancelButton"] {
        ScreenshotLayoutControlFits(uiLayout.%label%, "toolbar " . label)
        toolbarButtons.Push(uiLayout.%label%)
    }
    Assert.True(uiLayout._annotateButton.Enabled, "annotate is enabled with a selection")
    uiLayout._annotateButton.GetPos(&annotateX, &annotateY, &annotateW, &annotateH)
    uiLayout._copyButton.GetPos(&copyX, &copyY, &copyW, &copyH)
    Assert.Equal(annotateW, copyW, "annotation button matches the other toolbar buttons")
    ScreenshotLayoutControlsSeparated(toolbarButtons, "toolbar buttons")

    ScreenshotOverlay._OnBaseClick("left", uiLayout._ocrButton.Hwnd)
    layoutOcr.Callback.Call({Ok: true, Text: "第一行`n第二行", Source: "cloud",
        Truncated: false, Fallback: false, CloudError: ""})
    Sleep(120)
    Assert.True(uiLayout._ocrResultOpen, "OCR result card opens for layout audit")
    for label in ["_ocrResultStatus", "_ocrResultViewButton", "_ocrResultAskAiButton",
        "_ocrResultCopyAllButton", "_ocrResultCopySelectedButton", "_ocrResultCloseButton"]
        ScreenshotLayoutControlFits(uiLayout.%label%, "result " . label)
    resultButtons := []
    for label in ["_ocrResultViewButton", "_ocrResultAskAiButton",
        "_ocrResultCopyAllButton", "_ocrResultCopySelectedButton", "_ocrResultCloseButton"] {
        resultButtons.Push(uiLayout.%label%)
    }
    ScreenshotLayoutControlsSeparated(resultButtons, "OCR result buttons")
    uiLayout.Cancel()
    Assert.Done()
}
TestMain()
