; Bottom-centre Caps layer status HUD. It is click-through and never activates.
; On a hold it appears after a short delay; while latched it shows the full
; hint strip briefly and then shrinks to a persistent small badge. State changes
; come from the capsule controller through App; this class creates no timers
; outside the shared TaskHost.
class CapsHudUi {
    ; Match CapsController's short-press boundary (250ms, strictly less); this
    ; avoids a gap where releasing Caps is neither a short press nor a hold.
    static HoldDelayMs := 250
    static LatchFullMs := 2800
    static NoticeMs := 2200
    static GuardPeriodMs := 250
    static HoldTimer := "caps.hud.hold"
    static ShrinkTimer := "caps.hud.shrink"
    static NoticeTimer := "caps.hud.notice"
    static GuardTimer := "caps.hud.guard"

    _tasks := ""
    _config := ""
    _keymap := ""
    _window := ""
    _input := ""
    _reporter := ""
    _hidden := false
    _enabled := false
    _mode := "hidden"
    _latchedShown := false
    _gui := ""
    _accent := ""
    _header := ""
    _hints := ""
    _frame := ""
    _shown := false
    _headerText := ""
    _hintText := ""
    _boxW := 0
    _boxH := 0
    _noticeActive := false
    _noticeText := ""

    __New(tasks, config, keymap, window, input, reporter := "", hidden := false) {
        this._tasks := tasks
        this._config := config
        this._keymap := keymap
        this._window := window
        this._input := input
        this._reporter := reporter
        this._hidden := hidden
    }

    Configure() {
        this._enabled := false
        try this._enabled := this._config.Get("Basic", "ShowCapsHud") ? true : false
        this._CancelTimers()
        this._mode := "hidden"
        this._latchedShown := false
        this._noticeActive := false
        this._noticeText := ""
        this._DisposeGui()
    }

    Mode() => this._mode
    HeaderText() => this._headerText
    HintText() => this._hintText
    BoxWidth() => this._boxW
    BoxHeight() => this._boxH
    IsShown() => this._shown

    ; Called by App for Caps state transitions and (via TaskHost) UI changes.
    Sync() {
        if (not this._enabled or not IsObject(this._input)) {
            this._Hide()
            return
        }
        state := this._ReadState()
        if (state.Suspended or not state.Capturing or this._IsOwnForeground()) {
            this._Hide()
            return
        }
        if state.Latched {
            this._Cancel(CapsHudUi.HoldTimer)
            if not this._latchedShown {
                this._latchedShown := true
                this._Cancel(CapsHudUi.ShrinkTimer)
                this._mode := "expanded"
                this._RenderExpanded(true)
                if IsObject(this._tasks)
                    this._tasks.After(CapsHudUi.ShrinkTimer, CapsHudUi.LatchFullMs, () => this._Shrink())
            } else if (this._mode = "badge") {
                this._RenderBadge()
            } else {
                this._mode := "expanded"
                this._RenderExpanded(true)
            }
            return
        }
        if this._latchedShown {
            this._latchedShown := false
            this._Cancel(CapsHudUi.ShrinkTimer)
            this._Hide()
        }
        if (this._mode = "expanded") {
            this._RenderExpanded(false)
        } else if (this._mode = "hidden") {
            this._mode := "holdWait"
            if IsObject(this._tasks)
                this._tasks.After(CapsHudUi.HoldTimer, CapsHudUi.HoldDelayMs, () => this._OnHold())
        }
    }

    ; Hide without changing the configured preference. Used when a Capslock2 UI
    ; takes the foreground (settings, screenshot, reference window, ...).
    Hide() {
        this._Hide()
    }

