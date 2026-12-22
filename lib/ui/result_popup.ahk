; Translation result popup: display, copy, scroll and temporary Esc. It never
; starts a request itself.
;
; Busy -> answer happens in the SAME window: Update() swaps the text and
; animates the height around a stable anchor instead of closing and reopening.
; The width is fixed for the life of the popup, so growing content never makes
; the whole window shift sideways. Heights come from real GDI measurements of
; the Edit's font, not a characters-times-constant guess. Sizes are DPI-aware.
class ResultPopup {
    _tasks := ""
    _hotkeys := ""
    _gui := ""
    _text := ""
    _onDismiss := ""
    _edit := ""
    _titleCtrl := ""
    _copyBtn := ""
    _closeBtn := ""
    _frameBorder := ""
    _editW := 0
    _editH := 0
    _winW := 0
    _winH := 0
    _winX := 0
    _winY := 0
    _scale := 1
    _editY := 0
    _padBottom := 0
    _maxEditH := 0
    _workLeft := 0
    _workTop := 0
    _workRight := 0
    _workBottom := 0
    _anchorX := 0
    _anchorY := 0
    _above := true
    _busyBase := ""
    _busyStep := 0
    _onCancel := ""
    _escBound := false
    _escSuspended := false

    __New(tasks, hotkeys) {
        this._tasks := tasks
        this._hotkeys := hotkeys
    }

    ; Called only when the user closes the window (Esc or the close button).
    ; Internal Show() and Dismiss() calls do not fire it, so a caller can abort
    ; an in-flight request.
    SetOnDismiss(fn) {
        this._onDismiss := fn
    }

    ; While set, Esc calls this handler instead of only closing the popup. The
    ; translation adapter installs it after each Show; after a request finishes,
    ; cancellation is a harmless no-op.
    SetOnCancel(fn) {
        this._onCancel := fn
    }

    Show(text, title := "", caption := "") {
        this._Dismiss(false)
        this._text := text
        if (title = "")
            title := Strings.T("翻译")
        if (caption = "")
            caption := Strings.T("Capslock2 翻译")

        scale := A_ScreenDPI / 96
        this._scale := scale
        frame := this._Frame(scale)

        g := Gui(, caption)
        g.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale")
        g.BackColor := "c" . UiTheme.Bg
        g.MarginX := 0
        g.MarginY := 0
        g.OnEvent("Escape", (*) => this._Dismiss(true))

        g.SetFont("s8 c" . UiTheme.TextSecondary, UiTheme.Font)
        titleCtrl := g.Add("Text", Format("x{} y{} w{} h{}", frame.Pad, frame.HeaderY + Round(2 * scale), frame.TitleW, frame.HeaderH), title)
        this._titleCtrl := titleCtrl

        g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        copyBtn := g.Add("Text", Format("x{} y{} +0x200", frame.CopyX, frame.HeaderY + Round(3 * scale)), Strings.T("复制"))
        copyBtn.OnEvent("Click", (*) => this._Copy(copyBtn))
        this._copyBtn := copyBtn

        g.SetFont("s10 c" . UiTheme.TextMuted, UiTheme.Font)
        closeBtn := g.Add("Text", Format("x{} y{} +0x200", frame.CloseX, frame.HeaderY), Chr(0x2715))
        closeBtn.OnEvent("Click", (*) => this._Dismiss(true))
        this._closeBtn := closeBtn

        g.SetFont("s12 c" . UiTheme.TextPrimary, UiTheme.Font)
        editOptions := Format("ReadOnly -E0x200 +Wrap +VScroll x{} y{} w{} h{} +Backgroundc{}",
            frame.Pad, frame.EditY, frame.EditW, frame.MinEditH, UiTheme.Bg)
        this._edit := g.Add("Edit", editOptions, text)

        measured := this._Measure(text, frame.EditW, UiText.FontOf(this._edit), frame.MaxEditH)
        editH := measured.EditH
        this._edit.Move(, , frame.EditW, editH)
        winH := frame.EditY + editH + frame.PadBottom

        this._editW := frame.EditW
        this._editH := editH
        this._winW := frame.WinW
        this._winH := winH
        this._editY := frame.EditY
        this._padBottom := frame.PadBottom
        this._maxEditH := frame.MaxEditH
        this._workLeft := frame.WorkLeft
        this._workTop := frame.WorkTop
        this._workRight := frame.WorkRight
        this._workBottom := frame.WorkBottom

        placed := UiPlacement.NearCursor(frame.WinW, winH, Round(12 * scale), Round(24 * scale), frame.Margin)
        this._winX := placed.X
        this._winY := placed.Y
        this._above := placed.Above
        this._anchorX := placed.X + frame.WinW // 2
        this._anchorY := placed.Above ? placed.Y + winH : placed.Y

        this._frameBorder := UiFrameBorder(g, frame.WinW, winH, 0, UiTheme.Divider)
        g.Show(Format("NoActivate x{} y{} w{} h{}", placed.X, placed.Y, frame.WinW, winH))
        UiDragSet(g.Hwnd, 0, 0, frame.CopyX - Round(8 * scale),
            frame.HeaderY + Round(2 * scale) + frame.HeaderH)
        this._gui := g
        UiSurface.Round(g.Hwnd, frame.WinW, winH, Round(UiTheme.Radius * scale))
        this._ApplyScroll(measured.NeedsScroll)
        this._hotkeys.TempBind("$Esc", this._OnEsc.Bind(this))
        this._escBound := true
        UiMotion.FadeIn(g.Hwnd, this._tasks, "popup.fade")
    }

