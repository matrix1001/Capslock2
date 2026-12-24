; Dark theme support for the standard Win32 controls used by the settings UI.
; Uses the undocumented uxtheme exits SetPreferredAppMode/FlushMenuThemes and
; falls back to dark backgrounds/colours if they are unavailable. CheckBoxes
; deliberately keep the native visual style: Windows 11 23H2 draws their text
; black in dark mode, so the default light font colour of the window remains
; readable while the native box is left alone.
class UiDark {
    static _ready := false
    static _setPreferred := 0
    static _flush := 0
    static _available := false
    static _listCallback := 0
    static _listProcs := Map()
    static _listHeaders := Map()

    static Init() {
        if UiDark._ready
            return UiDark._available
        UiDark._ready := true
        try {
            module := DllCall("kernel32\GetModuleHandleW", "WStr", "uxtheme.dll", "Ptr")
            if not module
                module := DllCall("kernel32\LoadLibraryW", "WStr", "uxtheme.dll", "Ptr")
            if module {
                UiDark._setPreferred := DllCall("kernel32\GetProcAddress", "Ptr", module, "Ptr", 135, "Ptr")
                UiDark._flush := DllCall("kernel32\GetProcAddress", "Ptr", module, "Ptr", 136, "Ptr")
            }
        }
        UiDark._available := UiDark._setPreferred != 0
        UiDark._ApplyPreference()
        return UiDark._available
    }

    static ForceDark() {
        UiDark._SetAppMode(2)
    }

    static ForceLight() {
        UiDark._SetAppMode(3)
    }

    static _SetAppMode(mode) {
        if UiDark._setPreferred
            DllCall(UiDark._setPreferred, "Int", mode, "Int")
        if UiDark._flush
            DllCall(UiDark._flush)
    }

    static _ApplyPreference() {
        if (UiTheme.CurrentTheme = "light")
            UiDark.ForceLight()
        else
            UiDark.ForceDark()
    }

    ; Call after all controls exist and before Show. AfterShow repeats the mode
    ; switch once the window exists; without that second call Windows 11 23H2
    ; sometimes leaves buttons, tabs and list headers in the light theme.
    static Apply(gui) {
        UiDark.Init()
        UiDark._ApplyPreference()
        try gui.BackColor := "c" . UiTheme.Bg
        UiDark._SetTitle(gui.Hwnd)
        for hwnd, ctrl in gui {
            try UiDark._Control(ctrl)
        }
        UiSkin.Apply(gui)
    }

    static AfterShow(gui) {
        UiDark._ApplyPreference()
        UiDark._SetTitle(gui.Hwnd)
        try DllCall("user32\UpdateWindow", "Ptr", gui.Hwnd)
    }

    ; CheckBoxes are left untouched by Apply (their theme's label colour is
    ; black on Windows 11 23H2). Callers that draw the caption in an adjacent
    ; Text control can opt into the dark box explicitly.
    static ThemeCheckBox(ctrl) {
        if (UiTheme.CurrentTheme = "light")
            UiDark._Theme(ctrl.Hwnd, "")
        else
            UiDark._Theme(ctrl.Hwnd, "DarkMode_Explorer")
    }

    static _Control(ctrl) {
        kind := ctrl.Type
        hwnd := ctrl.Hwnd
        light := (UiTheme.CurrentTheme = "light")
        switch kind {
            case "Button", "Text", "Tab3", "Tab", "ListBox", "UpDown":
                UiDark._Theme(hwnd, light ? "" : "DarkMode_Explorer")
            case "CheckBox":
                return
            case "DDL", "ComboBox":
                UiDark._Theme(hwnd, light ? "" : "DarkMode_CFD")
            case "Edit":
                style := DllCall("user32\GetWindowLongPtrW", "Ptr", hwnd, "Int", -16, "Ptr")
                try ctrl.Opt("+Background" . UiTheme.ControlBg)
                if light
                    UiDark._Theme(hwnd, "")
                else
                    UiDark._Theme(hwnd, (style & 0x200004) ? "DarkMode_Explorer" : "DarkMode_CFD")
            case "ListView":
                UiDark._Theme(hwnd, light ? "" : "DarkMode_Explorer")
                back := UiDark.ColorRef(UiTheme.Bg)
                fore := UiDark.ColorRef(UiTheme.TextPrimary)
                SendMessage(0x1001, 0, back, hwnd)
                SendMessage(0x1024, 0, fore, hwnd)
                SendMessage(0x1026, 0, back, hwnd)
                ; Settings tables use fixed columns that fit their width. A
                ; horizontal scrollbar is only visual noise; vertical scrolling
                ; stays available for long row lists.
                try DllCall("user32\ShowScrollBar", "Ptr", hwnd, "Int", 0, "Int", 0)
                header := SendMessage(0x101F, 0, 0, hwnd)
                if (header and not light) {
                    UiDark._Theme(header, "DarkMode_ItemsView")
                    UiDark._SubclassList(ctrl, header)
                }
        }
    }

