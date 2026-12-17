; GDI text measurement for sizing wrapped overlay content to the font the
; control will actually use. Kept to the plain Win32/GDI functions the project
; already allows; no GDI+ dependency.
class UiText {
    ; The font handle of a Gui control (WM_GETFONT).
    static FontOf(ctrl) {
        return DllCall("SendMessageW", "Ptr", ctrl.Hwnd, "UInt", 0x31, "Ptr", 0, "Ptr", 0, "Ptr")
    }

    ; Height of word-wrapped static text laid out in the given width.
    static TextHeight(text, fontHwnd, width) {
        ; DT_CALCRECT | DT_WORDBREAK | DT_NOPREFIX
        return this._Height(text, fontHwnd, width, 0x410 | 0x800)
    }

    ; Height of word-wrapped multi-line Edit text laid out in the given width.
    static EditHeight(text, fontHwnd, width) {
        ; plus DT_EDITCONTROL, so line breaking matches a multiline edit
        return this._Height(text, fontHwnd, width, 0x410 | 0x800 | 0x2000)
    }

    ; Width of a single line of text in the control's font, in pixels.
    static Width(text, fontHwnd) {
        hdc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
        if not hdc
            return 0
        oldFont := 0
        if (fontHwnd)
            oldFont := DllCall("SelectObject", "Ptr", hdc, "Ptr", fontHwnd, "Ptr")
        size := Buffer(8, 0)
        try DllCall("GetTextExtentPoint32W", "Ptr", hdc, "Ptr", StrPtr(text), "Int", StrLen(text), "Ptr", size.Ptr)
        finally {
            if oldFont
                DllCall("SelectObject", "Ptr", hdc, "Ptr", oldFont, "Ptr")
            DllCall("DeleteDC", "Ptr", hdc)
        }
        return NumGet(size, 0, "Int")
    }

    static _Height(text, fontHwnd, width, flags) {
        ; DrawText treats a lone LF as a single line break only when CRLF is
        ; used; normalise whatever line endings the caller passed in.
        text := StrReplace(text, "`r`n", "`n")
        text := StrReplace(text, "`n", "`r`n")
        width := Max(1, width)
        hdc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
        if not hdc
            return 0
        oldFont := 0
        if (fontHwnd)
            oldFont := DllCall("SelectObject", "Ptr", hdc, "Ptr", fontHwnd, "Ptr")
        rect := Buffer(16, 0)
        NumPut("Int", 0, rect, 0)
        NumPut("Int", 0, rect, 4)
        NumPut("Int", width, rect, 8)
        NumPut("Int", 0, rect, 12)
        try {
            DllCall("DrawTextW", "Ptr", hdc, "Ptr", StrPtr(text), "Int", -1, "Ptr", rect, "UInt", flags)
        } finally {
            if (oldFont)
                DllCall("SelectObject", "Ptr", hdc, "Ptr", oldFont, "Ptr")
            DllCall("DeleteDC", "Ptr", hdc)
        }
        return NumGet(rect, 12, "Int")
    }
}