    ; Geometry that stays constant for the popup's lifetime. Width is a fixed
    ; DPI-scaled panel width so updates never change it.
    _Frame(scale) {
        UiPlacement.Cursor(&cursorX, &cursorY)
        mon := UiPlacement.MonitorAt(cursorX, cursorY)
        MonitorGetWorkArea(mon, &workLeft, &workTop, &workRight, &workBottom)
        margin := Round(8 * scale)
        winW := Round(UiTheme.PanelWidth * scale)
        winW := Min(winW, Max(Round(300 * scale), workRight - workLeft - margin * 2))
        pad := Round(16 * scale)
        editW := winW - pad * 2
        headerY := Round(14 * scale)
        headerH := Round(24 * scale)
        closeW := Round(20 * scale)
        closeX := winW - pad - closeW
        copyW := Round(50 * scale)
        copyX := closeX - Round(8 * scale) - copyW
        titleW := Max(Round(40 * scale), copyX - pad - Round(8 * scale))
        editY := Round(46 * scale)
        padBottom := Round(14 * scale)
        minEditH := Round(70 * scale)
        maxEditH := Max(minEditH, Floor((workBottom - workTop) * 0.55))
        return {
            WinW: winW, Pad: pad, EditW: editW, HeaderY: headerY, HeaderH: headerH,
            CloseX: closeX, CopyX: copyX, TitleW: titleW, EditY: editY,
            PadBottom: padBottom, MinEditH: minEditH, MaxEditH: maxEditH, Margin: margin,
            WorkLeft: workLeft, WorkTop: workTop, WorkRight: workRight, WorkBottom: workBottom
        }
    }

    ; Replaces the text and title in the existing window and animates the height
    ; around the fixed anchor. Falls back to Show() when no window is open.
    Update(text, title := "", caption := "") {
        if not IsObject(this._gui) {
            this.Show(text, title, caption)
            return
        }
        this._tasks.Cancel("popup.busy")
        this._text := text
        this._edit.Value := text
        if (title != "")
            this._titleCtrl.Value := title

        scale := this._scale
        measured := this._Measure(text, this._editW, UiText.FontOf(this._edit), this._maxEditH)
        this._editH := measured.EditH
        this._edit.Move(, , this._editW, measured.EditH)
        this._ApplyScroll(measured.NeedsScroll)

        newH := this._editY + measured.EditH + this._padBottom
        WinGetPos(&oldX, &oldY, , &oldH, "ahk_id " . this._gui.Hwnd)
        ; A manual drag moves the window without updating the stored anchor.
        ; Rebase on the new top-left so the next height change keeps that place.
        if (oldX != this._winX or oldY != this._winY) {
            this._anchorX := oldX + this._winW // 2
            this._above := false
            this._anchorY := oldY
        }
        margin := Round(8 * scale)
        newX := this._anchorX - this._winW // 2
        newX := Max(this._workLeft + margin, Min(newX, this._workRight - this._winW - margin))
        newY := this._above ? this._anchorY - newH : this._anchorY
        newY := Max(this._workTop + margin, Min(newY, this._workBottom - newH - margin))

        this._winX := newX
        this._winY := newY
        this._winH := newH
        this._anchorX := newX + this._winW // 2
        this._anchorY := this._above ? newY + newH : newY

        winW := this._winW
        radius := Round(UiTheme.Radius * scale)
        hwnd := this._gui.Hwnd
        UiMotion.Tween(this._tasks, "popup.resize", UiTheme.FadeInMs,
            this._ResizeStep.Bind(this, hwnd, oldX, oldY, newX, newY, oldH, newH, winW, radius))
    }

    _ResizeStep(hwnd, oldX, oldY, newX, newY, oldH, newH, winW, radius, p) {
        x := Round(oldX + (newX - oldX) * p)
        y := Round(oldY + (newY - oldY) * p)
        h := Round(oldH + (newH - oldH) * p)
        try {
            WinMove(x, y, winW, h, "ahk_id " . hwnd)
            UiSurface.Round(hwnd, winW, h, radius)
            if IsObject(this._frameBorder)
                this._frameBorder.Resize(winW, h)
        } catch {
        }
    }