    ; Show a short unbound-key cue only while the HUD is already visible. It is
    ; independent of the Info toast level so reducing notification noise does
    ; not make swallowed keys silent.
    ShowUnbound(keyName) {
        if (not this._enabled or not this._shown)
            return false
        state := this._ReadState()
        if (state.Suspended or not state.Capturing or this._IsOwnForeground()
            or this._IsFullScreenBlocked())
            return false
        view := this._CurrentView()
        header := this._HeaderFor(view, state.Latched)
        this._noticeActive := true
        this._noticeText := Format(Strings.T("当前层未绑定：{}"), KeyHelpModel.KeyText(keyName))
        this._RenderExpanded(state.Latched)
        if IsObject(this._tasks)
            this._tasks.After(CapsHudUi.NoticeTimer, CapsHudUi.NoticeMs, () => this._EndNotice())
        return true
    }

    _Hide() {
        this._CancelTimers()
        this._mode := "hidden"
        this._latchedShown := false
        this._noticeActive := false
        this._noticeText := ""
        this._HideWindow()
    }

    _ReadState() {
        suspended := false
        capturing := false
        latched := false
        layer := "-"
        try suspended := this._input.IsSuspended()
        try capturing := this._input.IsCapturing
        try latched := this._input.IsLatched()
        try layer := this._input.CurrentLayer()
        if (layer != "base" and layer != "alt" and layer != "win")
            layer := "base"
        return {Suspended: suspended, Capturing: capturing, Latched: latched, Layer: layer}
    }

    _OnHold() {
        if (this._mode != "holdWait")
            return
        state := this._ReadState()
        if (state.Suspended or not state.Capturing or state.Latched or this._IsOwnForeground()) {
            this._HideWindow()
            this._mode := "hidden"
            return
        }
        this._mode := "expanded"
        this._RenderExpanded(false)
    }

    _Shrink() {
        if (not this._latchedShown or this._mode != "expanded")
            return
        state := this._ReadState()
        if (state.Suspended or not state.Capturing or not state.Latched or this._IsOwnForeground()) {
            this._Hide()
            return
        }
        this._mode := "badge"
        if not this._noticeActive
            this._RenderBadge()
    }

    _EndNotice() {
        if not this._noticeActive
            return
        this._noticeActive := false
        this._noticeText := ""
        if not this._enabled {
            this._Hide()
            return
        }
        state := this._ReadState()
        if (state.Suspended or not state.Capturing or this._IsOwnForeground()) {
            this._Hide()
            return
        }
        if (state.Latched) {
            if (this._mode = "badge") {
                this._RenderBadge()
            } else {
                this._mode := "expanded"
                this._RenderExpanded(true)
            }
        } else if (this._mode = "expanded") {
            this._RenderExpanded(false)
        } else {
            this._Hide()
        }
    }

    _IsOwnForeground() {
        try {
            exe := this._window.ActiveExe()
            return exe != "" and this._window.IsOwnExe(exe)
        } catch {
            return false
        }
    }

    _CancelTimers() {
        this._Cancel(CapsHudUi.HoldTimer)
        this._Cancel(CapsHudUi.ShrinkTimer)
        this._Cancel(CapsHudUi.NoticeTimer)
        this._Cancel(CapsHudUi.GuardTimer)
    }

    _Cancel(name) {
        if IsObject(this._tasks)
            try this._tasks.Cancel(name)
    }

    _CurrentView() {
        exe := ""
        layer := "base"
        try exe := this._window.ActiveExe()
        try {
            stateLayer := this._input.CurrentLayer()
            if (stateLayer = "alt" or stateLayer = "win" or stateLayer = "base")
                layer := stateLayer
        }
        return {Exe: exe, Layer: layer, Model: KeyHelpModel.Build(this._keymap, exe, "")}
    }

    _HeaderFor(view, latched) {
        label := view.Layer = "alt" ? "ALT" : view.Layer = "win" ? "WIN" : "BASE"
        header := "Caps · " . label
        if (view.Model["OverrideCount"] > 0) {
            SplitPath("" . view.Exe, &fileName)
            if (fileName = "")
                fileName := "" . view.Exe
            header .= " · " . Format(Strings.T("{} 专用"), TextUtil.Truncate(fileName, 18))
        }
        if latched
            header .= " · " . Strings.T("已锁定")
        return header
    }

