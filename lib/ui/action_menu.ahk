; Caps+S chooser: a small, non-activating list of AI actions. Clicking a row,
; pressing Enter, Esc, clicking outside or 30 seconds of inactivity act on it.
; A fixed footer row opens the custom-prompt input. Lists longer than the
; viewport scroll with the mouse wheel and show a thin position bar.
;
; Keyboard navigation (arrows, Home/End, PageUp/PageDown, Enter) works without
; activating the menu, through temporary hotkeys owned by HotkeyBinder. The
; mouse takes over as soon as it moves; a stationary pointer never overrides a
; keyboard selection.
;
; Row states follow the Windows menu conventions: a filled background on
; pointer-over plus a left indicator (so the state is not color-only). Each row
; owns its own background controls, so a hover change repaints just the old and
; new rows instead of the whole window.
class ActionMenu {
    static VisibleRows := 9
    static RowHeight := 34
    static Width := 280
    static HeaderHeight := 28
    static PromptRowHeight := 38
    static FooterHeight := 24
    static PromptId := "__prompt__"

    _hotkeys := ""
    _tasks := ""
    _gui := ""
    _frameBorder := ""
    _actions := []
    _onChoose := ""
    _rows := []
    _promptRow := ""
    _thumb := ""
    _divider := ""
    _hover := -1
    _scroll := 0
    _total := 0
    _visible := 0
    _viewportH := 0
    _promptTop := 0
    _rowH := 32
    _top := 6
    _wasDown := false
    _mouseMode := true
    _lastMx := ""
    _lastMy := ""

    __New(hotkeys, tasks) {
        this._hotkeys := hotkeys
        this._tasks := tasks
    }

    Show(actions, onChoose) {
        this._actions := actions
        this._onChoose := onChoose
        this._ShowPage()
    }

    Close() {
        this._Close()
    }

