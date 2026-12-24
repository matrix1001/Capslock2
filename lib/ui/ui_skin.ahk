; Flat, theme-aware painting for native Button and CheckBox controls.
;
; The controls keep their native HWND/class and native window procedure for
; mouse, keyboard, focus, default-button and accessibility behaviour. Only
; WM_PAINT / WM_PRINTCLIENT / WM_ERASEBKGND are intercepted so the visual
; language follows UiTheme instead of the Windows button chrome.

class UiSkin {
    static _callback := 0
    static _controls := Map()
    static _roles := Map()

    static Apply(gui) {
        if not IsObject(gui)
            return
        for hwnd, ctrl in gui {
            try {
                kind := ctrl.Type
                if (kind = "Button")
                    this._Register(ctrl, "button")
                else if (kind = "CheckBox" or kind = "Checkbox")
                    this._Register(ctrl, "checkbox")
            }
        }
        for hwnd, state in this._controls
            this._Invalidate(hwnd)
    }

    ; Mark a button as the primary action without changing its native
    ; BS_DEFPUSHBUTTON style (which also controls Enter-key behaviour).
    static SetRole(ctrl, role) {
        if not IsObject(ctrl) or not ctrl.Hwnd
            return
        hwnd := ctrl.Hwnd
        this._roles[hwnd] := role
        if this._controls.Has(hwnd) {
            this._controls[hwnd].Role := role
            this._Invalidate(hwnd)
        }
    }

    static _Register(ctrl, kind) {
        hwnd := ctrl.Hwnd
        if this._controls.Has(hwnd)
            return
        oldProc := this._GetWindowProc(hwnd)
        if not oldProc
            return
        if not this._callback
            this._callback := CallbackCreate(UiSkin_WindowProc, "", 4)
        style := DllCall("user32\GetWindowLongPtrW", "Ptr", hwnd, "Int", -16, "Ptr")
        role := this._roles.Has(hwnd) ? this._roles[hwnd]
            : ((kind = "button" and (style & 0xF) = 1) ? "primary" : "secondary")
        this._controls[hwnd] := {
            OldProc: oldProc,
            Kind: kind,
            Hover: false,
            Pressed: false,
            Role: role
        }
        this._SetWindowProc(hwnd, this._callback)
    }

    static _WindowProc(hwnd, msg, wParam, lParam) {
        state := this._controls.Get(hwnd, "")
        if not IsObject(state)
            return 0
        if (msg = 0x000F) {                 ; WM_PAINT
            ps := Buffer(72, 0)
            hdc := DllCall("user32\BeginPaint", "Ptr", hwnd, "Ptr", ps.Ptr, "Ptr")
            if hdc
                try this._Paint(hwnd, state, hdc)
            DllCall("user32\EndPaint", "Ptr", hwnd, "Ptr", ps.Ptr)
            return 0
        }
        if (msg = 0x0014)                    ; WM_ERASEBKGND
            return 1
        if (msg = 0x0318) {                  ; WM_PRINTCLIENT
            if wParam
                try this._Paint(hwnd, state, wParam)
            return 0
        }
        if (msg = 0x0082) {                  ; WM_NCDESTROY
            oldProc := state.OldProc
            this._controls.Delete(hwnd)
            if this._roles.Has(hwnd)
                this._roles.Delete(hwnd)
            return DllCall("user32\CallWindowProcW", "Ptr", oldProc,
                "Ptr", hwnd, "UInt", msg, "Ptr", wParam, "Ptr", lParam, "Ptr")
        }

        dirty := false
        if (msg = 0x0200) {                  ; WM_MOUSEMOVE
            if not state.Hover {
                state.Hover := true
                this._TrackLeave(hwnd)
                dirty := true
            }
        } else if (msg = 0x02A3) {           ; WM_MOUSELEAVE
            state.Hover := false
            dirty := true
        } else if (msg = 0x0201) {           ; WM_LBUTTONDOWN
            state.Pressed := true
            dirty := true
        } else if (msg = 0x0202) {           ; WM_LBUTTONUP
            state.Pressed := false
            dirty := true
        } else if (msg = 0x0215) {           ; WM_CAPTURECHANGED
            state.Pressed := false
            dirty := true
        } else if (msg = 0x0007 or msg = 0x0008 or msg = 0x000A) {
            dirty := true                  ; focus / enabled changes
        }
        if dirty
            this._Invalidate(hwnd)

        procResult := DllCall("user32\CallWindowProcW", "Ptr", state.OldProc,
            "Ptr", hwnd, "UInt", msg, "Ptr", wParam, "Ptr", lParam, "Ptr")
        ; Native click handling and programmatic .Value updates change the
        ; checked/text state inside the original procedure.
        if (msg = 0x00F1 or msg = 0x000C or msg = 0x0030) {
            if this._controls.Has(hwnd)
                this._Invalidate(hwnd)
        }
        return procResult
    }

