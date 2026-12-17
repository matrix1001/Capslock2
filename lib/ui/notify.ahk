; Dark non-modal notifications + the event log. Never a modal dialog.
;
; Toasts stack in the bottom-right of the monitor under the pointer: the newest
; card is at the bottom, up to three are visible. Cards slide/fade in, slide up
; as newer ones arrive and fade out when their time is up. Long messages wrap
; at a fixed width; a message too tall for the card is shortened with an
; ellipsis (the full text is still in the log and in RecentWarnings/Errors).
class Notifier extends Reporter {
    _level := 1
    _tasks := ""
    _logPath := ""
    _toasts := []
    _toastSeq := 0
    _maxToasts := 3
    _recentErrors := []
    _recentWarnings := []
    _lastShown := Map()
    _toastCount := 0
    _silent := false

    __New(logPath := "", silent := false) {
        this._logPath := logPath
        this._silent := silent
    }

    SetTasks(tasks) {
        this._tasks := tasks
    }

    Configure(config) {
        this._level := Notifier.ClampLevel(config.Get("Notify", "MsgLevel"))
    }

    ToastCount() => this._toastCount

    static ClampLevel(level) {
        try n := Integer(level)
        catch
            return 1
        return (n >= 0 and n <= 3) ? n : 1
    }

    Debug(msg) {
        if (this._level <= 0)
            this._Toast(msg, 3000, UiTheme.ToastInfo)
    }

    Info(msg) {
        if (this._level <= 1)
            this._Toast(msg, 3000, UiTheme.ToastInfo)
    }

    Warn(msg, context := "") {
        this._Record(this._recentWarnings, "WARN", msg, context)
        if (this._level > 2)
            return
        key := StrLower(context . "|" . msg)
        if (this._Deduped(key))
            return
        this._Toast(msg, 6000, UiTheme.ToastWarn)
    }

    Error(msg, context := "") {
        this._Record(this._recentErrors, "ERROR", msg, context)
        if (this._level > 3)
            return
        key := StrLower(context . "|" . msg)
        if (this._Deduped(key))
            return
        this._Toast(Strings.T("错误") . "`n" . msg, 8000, UiTheme.ToastError)
    }

    Log(level, msg, context := "") {
        if (level = "ERROR")
            this._Record(this._recentErrors, "ERROR", msg, context)
        else
            this._Record(this._recentWarnings, "WARN", msg, context)
    }

    RecentErrors() => this._recentErrors
    RecentWarnings() => this._recentWarnings

    LogPath() {
        if (this._logPath != "")
            return this._logPath
        base := EnvGet("LOCALAPPDATA")
        if (base = "")
            base := A_AppData
        return base . "\Capslock2\error.log"
    }

    OpenLog() {
        path := this.LogPath()
        if not FileExist(path) {
            this.Info(Strings.T("还没有错误记录"))
            return
        }
        try Run('"' . path . '"')
        catch
            Run('notepad.exe "' . path . '"')
    }

    _Deduped(key) {
        now := A_TickCount
        if (this._lastShown.Has(key) and now - this._lastShown[key] < 10000)
            return true
        this._lastShown[key] := now
        return false
    }

    _Record(list, level, msg, context) {
        list.Push(Map("Time", FormatTime(, "HH:mm:ss"), "Msg", msg))
        while (list.Length > 20)
            list.RemoveAt(1)

        path := this.LogPath()
        try {
            SplitPath(path, , &dir)
            if (dir != "" and not DirExist(dir))
                DirCreate(dir)
            try {
                if (FileExist(path) and FileGetSize(path) > 200000)
                    FileMove(path, path . ".1", true)
            }
            line := FormatTime(, "yyyy-MM-dd HH:mm:ss") . " [" . level . "] "
            if (context != "")
                line .= context . ": "
            line .= StrReplace(msg, "`n", " | ")
            FileAppend(line . "`n", path, "UTF-8")
        }
    }