    _Suffix(view) {
        for item in view.Model["Layers"]["base"] {
            if (item["Key"] = "slash" and item["Adapter"] = "KeyHelp")
                return "Caps+/ " . Strings.T("速查")
        }
        return Strings.T("托盘 → 键位速查")
    }

    _RenderExpanded(latched) {
        view := this._CurrentView()
        header := this._HeaderFor(view, latched)
        items := KeyHelpModel.HudItems(view.Model, view.Layer)
        ; When the active layer already lists a KeyHelp binding, repeating the
        ; Caps+/ hint in the footer is redundant. Other layers still point at
        ; the shortcut (or the tray entry) because their list does not include it.
        hasKeyHelpItem := false
        for item in items {
            if (item["Adapter"] = "KeyHelp") {
                hasKeyHelpItem := true
                break
            }
        }
        suffix := Format(Strings.T("共 {} 项"), items.Length)
        if (not hasKeyHelpItem)
            suffix := this._Suffix(view) . " · " . suffix
        this._headerText := header
        if this._hidden {
            if this._noticeActive {
                this._hintText := this._noticeText
                return
            }
            base := KeyHelpModel.HintJoiner(items, items.Length)
            if (base = "" and items.Length = 0)
                base := Strings.T("该层暂无绑定")
            this._hintText := base = "" ? suffix : base . "  " . suffix
            return
        }

        this._EnsureGui()
        scale := A_ScreenDPI / 96
        bar := Max(2, Round(3 * scale))
        pad := Round(14 * scale)
        topPad := Round(8 * scale)
        gapY := Round(2 * scale)
        headerH := Round(18 * scale)
        work := this._WorkArea()
        maxW := Max(Round(320 * scale), Min(Round(720 * scale), work.W - Round(24 * scale)))
        minW := Round(300 * scale)
        headerFont := UiText.FontOf(this._header)
        hintFont := UiText.FontOf(this._hints)
        hint := ""
        if this._noticeActive {
            hint := this._noticeText
        } else {
            base := KeyHelpModel.HintJoiner(items, items.Length)
            if (base = "" and items.Length = 0)
                base := Strings.T("该层暂无绑定")
            hint := base = "" ? suffix : base . "  " . suffix
        }
        contentW := Max(UiText.Width(header, headerFont), UiText.Width(hint, hintFont))
        boxW := Max(minW, Min(maxW, contentW + bar + pad * 2))
        hintW := Max(1, boxW - bar - pad * 2)
        hintH := Max(Round(19 * scale), UiText.TextHeight(hint, hintFont, hintW) + Round(4 * scale))
        boxH := topPad * 2 + headerH + gapY + hintH

        this._header.Value := header
        this._hints.Value := hint
        this._header.Visible := true
        this._hints.Visible := true
        this._header.Move(bar + pad, topPad, boxW - bar - pad * 2, headerH)
        this._hints.Move(bar + pad, topPad + headerH + gapY, hintW, hintH)
        this._accent.Move(0, 0, bar, boxH)
        this._frame.Resize(boxW, boxH)
        this._PlaceAndShow(boxW, boxH)
        this._StartGuard()
        this._headerText := header
        this._hintText := hint
        this._boxW := boxW
        this._boxH := boxH
    }