    static _Paint(hwnd, state, hdc) {
        rect := Buffer(16, 0)
        if not DllCall("user32\GetClientRect", "Ptr", hwnd, "Ptr", rect.Ptr, "Int")
            return
        width := NumGet(rect, 8, "Int")
        height := NumGet(rect, 12, "Int")
        if (width <= 0 or height <= 0)
            return
        this._FillRect(hdc, rect, UiTheme.Bg)
        if (state.Kind = "checkbox")
            this._PaintCheckBox(hwnd, state, hdc, rect, width, height)
        else
            this._PaintButton(hwnd, state, hdc, rect, width, height)
    }

    static _PaintButton(hwnd, state, hdc, rect, width, height) {
        scale := A_ScreenDPI / 96
        enabled := DllCall("user32\IsWindowEnabled", "Ptr", hwnd, "Int")
        focused := DllCall("user32\GetFocus", "Ptr") = hwnd
        primary := (state.Role = "primary")
        bg := UiTheme.GhostBg
        fg := UiTheme.GhostText
        border := UiTheme.Divider

        if not enabled {
            bg := UiTheme.Bg
            fg := UiTheme.TextMuted
            border := UiTheme.Divider
        } else if primary {
            bg := state.Hover ? UiTheme.AiAccent : UiTheme.Accent
            fg := UiTheme.OnAccent
            border := focused ? UiTheme.TextPrimary : (state.Hover ? UiTheme.AiAccent : UiTheme.Accent)
        } else {
            if state.Pressed {
                bg := UiTheme.Accent
                fg := UiTheme.OnAccent
                border := UiTheme.Accent
            } else if state.Hover {
                bg := UiTheme.Hover
                fg := UiTheme.TextPrimary
                border := UiTheme.Accent
            }
            if focused and not state.Pressed
                border := UiTheme.Accent
        }

        borderWidth := Max(1, Round((focused ? 2 : 1) * scale))
        radius := Round(UiTheme.RadiusSmall * scale)
        this._RoundRect(hdc, 0, 0, width, height, radius, bg, border, borderWidth)

        ; Compact icon-bar buttons need nearly all of their width for text.
        pad := Round((width < 70 * scale ? 2 : 6) * scale)
        r := Buffer(16, 0)
        NumPut("Int", pad, r, 0)
        NumPut("Int", 0, r, 4)
        NumPut("Int", Max(pad + 1, width - pad), r, 8)
        NumPut("Int", height, r, 12)
        this._DrawText(hwnd, hdc, r, fg, 0x8825) ; CENTER|VCENTER|SINGLELINE|ELLIPSIS|NOPREFIX
    }

    static _PaintCheckBox(hwnd, state, hdc, rect, width, height) {
        scale := A_ScreenDPI / 96
        enabled := DllCall("user32\IsWindowEnabled", "Ptr", hwnd, "Int")
        focused := DllCall("user32\GetFocus", "Ptr") = hwnd
        checked := DllCall("user32\SendMessageW", "Ptr", hwnd, "UInt", 0x00F0,
            "Ptr", 0, "Ptr", 0, "Ptr")
        pad := Round(1 * scale)
        box := Min(Round(16 * scale), height - Round(2 * scale))
        if (box < 1)
            box := 1
        left := pad
        top := (height - box) // 2

        bg := UiTheme.ControlBg
        border := UiTheme.TextMuted
        if checked
            bg := UiTheme.Accent
        if not enabled {
            border := UiTheme.Divider
            if checked
                bg := UiTheme.Divider
        } else if focused {
            border := UiTheme.Accent
        }
        borderWidth := Max(1, Round((focused ? 2 : 1) * scale))
        this._RoundRect(hdc, left, top, left + box, top + box, Round(3 * scale),
            bg, border, borderWidth)

        mark := enabled ? (checked ? UiTheme.OnAccent : UiTheme.TextPrimary) : UiTheme.TextMuted
        if (checked = 1) {
            line := Max(1, Round(2 * scale))
            pen := DllCall("gdi32\CreatePen", "Int", 0, "Int", line,
                "UInt", this.ColorRef(mark), "Ptr")
            oldPen := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", pen, "Ptr")
            DllCall("gdi32\MoveToEx", "Ptr", hdc,
                "Int", left + Round(box * 0.24), "Int", top + Round(box * 0.53), "Ptr", 0)
            DllCall("gdi32\LineTo", "Ptr", hdc,
                "Int", left + Round(box * 0.43), "Int", top + Round(box * 0.72))
            DllCall("gdi32\LineTo", "Ptr", hdc,
                "Int", left + Round(box * 0.78), "Int", top + Round(box * 0.29))
            DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldPen, "Ptr")
            DllCall("gdi32\DeleteObject", "Ptr", pen)
        } else if (checked = 2) {
            ; BM_GETCHECK returns 2 for an indeterminate checkbox.
            dash := Buffer(16, 0)
            inset := Round(box * 0.25)
            NumPut("Int", left + inset, dash, 0)
            NumPut("Int", top + box // 2 - Max(1, Round(scale)), dash, 4)
            NumPut("Int", left + box - inset, dash, 8)
            NumPut("Int", top + box // 2 + Max(1, Round(scale)), dash, 12)
            this._FillRect(hdc, dash, mark)
        }

        text := this._WindowText(hwnd)
        if (text != "") {
            gap := Round(6 * scale)
            r := Buffer(16, 0)
            NumPut("Int", left + box + gap, r, 0)
            NumPut("Int", 0, r, 4)
            NumPut("Int", width, r, 8)
            NumPut("Int", height, r, 12)
            this._DrawText(hwnd, hdc, r, enabled ? UiTheme.TextPrimary : UiTheme.TextMuted, 0x8824)
        }
    }

    static _DrawText(hwnd, hdc, rect, color, flags) {
        text := this._WindowText(hwnd)
        if (text = "")
            return
        font := DllCall("user32\SendMessageW", "Ptr", hwnd, "UInt", 0x0031,
            "Ptr", 0, "Ptr", 0, "Ptr")
        oldFont := 0
        if font
            oldFont := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", font, "Ptr")
        DllCall("gdi32\SetBkMode", "Ptr", hdc, "Int", 1)
        DllCall("gdi32\SetTextColor", "Ptr", hdc, "UInt", this.ColorRef(color))
        DllCall("user32\DrawTextW", "Ptr", hdc, "Ptr", StrPtr(text), "Int", -1,
            "Ptr", rect.Ptr, "UInt", flags)
        if oldFont
            DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldFont, "Ptr")
    }