    ; Windows 11 23H2's dark ListView header theme supplies the dark background
    ; but leaves the caption text black. Draw that text through a ListView
    ; window-procedure subclass: the header sends NM_CUSTOMDRAW to the ListView,
    ; and the subclass sets the item text colour. A process-level OnMessage
    ; monitor receives the first stage but does not let the header continue to
    ; the item stage, so the control needs to be subclassed directly.
    static _SubclassList(ctrl, header) {
        if not UiDark._available or not header
            return
        hwnd := ctrl.Hwnd
        UiDark._listHeaders[hwnd] := header
        try {
            if not UiDark._listCallback
                UiDark._listCallback := CallbackCreate(UiDarkListProc, "", 4)
            if (UiDark._GetWindowProc(hwnd) = UiDark._listCallback)
                return
            oldProc := UiDark._SetWindowProc(hwnd, UiDark._listCallback)
            if oldProc
                UiDark._listProcs[hwnd] := oldProc
        }
    }

    static _ListProc(hwnd, msg, wParam, lParam) {
        if (msg = 0x004E and lParam) {
            code := NumGet(lParam, A_PtrSize * 2, "UInt")
            if (code = 0xFFFFFFF4) {
                header := UiDark._listHeaders.Get(hwnd, 0)
                if (header and NumGet(lParam, 0, "Ptr") = header) {
                    stage := NumGet(lParam, A_PtrSize * 3, "UInt")
                    if (stage = 0x1)
                        return 0x20 ; CDRF_NOTIFYITEMDRAW
                    if (stage = 0x10001) {
                        hdc := NumGet(lParam, A_PtrSize * 4, "Ptr")
                        if hdc {
                            DllCall("gdi32\SetTextColor", "Ptr", hdc, "UInt", 0xFFFFFF)
                            DllCall("gdi32\SetBkMode", "Ptr", hdc, "Int", 1)
                        }
                        return 0x2 ; CDRF_NEWFONT
                    }
                }
            }
        }
        oldProc := UiDark._listProcs.Get(hwnd, 0)
        if not oldProc
            return 0
        return DllCall("user32\CallWindowProcW", "Ptr", oldProc, "Ptr", hwnd, "UInt", msg, "Ptr", wParam, "Ptr", lParam, "Ptr")
    }

    static _GetWindowProc(hwnd) {
        if (A_PtrSize = 8)
            return DllCall("user32\GetWindowLongPtrW", "Ptr", hwnd, "Int", -4, "Ptr")
        return DllCall("user32\GetWindowLongW", "Ptr", hwnd, "Int", -4, "Ptr")
    }

    static _SetWindowProc(hwnd, proc) {
        if (A_PtrSize = 8)
            return DllCall("user32\SetWindowLongPtrW", "Ptr", hwnd, "Int", -4, "Ptr", proc, "Ptr")
        return DllCall("user32\SetWindowLongW", "Ptr", hwnd, "Int", -4, "Ptr", proc, "Ptr")
    }

    static _Theme(hwnd, name) {
        try DllCall("uxtheme\SetWindowTheme", "Ptr", hwnd, "Str", name, "Ptr", 0)
        try DllCall("user32\SendMessageW", "Ptr", hwnd, "UInt", 0x031A, "Ptr", 0, "Ptr", 0, "Ptr")
    }