    _Toast(msg, timeout, accent := "") {
        this._toastCount += 1
        if (this._silent or not IsObject(this._tasks))
            return
        scale := A_ScreenDPI / 96
        UiPlacement.Cursor(&cursorX, &cursorY)
        mon := UiPlacement.MonitorAt(cursorX, cursorY)
        MonitorGetWorkArea(mon, &left, &top, &right, &bottom)
        margin := Round(10 * scale)
        pad := Round(14 * scale)
        cardW := Min(Round(UiTheme.ToastWidth * scale), right - left - margin * 2)
        contentW := cardW - pad * 2
        labelH := Round(15 * scale)
        msgY := pad + labelH + Round(4 * scale)
        token := ++this._toastSeq

        g := Gui()
        ; WS_EX_NOACTIVATE: a toast must never take focus when clicked.
        g.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale +E0x08000000")
        g.BackColor := "c" . UiTheme.Bg
        g.MarginX := 0
        g.MarginY := 0
        ; The background is a control so clicking the card's padding also
        ; closes it; it is added first so the text stays above it.
        hitCtrl := g.Add("Text", Format("x0 y0 w{} h10 Background{}", cardW, UiTheme.Bg), "")
        g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        labelCtrl := g.Add("Text", Format("x{} y{} w{} h{}", pad, pad, contentW, labelH), "CAPSLOCK2")
        g.SetFont("s10 c" . UiTheme.TextPrimary, UiTheme.Font)
        ; Give the wrapping Text control only a width: AutoHotkey sizes its
        ; height for the wrapped text, so the card always fits what is drawn.
        msgCtrl := g.Add("Text", Format("x{} y{} w{} +0x80", pad, msgY, contentW), msg)
        msgCtrl.GetPos(, , , &msgH)
        fontHwnd := UiText.FontOf(msgCtrl)
        maxMsgH := Max(Round(18 * scale), Floor((bottom - top) * 0.3) - msgY - pad)
        if (msgH > maxMsgH) {
            ; Keep the card bounded while still showing as much as fits.
            lo := 0
            hi := StrLen(msg)
            while (lo < hi) {
                mid := (lo + hi + 1) // 2
                if (UiText.TextHeight(SubStr(msg, 1, mid) . "…", fontHwnd, contentW) + Round(4 * scale) <= maxMsgH)
                    lo := mid
                else
                    hi := mid - 1
            }
            msg := lo > 0 ? SubStr(msg, 1, lo) . "…" : "…"
            msgCtrl.Value := msg
            msgH := Min(maxMsgH, UiText.TextHeight(msg, fontHwnd, contentW) + Round(4 * scale))
            msgCtrl.Move(, , contentW, msgH)
        }
        msgH := Max(Round(18 * scale), msgH)
        cardH := msgY + msgH + pad
        hitCtrl.Move(, , cardW, cardH)
        barCtrl := g.Add("Text", Format("x0 y0 w{} h{} Background{}", Round(3 * scale), cardH, accent != "" ? accent : UiTheme.ToastInfo), "")
        for ctrl in [hitCtrl, labelCtrl, msgCtrl, barCtrl]
            ctrl.OnEvent("Click", this._DismissToast.Bind(this, token))

        card := {
            Token: token, Gui: g, Hwnd: g.Hwnd,
            W: cardW, H: cardH, X: right - margin - cardW, Y: 0, TargetY: 0,
            Mon: mon, Left: left, Top: top, Right: right, Bottom: bottom,
            Scale: scale, Leaving: false,
            Deadline: A_TickCount + timeout, Remaining: timeout, Paused: false
        }
        this._toasts.Push(card)

        ; Positions are anchored at the bottom, so dropping the oldest card
        ; first does not move the others; then the new stack is laid out.
        while (this._VisibleCount() > this._maxToasts) {
            oldest := ""
            for entry in this._toasts {
                if not entry.Leaving {
                    oldest := entry
                    break
                }
            }
            if not IsObject(oldest)
                break
            this._FinishRemove(oldest, false)
        }

        this._Restack(mon, scale, card.Hwnd)
        this._ShowCard(card)
        this._tasks.Every("notify.monitor", 100, this._MonitorToasts.Bind(this))
    }

    ; One timer watches all cards: hovering a card pauses its countdown and
    ; moving away resumes the remaining time. It also expires due cards.
    _MonitorToasts() {
        if (this._toasts.Length = 0) {
            this._tasks.Cancel("notify.monitor")
            return
        }
        UiPlacement.Cursor(&cursorX, &cursorY)
        now := A_TickCount
        expired := []
        for card in this._toasts {
            if card.Leaving
                continue
            inside := (cursorX >= card.X and cursorX < card.X + card.W
                and cursorY >= card.Y and cursorY < card.Y + card.H)
            if inside and not card.Paused {
                card.Remaining := Max(0, card.Deadline - now)
                card.Paused := true
            } else if not inside and card.Paused {
                card.Paused := false
                card.Deadline := now + card.Remaining
            }
            if not card.Paused and now >= card.Deadline
                expired.Push(card.Token)
        }
        for token in expired
            this._ExpireToast(token)
    }

    _DismissToast(token, *) {
        this._ExpireToast(token)
    }