    _ShowPage() {
        this._Close()
        scale := A_ScreenDPI / 96
        rowH := Round(ActionMenu.RowHeight * scale)
        pad := Round(16 * scale)
        width := Round(ActionMenu.Width * scale)
        top := Round(10 * scale)
        headerH := Round(ActionMenu.HeaderHeight * scale)
        headerGap := Round(6 * scale)
        barW := Round(3 * scale)
        dividerH := Max(1, Round(1 * scale))
        promptH := Round(ActionMenu.PromptRowHeight * scale)
        footH := Round(ActionMenu.FooterHeight * scale)
        bottomPad := Round(8 * scale)
        total := this._actions.Length

        ; GetCursorPos is always in screen coordinates. MouseGetPos depends on
        ; the thread's CoordMode, and a timer thread starts with the
        ; auto-execute thread's setting (Client by default), which shifted the
        ; hit-test by the active window's client origin.
        UiPlacement.Cursor(&mouseX, &mouseY)
        mon := UiPlacement.MonitorAt(mouseX, mouseY)
        MonitorGetWorkArea(mon, &left, &workTop, &right, &workBottom)
        margin := Round(8 * scale)

        viewportTop := top + headerH + headerGap
        fixedH := viewportTop + dividerH + promptH + footH + bottomPad
        maxRows := Floor((workBottom - workTop - margin * 2 - fixedH) / rowH)
        visible := Min(total, ActionMenu.VisibleRows, Max(1, maxRows))
        viewportH := visible * rowH
        promptY := viewportTop + viewportH + dividerH
        footY := promptY + promptH
        height := footY + footH + bottomPad

        g := Gui(, "Capslock2 AI")
        ; WS_EX_NOACTIVATE: clicking the menu must not take focus away from the
        ; app the selection came from, otherwise the text is gone by the time
        ; the action runs.
        g.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale +E0x08000000")
        g.BackColor := "c" . UiTheme.Bg
        g.MarginX := 0
        g.MarginY := 0

        chipSize := Round(22 * scale)
        g.SetFont("s8 bold c" . UiTheme.OnAccent, UiTheme.Font)
        chip := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x1 +0x80 Background{}", pad, top + (headerH - chipSize) // 2, chipSize, chipSize, UiTheme.Accent), "AI")
        this._RoundControl(chip, chipSize, chipSize, Round(5 * scale))
        titleX := pad + chipSize + Round(8 * scale)
        g.SetFont("s10 bold c" . UiTheme.TextPrimary, UiTheme.Font)
        titleCtrl := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 Background{}", titleX, top, width - titleX - pad - Round(24 * scale), headerH, UiTheme.Bg), Strings.T("动作"))
        closeW := Round(20 * scale)
        g.SetFont("s10 c" . UiTheme.TextMuted, UiTheme.Font)
        closeCtrl := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x1 +0x80 Background{}", width - pad - closeW, top, closeW, headerH, UiTheme.Bg), Chr(0x2715))
        closeCtrl.OnEvent("Click", this._Escape.Bind(this))

        g.SetFont("s10 c" . UiTheme.TextPrimary, UiTheme.Font)
        rows := []
        for index, action in this._actions {
            y := viewportTop + (index - 1) * rowH
            ; Opaque full-width row background; hover changes only this
            ; control's colour and repaints it.
            bg := g.Add("Text", Format("x0 y{} w{} h{} Background{}", y, width, rowH, UiTheme.Bg), "")
            bg.OnEvent("Click", this._Choose.Bind(this, action["Id"]))
            bar := g.Add("Text", Format("x0 y{} w{} h{} Background{}", y, barW, rowH, UiTheme.Bg), "")
            bar.OnEvent("Click", this._Choose.Bind(this, action["Id"]))
            ; Opaque label with the same background as its row: the label
            ; repaints its own background together with the text, so wiping
            ; the row background cannot leave the text missing.
            menuLabel := action["Label"]
            if (action.Has("Favorite") and action["Favorite"])
                menuLabel := Chr(0x2605) . " " . menuLabel
            label := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 Background{}", pad, y, width - pad * 2, rowH, UiTheme.Bg), menuLabel)
            label.OnEvent("Click", this._Choose.Bind(this, action["Id"]))
            rows.Push({Id: action["Id"], Bg: bg, Bar: bar, Label: label})
        }

        ; The prompt row stays fixed below the scrollable viewport, and the
        ; footer covers any row that would otherwise paint below it.
        divider := g.Add("Text", Format("x0 y{} w{} h{} Background{}", viewportTop + viewportH, width, dividerH, UiTheme.Divider), "")
        promptBg := g.Add("Text", Format("x0 y{} w{} h{} Background{}", promptY, width, promptH, UiTheme.Bg), "")
        promptBg.OnEvent("Click", this._Choose.Bind(this, ActionMenu.PromptId))
        promptBar := g.Add("Text", Format("x0 y{} w{} h{} Background{}", promptY, barW, promptH, UiTheme.Bg), "")
        promptBar.OnEvent("Click", this._Choose.Bind(this, ActionMenu.PromptId))
        hintW := Round(52 * scale)
        hintX := width - pad - hintW
        g.SetFont("s10 c" . UiTheme.AiAccent, UiTheme.Font)
        promptLabel := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 Background{}", pad, promptY, width - pad * 2 - hintW - Round(4 * scale), promptH, UiTheme.Bg), "+ " . Strings.T("输入提示词…"))
        promptLabel.OnEvent("Click", this._Choose.Bind(this, ActionMenu.PromptId))
        g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        promptHint := g.Add("Text", Format("x{} y{} w{} h{} +0x2 +0x200 +0x80 Background{}", hintX, promptY, hintW, promptH, UiTheme.Bg), Strings.T("自定义"))
        promptHint.OnEvent("Click", this._Choose.Bind(this, ActionMenu.PromptId))
        promptRow := {Bg: promptBg, Bar: promptBar, Label: promptLabel, Hint: promptHint, Prompt: true}

        footBg := g.Add("Text", Format("x0 y{} w{} h{} Background{}", footY, width, footH + bottomPad, UiTheme.Bg), "")
        g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 Background{}", pad, footY, width - pad * 2, footH, UiTheme.Bg), Strings.T("↑↓ 选择 · Enter 执行 · Esc 关闭"))

        thumb := ""
        if (total > visible) {
            thumbW := Round(3 * scale)
            thumbX := width - thumbW - Round(4 * scale)
            thumbH := Max(Round(rowH * 0.5), Round(viewportH * visible / total))
            ; WS_EX_TRANSPARENT keeps the thin bar from swallowing row clicks.
            thumb := g.Add("Text", Format("x{} y{} w{} h{} +E0x20 Background{}", thumbX, viewportTop, thumbW, thumbH, UiTheme.Thumb), "")
        }

        this._rows := rows
        this._promptRow := promptRow
        this._thumb := thumb
        this._divider := divider
        this._total := total
        this._visible := visible
        this._scroll := 0
        this._rowH := rowH
        this._top := viewportTop
        this._viewportH := viewportH
        this._promptTop := promptY
        this._promptRowH := promptH
        this._hover := -1
        this._wasDown := GetKeyState("LButton", "P")
        this._mouseMode := true
        this._lastMx := ""
        this._lastMy := ""
        this._UpdateRowVisibility()

        posX := Min(mouseX, right - width - margin)
        posX := Max(left + margin, posX)
        posY := mouseY
        if (posY + height > workBottom - margin)
            posY := workBottom - height - margin
        posY := Max(workTop + margin, posY)

        this._frameBorder := UiFrameBorder(g, width, height, 0, UiTheme.Divider)
        g.Show(Format("NoActivate x{} y{} w{} h{}", posX, posY, width, height))
        UiDragSet(g.Hwnd, 0, 0, width - pad - closeW - Round(8 * scale), top + headerH)
        UiSurface.Round(g.Hwnd, width, height, Round(12 * scale))

        this._gui := g
        this._hotkeys.TempBind("$Esc", this._Escape.Bind(this))
        this._hotkeys.TempBind("WheelUp", this._Wheel.Bind(this, -1))
        this._hotkeys.TempBind("WheelDown", this._Wheel.Bind(this, 1))
        ; The $ prefix uses the keyboard hook so these keys still reach the
        ; menu while a latched Caps layer's InputHook is filtering keys.
        this._hotkeys.TempBind("$Up", this._KeyMove.Bind(this, -1))
        this._hotkeys.TempBind("$Down", this._KeyMove.Bind(this, 1))
        this._hotkeys.TempBind("$PgUp", this._KeyPage.Bind(this, -1))
        this._hotkeys.TempBind("$PgDn", this._KeyPage.Bind(this, 1))
        this._hotkeys.TempBind("$Home", this._KeyEdge.Bind(this, false))
        this._hotkeys.TempBind("$End", this._KeyEdge.Bind(this, true))
        this._hotkeys.TempBind("$Enter", this._KeyEnter.Bind(this))
        this._tasks.Every("ai.menu.tick", 40, this._Tick.Bind(this))
        this._tasks.After("ai.menu.timeout", 30000, this._Escape.Bind(this))
        UiMotion.FadeIn(g.Hwnd, this._tasks, "ai.menu.fade")
        this._Tick()
    }