    static _SetTitle(hwnd) {
        value := Buffer(4, 0)
        NumPut("Int", UiTheme.CurrentTheme = "light" ? 0 : 1, value, 0)
        hr := 0
        try hr := DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 20, "Ptr", value, "Int", 4, "Int")
        if hr != 0
            try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 19, "Ptr", value, "Int", 4, "Int")
    }

    static ColorRef(hex) {
        if StrLen(hex) != 6
            return 0
        r := Integer("0x" . SubStr(hex, 1, 2))
        g := Integer("0x" . SubStr(hex, 3, 2))
        b := Integer("0x" . SubStr(hex, 5, 2))
        return (b << 16) | (g << 8) | r
    }
}

UiDarkListProc(hwnd, msg, wParam, lParam) {
    return UiDark._ListProc(hwnd, msg, wParam, lParam)
}

; Small modal dialogs used where the settings UI previously called MsgBox or
; InputBox. They are ordinary dark Guis, so the owner window is disabled while
; WinWaitClose supplies the modal message loop.
class UiDialog {
    static Message(text, title, ownerHwnd := 0, buttonText := "") {
        ownerHwnd := UiDialog._Owner(ownerHwnd)
        if (buttonText = "")
            buttonText := Strings.T("确定")
        outcome := {Ok: false}
        opts := "-Resize -MinimizeBox -MaximizeBox"
        if ownerHwnd
            opts := "+Owner" . ownerHwnd . " " . opts
        dialog := Gui(opts, title)
        dialog.BackColor := "c" . UiTheme.Bg
        dialog.SetFont("s10 c" . UiTheme.TextPrimary, "Segoe UI")
        msgEdit := dialog.Add("Edit", "x16 y16 w468 h100 ReadOnly +Multi +Wrap +VScroll", text)
        okBtn := dialog.Add("Button", "x400 y128 w84 Default", buttonText)
        okBtn.OnEvent("Click", (*) => (outcome.Ok := true, dialog.Destroy()))
        dialog.OnEvent("Escape", (*) => dialog.Destroy())
        dialog.OnEvent("Close", (*) => dialog.Destroy())
        UiDark.Apply(dialog)
        scale := A_ScreenDPI / 96
        msgHeight := Ceil(UiText.EditHeight(text, UiText.FontOf(msgEdit), Round(440 * scale)) / scale) + 8
        msgHeight := Min(300, Max(64, msgHeight))
        msgEdit.Move(16, 16, 468, msgHeight)
        buttonY := 16 + msgHeight + 12
        okBtn.Move(400, buttonY, 84)
        dialogHeight := buttonY + 40
        disabledOwner := UiDialog._DisableOwner(ownerHwnd)
        try {
            UiDialog._Show(dialog, ownerHwnd, 500, dialogHeight)
            UiDark.AfterShow(dialog)
            okBtn.Focus()
            WinWaitClose("ahk_id " . dialog.Hwnd)
        } finally {
            UiDialog._RestoreOwner(ownerHwnd, disabledOwner)
        }
        return outcome.Ok
    }

    static Confirm(text, title, ownerHwnd := 0, yesDefault := true) {
        ownerHwnd := UiDialog._Owner(ownerHwnd)
        outcome := {Yes: false}
        opts := "-Resize -MinimizeBox -MaximizeBox"
        if ownerHwnd
            opts := "+Owner" . ownerHwnd . " " . opts
        dialog := Gui(opts, title)
        dialog.BackColor := "c" . UiTheme.Bg
        dialog.SetFont("s10 c" . UiTheme.TextPrimary, "Segoe UI")
        msgEdit := dialog.Add("Edit", "x16 y16 w468 h100 ReadOnly +Multi +Wrap +VScroll", text)
        noBtn := dialog.Add("Button", "x310 y128 w80", Strings.T("否"))
        yesBtn := dialog.Add("Button", "x400 y128 w80 Default", Strings.T("是"))
        noBtn.OnEvent("Click", (*) => dialog.Destroy())
        yesBtn.OnEvent("Click", (*) => (outcome.Yes := true, dialog.Destroy()))
        dialog.OnEvent("Escape", (*) => dialog.Destroy())
        dialog.OnEvent("Close", (*) => dialog.Destroy())
        UiDark.Apply(dialog)
        scale := A_ScreenDPI / 96
        msgHeight := Ceil(UiText.EditHeight(text, UiText.FontOf(msgEdit), Round(440 * scale)) / scale) + 8
        msgHeight := Min(260, Max(64, msgHeight))
        msgEdit.Move(16, 16, 468, msgHeight)
        buttonY := 16 + msgHeight + 12
        noBtn.Move(310, buttonY, 80)
        yesBtn.Move(400, buttonY, 80)
        dialogHeight := buttonY + 40
        disabledOwner := UiDialog._DisableOwner(ownerHwnd)
        try {
            UiDialog._Show(dialog, ownerHwnd, 500, dialogHeight)
            UiDark.AfterShow(dialog)
            (yesDefault ? yesBtn : noBtn).Focus()
            WinWaitClose("ahk_id " . dialog.Hwnd)
        } finally {
            UiDialog._RestoreOwner(ownerHwnd, disabledOwner)
        }
        return outcome.Yes
    }