    static _WindowText(hwnd) {
        buf := Buffer(2048, 0)
        length := DllCall("user32\GetWindowTextW", "Ptr", hwnd, "Ptr", buf.Ptr, "Int", 1023, "Int")
        if (length <= 0)
            return ""
        return StrGet(buf, length, "UTF-16")
    }

    static _FillRect(hdc, rect, color) {
        brush := DllCall("gdi32\CreateSolidBrush", "UInt", this.ColorRef(color), "Ptr")
        if not brush
            return
        DllCall("user32\FillRect", "Ptr", hdc, "Ptr", rect.Ptr, "Ptr", brush)
        DllCall("gdi32\DeleteObject", "Ptr", brush)
    }

    static _RoundRect(hdc, left, top, right, bottom, radius, fill, border, borderWidth) {
        brush := DllCall("gdi32\CreateSolidBrush", "UInt", this.ColorRef(fill), "Ptr")
        pen := DllCall("gdi32\CreatePen", "Int", 0, "Int", Max(1, borderWidth),
            "UInt", this.ColorRef(border), "Ptr")
        oldBrush := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", brush, "Ptr")
        oldPen := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", pen, "Ptr")
        DllCall("gdi32\RoundRect", "Ptr", hdc, "Int", left, "Int", top,
            "Int", right, "Int", bottom, "Int", radius * 2, "Int", radius * 2)
        DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldBrush, "Ptr")
        DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldPen, "Ptr")
        DllCall("gdi32\DeleteObject", "Ptr", brush)
        DllCall("gdi32\DeleteObject", "Ptr", pen)
    }

    static _TrackLeave(hwnd) {
        te := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
        NumPut("UInt", te.Size, te, 0)
        NumPut("UInt", 0x2, te, 4)             ; TME_LEAVE
        NumPut("Ptr", hwnd, te, 8)
        DllCall("user32\TrackMouseEvent", "Ptr", te.Ptr)
    }

    static _Invalidate(hwnd) {
        DllCall("user32\InvalidateRect", "Ptr", hwnd, "Ptr", 0, "Int", 1)
    }

    static _GetWindowProc(hwnd) {
        if (A_PtrSize = 8)
            return DllCall("user32\GetWindowLongPtrW", "Ptr", hwnd, "Int", -4, "Ptr")
        return DllCall("user32\GetWindowLongW", "Ptr", hwnd, "Int", -4, "Ptr")
    }

    static _SetWindowProc(hwnd, proc) {
        if (A_PtrSize = 8)
            return DllCall("user32\SetWindowLongPtrW", "Ptr", hwnd, "Int", -4,
                "Ptr", proc, "Ptr")
        return DllCall("user32\SetWindowLongW", "Ptr", hwnd, "Int", -4,
            "Ptr", proc, "Ptr")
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

UiSkin_WindowProc(hwnd, msg, wParam, lParam) {
    return UiSkin._WindowProc(hwnd, msg, wParam, lParam)
}