    _RoundControl(ctrl, w, h, radius) {
        try {
            hRgn := DllCall("gdi32\CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", w + 1, "Int", h + 1, "Int", radius * 2, "Int", radius * 2, "Ptr")
            if hRgn
                DllCall("user32\SetWindowRgn", "Ptr", ctrl.Hwnd, "Ptr", hRgn, "Int", 1)
        }
    }

    _Choose(id, *) {
        handler := this._onChoose
        this._Close()
        if IsObject(handler)
            try handler.Call(id)
    }

    _Escape(*) {
        this._Close()
    }

    ; One wheel notch scrolls one row, then the highlight follows the pointer
    ; again (the wheel counts as mouse input).
    _Wheel(direction, *) {
        if not IsObject(this._gui)
            return
        maxScroll := Max(0, this._total - this._visible)
        next := Max(0, Min(maxScroll, this._scroll + direction))
        this._ScrollTo(next)
        this._mouseMode := true
        this._SetHover(this._HoverFromPointer())
    }

    _ScrollTo(next) {
        if (next = this._scroll)
            return
        this._scroll := next
        for index, row in this._rows {
            y := this._top + (index - 1) * this._rowH - next * this._rowH
            row.Bg.Move(, y)
            row.Bar.Move(, y)
            row.Label.Move(, y)
        }
        this._UpdateRowVisibility()
        this._UpdateThumb()
    }