    static Input(prompt, title, initial := "", ownerHwnd := 0) {
        ownerHwnd := UiDialog._Owner(ownerHwnd)
        outcome := {Ok: false, Value: ""}
        opts := "-Resize -MinimizeBox -MaximizeBox"
        if ownerHwnd
            opts := "+Owner" . ownerHwnd . " " . opts
        dialog := Gui(opts, title)
        dialog.BackColor := "c" . UiTheme.Bg
        dialog.SetFont("s10 c" . UiTheme.TextPrimary, "Segoe UI")
        dialog.Add("Text", "x16 y16 w448", prompt)
        valueEdit := dialog.Add("Edit", "x16 y46 w448", initial)
        cancelBtn := dialog.Add("Button", "x300 y88 w80", Strings.T("取消"))
        okBtn := dialog.Add("Button", "x390 y88 w80 Default", Strings.T("确定"))
        cancelBtn.OnEvent("Click", (*) => dialog.Destroy())
        okBtn.OnEvent("Click", (*) => (outcome.Ok := true, outcome.Value := valueEdit.Value, dialog.Destroy()))
        dialog.OnEvent("Escape", (*) => dialog.Destroy())
        dialog.OnEvent("Close", (*) => dialog.Destroy())
        UiDark.Apply(dialog)
        disabledOwner := UiDialog._DisableOwner(ownerHwnd)
        try {
            UiDialog._Show(dialog, ownerHwnd, 480, 128)
            UiDark.AfterShow(dialog)
            valueEdit.Focus()
            try PostMessage(0x00B1, 0, -1, , "ahk_id " . valueEdit.Hwnd)
            WinWaitClose("ahk_id " . dialog.Hwnd)
        } finally {
            UiDialog._RestoreOwner(ownerHwnd, disabledOwner)
        }
        return outcome
    }

    static _Owner(ownerHwnd) {
        if ownerHwnd and WinExist("ahk_id " . ownerHwnd)
            return ownerHwnd
        return 0
    }

    static _Show(dialog, ownerHwnd, logicalW, logicalH) {
        if ownerHwnd {
            pos := UiPlacement.OwnerCenter(ownerHwnd, logicalW, logicalH)
            dialog.Show(Format("x{} y{} w{} h{}", pos.X, pos.Y, logicalW, logicalH))
            return
        }
        mon := MonitorGetPrimary()
        MonitorGetWorkArea(mon, &left, &top, &right, &bottom)
        scale := A_ScreenDPI / 96
        x := left + (right - left - Round(logicalW * scale)) // 2
        y := top + (bottom - top - Round(logicalH * scale)) // 2
        dialog.Show(Format("x{} y{} w{} h{}", x, y, logicalW, logicalH))
    }

    static _DisableOwner(ownerHwnd) {
        if not ownerHwnd
            return false
        if not DllCall("user32\IsWindowEnabled", "Ptr", ownerHwnd, "Int")
            return false
        DllCall("user32\EnableWindow", "Ptr", ownerHwnd, "Int", 0)
        return true
    }

    static _RestoreOwner(ownerHwnd, disabled) {
        if not disabled or not ownerHwnd
            return
        if WinExist("ahk_id " . ownerHwnd) {
            DllCall("user32\EnableWindow", "Ptr", ownerHwnd, "Int", 1)
            try WinActivate("ahk_id " . ownerHwnd)
        }
    }
}