    ShowBusy(text := "", title := "", caption := "") {
        if (text = "")
            text := Strings.T("正在翻译...")
        if (title = "")
            title := Strings.T("翻译中")
        this.Show(text, title, caption)
        this._busyBase := RTrim(text, ".")
        this._busyStep := 0
        this._tasks.Every("popup.busy", 450, this._AnimateBusy.Bind(this))
    }

    IsShown() => IsObject(this._gui)

    ; While the follow-up dialog is open it owns Esc; the popup's global Esc
    ; hotkey must be off so canceling the input cannot close the answer window.
    SuspendEsc() {
        this._escSuspended := true
        if this._escBound {
            this._hotkeys.TempUnbind("$Esc")
            this._escBound := false
        }
    }

    ResumeEsc() {
        this._escSuspended := false
        if IsObject(this._gui) and not this._escBound {
            this._hotkeys.TempBind("$Esc", this._OnEsc.Bind(this))
            this._escBound := true
        }
    }

    ScrollToBottom() {
        if not IsObject(this._edit)
            return
        ; WM_VSCROLL with SB_BOTTOM = 7.
        PostMessage(0x115, 7, 0, , "ahk_id " . this._edit.Hwnd)
    }

    ; offset is 0-based into the LF-normalized text returned by Edit.Value; the
    ; control stores CRLF internally, so every preceding line break adds one.
    ScrollToOffset(offset) {
        if not IsObject(this._edit)
            return
        offset := Max(0, offset)
        prefix := SubStr(this._edit.Value, 1, offset)
        newlines := 0
        start := 1
        while (found := InStr(prefix, "`n", , start)) {
            newlines += 1
            start := found + 1
        }
        winOffset := offset + newlines
        ; EM_SETSEL then EM_SCROLLCARET, without focusing (the popup is inactive).
        PostMessage(0xB1, winOffset, winOffset, , "ahk_id " . this._edit.Hwnd)
        PostMessage(0xB7, 0, 0, , "ahk_id " . this._edit.Hwnd)
    }

    ; Small liveness cue inside the same window while a request is running.
    _AnimateBusy() {
        if not IsObject(this._edit)
            return
        this._busyStep := Mod(this._busyStep + 1, 4)
        dots := ""
        loop this._busyStep
            dots .= "."
        this._edit.Value := this._busyBase . dots
    }

    Dismiss() {
        this._Dismiss(false)
    }

    _OnEsc(*) {
        if IsObject(this._onCancel) {
            handler := this._onCancel
            this._onCancel := ""
            handler.Call()
            return
        }
        this._Dismiss(true)
    }

    _Measure(text, editW, fontHwnd, maxEditH) {
        scale := this._scale
        contentH := UiText.EditHeight(text, fontHwnd, editW) + Round(12 * scale)
        minH := Round(70 * scale)
        needsScroll := contentH > maxEditH
        editH := Min(Max(contentH, minH), maxEditH)
        return {EditH: editH, NeedsScroll: needsScroll}
    }

    _ApplyScroll(needs) {
        if not IsObject(this._edit)
            return
        ; SB_VERT = 1: show the bar only when the text overflows.
        DllCall("ShowScrollBar", "Ptr", this._edit.Hwnd, "Int", 1, "Int", needs ? 1 : 0)
    }

    _Copy(btn) {
        A_Clipboard := this._text
        this._tasks.Cancel("popup.copy")
        btn.Value := Strings.T("已复制")
        btn.Opt("c" . UiTheme.AiAccent)
        this._tasks.After("popup.copy", 800, (*) => this._ResetCopy(btn))
    }

    _ResetCopy(btn) {
        try {
            btn.Value := Strings.T("复制")
            btn.Opt("c" . UiTheme.TextMuted)
        }
    }

    _Dismiss(userInitiated) {
        this._tasks.Cancel("popup.busy")
        this._tasks.Cancel("popup.copy")
        this._tasks.Cancel("popup.resize")
        this._tasks.Cancel("popup.fade")
        this._hotkeys.TempUnbind("$Esc")
        this._escBound := false
        this._escSuspended := false
        if IsObject(this._gui) {
            UiDragRemove(this._gui.Hwnd)
            try this._gui.Destroy()
            this._gui := ""
        }
        this._edit := ""
        this._titleCtrl := ""
        this._copyBtn := ""
        this._closeBtn := ""
        this._frameBorder := ""
        this._onCancel := ""
        if (userInitiated and IsObject(this._onDismiss)) {
            handler := this._onDismiss
            this._onDismiss := ""
            try handler.Call()
        }
    }
}