    ; Rows outside the viewport must be hidden, or a scrolled row would paint
    ; over the fixed header and footer.
    _UpdateRowVisibility() {
        for index, row in this._rows {
            rowIndex := index - 1
            visible := (rowIndex >= this._scroll) and (rowIndex < this._scroll + this._visible)
            row.Bg.Visible := visible
            row.Bar.Visible := visible
            row.Label.Visible := visible
        }
    }

    _KeyMove(delta, *) {
        if not IsObject(this._gui)
            return
        this._mouseMode := false
        cur := this._hover
        if (cur < 0 or cur > this._total) {
            ; First key press: positive moves pick the first visible row, negative
            ; moves pick the last visible action row.
            next := delta > 0 ? this._scroll : this._scroll + this._visible - 1
        } else {
            next := cur + delta
        }
        next := Max(0, Min(this._total, next))
        this._EnsureVisible(next)
        this._SetHover(next)
    }

    _KeyPage(direction, *) {
        if not IsObject(this._gui)
            return
        this._mouseMode := false
        cur := this._hover
        if (cur < 0 or cur > this._total)
            cur := this._scroll
        next := Max(0, Min(this._total, cur + direction * Max(1, this._visible)))
        this._EnsureVisible(next)
        this._SetHover(next)
    }

    _KeyEdge(toEnd, *) {
        if not IsObject(this._gui)
            return
        this._mouseMode := false
        next := toEnd ? this._total : 0
        this._EnsureVisible(next)
        this._SetHover(next)
    }

    _KeyEnter(*) {
        if not IsObject(this._gui)
            return
        index := this._hover
        if (index < 0)
            return
        if (index >= this._total) {
            this._Choose(ActionMenu.PromptId)
            return
        }
        if (index < this._rows.Length)
            this._Choose(this._rows[index + 1].Id)
    }

    ; Keep the selected action row inside the viewport. The prompt row is fixed
    ; and therefore never needs scrolling.
    _EnsureVisible(index) {
        if (index >= this._total)
            return
        maxScroll := Max(0, this._total - this._visible)
        next := this._scroll
        if (index < next)
            next := index
        else if (index >= next + this._visible)
            next := index - this._visible + 1
        next := Max(0, Min(maxScroll, next))
        this._ScrollTo(next)
    }

    _UpdateThumb() {
        if not IsObject(this._thumb)
            return
        maxScroll := this._total - this._visible
        if (maxScroll <= 0)
            return
        thumbH := Max(Round(this._rowH * 0.5), Round(this._viewportH * this._visible / this._total))
        y := this._top + Round((this._viewportH - thumbH) * this._scroll / maxScroll)
        this._thumb.Move(, y, , thumbH)
    }

    ; Hover, click-away and press tracking in one timer callback. Only pointer
    ; movement switches back to mouse-driven selection, so a stationary mouse
    ; does not overwrite a keyboard selection.
    _Tick() {
        if not IsObject(this._gui)
            return
        UiPlacement.Cursor(&mx, &my)
        WinGetPos(&wx, &wy, &ww, &wh, "ahk_id " . this._gui.Hwnd)
        inside := (mx >= wx and mx < wx + ww and my >= wy and my < wy + wh)
        moved := (mx != this._lastMx or my != this._lastMy)
        this._lastMx := mx
        this._lastMy := my
        if moved
            this._mouseMode := true
        down := GetKeyState("LButton", "P")
        if inside {
            if (moved or this._mouseMode)
                this._SetHover(this._HoverFromPointer())
        } else {
            if (moved or this._mouseMode)
                this._SetHover(-1)
            ; A fresh press outside the window dismisses the menu. A button
            ; already held when the menu opened does not.
            if (down and not this._wasDown)
                this._Close()
        }
        this._wasDown := down
    }