    _RenderBadge() {
        view := this._CurrentView()
        header := this._HeaderFor(view, true)
        this._headerText := header
        this._hintText := ""
        if this._hidden
            return

        this._EnsureGui()
        scale := A_ScreenDPI / 96
        bar := Max(2, Round(3 * scale))
        pad := Round(12 * scale)
        headerH := Round(18 * scale)
        boxH := Round(30 * scale)
        work := this._WorkArea()
        maxW := Max(Round(200 * scale), Min(Round(720 * scale), work.W - Round(24 * scale)))
        textW := UiText.Width(header, UiText.FontOf(this._header))
        boxW := Max(Round(180 * scale), Min(maxW, textW + bar + pad * 2))

        this._header.Value := header
        this._header.Visible := true
        this._hints.Visible := false
        this._header.Move(bar + pad, (boxH - headerH) // 2, boxW - bar - pad * 2, headerH)
        this._accent.Move(0, 0, bar, boxH)
        this._frame.Resize(boxW, boxH)
        this._PlaceAndShow(boxW, boxH)
        this._StartGuard()
        this._boxW := boxW
        this._boxH := boxH
    }

    _EnsureGui() {
        if IsObject(this._gui)
            return
        g := Gui()
        ; WS_EX_NOACTIVATE | WS_EX_TRANSPARENT: the HUD never takes focus and a
        ; click passes through to whatever is underneath.
        g.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale +E0x08000020")
        g.MarginX := 0
        g.MarginY := 0
        g.BackColor := "c" . UiTheme.Bg
        g.SetFont("s9 bold c" . UiTheme.TextPrimary, UiTheme.Font)
        this._header := g.Add("Text", "x0 y0 w10 h16", "")
        g.SetFont("s9 c" . UiTheme.TextSecondary, UiTheme.Font)
        this._hints := g.Add("Text", "x0 y0 w10 h16 +Wrap", "")
        this._frame := UiFrameBorder(g, 10, 10, 0, UiTheme.Divider)
        this._accent := g.Add("Text", "x0 y0 w3 h10 Background" . UiTheme.Brand, "")
        this._gui := g
    }

    _DisposeGui() {
        this._shown := false
        if IsObject(this._gui)
            try this._gui.Destroy()
        this._gui := ""
        this._accent := ""
        this._header := ""
        this._hints := ""
        this._frame := ""
    }

    _HideWindow() {
        if this._shown and IsObject(this._gui)
            try this._gui.Hide()
        this._shown := false
    }

    _WorkArea() {
        mon := 0
        try {
            hwnd := this._window.ActiveHwnd()
            if hwnd and WinExist("ahk_id " . hwnd) {
                WinGetPos(&winX, &winY, &winW, &winH, "ahk_id " . hwnd)
                mon := UiPlacement.MonitorAt(winX + winW // 2, winY + winH // 2)
            }
        } catch {
        }
        if not mon {
            UiPlacement.Cursor(&cursorX, &cursorY)
            mon := UiPlacement.MonitorAt(cursorX, cursorY)
        }
        MonitorGetWorkArea(mon, &left, &top, &right, &bottom)
        return {L: left, T: top, R: right, B: bottom, W: right - left, H: bottom - top}
    }

    _PlaceAndShow(boxW, boxH) {
        work := this._WorkArea()
        margin := Round(12 * (A_ScreenDPI / 96))
        x := work.L + (work.W - boxW) // 2
        y := work.B - boxH - margin
        if (y < work.T + margin)
            y := work.T + margin
        this._gui.Show(Format("NoActivate x{} y{} w{} h{}", x, y, boxW, boxH))
        this._shown := true
    }

    _StartGuard() {
        if not IsObject(this._tasks) or not this._tasks.HasMethod("Every")
            return
        this._tasks.Every(CapsHudUi.GuardTimer, CapsHudUi.GuardPeriodMs, () => this._Guard())
    }

    ; Fullscreen can start without a Caps event; a light guard hides the HUD
    ; while it is visible. It uses the shared TaskHost and stops on Hide().
    _Guard() {
        if (not this._shown or this._mode = "hidden") {
            this._Cancel(CapsHudUi.GuardTimer)
            return
        }
        state := this._ReadState()
        if (state.Suspended or not state.Capturing or this._IsOwnForeground()
            or this._IsFullScreenBlocked())
            this._Hide()
    }

    _IsFullScreenBlocked() {
        try
            return this._window.IsFullScreenActive() and not this._window.IsDesktopActive()
        catch
            return false
    }
}