    ; Lay out the visible cards on one monitor from the bottom up. Existing
    ; cards animate to their new position; the card still being shown is skipped.
    _Restack(mon, scale, skipHwnd := 0) {
        bottom := 0
        for entry in this._toasts {
            if (entry.Mon = mon and not entry.Leaving) {
                bottom := entry.Bottom - Round(10 * scale)
                break
            }
        }
        if (bottom = 0)
            return
        gap := Round(6 * scale)
        y := bottom
        index := this._toasts.Length
        while (index >= 1) {
            card := this._toasts[index]
            if (card.Mon = mon and not card.Leaving) {
                card.TargetY := y - card.H
                y := card.TargetY - gap
            }
            index -= 1
        }
        for index, card in this._toasts {
            if (card.Mon != mon or card.Leaving or card.Hwnd = skipHwnd)
                continue
            if (card.Y != card.TargetY)
                this._MoveCard(card)
        }
    }

    _ShowCard(card) {
        startY := card.TargetY + Round(12 * card.Scale)
        card.Y := startY
        g := card.Gui
        g.Show(Format("NoActivate x{} y{} w{} h{}", card.X, startY, card.W, card.H))
        WinSetRegion("0-0 w" . card.W . " h" . card.H . " r" . Round(UiTheme.Radius * card.Scale) . "-" . Round(UiTheme.Radius * card.Scale), card.Hwnd)
        if not UiMotion.animationsEnabled() {
            WinMove(card.X, card.TargetY, card.W, card.H, "ahk_id " . card.Hwnd)
            card.Y := card.TargetY
            return
        }
        try WinSetTransparent(1, "ahk_id " . card.Hwnd)
        targetY := card.TargetY
        UiMotion.Tween(this._tasks, "notify.anim." . card.Token, UiTheme.FadeInMs,
            this._ToastShowStep.Bind(this, card, startY, targetY),
            this._SettleCard.Bind(this, card))
    }

    _ToastShowStep(card, startY, targetY, p) {
        try {
            WinMove(card.X, Round(startY + (targetY - startY) * p), card.W, card.H, "ahk_id " . card.Hwnd)
            WinSetTransparent(1 + Round(254 * p), "ahk_id " . card.Hwnd)
        } catch {
        }
    }

    _MoveCard(card) {
        this._tasks.Cancel("notify.anim." . card.Token)
        try WinSetTransparent(255, "ahk_id " . card.Hwnd)
        WinGetPos(, &fromY, , , "ahk_id " . card.Hwnd)
        targetY := card.TargetY
        UiMotion.Tween(this._tasks, "notify.anim." . card.Token, UiTheme.FadeInMs,
            this._ToastMoveStep.Bind(this, card, fromY, targetY),
            this._SettleCard.Bind(this, card))
    }

    _ToastMoveStep(card, fromY, targetY, p) {
        try WinMove(card.X, Round(fromY + (targetY - fromY) * p), card.W, card.H, "ahk_id " . card.Hwnd)
        catch {
        }
    }

    _SettleCard(card) {
        card.Y := card.TargetY
    }

    _ExpireToast(token) {
        card := this._FindToast(token)
        if not IsObject(card) or card.Leaving
            return
        card.Leaving := true
        this._tasks.Cancel("notify.anim." . token)
        this._Restack(card.Mon, card.Scale)
        if not UiMotion.animationsEnabled() {
            this._FinishRemove(card)
            return
        }
        try WinSetTransparent(255, "ahk_id " . card.Hwnd)
        WinGetPos(, &fromY, , , "ahk_id " . card.Hwnd)
        endY := fromY + Round(8 * card.Scale)
        UiMotion.Tween(this._tasks, "notify.anim." . token, UiTheme.FadeOutMs,
            this._ToastFadeStep.Bind(this, card, fromY, endY),
            this._FinishRemove.Bind(this, card))
    }

    _ToastFadeStep(card, fromY, endY, p) {
        try {
            WinSetTransparent(Max(1, Round(255 * (1 - p))), "ahk_id " . card.Hwnd)
            WinMove(card.X, Round(fromY + (endY - fromY) * p), card.W, card.H, "ahk_id " . card.Hwnd)
        } catch {
        }
    }

    _FindToast(token) {
        for card in this._toasts {
            if (card.Token = token)
                return card
        }
        return ""
    }

    _VisibleCount() {
        count := 0
        for entry in this._toasts {
            if not entry.Leaving
                count += 1
        }
        return count
    }

    _FinishRemove(card, restack := true) {
        for index, entry in this._toasts {
            if (entry.Token = card.Token) {
                this._toasts.RemoveAt(index)
                break
            }
        }
        this._tasks.Cancel("notify.anim." . card.Token)
        if IsObject(card.Gui) {
            try card.Gui.Destroy()
            card.Gui := ""
        }
        if (restack)
            this._Restack(card.Mon, card.Scale)
        if (this._toasts.Length = 0)
            this._tasks.Cancel("notify.monitor")
    }
}
