#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\lib\assert.ahk
#Include ..\..\lib\ui\ui_theme.ahk
#Include ..\..\lib\ui\ui_placement.ahk
#Include ..\..\lib\ui\ui_text.ahk
#Include ..\..\lib\ui\ui_motion.ahk
#Include ..\..\lib\ui\ui_skin.ahk
#Include ..\..\lib\ui\ui_dark.ahk

global UiKitDragPostedHwnd := 0

UiKitDragNCLButtonDown(wParam, lParam, msg, hwnd) {
    global UiKitDragPostedHwnd
    UiKitDragPostedHwnd := hwnd
    return 0
}

; Headless checks for the shared overlay helpers. The owner window is hidden,
; and the Edit/Text controls are never shown.
TestUiKit()

TestUiKit() {
    Assert.Begin()
    global UiKitDragPostedHwnd

    ; --- UiText: real-font measurement ---
    g := Gui()
    g.Opt("-DPIScale")
    g.SetFont("s10 cFFFFFF", UiTheme.Font)
    ed := g.Add("Edit", "x0 y0 w400 h200 +Multi +Wrap", "")
    g.Show("Hide")
    fontHwnd := UiText.FontOf(ed)
    Assert.True(fontHwnd != 0, "UiText.FontOf returns the control font")
    shortH := UiText.EditHeight("hello", fontHwnd, 400)
    wrappedH := UiText.EditHeight("hello world hello world hello world hello world hello world hello world hello world hello world", fontHwnd, 120)
    cjkH := UiText.EditHeight("中文换行测试，中文换行测试，中文换行测试，中文换行测试。", fontHwnd, 80)
    Assert.True(shortH > 0, "edit height is positive")
    Assert.True(wrappedH > shortH, "narrow width makes wrapped English taller")
    Assert.True(cjkH > 0, "CJK text height is measurable")
    Assert.True(UiText.EditHeight("a`nb", fontHwnd, 400) > UiText.EditHeight("a", fontHwnd, 400), "line breaks add height")

    g.SetFont("s10 cFFFFFF", UiTheme.Font)
    textCtrl := g.Add("Text", "x0 y300 w300", "one two three four five six seven eight nine ten eleven twelve")
    textH := UiText.TextHeight(textCtrl.Value, UiText.FontOf(textCtrl), 300)
    narrowTextH := UiText.TextHeight(textCtrl.Value, UiText.FontOf(textCtrl), 80)
    Assert.True(textH > 0, "text height is positive")
    Assert.True(narrowTextH > textH, "narrow width makes wrapped Text taller")
    g.Destroy()

    ; --- UiMotion easing endpoints ---
    Assert.Equal(UiMotion.EaseOut(0), 0, "ease-out starts at 0")
    Assert.Equal(UiMotion.EaseOut(1), 1, "ease-out ends at 1")
    midEase := UiMotion.EaseOut(0.5)
    Assert.True(midEase > 0.5 and midEase < 1, "ease-out is fast at first and monotonic")

    ; --- UiDark: RGB tokens must convert to Win32 COLORREF (0x00BBGGRR) ---
    Assert.Equal(UiDark.ColorRef("112233"), 0x332211, "dark theme converts RGB to COLORREF")
    Assert.Equal(UiDark.ColorRef("FFFFFF"), 0xFFFFFF, "white is symmetric")
    Assert.Equal(UiDark.ColorRef("282828"), 0x282828, "dark background round-trips")

    ; --- UiDark: dark ListView header custom draw ---
    listGui := Gui()
    listView := listGui.Add("ListView", "w320 h120", ["A", "B"])
    listGui.Show("Hide")
    listHeader := SendMessage(0x101F, 0, 0, listView.Hwnd)
    Assert.True(listHeader != 0, "list view exposes a header")
    UiDark._listHeaders[listView.Hwnd] := listHeader
    nmcd := Buffer(A_PtrSize * 12, 0)
    NumPut("Ptr", listHeader, nmcd, 0)
    NumPut("UInt", 0xFFFFFFF4, nmcd, A_PtrSize * 2)
    NumPut("UInt", 0x1, nmcd, A_PtrSize * 3)
    Assert.Equal(UiDark._ListProc(listView.Hwnd, 0x4E, 0, nmcd.Ptr), 0x20, "header pre-paint requests item drawing")
    NumPut("UInt", 0x10001, nmcd, A_PtrSize * 3)
    Assert.Equal(UiDark._ListProc(listView.Hwnd, 0x4E, 0, nmcd.Ptr), 0x2, "header item paint uses the light text colour")
    UiDark._listHeaders.Delete(listView.Hwnd)
    listGui.Destroy()

    ; --- UiPlacement: monitor lookup ---
    primary := MonitorGetPrimary()
    Assert.Equal(UiPlacement.MonitorAt(0, 0), primary, "origin is on the primary monitor")
    Assert.Equal(UiPlacement.MonitorAt(999999, 999999), primary, "off-screen point falls back to primary")

    ; --- UiPlacement.OwnerCenter ---
    DetectHiddenWindows(true)
    ownerGui := Gui(, "ui-kit-owner")
    ownerGui.Show("Hide")
    MonitorGetWorkArea(primary, &workLeft, &workTop, &workRight, &workBottom)
    ownerW := Min(800, Max(200, (workRight - workLeft) // 2))
    ownerH := Min(600, Max(200, (workBottom - workTop) // 2))
    WinMove(workLeft + ((workRight - workLeft) - ownerW) // 2, workTop + ((workBottom - workTop) - ownerH) // 2, ownerW, ownerH, "ahk_id " . ownerGui.Hwnd)
    WinGetPos(&actualX, &actualY, &actualW, &actualH, "ahk_id " . ownerGui.Hwnd)
    placed := UiPlacement.OwnerCenter(ownerGui.Hwnd, 200, 100)
    scale := A_ScreenDPI / 96
    dialogW := Round(200 * scale)
    dialogH := Round(100 * scale)
    if (dialogW <= actualW and dialogH <= actualH) {
        Assert.True(Abs((placed.X + dialogW // 2) - (actualX + actualW // 2)) <= 1, "dialog is horizontally centred on the owner")
        Assert.True(Abs((placed.Y + dialogH // 2) - (actualY + actualH // 2)) <= 1, "dialog is vertically centred on the owner")
    }
    ownerGui.Destroy()
    DetectHiddenWindows(false)

    ; --- UiDrag: a press inside a registered title rectangle starts a native move ---
    dragGui := Gui(, "ui-kit-drag")
    dragGui.Opt("-DPIScale")
    dragChild := dragGui.Add("Text", "x0 y0 w120 h30", "drag")
    dragGui.Show("Hide")
    UiKitDragPostedHwnd := 0
    OnMessage(0x00A1, UiKitDragNCLButtonDown, 1)
    UiDragSet(dragGui.Hwnd, -1000000, -1000000, 2000000, 2000000)
    DllCall("PostMessageW", "Ptr", dragChild.Hwnd, "UInt", 0x0201, "UPtr", 1, "Ptr", 0)
    Sleep(80)
    Assert.Equal(UiKitDragPostedHwnd, dragGui.Hwnd, "left press on a child inside the title region starts a move")
    UiKitDragPostedHwnd := 0
    DllCall("PostMessageW", "Ptr", dragGui.Hwnd, "UInt", 0x0201, "UPtr", 1, "Ptr", 0)
    Sleep(80)
    Assert.Equal(UiKitDragPostedHwnd, dragGui.Hwnd, "left press on the top-level title region starts a move")
    UiKitDragPostedHwnd := 0
    UiDragSet(dragGui.Hwnd, 1000000, 1000000, 10, 10)
    DllCall("PostMessageW", "Ptr", dragGui.Hwnd, "UInt", 0x0201, "UPtr", 1, "Ptr", 0)
    Sleep(80)
    Assert.Equal(UiKitDragPostedHwnd, 0, "left press outside the title region is not captured")
    UiDragSet(dragGui.Hwnd, 1000000, 1000000, 10, 10,
        [{X: -1000000, Y: -1000000, W: 2000000, H: 2000000}])
    dragInfo := UiDragRects[dragGui.Hwnd]
    Assert.Equal(dragInfo.Rects.Length, 2, "multiple drag regions are supported")
    UiKitDragPostedHwnd := 0
    DllCall("PostMessageW", "Ptr", dragGui.Hwnd, "UInt", 0x0201, "UPtr", 1, "Ptr", 0)
    Sleep(80)
    Assert.Equal(UiKitDragPostedHwnd, dragGui.Hwnd, "left press inside an extra drag region starts a move")
    OnMessage(0x00A1, UiKitDragNCLButtonDown, 0)
    UiDragRemove(dragGui.Hwnd)
    dragGui.Destroy()

    UiTheme.Apply("light")
    Assert.Equal(UiTheme.CurrentTheme, "light", "light theme can be applied")
    Assert.Equal(UiTheme.Bg, "F3F3F3", "light theme uses a light window background")
    Assert.Equal(UiTheme.ControlBg, "FFFFFF", "light theme uses light input backgrounds")
    UiTheme.Apply("dark")
    Assert.Equal(UiTheme.CurrentTheme, "dark", "dark theme can be restored")
    Assert.Equal(UiTheme.Bg, "282828", "dark theme uses the original background")

    ; --- UiSkin: skins native controls while keeping native classes/styles ---
    Assert.Equal(UiSkin.ColorRef("112233"), 0x332211, "skin converts RGB to COLORREF")
    skinGui := Gui(, "ui-kit-skin")
    skinBtn := skinGui.Add("Button", "w120 h32 Default", "OK")
    skinSecondary := skinGui.Add("Button", "x130 y0 w120 h32", "Secondary")
    skinBox := skinGui.Add("CheckBox", "x0 y40 w160 Checked", "Enable")
    skinGui.Show("Hide")
    UiSkin.Apply(skinGui)
    Assert.True(UiSkin._controls.Has(skinBtn.Hwnd), "native button is registered for skinning")
    Assert.Equal(UiSkin._controls[skinBtn.Hwnd].Role, "primary", "default button keeps its primary role")
    Assert.Equal(UiSkin._controls[skinSecondary.Hwnd].Role, "secondary", "ordinary button is secondary")
    Assert.Equal(UiSkin._controls[skinBox.Hwnd].Kind, "checkbox", "checkbox uses the checkbox painter")
    Assert.Equal(WinGetClass("ahk_id " . skinBtn.Hwnd), "Button", "skinning keeps the native button class")
    style := DllCall("user32\GetWindowLongPtrW", "Ptr", skinBtn.Hwnd, "Int", -16, "Ptr")
    Assert.Equal(style & 0xF, 1, "default-button style is not replaced with BS_OWNERDRAW")
    UiSkin.SetRole(skinSecondary, "primary")
    Assert.Equal(UiSkin._controls[skinSecondary.Hwnd].Role, "primary", "primary role can be set without changing style")
    Assert.True(DllCall("user32\SendMessageW", "Ptr", skinBox.Hwnd, "UInt", 0x00F0,
        "Ptr", 0, "Ptr", 0, "Ptr") = 1, "skinned checkbox keeps native checked state")
    ; Exercise the paint path through WM_PRINTCLIENT without showing a window.
    memDc := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
    if memDc {
        DllCall("user32\SendMessageW", "Ptr", skinBtn.Hwnd, "UInt", 0x0318,
            "Ptr", memDc, "Ptr", 0, "Ptr")
        DllCall("gdi32\DeleteDC", "Ptr", memDc)
    }
    btnHwnd := skinBtn.Hwnd
    skinGui.Destroy()
    Assert.False(UiSkin._controls.Has(btnHwnd), "destroying a skinned control releases its registry entry")

    Assert.Done()
}