    _HoverFromPointer() {
        if not IsObject(this._gui)
            return -1
        UiPlacement.Cursor(&mx, &my)
        WinGetPos(&wx, &wy, &ww, &wh, "ahk_id " . this._gui.Hwnd)
        if not (mx >= wx and mx < wx + ww and my >= wy and my < wy + wh)
            return -1
        WinGetClientPos(&cx, &cy, , , "ahk_id " . this._gui.Hwnd)
        return this._IndexAt(my - cy)
    }

    _IndexAt(localY) {
        if (localY >= this._top and localY < this._top + this._viewportH) {
            row := this._scroll + Floor((localY - this._top) / this._rowH)
            if (row >= 0 and row < this._total)
                return row
        } else if (localY >= this._promptTop and localY < this._promptTop + this._promptRowH) {
            return this._total
        }
        return -1
    }

    _SetHover(index) {
        if (index = this._hover)
            return
        old := this._hover
        this._hover := index
        if (old >= 0)
            this._PaintIndex(old, false)
        if (index >= 0)
            this._PaintIndex(index, true)
    }

    _PaintIndex(index, active) {
        if (index = this._total) {
            if IsObject(this._promptRow)
                this._PaintRow(this._promptRow, active)
            return
        }
        if (index >= 0 and index < this._rows.Length)
            this._PaintRow(this._rows[index + 1], active)
    }

    ; Repaints only this row's background and indicator. Repainting the whole
    ; window on every hover change flickered while the mouse swept the rows.
    _PaintRow(row, active) {
        isPrompt := row.HasProp("Prompt") and row.Prompt
        row.Bg.Opt("+Background" . (active ? UiTheme.Hover : UiTheme.Bg))
        ActionMenu.RedrawControl(row.Bg.Hwnd)
        row.Bar.Opt("+Background" . (active or isPrompt ? UiTheme.Accent : UiTheme.Bg))
        ActionMenu.RedrawControl(row.Bar.Hwnd)
        row.Label.Opt("+Background" . (active ? UiTheme.Hover : UiTheme.Bg))
        if isPrompt
            row.Label.Opt("c" . (active ? UiTheme.TextPrimary : UiTheme.AiAccent))
        ActionMenu.RedrawControl(row.Label.Hwnd)
        if (row.HasProp("Hint") and IsObject(row.Hint)) {
            row.Hint.Opt("+Background" . (active ? UiTheme.Hover : UiTheme.Bg))
            ActionMenu.RedrawControl(row.Hint.Hwnd)
        }
    }

    static RedrawControl(hwnd) {
        ; RDW_INVALIDATE | RDW_ERASE | RDW_UPDATENOW
        if hwnd
            DllCall("RedrawWindow", "Ptr", hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0105)
    }

    _Close() {
        this._tasks.Cancel("ai.menu.tick")
        this._tasks.Cancel("ai.menu.timeout")
        this._tasks.Cancel("ai.menu.fade")
        this._hotkeys.TempUnbind("$Esc")
        this._hotkeys.TempUnbind("WheelUp")
        this._hotkeys.TempUnbind("WheelDown")
        this._hotkeys.TempUnbind("$Up")
        this._hotkeys.TempUnbind("$Down")
        this._hotkeys.TempUnbind("$PgUp")
        this._hotkeys.TempUnbind("$PgDn")
        this._hotkeys.TempUnbind("$Home")
        this._hotkeys.TempUnbind("$End")
        this._hotkeys.TempUnbind("$Enter")
        if IsObject(this._gui) {
            UiDragRemove(this._gui.Hwnd)
            try this._gui.Destroy()
            this._gui := ""
        }
        this._rows := []
        this._promptRow := ""
        this._thumb := ""
        this._divider := ""
        this._frameBorder := ""
        this._hover := -1
        this._scroll := 0
    }
}
