; Caps+S result surface: a compact chat popup with a native header toolbar,
; an RTF transcript in a RichEdit control, and a fixed footer.
;
; The popup never starts a request. The AI adapter owns the conversation,
; passes a view model through Show(), and installs callbacks for follow-up,
; regenerate/retry, cancellation and user dismissal.
;
; RichEdit's EDITSTREAM is packed to 4 bytes in richedit.h, so the callback
; pointer sits at A_PtrSize + 4 rather than on the natural 8-byte boundary.
global AiRtfBuffer := ""
global AiRtfPtr := 0
global AiRtfLen := 0
global AiRtfPos := 0

AiRtfStreamProc(cookie, pbBuff, cb, pcb) {
    global AiRtfPtr, AiRtfLen, AiRtfPos
    n := Min(AiRtfLen - AiRtfPos, cb)
    if (n > 0)
        DllCall("kernel32\RtlMoveMemory", "Ptr", pbBuff, "Ptr", AiRtfPtr + AiRtfPos, "UPtr", n)
    AiRtfPos += n
    NumPut("UInt", n, pcb)
    ; EDITSTREAMCALLBACK returns 0 for success and nonzero for an error.
    return 0
}

class AiChatPopup {
    static PanelWidth := 510
    static Pad := 16
    static TopPad := 14
    static TitleRowH := 28
    static RowGap := 8
    static ActionH := 26
    static HeaderGap := 10
    static RichTopGap := 10
    static FooterGap := 8
    static FooterH := 30
    static BottomPad := 10
    static ChipSize := 24
    static BadgeW := 82
    static BadgeH := 20
    static ToggleW := 82
    static ToggleH := 22
    static WebW := 84
    static CloseW := 20
    static RetryW := 62
    static StopW := 62
    static RegenW := 82
    static ApplyW := 110
    static CopyLatestW := 92
    static CopyAllW := 72
    static ButtonH := 26
    static ButtonGap := 8
    static ComposerGap := 10
    static ComposerHeight := 36
    static ComposerVisibleLines := 1
    static ComposerRadius := 10
    static FinishPaintDelayMs := 100
    static SendW := 56
    static SendH := 30
    static SourceCollapseChars := 160
    static SourcePreviewChars := 160
    static MaxSourceLines := 3
    static StreamMinRichH := 110
    static EmbeddedRichH := 220
    static _loaded := false

    _tasks := ""
    _hotkeys := ""
    _gui := ""
    _rich := ""
    _chip := ""
    _title := ""
    _badge := ""
    _toggle := ""
    _webBtn := ""
    _closeBtn := ""
    _stopBtn := ""
    _retryBtn := ""
    _regenBtn := ""
    _applyBtn := ""
    _copyLatestBtn := ""
    _copyAllBtn := ""
    _copyFlashBtn := ""
    _actionHandlers := ""
    _actionFocus := ""
    _focusRing := []
    _composerBorder := ""
    _composerPanel := ""
    _composerChip := ""
    _edit := ""
    _placeholder := ""
    _sendBtn := ""
    _composerLimit := ""
    _headerDivider := ""
    _footerDivider := ""
    _frameBorder := ""
    _footHint := ""
    _footNote := ""
    _view := ""
    _session := 0
    _sourceCollapsible := false
    _sourceCollapsed := false
    _shown := false
    _scale := 1
    _dpi := 96
    _winW := 0
    _winH := 0
    _scrollW := 0
    _workLeft := 0
    _workTop := 0
    _workRight := 0
    _workBottom := 0
    _anchorX := 0
    _anchorY := 0
    _above := true
    _placedX := ""
    _placedY := ""
    _motionFrom := ""
    _resizing := false
    _onDismiss := ""
    _onFollowUp := ""
    _onRegenerate := ""
    _onApply := ""
    _onCancel := ""
    _onInputRequest := ""
    _onWebSearch := ""
    _escBound := false
    _focusBound := false
    _applyBound := false
    _applyVisible := false
    _editFocused := false
    _sendEnabled := false
    _lastStopTick := 0
    _msgOn := false
    _keyHandler := ""
    _focusMsgHandler := ""
    _restoreHwnd := 0
    _busyStep := 0
    _pendingScroll := 0
    _overflow := false
    _measureHdc := 0
    _measureFont := 0
    _measureFonts := ""
    _measureCache := ""
    _embedded := false
    _embeddedHost := ""
    _embeddedLayout := ""
    _embeddedInputTop := 0
    _composerY := 0
    _layoutPad := 0
    _layoutComposerH := 0
    _composerVisibleLines := AiChatPopup.ComposerVisibleLines
    _sharedEdit := false
    _flatComposer := false
    _embeddedEditX := 0
    _embeddedEditW := 0
    _embeddedEditH := 0
    _embeddedEditDY := 0
    _embeddedStreaming := false
    _webAvailable := false
    _webEnabled := false
    _streamingActive := false
    _streamingRichH := 0
    _streamingTextW := 0
    _streamingText := ""
    _streamingSession := 0
    _streamingRound := 0
    _embeddedBoxRichH := 0

    __New(tasks, hotkeys) {
        this._tasks := tasks
        this._hotkeys := hotkeys
        this._keyHandler := this._OnKeyDown.Bind(this)
        this._focusMsgHandler := this._OnActionFocusMessage.Bind(this)
    }

    AttachEmbedded(hostOwner, hostGui, workTop := 0, workBottom := 0, layout := "") {
        if not IsObject(hostOwner) or not IsObject(hostGui) or IsObject(this._gui)
            return false
        this._embeddedHost := hostOwner
        this._embeddedLayout := layout
        this._Create(hostGui)
        if (workTop != 0)
            this._workTop := workTop
        if (workBottom != 0)
            this._workBottom := workBottom
        this._shown := false
        this._resizing := false
        this._motionFrom := ""
        return true
    }

    SetOnDismiss(fn) {
        this._onDismiss := fn
    }

    SetOnFollowUp(fn) {
        this._onFollowUp := fn
    }

    SetOnRegenerate(fn) {
        this._onRegenerate := fn
    }

    SetOnApply(fn) {
        this._onApply := fn
    }

    SetOnCancel(fn) {
        this._onCancel := fn
    }

    SetRestoreHwnd(hwnd) {
        this._restoreHwnd := hwnd
    }

    SetOnInputRequest(fn) {
        this._onInputRequest := fn
    }

    SetOnWebSearch(fn) {
        this._onWebSearch := fn
    }

    IsShown() => IsObject(this._gui)

    BringToFront() {
        if IsObject(this._gui) and this._shown and not this._embedded
            try WinActivate("ahk_id " . this._gui.Hwnd)
    }

    Dismiss() {
        this._Dismiss(false)
    }

    ; view: Map. Keys: Session, Label, Round, MaxTurns, Status, CanFollowUp,
    ; Assistant, Blocks. Each block is a Map with Kind (source/followup/ask/
    ; context/ai/error), Text, Round and optional Pending. Round 0 hides the
    ; round badge until the first user message exists.
    Show(view) {
        if not IsObject(this._gui)
            this._Create()
        streaming := view.Has("Streaming") and view["Streaming"] ? true : false
        continuing := streaming and this._streamingActive and this._shown
            and IsObject(this._view)
            and this._streamingSession = view["Session"]
            and this._streamingRound = view["Round"]
        if continuing and this._AppendStreamingView(view)
            return
        this._PrepareView(view)
        if (not streaming or not continuing) {
            this._streamingActive := false
            this._streamingRichH := 0
            this._streamingTextW := 0
            this._streamingText := ""
        }
        if this._embedded {
            oldControls := (this._shown and not continuing) ? this._CaptureMotion() : ""
            if not this._shown
                this._shown := true
            this._resizing := false
            this._motionFrom := ""
            this._embeddedStreaming := continuing
            this._ApplyLayout(false, streaming)
            this._NotifyEmbeddedLayout(oldControls)
            this._embeddedStreaming := false
            this._FinishStreamingState(view, streaming)
            this._ApplyScrollBarState()
            this._ApplyComposerScrollBarState()
            this._ApplyScroll()
            this._SyncBusy()
            this._SyncKeys()
            return
        }
        if (this._shown and not continuing)
            this._motionFrom := this._CaptureMotion()
        else
            this._motionFrom := ""
        this._ApplyLayout(false, streaming)
        this._FinishStreamingState(view, streaming)
        if not this._shown
            this._ShowWindow()
        else
            this._MoveWindow()
        this._ApplyScrollBarState()
        this._ApplyComposerScrollBarState()
        this._ApplyScroll()
        this._SyncKeys()
        this._SyncBusy()
    }

    _PendingAnswerText(view) {
        if not IsObject(view) or not view.Has("Blocks")
            return ""
        blocks := view["Blocks"]
        if (blocks.Length = 0)
            return ""
        last := blocks[blocks.Length]
        if last.Has("Kind") and last["Kind"] = "ai"
            return last.Has("Text") ? last["Text"] : ""
        return ""
    }

    _FinishStreamingState(view, streaming) {
        this._streamingActive := streaming
        if streaming {
            this._streamingSession := view["Session"]
            this._streamingRound := view["Round"]
            this._streamingText := this._PendingAnswerText(view)
        } else {
            this._streamingText := ""
        }
    }

    ; Streaming updates reuse the already laid-out frame. Only the RichEdit
    ; content changes: the placeholder is replaced once, then new characters
    ; are appended in place (no full-window repaint, no layout tween).
    _AppendStreamingView(view) {
        newText := this._PendingAnswerText(view)
        oldText := this._streamingText
        if (newText = oldText) {
            this._PrepareView(view)
            return true
        }
        if (oldText != "" and SubStr(newText, 1, StrLen(oldText)) != oldText)
            return false
        if (oldText = "" and Trim(newText) = "") {
            this._PrepareView(view)
            return true
        }
        if (oldText = "" and Trim(newText) != "") {
            this._PrepareView(view)
            plan := this._BuildContent(this._streamingTextW)
            this._SetRichText(plan["Rtf"])
            this._streamingText := newText
            this._pendingScroll := 0x7FFFFFFF
            this._ApplyScrollBarState()
            this._ApplyScroll()
            return true
        }
        delta := SubStr(newText, StrLen(oldText) + 1)
        this._PrepareView(view)
        if (delta != "" and IsObject(this._rich)) {
            hwnd := this._rich.Hwnd
            length := DllCall("user32\SendMessageW", "Ptr", hwnd, "UInt", 0x000E, "Ptr", 0, "Ptr", 0, "Ptr")
            position := Max(0, length - 1)
            DllCall("user32\SendMessageW", "Ptr", hwnd, "UInt", 0x00B1, "Ptr", position, "Ptr", position, "Ptr")
            DllCall("user32\SendMessageW", "Ptr", hwnd, "UInt", 0x00C2, "Ptr", 0, "Str", delta, "Ptr")
            this._streamingText := newText
            this._pendingScroll := 0x7FFFFFFF
            ; Apply the bottom scroll before one paint. RichEdit invalidates the
            ; changed text itself; forcing InvalidateRect(0,0) and toggling
            ; WM_SETREDRAW here repainted the whole transcript ~50 times/sec and
            ; looked like flicker. UpdateWindow only flushes those minimal
            ; invalidations once, with the scroll already at its final position.
            this._ApplyScroll()
            DllCall("user32\UpdateWindow", "Ptr", hwnd)
            return true
        }
        this._streamingText := newText
        this._pendingScroll := 0x7FFFFFFF
        this._ApplyScroll()
        return true
    }

    _NotifyEmbeddedLayout(oldControls := "") {
        if (not this._embedded or not IsObject(this._embeddedHost))
            return
        if not IsObject(oldControls) {
            if this._embeddedStreaming {
                try this._embeddedHost.OnAiChatLayout(this._winH, {Instant: true})
                return
            }
            ; First embedded layout: controls are already at their final
            ; geometry. The host reveals the final window by shrinking only
            ; its visible top region, so no native child moves during the
            ; introduction.
            if (this._embeddedInputTop != 0) {
                try this._embeddedHost.OnAiChatLayout(this._winH,
                    {Old: [], New: [], Intro: true})
            } else {
                try this._embeddedHost.OnAiChatLayout(this._winH)
            }
            return
        }
        motion := ""
        if oldControls.Length {
            newControls := this._CaptureMotion()
            if (newControls.Length = oldControls.Length) {
                ; Put the children back at their old relative positions for the
                ; first animation frame, just like the standalone window path.
                for old in oldControls
                    try old.Ctrl.Move(old.X, old.Y, old.W, old.H)
                motion := {Old: oldControls, New: newControls, Intro: false}
            }
        }
        try this._embeddedHost.OnAiChatLayout(this._winH, motion)
    }

    _EmbeddedApplyMotion(motion, p) {
        if not IsObject(motion)
            return
        oldControls := motion.Old
        newControls := motion.New
        if not IsObject(oldControls) or not IsObject(newControls)
            return
        loop Min(oldControls.Length, newControls.Length) {
            old := oldControls[A_Index]
            target := newControls[A_Index]
            try old.Ctrl.Move(
                Round(old.X + (target.X - old.X) * p),
                Round(old.Y + (target.Y - old.Y) * p),
                Round(old.W + (target.W - old.W) * p),
                Round(old.H + (target.H - old.H) * p))
        }
    }

    _PrepareView(view) {
        source := this._SourceText(view)
        newSession := not IsObject(this._view) or (view["Session"] != this._session)
        this._session := view["Session"]
        this._sourceCollapsible := this._IsSourceLong(source)
        if newSession {
            this._sourceCollapsed := this._sourceCollapsible
            this._lastStopTick := 0
            if IsObject(this._edit)
                this._edit.Value := ""
        } else if not this._sourceCollapsible
            this._sourceCollapsed := false
        this._view := view
        this._webAvailable := (view.Has("WebAvailable") and view["WebAvailable"]) ? true : false
        this._webEnabled := this._webAvailable and view.Has("WebSearch") and view["WebSearch"] ? true : false
    }

    _Create(hostGui := "") {
        if not AiChatPopup._loaded {
            DllCall("kernel32\LoadLibraryW", "WStr", "Msftedit.dll", "Ptr")
            AiChatPopup._loaded := true
        }
        this._dpi := A_ScreenDPI
        this._scale := A_ScreenDPI / 96
        scale := this._scale
        this._embedded := IsObject(hostGui)
        this._embeddedBoxRichH := 0
        this._flatComposer := not this._embedded
        this._composerChip := ""
        this._layoutPad := Round(AiChatPopup.Pad * scale)
        this._layoutComposerH := Round(AiChatPopup.ComposerHeight * scale)
        this._composerVisibleLines := AiChatPopup.ComposerVisibleLines
        this._actionHandlers := Map()
        this._actionFocus := ""
        this._focusRing := []
        this._embeddedInputTop := 0
        this._composerY := 0
        this._sharedEdit := false
        this._embeddedEditX := 0
        this._embeddedEditW := 0
        this._embeddedEditH := 0
        this._embeddedEditDY := 0
        if (this._embedded and IsObject(this._embeddedLayout)) {
            layout := this._embeddedLayout
            if layout.Has("Pad")
                this._layoutPad := layout["Pad"]
            if layout.Has("ComposerH")
                this._layoutComposerH := layout["ComposerH"]
            if layout.Has("InputTop")
                this._embeddedInputTop := layout["InputTop"]
            if layout.Has("ComposerLines")
                this._composerVisibleLines := layout["ComposerLines"]
            if layout.Has("Edit") and IsObject(layout["Edit"])
                this._sharedEdit := true
            if layout.Has("EditX")
                this._embeddedEditX := layout["EditX"]
            if layout.Has("EditW")
                this._embeddedEditW := layout["EditW"]
            if layout.Has("EditH")
                this._embeddedEditH := layout["EditH"]
            if layout.Has("EditDY")
                this._embeddedEditDY := layout["EditDY"]
        }
        if this._embedded {
            g := hostGui
            this._gui := g
            WinGetPos(&hostX, &hostY, &hostW, &hostH, "ahk_id " . g.Hwnd)
            mon := UiPlacement.MonitorAt(hostX + hostW // 2, hostY + hostH // 2)
        } else {
            UiPlacement.Cursor(&cursorX, &cursorY)
            mon := UiPlacement.MonitorAt(cursorX, cursorY)
        }
        MonitorGetWorkArea(mon, &workLeft, &workTop, &workRight, &workBottom)
        this._workLeft := workLeft
        this._workTop := workTop
        this._workRight := workRight
        this._workBottom := workBottom
        margin := Round(8 * scale)
        if this._embedded
            this._winW := hostW
        else
            this._winW := Min(Round(AiChatPopup.PanelWidth * scale),
                Max(Round(360 * scale), workRight - workLeft - margin * 2))
        this._scrollW := DllCall("user32\GetSystemMetrics", "Int", 2, "Int")
        if (this._scrollW <= 0)
            this._scrollW := Round(17 * scale)

        if not this._embedded {
            g := Gui(, "Capslock2 AI")
            g.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale")
            g.BackColor := "c" . UiTheme.Bg
            g.MarginX := 0
            g.MarginY := 0
            this._gui := g
        }

        chipSize := Round(AiChatPopup.ChipSize * scale)
        g.SetFont("s8 bold c" . UiTheme.OnAccent, UiTheme.Font)
        this._chip := g.Add("Text", Format("x0 y0 w{} h{} +0x200 +0x1 +0x80 Background{}", chipSize, chipSize, UiTheme.Accent), "AI")
        this._RoundCtrl(this._chip, chipSize, chipSize, Round(5 * scale))

        g.SetFont("s10 bold c" . UiTheme.TextPrimary, UiTheme.Font)
        this._title := g.Add("Text", "x0 y0 w10 h10 +0x200 +0x80 +0x4000 Background" . UiTheme.Bg, "")

        g.SetFont("s8 c" . UiTheme.BadgeText, UiTheme.Font)
        badgeW := Round(AiChatPopup.BadgeW * scale)
        badgeH := Round(AiChatPopup.BadgeH * scale)
        this._badge := g.Add("Text", Format("x0 y0 w{} h{} +0x200 +0x1 +0x80 Background{}", badgeW, badgeH, UiTheme.BadgeBg), "")
        this._RoundCtrl(this._badge, badgeW, badgeH, Round(10 * scale))

        g.SetFont("s8 c" . UiTheme.GhostText, UiTheme.Font)
        this._toggle := this._AddButton(g, Strings.T("展开原文"), UiTheme.GhostBg, UiTheme.GhostText,
            AiChatPopup.ToggleW, AiChatPopup.ToggleH, this._ToggleSource.Bind(this))
        this._toggle.Visible := false
        this._webBtn := this._AddButton(g, Strings.T("联网：关"), UiTheme.GhostBg, UiTheme.GhostText,
            AiChatPopup.WebW, AiChatPopup.ButtonH, this._ToggleWebSearch.Bind(this))
        this._webBtn.Visible := false

        g.SetFont("s10 c" . UiTheme.TextMuted, UiTheme.Font)
        closeW := Round(AiChatPopup.CloseW * scale)
        this._closeBtn := g.Add("Text", Format("x0 y0 w{} h{} +0x200 +0x1 +0x80 Background{}", closeW, Round(24 * scale), UiTheme.Bg), Chr(0x2715))
        this._closeBtn.OnEvent("Click", (*) => this._Dismiss(true))
        this._actionHandlers[this._closeBtn.Hwnd] := (*) => this._Dismiss(true)

        this._stopBtn := this._AddButton(g, Strings.T("停止"), UiTheme.Accent, UiTheme.OnAccent,
            AiChatPopup.StopW, AiChatPopup.ButtonH, this._OnStopButton.Bind(this))
        this._retryBtn := this._AddButton(g, Strings.T("重试"), UiTheme.Accent, UiTheme.OnAccent,
            AiChatPopup.RetryW, AiChatPopup.ButtonH, this._InvokeRegenerate.Bind(this))
        this._regenBtn := this._AddButton(g, Strings.T("重新生成"), UiTheme.GhostBg, UiTheme.GhostText,
            AiChatPopup.RegenW, AiChatPopup.ButtonH, this._InvokeRegenerate.Bind(this))
        this._applyBtn := this._AddButton(g, Strings.T("粘贴到原窗口"), UiTheme.Accent, UiTheme.OnAccent,
            AiChatPopup.ApplyW, AiChatPopup.ButtonH, this._InvokeApply.Bind(this))
        this._copyLatestBtn := this._AddButton(g, Strings.T("复制回答"), UiTheme.GhostBg, UiTheme.GhostText,
            AiChatPopup.CopyLatestW, AiChatPopup.ButtonH, this._CopyLatest.Bind(this))
        this._copyAllBtn := this._AddButton(g, Strings.T("复制全部"), UiTheme.GhostBg, UiTheme.GhostText,
            AiChatPopup.CopyAllW, AiChatPopup.ButtonH, this._CopyAll.Bind(this))

        this._headerDivider := g.Add("Text", "x0 y0 w10 h1 Background" . UiTheme.Divider, "")
        this._footerDivider := g.Add("Text", "x0 y0 w10 h1 Background" . UiTheme.Divider, "")

        this._rich := g.Add("Custom", "ClassRICHEDIT50W x0 y0 w10 h10 +0x0004 +0x0800 +0x00200000 +0x0040 -E0x200", "")
        DllCall("user32\SendMessageW", "Ptr", this._rich.Hwnd, "UInt", 0x443, "Ptr", 0, "Ptr", UiDark.ColorRef(UiTheme.Bg), "Ptr")
        UiDark._Theme(this._rich.Hwnd, UiTheme.CurrentTheme = "light" ? "" : "DarkMode_Explorer")

        metrics := this._ComposerGeometry(0)
        g.SetFont("s10 c" . UiTheme.TextPrimary, UiTheme.Font)
        this._composerBorder := g.Add("Text", Format("x{} y0 w{} h{} Background{}",
            metrics["BorderX"], metrics["BorderW"], metrics["BorderH"],
            (this._embedded or this._flatComposer) ? UiTheme.Accent : UiTheme.Divider), "")
        this._RoundCtrl(this._composerBorder, metrics["BorderW"], metrics["BorderH"], metrics["Radius"])
        this._composerPanel := g.Add("Text", Format("x{} y0 w{} h{} Background{}",
            metrics["PanelX"], metrics["PanelW"], metrics["PanelH"], UiTheme.ControlBg), "")
        this._RoundCtrl(this._composerPanel, metrics["PanelW"], metrics["PanelH"],
            Max(1, metrics["Radius"] - metrics["Edge"]))
        if this._flatComposer {
            g.SetFont("s8 bold c" . UiTheme.BadgeText, UiTheme.Font)
            this._composerChip := g.Add("Text", Format("x{} y0 w{} h{} +0x1 +0x200 +0x80 Background{}",
                metrics["ChipX"], metrics["ChipW"], metrics["ChipH"], UiTheme.BadgeBg), "Caps")
            this._RoundCtrl(this._composerChip, metrics["ChipW"], metrics["ChipH"], Round(5 * scale))
            this._composerChip.OnEvent("Click", this._FocusComposer.Bind(this))
            g.SetFont("s10 c" . UiTheme.TextPrimary, UiTheme.Font)
        }
        if this._sharedEdit {
            this._edit := this._embeddedLayout["Edit"]
        } else {
            this._edit := g.Add("Edit", Format("x{} y0 w{} h{} +Multi +VScroll +Wrap +0x1000 -E0x200 +Backgroundc{}",
                metrics["EditX"], metrics["EditW"], metrics["EditH"], UiTheme.ControlBg), "")
            UiDark._Theme(this._edit.Hwnd, UiTheme.CurrentTheme = "light" ? "" : "DarkMode_Explorer")
            this._edit.OnEvent("Change", this._OnComposerChange.Bind(this))
            this._edit.OnEvent("Focus", this._OnComposerFocus.Bind(this))
            this._edit.OnEvent("LoseFocus", this._OnComposerLoseFocus.Bind(this))
        }
        this._composerBorder.OnEvent("Click", this._FocusComposer.Bind(this))
        this._composerPanel.OnEvent("Click", this._FocusComposer.Bind(this))

        g.SetFont("s10 c" . UiTheme.TextMuted, UiTheme.Font)
        this._placeholder := g.Add("Text", Format("x{} y0 w{} h{} +0x80 Background{}",
            metrics["PlaceholderX"], metrics["PlaceholderW"], metrics["PlaceholderH"], UiTheme.ControlBg),
            Strings.T("输入追问…"))
        this._placeholder.OnEvent("Click", this._FocusComposer.Bind(this))
        this._composerLimit := g.Add("Text", Format("x{} y0 w{} h{} +0x200 +0x80 Background{}",
            metrics["LimitX"], metrics["LimitW"], metrics["LimitH"], UiTheme.ControlBg),
            Strings.T("已达上限"))
        this._composerLimit.Visible := false

        g.SetFont("s9 c" . UiTheme.TextMuted, UiTheme.Font)
        this._sendBtn := g.Add("Text", Format("x{} y0 w{} h{} +0x200 +0x1 +0x80 Background{}",
            metrics["SendX"], metrics["SendW"], metrics["SendH"], UiTheme.GhostBg), Strings.T("发送"))
        this._sendBtn.OnEvent("Click", this._OnSendButton.Bind(this))
        this._actionHandlers[this._sendBtn.Hwnd] := this._OnSendButton.Bind(this)
        this._RoundCtrl(this._sendBtn, metrics["SendW"], metrics["SendH"], Round(8 * scale))
        this._editFocused := false
        this._sendEnabled := false

        g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        footH := Round(AiChatPopup.FooterH * scale)
        this._footHint := g.Add("Text", Format("x0 y0 w10 h{} +0x200 +0x80 Background{}", footH, UiTheme.Bg), "")
        this._footNote := g.Add("Text", Format("x0 y0 w10 h{} +0x200 +0x2 +0x80 Background{}", footH, UiTheme.Bg), Strings.T("会话仅保留在内存"))
        if this._sharedEdit {
            ; The launcher's own search field already supplies the border,
            ; interior and Caps badge, and its input stays the same control.
            this._composerBorder.Visible := false
            this._composerPanel.Visible := false
            this._sendBtn.Visible := false
        }
        if not this._msgOn {
            OnMessage(0x0100, this._keyHandler, 1)
            OnMessage(0x0007, this._focusMsgHandler, 1)
            OnMessage(0x0008, this._focusMsgHandler, 1)
            this._msgOn := true
        }
        this._frameBorder := UiFrameBorder(g, this._winW, Max(1, this._winH), 0, UiTheme.Divider)
        if not this._embedded {
            loop 4 {
                ringPart := g.Add("Text", Format("x0 y0 w1 h1 +E0x20 Background{}",
                    UiTheme.TextPrimary), "")
                ringPart.Visible := false
                this._focusRing.Push(ringPart)
            }
        }
        if this._embedded
            this._frameBorder.SetVisible(false)
    }

    _AddButton(g, label, bg, fg, wCss, hCss, handler) {
        g.SetFont("s9 c" . fg, UiTheme.Font)
        w := Round(wCss * this._scale)
        h := Round(hCss * this._scale)
        btn := g.Add("Text", Format("x0 y0 w{} h{} +0x200 +0x1 +0x80 Background{}", w, h, bg), label)
        btn.OnEvent("Click", handler)
        if IsObject(this._actionHandlers)
            this._actionHandlers[btn.Hwnd] := handler
        btn.Visible := false
        this._RoundCtrl(btn, w, h, Round(6 * this._scale))
        return btn
    }

    _RoundCtrl(ctrl, w, h, radius) {
        if not IsObject(ctrl) or w <= 0 or h <= 0
            return
        try {
            hRgn := DllCall("gdi32\CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", w + 1, "Int", h + 1, "Int", radius * 2, "Int", radius * 2, "Ptr")
            if hRgn
                DllCall("user32\SetWindowRgn", "Ptr", ctrl.Hwnd, "Ptr", hRgn, "Int", 1)
        }
    }

    _ShowWindow() {
        scale := this._scale
        margin := Round(8 * scale)
        placed := UiPlacement.NearCursor(this._winW, this._winH, Round(12 * scale), Round(24 * scale), margin)
        this._above := placed.Above
        this._anchorX := placed.X + this._winW // 2
        this._anchorY := placed.Above ? placed.Y + this._winH : placed.Y
        this._gui.Show(Format("NoActivate x{} y{} w{} h{}", placed.X, placed.Y, this._winW, this._winH))
        this._shown := true
        this._resizing := false
        this._ApplyRegion()
        WinGetPos(&actualX, &actualY, , , "ahk_id " . this._gui.Hwnd)
        this._placedX := actualX
        this._placedY := actualY
        UiMotion.FadeIn(this._gui.Hwnd, this._tasks, "ai.popup.fade")
    }

    _MoveWindow() {
        if not IsObject(this._gui) or not this._shown
            return
        this._tasks.Cancel("ai.popup.resize")
        this._tasks.Cancel("ai.popup.finishpaint")
        this._resizing := false
        scale := this._scale
        margin := Round(8 * scale)
        WinGetPos(&oldX, &oldY, , &oldH, "ahk_id " . this._gui.Hwnd)
        ; A manual drag moves the frame without updating the stored anchor.
        ; Rebase on the current top-left so later height changes keep that place.
        if (this._placedX != "" and (oldX != this._placedX or oldY != this._placedY)) {
            this._anchorX := oldX + this._winW // 2
            this._above := false
            this._anchorY := oldY
            this._RefreshWorkAreaFor(oldX, oldY, this._winW, oldH)
        }
        newX := this._anchorX - this._winW // 2
        newX := Max(this._workLeft + margin, Min(newX, this._workRight - this._winW - margin))
        newY := this._above ? this._anchorY - this._winH : this._anchorY
        newY := Max(this._workTop + margin, Min(newY, this._workBottom - this._winH - margin))
        this._anchorX := newX + this._winW // 2
        this._anchorY := this._above ? newY + this._winH : newY

        oldControls := this._motionFrom
        this._motionFrom := ""
        newControls := this._CaptureMotion()
        changed := (newX != oldX or newY != oldY or this._winH != oldH)
        if (not changed and IsObject(oldControls) and oldControls.Length = newControls.Length) {
            for index, old in oldControls {
                target := newControls[index]
                if (old.X != target.X or old.Y != target.Y or old.W != target.W or old.H != target.H) {
                    changed := true
                    break
                }
            }
        }
        if (not changed or not IsObject(oldControls) or oldControls.Length != newControls.Length) {
            if (newX != oldX or newY != oldY or this._winH != oldH)
                WinMove(newX, newY, this._winW, this._winH, "ahk_id " . this._gui.Hwnd)
            this._placedX := newX
            this._placedY := newY
            this._ApplyRegion()
            ; Even when the frame size did not change, the view may have shown
            ; or moved action buttons and changed composer placeholders. Those
            ; updates still need a full repaint or old button text can mix with
            ; the new layout (for example a clipped paste-back label).
            this._RepaintFrame(this._gui.Hwnd)
            this._tasks.After("ai.popup.finishpaint", AiChatPopup.FinishPaintDelayMs,
                this._RepaintAfterResize.Bind(this, this._gui.Hwnd))
            return
        }

        this._placedX := oldX
        this._placedY := oldY
        ; _ApplyLayout has already moved the children to the new geometry.
        ; Put them back at the old geometry for the first animation frame so
        ; the controls, the frame and the custom region start in sync.
        for old in oldControls
            try old.Ctrl.Move(old.X, old.Y, old.W, old.H)
        this._resizing := true
        UiMotion.Tween(this._tasks, "ai.popup.resize", UiTheme.FadeInMs,
            this._ResizeStep.Bind(this, this._gui.Hwnd, oldX, oldY, newX, newY, oldH, this._winH,
                oldControls, newControls),
            this._FinishResize.Bind(this))
    }

    _ResizeStep(hwnd, oldX, oldY, newX, newY, oldH, newH, oldControls, newControls, p) {
        if not IsObject(this._gui) or this._gui.Hwnd != hwnd
            return
        x := Round(oldX + (newX - oldX) * p)
        y := Round(oldY + (newY - oldY) * p)
        h := Round(oldH + (newH - oldH) * p)
        try WinMove(x, y, this._winW, h, "ahk_id " . hwnd)
        loop oldControls.Length {
            old := oldControls[A_Index]
            target := newControls[A_Index]
            try old.Ctrl.Move(
                Round(old.X + (target.X - old.X) * p),
                Round(old.Y + (target.Y - old.Y) * p),
                Round(old.W + (target.W - old.W) * p),
                Round(old.H + (target.H - old.H) * p))
        }
        this._placedX := x
        this._placedY := y
        this._ApplyRegionFor(hwnd, h)
        this._RepaintFrame(hwnd)
    }

    _RepaintFrame(hwnd) {
        ; Moving a child control can leave its previous pixels behind until the
        ; parent repaints. Repaint the whole surface and its children for every
        ; tween frame so a fast size change cannot leave a ghost button/footer.
        ; RDW_INVALIDATE | RDW_ERASE | RDW_ALLCHILDREN | RDW_UPDATENOW
        try DllCall("user32\RedrawWindow", "Ptr", hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0185)
    }

    _FinishResize() {
        this._resizing := false
        if not IsObject(this._gui) or not this._shown
            return
        ; Show/ToggleSource apply these while the animation still has the old
        ; geometry; apply them once more at the final size.
        this._ApplyScrollBarState()
        this._ApplyScroll()
        ; The last tween frame can run before the scrollbar/composer state settles.
        ; Static buttons and the composer placeholder otherwise keep pixels from
        ; an intermediate frame (for example a clipped paste-back label and a
        ; ghost button label) until the window is repainted by something else.
        this._RepaintFrame(this._gui.Hwnd)
        ; Windows may still have a pending control invalidation from the last
        ; WinMove/ShowWindow. Repaint once more after a brief settle delay so
        ; the completed layout, not an intermediate frame, stays on screen.
        this._tasks.After("ai.popup.finishpaint", AiChatPopup.FinishPaintDelayMs,
            this._RepaintAfterResize.Bind(this, this._gui.Hwnd))
    }

    _RepaintAfterResize(hwnd) {
        if IsObject(this._gui) and this._shown and this._gui.Hwnd = hwnd
            this._RepaintFrame(hwnd)
    }

    _MotionControls() {
        controls := [this._rich, this._composerBorder, this._composerPanel, this._composerChip, this._edit,
            this._placeholder, this._sendBtn, this._composerLimit, this._footerDivider,
            this._footHint, this._footNote]
        if (not this._embedded and IsObject(this._frameBorder))
            for ctrl in this._frameBorder.Controls
                controls.Push(ctrl)
        return controls
    }

    _CaptureMotion() {
        items := []
        for ctrl in this._MotionControls() {
            if not IsObject(ctrl) or not ctrl.Hwnd
                continue
            ctrl.GetPos(&x, &y, &w, &h)
            items.Push({Ctrl: ctrl, X: x, Y: y, W: w, H: h})
        }
        return items
    }

    _PinPosition() {
        if not IsObject(this._gui) or not this._shown
            return
        WinGetPos(&x, &y, , , "ahk_id " . this._gui.Hwnd)
        this._RefreshWorkAreaFor(x, y, this._winW, this._winH)
        this._anchorX := x + this._winW // 2
        this._anchorY := y
        this._above := false
        this._placedX := x
        this._placedY := y
    }

    _RefreshWorkAreaFor(x, y, w, h) {
        mon := UiPlacement.MonitorAt(x + w // 2, y + h // 2)
        MonitorGetWorkArea(mon, &left, &top, &right, &bottom)
        this._workLeft := left
        this._workTop := top
        this._workRight := right
        this._workBottom := bottom
    }

    _ApplyRegion() {
        if not IsObject(this._gui)
            return
        this._ApplyRegionFor(this._gui.Hwnd, this._winH)
    }

    _ApplyRegionFor(hwnd, h) {
        radius := Round(UiTheme.Radius * this._scale)
        UiSurface.Round(hwnd, this._winW, h, radius)
    }

    _ApplyLayout(forceTop, streaming := false) {
        scale := this._scale
        pad := this._layoutPad
        contentW := this._winW - pad * 2
        textW := Max(Round(80 * scale), contentW - this._scrollW)
        row1Y := Round(AiChatPopup.TopPad * scale)
        row1H := Round(AiChatPopup.TitleRowH * scale)
        row2Y := row1Y + row1H + Round(AiChatPopup.RowGap * scale)
        row2H := Round(AiChatPopup.ActionH * scale)
        divisorY := row2Y + row2H + Round(AiChatPopup.HeaderGap * scale)
        richY := divisorY + 1 + Round(AiChatPopup.RichTopGap * scale)
        composerGap := Round(AiChatPopup.ComposerGap * scale)
        composerH := this._layoutComposerH
        footerGap := Round(AiChatPopup.FooterGap * scale)
        footerH := Round(AiChatPopup.FooterH * scale)
        bottomPad := Round(AiChatPopup.BottomPad * scale)
        margin := Round(8 * scale)

        maxRichH := Floor((this._workBottom - this._workTop) * 0.55)
        fixedH := richY + composerGap + composerH + footerGap + 1 + footerH + bottomPad
        avail := this._workBottom - this._workTop - margin * 2 - fixedH
        if (maxRichH > avail)
            maxRichH := avail
        maxRichH := Max(maxRichH, Round(30 * scale))
        if (this._embedded and this._embeddedInputTop != 0) {
            ; The host keeps the composer's search-box rectangle fixed on
            ; screen. Limit the transcript so the top edge stays inside the
            ; work area instead of pushing the input bar downward.
            maxAbove := this._embeddedInputTop - (this._workTop + margin) - richY - composerGap
            maxRichH := Min(maxRichH, Max(Round(20 * scale), maxAbove))
        }

        ; Normal views try the full content width first. Embedded launcher
        ; chats lock the transcript height and the scrollbar gutter for the
        ; whole conversation, so busy/streaming/ready text never changes the
        ; window rectangle; the host fades the fixed frame in once.
        fixedEmbedded := this._embedded
        plan := this._BuildContent(fixedEmbedded ? textW : contentW)
        contentH := plan["Height"]
        overflow := contentH > maxRichH
        if (not fixedEmbedded and (overflow or streaming)) {
            plan := this._BuildContent(textW)
            contentH := plan["Height"]
            overflow := contentH > maxRichH
        }
        if fixedEmbedded {
            if (this._embeddedBoxRichH <= 0)
                this._embeddedBoxRichH := Min(maxRichH,
                    Max(Round(AiChatPopup.EmbeddedRichH * scale), Round(20 * scale)))
            richH := this._embeddedBoxRichH
            this._streamingTextW := textW
            this._streamingRichH := richH
            overflow := true
        } else if streaming {
            if (this._streamingRichH <= 0)
                this._streamingRichH := Min(maxRichH, Max(contentH, Round(AiChatPopup.StreamMinRichH * scale)))
            richH := Max(this._streamingRichH, Round(20 * scale))
            this._streamingTextW := textW
            overflow := true
        } else {
            richH := Min(contentH, maxRichH)
            richH := Max(richH, Round(20 * scale))
        }
        richW := contentW
        composerY := richY + richH + composerGap
        this._composerY := composerY
        footerDivY := composerY + composerH + footerGap
        footerRowY := footerDivY + 1
        this._winH := footerRowY + footerH + bottomPad
        if IsObject(this._frameBorder)
            this._frameBorder.Resize(this._winW, this._winH)

        this._RefreshChrome()
        this._LayoutHeader(row1Y, row1H)
        this._LayoutActions(row2Y, row2H)
        this._LayoutComposer(composerY)
        this._LayoutFooter(footerRowY, footerH)

        this._MoveCtrl(this._headerDivider, pad, divisorY, contentW, 1)
        this._MoveCtrl(this._footerDivider, pad, footerDivY, contentW, 1)
        this._MoveCtrl(this._rich, pad, richY, richW, richH)
        DllCall("user32\ShowScrollBar", "Ptr", this._rich.Hwnd, "Int", 1, "Int", overflow ? 1 : 0)

        this._SetRichText(plan["Rtf"])
        target := overflow ? (forceTop ? 0 : plan["Target"]) : 0
        this._overflow := overflow
        this._pendingScroll := Max(0, target)
        this._UpdateActionFocusRing()
    }

    ; ShowScrollBar is ignored while the parent window is still hidden, and
    ; RichEdit can re-show its scrollbar when content arrives. Re-apply the
    ; desired state after the window is actually shown, before scrolling.
    _ApplyScrollBarState() {
        if IsObject(this._rich)
            DllCall("user32\ShowScrollBar", "Ptr", this._rich.Hwnd, "Int", 1, "Int", this._overflow ? 1 : 0)
    }

    _ApplyScroll() {
        if not IsObject(this._rich)
            return
        target := Max(0, Round(this._pendingScroll))
        ; EM_SETSCROLLPOS accepts positions past the real maximum and leaves
        ; blank space below the transcript. The real maximum is nMax - nPage + 1.
        info := Buffer(28, 0)
        NumPut("UInt", 28, info, 0)
        NumPut("UInt", 0x00000003, info, 4)
        DllCall("user32\GetScrollInfo", "Ptr", this._rich.Hwnd, "Int", 1, "Ptr", info.Ptr, "Int")
        maxScroll := NumGet(info, 12, "Int") - NumGet(info, 16, "UInt") + 1
        target := (maxScroll > 0) ? Min(target, maxScroll) : 0
        pt := Buffer(8, 0)
        NumPut("Int", 0, pt, 0)
        NumPut("Int", target, pt, 4)
        DllCall("user32\SendMessageW", "Ptr", this._rich.Hwnd, "UInt", 0x4DE, "Ptr", 0, "Ptr", pt.Ptr, "Ptr")
    }

    _MoveCtrl(ctrl, x, y, w, h) {
        if IsObject(ctrl)
            ctrl.Move(x, y, w, h)
    }

    _RefreshChrome() {
        view := this._view
        if not IsObject(view)
            return
        this._title.Value := view["Label"]
        this._badge.Value := Format(Strings.T("第 {}/{} 轮"), view["Round"], view["MaxTurns"])
        this._badge.Visible := view["Round"] > 0
        this._toggle.Visible := this._sourceCollapsible
        this._toggle.Value := this._sourceCollapsed ? Strings.T("展开原文") : Strings.T("收起原文")
        this._UpdateWebButton()

        blocks := view["Blocks"]
        hasFinal := false
        for block in blocks {
            if (block["Kind"] = "ai" and not (block.Has("Pending") and block["Pending"])) {
                hasFinal := true
                break
            }
        }
        status := view["Status"]
        retryVisible := (status = "error") and IsObject(this._onRegenerate)
        regenVisible := (status = "ready") and hasFinal and IsObject(this._onRegenerate)
        copyVisible := hasFinal
        applyVisible := hasFinal and not this._embedded and IsObject(this._onApply)
        stopVisible := (status = "busy") and IsObject(this._onCancel)
        this._applyVisible := applyVisible
        this._stopBtn.Visible := stopVisible
        this._retryBtn.Visible := retryVisible
        this._regenBtn.Visible := regenVisible
        this._applyBtn.Visible := applyVisible
        this._copyLatestBtn.Visible := copyVisible
        this._copyLatestBtn.Value := this._AnswerCopyChoices().Length > 1
            ? Strings.T("复制回答") . "…" : Strings.T("复制回答")
        copyAllVisible := copyVisible
        if applyVisible {
            gap := Round(AiChatPopup.ButtonGap * this._scale)
            needed := Round((AiChatPopup.RegenW + AiChatPopup.ApplyW
                + AiChatPopup.CopyLatestW + AiChatPopup.CopyAllW) * this._scale)
                + gap * 4 + this._layoutPad * 2
            if (this._winW < needed)
                copyAllVisible := false
        }
        this._copyAllBtn.Visible := copyAllVisible
        this._UpdateFooterText()
        this._UpdateComposer()
    }

    _LayoutHeader(row1Y, row1H) {
        scale := this._scale
        pad := this._layoutPad
        chipSize := Round(AiChatPopup.ChipSize * scale)
        chipY := row1Y + (row1H - chipSize) // 2
        this._MoveCtrl(this._chip, pad, chipY, chipSize, chipSize)
        chipX := pad
        closeW := Round(AiChatPopup.CloseW * scale)
        closeX := this._winW - pad - closeW
        this._MoveCtrl(this._closeBtn, closeX, row1Y + Round(2 * scale), closeW, Round(24 * scale))
        gap := Round(8 * scale)
        toggleW := Round(AiChatPopup.ToggleW * scale)
        toggleH := Round(AiChatPopup.ToggleH * scale)
        toggleVisible := this._toggle.Visible
        toggleX := closeX - gap - toggleW
        if toggleVisible
            this._MoveCtrl(this._toggle, toggleX, row1Y + (row1H - toggleH) // 2, toggleW, toggleH)
        rightEdge := toggleVisible ? toggleX - gap : closeX - gap
        webW := Round(AiChatPopup.WebW * scale)
        webH := Round(AiChatPopup.ButtonH * scale)
        webVisible := this._webBtn.Visible
        webX := rightEdge - webW
        if webVisible {
            this._MoveCtrl(this._webBtn, webX, row1Y + (row1H - webH) // 2, webW, webH)
            rightEdge := webX - gap
        }
        badgeW := Round(AiChatPopup.BadgeW * scale)
        badgeH := Round(AiChatPopup.BadgeH * scale)
        badgeVisible := this._badge.Visible
        titleX := chipX + chipSize + gap
        maxTitleW := Max(Round(24 * scale), rightEdge - titleX - gap - (badgeVisible ? gap + badgeW : 0))
        measured := UiText.Width(this._title.Value, UiText.FontOf(this._title)) + Round(2 * scale)
        titleW := Min(measured, maxTitleW)
        this._MoveCtrl(this._title, titleX, row1Y, titleW, row1H)
        if badgeVisible {
            badgeX := titleX + titleW + gap
            this._MoveCtrl(this._badge, badgeX, row1Y + (row1H - badgeH) // 2, badgeW, badgeH)
        }
        UiDragSet(this._gui.Hwnd, 0, 0, rightEdge, row1Y + row1H)
    }

    _LayoutActions(row2Y, row2H) {
        scale := this._scale
        pad := this._layoutPad
        gap := Round(AiChatPopup.ButtonGap * scale)
        leftW := 0
        if this._stopBtn.Visible {
            leftW := AiChatPopup.StopW
            this._MoveCtrl(this._stopBtn, pad, row2Y, Round(leftW * scale), row2H)
        } else if this._retryBtn.Visible {
            leftW := AiChatPopup.RetryW
            this._MoveCtrl(this._retryBtn, pad, row2Y, Round(leftW * scale), row2H)
        } else if this._regenBtn.Visible {
            leftW := AiChatPopup.RegenW
            this._MoveCtrl(this._regenBtn, pad, row2Y, Round(leftW * scale), row2H)
        }
        if this._applyBtn.Visible {
            applyX := pad + (leftW > 0 ? Round(leftW * scale) + gap : 0)
            this._MoveCtrl(this._applyBtn, applyX, row2Y, Round(AiChatPopup.ApplyW * scale), row2H)
        }
        copyAllW := Round(AiChatPopup.CopyAllW * scale)
        copyAllX := this._winW - pad - copyAllW
        if this._copyAllBtn.Visible
            this._MoveCtrl(this._copyAllBtn, copyAllX, row2Y, copyAllW, row2H)
        copyLatestW := Round(AiChatPopup.CopyLatestW * scale)
        copyLatestX := copyAllX - gap - copyLatestW
        if this._copyLatestBtn.Visible
            this._MoveCtrl(this._copyLatestBtn, copyLatestX, row2Y, copyLatestW, row2H)
    }

    _ComposerGeometry(y) {
        scale := this._scale
        pad := this._layoutPad
        contentW := this._winW - pad * 2
        edge := Max(1, Round(1 * scale))
        composerH := this._layoutComposerH
        borderX := pad
        borderW := contentW
        panelX := borderX + edge
        panelY := y + edge
        panelW := borderW - edge * 2
        panelH := composerH - edge * 2
        editInsetX := Round(10 * scale)
        editInsetY := Round(2 * scale)
        sendW := Round(AiChatPopup.SendW * scale)
        sendH := Round(AiChatPopup.SendH * scale)
        sendRight := Round(6 * scale)
        sendGap := Round(8 * scale)
        sendX := panelX + panelW - sendRight - sendW
        editX := panelX + editInsetX
        editY := panelY + editInsetY
        editW := Max(Round(40 * scale), sendX - sendGap - editX)
        editH := Max(Round(20 * scale), panelH - editInsetY * 2)
        if (this._sharedEdit and this._embeddedEditW > 0) {
            editX := this._embeddedEditX
            editY := y + this._embeddedEditDY
            editW := this._embeddedEditW
            editH := this._embeddedEditH
            sendX := editX + editW + Round(4 * scale)
            sendW := Min(sendW, Max(Round(40 * scale),
                borderX + borderW - Round(2 * scale) - sendX))
            sendGap := Round(4 * scale)
        }
        chipW := Round(34 * scale)
        chipH := Round(22 * scale)
        chipX := borderX + Round(8 * scale)
        chipY := y + (composerH - chipH) // 2
        if this._flatComposer {
            editX := chipX + chipW + Round(8 * scale)
            editW := Max(Round(80 * scale), borderX + borderW - Round(8 * scale) - editX)
            editH := Round(26 * scale)
            editY := y + (composerH - editH) // 2
        }
        placeholderH := Round(24 * scale)
        placeholderY := editY + Round(3 * scale)
        if (this._sharedEdit and this._embeddedEditW > 0) or this._flatComposer
            placeholderY := editY + Max(0, (editH - placeholderH) // 2)
        return Map(
            "BorderX", borderX, "BorderY", y, "BorderW", borderW, "BorderH", composerH,
            "PanelX", panelX, "PanelY", panelY, "PanelW", panelW, "PanelH", panelH,
            "EditX", editX, "EditY", editY, "EditW", editW, "EditH", editH,
            "PlaceholderX", editX + Round(4 * scale), "PlaceholderY", placeholderY,
            "PlaceholderW", Max(1, editW - Round(8 * scale)), "PlaceholderH", placeholderH,
            "SendX", sendX, "SendY", y + (composerH - sendH) // 2, "SendW", sendW, "SendH", sendH,
            "ChipX", chipX, "ChipY", chipY, "ChipW", chipW, "ChipH", chipH,
            "LimitX", editX + Round(4 * scale), "LimitY", editY,
            "LimitW", Max(1, editW - Round(8 * scale)), "LimitH", editH,
            "Radius", Round(AiChatPopup.ComposerRadius * scale), "Edge", edge
        )
    }

    _LayoutComposer(y) {
        metrics := this._ComposerGeometry(y)
        this._MoveCtrl(this._composerBorder, metrics["BorderX"], metrics["BorderY"], metrics["BorderW"], metrics["BorderH"])
        this._MoveCtrl(this._composerPanel, metrics["PanelX"], metrics["PanelY"], metrics["PanelW"], metrics["PanelH"])
        this._MoveCtrl(this._composerChip, metrics["ChipX"], metrics["ChipY"], metrics["ChipW"], metrics["ChipH"])
        this._MoveCtrl(this._edit, metrics["EditX"], metrics["EditY"], metrics["EditW"], metrics["EditH"])
        this._MoveCtrl(this._placeholder, metrics["PlaceholderX"], metrics["PlaceholderY"], metrics["PlaceholderW"], metrics["PlaceholderH"])
        this._MoveCtrl(this._sendBtn, metrics["SendX"], metrics["SendY"], metrics["SendW"], metrics["SendH"])
        this._MoveCtrl(this._composerLimit, metrics["LimitX"], metrics["LimitY"], metrics["LimitW"], metrics["LimitH"])
        this._ApplyComposerTextRect()
    }

    _LayoutFooter(rowY, rowH) {
        pad := this._layoutPad
        noteW := Min(this._winW - pad * 2,
            UiText.Width(this._footNote.Value, UiText.FontOf(this._footNote)) + Round(2 * this._scale))
        noteX := this._winW - pad - noteW
        hintW := Max(Round(40 * this._scale), noteX - pad - Round(8 * this._scale))
        this._MoveCtrl(this._footHint, pad, rowY, hintW, rowH)
        this._MoveCtrl(this._footNote, noteX, rowY, noteW, rowH)
    }

    _UpdateWebButton() {
        if not IsObject(this._webBtn)
            return
        this._webBtn.Visible := this._webAvailable
        if not this._webAvailable
            return
        this._webBtn.Value := this._webEnabled ? Strings.T("联网：开") : Strings.T("联网：关")
        try this._webBtn.Opt("c" . (this._webEnabled ? UiTheme.AiAccent : UiTheme.GhostText))
    }

    _ToggleWebSearch(*) {
        if not this._webAvailable or not IsObject(this._view)
            return
        if (this._view["Status"] = "busy")
            return
        this._webEnabled := not this._webEnabled
        this._UpdateWebButton()
        if IsObject(this._onWebSearch)
            try this._onWebSearch.Call(this._webEnabled)
    }

    _UpdateFooterText() {
        view := this._view
        if not IsObject(view) or not IsObject(this._footHint)
            return
        status := view["Status"]
        focusHint := ""
        if this._CanFocusComposer() and not this._editFocused
            focusHint := Strings.T("Ctrl+Enter 输入") . " · "
        if (status = "busy") {
            esc := IsObject(this._onCancel) ? Strings.T("Esc 取消") : Strings.T("Esc 关闭")
            phase := view.Has("WebPhase") ? view["WebPhase"] : ""
            if (phase = "search" or phase = "read") {
                phaseText := (phase = "search") ? Strings.T("正在搜索…") : Strings.T("正在读取网页…")
                this._footHint.Value := phaseText . " · " . focusHint . esc
            } else {
                base := RTrim(Strings.T("正在生成..."), ".")
                dots := ""
                loop (1 + Mod(this._busyStep, 3))
                    dots .= "."
                this._footHint.Value := base . dots . " · " . focusHint . esc
            }
        } else if this._ComposerAllowed() {
            if this._editFocused
                this._footHint.Value := Strings.T("Enter 发送 · Shift+Enter 换行 · Esc 关闭")
            else
                this._footHint.Value := focusHint . (this._applyVisible ? Strings.T("Ctrl+Shift+Enter 粘贴到原窗口") . " · " : "") . Strings.T("Esc 关闭")
        } else {
            this._footHint.Value := Strings.T("Esc 关闭")
        }
        this._footNote.Value := Strings.T("会话仅保留在内存")
    }

    _SyncBusy() {
        if not IsObject(this._view) or not this._shown
            return
        if (this._view["Status"] = "busy") {
            this._busyStep := 0
            this._tasks.Every("ai.popup.tick", 380, this._TickBusy.Bind(this))
        } else {
            this._tasks.Cancel("ai.popup.tick")
        }
    }

    _TickBusy() {
        if not IsObject(this._gui) or not IsObject(this._view) or (this._view["Status"] != "busy") {
            this._tasks.Cancel("ai.popup.tick")
            return
        }
        this._busyStep += 1
        this._UpdateFooterText()
    }

    _SyncKeys() {
        if not IsObject(this._gui) or not this._shown or this._editFocused {
            this._UnbindKeys()
            return
        }
        if not this._escBound {
            this._hotkeys.TempBind("$Esc", this._OnEsc.Bind(this))
            this._escBound := true
        }
        if this._CanFocusComposer() {
            if not this._focusBound {
                this._hotkeys.TempBind("$^Enter", this._FocusComposer.Bind(this))
                this._focusBound := true
            }
        } else if this._focusBound {
            this._hotkeys.TempUnbind("$^Enter")
            this._focusBound := false
        }
        if this._applyVisible and not this._embedded and IsObject(this._onApply) {
            if not this._applyBound {
                this._hotkeys.TempBind("$^+Enter", this._InvokeApply.Bind(this))
                this._applyBound := true
            }
        } else if this._applyBound {
            this._hotkeys.TempUnbind("$^+Enter")
            this._applyBound := false
        }
    }

    _UnbindKeys() {
        if this._escBound {
            this._hotkeys.TempUnbind("$Esc")
            this._escBound := false
        }
        if this._focusBound {
            this._hotkeys.TempUnbind("$^Enter")
            this._focusBound := false
        }
        if this._applyBound {
            this._hotkeys.TempUnbind("$^+Enter")
            this._applyBound := false
        }
    }

    _OnStopButton(*) {
        this._StopGeneration(true)
    }

    _StopGeneration(markClick := false) {
        if not IsObject(this._view) or this._view["Status"] != "busy" or not IsObject(this._onCancel)
            return false
        if not this._embedded
            this._PinPosition()
        if markClick
            this._lastStopTick := A_TickCount
        handler := this._onCancel
        try handler.Call()
        return true
    }

    _OnEsc(*) {
        if not IsObject(this._view)
            return
        if (this._view["Status"] = "busy" and IsObject(this._onCancel)) {
            this._StopGeneration(false)
            return
        }
        this._Dismiss(true)
    }

    _OnKeyDown(wParam, lParam, msg, hwnd) {
        if not IsObject(this._edit)
            return
        if hwnd = this._edit.Hwnd {
            if UiText.IsComposing(hwnd)
                return
            if (wParam = 0x09 and not this._embedded
                and not GetKeyState("Ctrl", "P") and not GetKeyState("Alt", "P")) {
                if this._MoveActionFocus(GetKeyState("Shift", "P") ? -1 : 1, hwnd)
                    return 0
            }
            if (wParam = 0x1B) {
                this._tasks.Once(this._OnEsc.Bind(this))
                return 0
            }
            if (wParam = 0x0D) {
                if GetKeyState("Shift", "P")
                    return
                ; Defer the work out of the OnMessage callback thread.
                this._tasks.Once(this._SubmitComposer.Bind(this))
                return 0
            }
            return
        }
        if IsObject(this._actionHandlers) and this._actionHandlers.Has(hwnd) {
            if (wParam = 0x09 and not this._embedded
                and not GetKeyState("Ctrl", "P") and not GetKeyState("Alt", "P")) {
                if this._MoveActionFocus(GetKeyState("Shift", "P") ? -1 : 1, hwnd)
                    return 0
                return
            }
            if ((wParam = 0x0D or wParam = 0x20) and (lParam & 0x40000000) = 0) {
                this._actionHandlers[hwnd].Call()
                return 0
            }
        }
    }

    _ActionControls() {
        return [this._toggle, this._webBtn, this._stopBtn, this._retryBtn, this._regenBtn,
            this._applyBtn, this._copyLatestBtn, this._copyAllBtn, this._sendBtn, this._closeBtn]
    }

    _OnActionFocusMessage(wParam, lParam, msg, hwnd) {
        if not IsObject(this._actionHandlers) or not this._actionHandlers.Has(hwnd)
            return ""
        if (msg = 0x0007) {
            this._actionFocus := ""
            for ctrl in this._ActionControls() {
                if IsObject(ctrl) and ctrl.Hwnd = hwnd {
                    this._actionFocus := ctrl
                    break
                }
            }
            this._UpdateActionFocusRing()
        } else if (msg = 0x0008) {
            if IsObject(this._actionFocus) and this._actionFocus.Hwnd = hwnd {
                this._actionFocus := ""
                this._UpdateActionFocusRing()
            }
        }
        return ""
    }

    _ActionTabRing() {
        ring := []
        if not this._embedded and IsObject(this._edit) and this._edit.Visible
            ring.Push(this._edit)
        for ctrl in this._ActionControls() {
            if not IsObject(ctrl) or not ctrl.Visible or not ctrl.Enabled
                continue
            if (ctrl.Hwnd = this._sendBtn.Hwnd and not this._sendEnabled)
                continue
            ring.Push(ctrl)
        }
        return ring
    }

    _MoveActionFocus(step, fromHwnd) {
        ring := this._ActionTabRing()
        if (ring.Length < 2)
            return false
        currentIndex := 0
        for index, ctrl in ring {
            if ctrl.Hwnd = fromHwnd {
                currentIndex := index
                break
            }
        }
        if not currentIndex
            return false
        nextIndex := currentIndex + step
        if (nextIndex < 1)
            nextIndex := ring.Length
        else if (nextIndex > ring.Length)
            nextIndex := 1
        nextCtrl := ring[nextIndex]
        try nextCtrl.Focus()
        if (nextCtrl.Hwnd = this._edit.Hwnd)
            this._actionFocus := ""
        else
            this._actionFocus := nextCtrl
        this._UpdateActionFocusRing()
        return true
    }

    _UpdateActionFocusRing() {
        if not IsObject(this._focusRing) or this._focusRing.Length < 4
            return
        btn := this._actionFocus
        visible := false
        if IsObject(btn) {
            try visible := btn.Visible
            catch
                visible := false
        }
        if not visible {
            for ringPart in this._focusRing
                try ringPart.Visible := false
            return
        }
        try btn.GetPos(&x, &y, &w, &h)
        catch
            return
        t := Max(1, Round(2 * this._scale))
        this._focusRing[1].Move(x - t, y - t, w + 2 * t, t)
        this._focusRing[2].Move(x - t, y + h, w + 2 * t, t)
        this._focusRing[3].Move(x - t, y - t, t, h + 2 * t)
        this._focusRing[4].Move(x + w, y - t, t, h + 2 * t)
        for ringPart in this._focusRing
            ringPart.Visible := true
    }

    _CanFocusComposer() {
        return IsObject(this._view) and IsObject(this._edit) and this._edit.Visible
    }

    _ComposerAllowed() {
        if not IsObject(this._view) or not IsObject(this._edit) or not IsObject(this._onFollowUp)
            return false
        status := this._view["Status"]
        return (status = "ready" or status = "error") and this._view["CanFollowUp"] and this._edit.Visible
    }

    _ComposerHasText() {
        return IsObject(this._edit) and Trim(this._edit.Value) != ""
    }

    _ComposerCanSubmit() {
        return this._ComposerAllowed() and this._ComposerHasText()
    }

    _OnComposerChange(*) {
        this._UpdateComposer()
    }

    _OnComposerFocus(*) {
        if (not this._resizing and not this._embedded)
            this._PinPosition()
        this._editFocused := true
        if IsObject(this._onInputRequest)
            try this._onInputRequest.Call()
        this._UpdateComposer()
        this._SyncKeys()
        this._UpdateFooterText()
    }

    _OnComposerLoseFocus(*) {
        this._editFocused := false
        this._UpdateComposer()
        this._SyncKeys()
        this._UpdateFooterText()
    }

    FocusComposer() {
        this._FocusComposer()
    }

    SyncEmbeddedComposerFocus() {
        if (not this._embedded or not IsObject(this._edit))
            return
        focused := DllCall("user32\GetFocus", "Ptr") = this._edit.Hwnd
        if (focused and not this._editFocused)
            this._OnComposerFocus()
        else if (not focused and this._editFocused)
            this._OnComposerLoseFocus()
    }

    PrefillComposer(text) {
        if not IsObject(this._edit)
            return
        this._edit.Value := "" . text
        this._UpdateComposer()
        try PostMessage(0xB1, -1, -1, , "ahk_id " . this._edit.Hwnd)
    }

    _FocusComposer(*) {
        if not IsObject(this._edit) or not this._edit.Visible
            return
        if IsObject(this._gui)
            try WinActivate("ahk_id " . this._gui.Hwnd)
        try this._edit.Focus()
    }

    _SubmitComposer(*) {
        if not IsObject(this._edit)
            return
        if not this._ComposerCanSubmit() {
            this._FocusComposer()
            return
        }
        text := Trim(this._edit.Value)
        if (text = "")
            return
        this._PinPosition()
        handler := this._onFollowUp
        this._edit.Value := ""
        this._UpdateComposer()
        try handler.Call(text)
        if IsObject(this._edit) and this._edit.Visible
            this._FocusComposer()
    }

    _OnSendButton(*) {
        if not IsObject(this._view) or not IsObject(this._edit)
            return
        if (this._view["Status"] = "busy") {
            ; Ignore the second click of a double-click after the button turns
            ; back into Send, so cancelling cannot immediately submit a draft.
            this._StopGeneration(true)
            return
        }
        if (A_TickCount - this._lastStopTick < 350)
            return
        this._SubmitComposer()
    }

    _UpdateComposer() {
        if not IsObject(this._view) or not IsObject(this._edit) or not IsObject(this._placeholder)
            return
        view := this._view
        status := view["Status"]
        limit := (status = "ready") and (not view["CanFollowUp"]) and (view["Round"] >= view["MaxTurns"])
        this._composerLimit.Visible := limit
        this._edit.Visible := not limit
        this._sendBtn.Visible := not limit and not this._sharedEdit and not this._flatComposer
        if limit {
            this._placeholder.Visible := false
            this._editFocused := false
            this._UpdateSendButton(Strings.T("发送"), false)
            this._SyncKeys()
            this._UpdateFooterText()
            this._ApplyComposerScrollBarState()
            return
        }
        errorHint := (status = "error") and view["CanFollowUp"]
        assistant := view.Has("Assistant") and view["Assistant"]
        if errorHint
            this._placeholder.Value := Strings.T("可重试，或输入新内容…")
        else
            this._placeholder.Value := assistant ? Strings.T("输入消息…") : Strings.T("输入追问…")
        this._placeholder.Visible := (this._edit.Value = "") and not this._editFocused
        if (status = "busy")
            this._UpdateSendButton(Strings.T("停止"), IsObject(this._onCancel))
        else
            this._UpdateSendButton(Strings.T("发送"), this._ComposerCanSubmit())
        this._ApplyComposerScrollBarState()
    }

    _UpdateSendButton(label, enabled) {
        if not IsObject(this._sendBtn)
            return
        changed := false
        if (this._sendBtn.Value != label) {
            this._sendBtn.Value := label
            changed := true
        }
        if (enabled != this._sendEnabled) {
            this._sendEnabled := enabled
            if enabled {
                this._sendBtn.Opt("+Background" . UiTheme.Accent)
            this._sendBtn.Opt("c" . UiTheme.OnAccent)
            } else {
                this._sendBtn.Opt("+Background" . UiTheme.GhostBg)
                this._sendBtn.Opt("c" . UiTheme.TextMuted)
            }
            changed := true
        }
        if changed
            AiChatPopup.RedrawControl(this._sendBtn.Hwnd)
    }

    _ApplyComposerScrollBarState() {
        if not IsObject(this._edit)
            return
        overflow := false
        if this._edit.Visible {
            ; GetScrollInfo reports nothing while the scrollbar is hidden.
            ; EM_GETLINECOUNT includes wrapped display lines and works either way.
            lineCount := DllCall("user32\SendMessageW", "Ptr", this._edit.Hwnd, "UInt", 0x00BA, "Ptr", 0, "Ptr", 0, "Ptr")
            overflow := (lineCount > this._composerVisibleLines)
        }
        DllCall("user32\ShowScrollBar", "Ptr", this._edit.Hwnd, "Int", 1, "Int", overflow ? 1 : 0)
        this._ApplyComposerTextRect()
    }

    _ApplyComposerTextRect() {
        if (not IsObject(this._edit) or this._composerVisibleLines > 1)
            return
        UiText.CenterEditText(this._edit)
    }

    static RedrawControl(hwnd) {
        if hwnd
            DllCall("user32\RedrawWindow", "Ptr", hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0105)
    }

    _InvokeRegenerate(*) {
        if IsObject(this._onRegenerate) {
            this._PinPosition()
            this._onRegenerate.Call()
        }
    }

    _InvokeApply(*) {
        if not this._applyVisible or not IsObject(this._onApply)
            return
        this._PinPosition()
        this._onApply.Call()
    }

    _ToggleSource(*) {
        if not this._sourceCollapsible
            return
        if this._embedded {
            oldControls := this._CaptureMotion()
            this._sourceCollapsed := not this._sourceCollapsed
            this._ApplyLayout(true)
            this._NotifyEmbeddedLayout(oldControls)
            this._ApplyScrollBarState()
            this._ApplyScroll()
            return
        }
        this._PinPosition()
        this._motionFrom := this._CaptureMotion()
        this._sourceCollapsed := not this._sourceCollapsed
        this._ApplyLayout(true)
        this._MoveWindow()
        this._ApplyScrollBarState()
        this._ApplyScroll()
    }

    _AnswerCopyChoices() {
        choices := []
        if not IsObject(this._view) or not this._view.Has("Blocks")
            return choices
        ordinal := 0
        for block in this._view["Blocks"] {
            if not (block.Has("Kind") and block["Kind"] = "ai")
                continue
            if (block.Has("Pending") and block["Pending"])
                continue
            if not block.Has("Text")
                continue
            body := "" . block["Text"]
            if (Trim(body) = "")
                continue
            ordinal += 1
            roundNumber := ordinal
            if (block.Has("Round") and block["Round"] != "")
                roundNumber := block["Round"]
            choices.Push(Map("Ordinal", ordinal, "Round", roundNumber, "Text", body))
        }
        return choices
    }

    _AnswerCopyLabel(choice, ordinal) {
        preview := Trim(RegExReplace(choice["Text"], "\s+", " "))
        if (StrLen(preview) > 32)
            preview := SubStr(preview, 1, 32) . "…"
        preview := StrReplace(preview, "&", "&&")
        label := ordinal . ". " . Format(Strings.T("第 {} 轮"), choice["Round"])
        if (preview != "")
            label .= " · " . preview
        return label
    }

    _CopyLatest(*) {
        choices := this._AnswerCopyChoices()
        if (choices.Length = 0)
            return
        if (choices.Length = 1) {
            this._CopyAnswerText(choices[1]["Text"])
            return
        }
        popupMenu := Menu()
        index := 0
        for choice in choices {
            index += 1
            popupMenu.Add(this._AnswerCopyLabel(choice, index),
                this._CopyAnswerAt.Bind(this, index))
        }
        this._copyLatestBtn.GetPos(&buttonX, &buttonY, &buttonW, &buttonH)
        popupMenu.Show(buttonX, buttonY + buttonH)
    }

    _CopyAnswerAt(index, *) {
        choices := this._AnswerCopyChoices()
        if (index < 1 or index > choices.Length)
            return
        this._CopyAnswerText(choices[index]["Text"])
    }

    _CopyAnswerText(text) {
        if (text = "")
            return
        A_Clipboard := text
        this._FlashCopy(this._copyLatestBtn)
    }

    _CopyAll(*) {
        if not IsObject(this._view)
            return
        parts := []
        for block in this._view["Blocks"] {
            kind := block["Kind"]
            if (kind = "ai" and block.Has("Pending") and block["Pending"])
                continue
            if (kind = "error")
                continue
            if (kind = "source")
                heading := Strings.T("原文")
            else if (kind = "followup")
                heading := Strings.T("追问")
            else if (kind = "ask")
                heading := Strings.T("你")
            else if (kind = "ai")
                heading := "AI"
            else
                continue
            parts.Push(heading . "`n" . block["Text"])
        }
        if (parts.Length = 0)
            return
        out := ""
        for part in parts
            out .= (out = "" ? "" : "`n`n") . part
        A_Clipboard := out
        this._FlashCopy(this._copyAllBtn)
    }

    _FlashCopy(btn) {
        if not IsObject(btn)
            return
        this._tasks.Cancel("ai.popup.copy")
        if IsObject(this._copyFlashBtn)
            this._ResetCopyFeedback(this._copyFlashBtn)
        this._copyFlashBtn := btn
        btn.Value := Strings.T("已复制")
        btn.Opt("c" . UiTheme.AiAccent)
        this._tasks.After("ai.popup.copy", 800, (*) => this._ResetCopyFeedback(btn))
    }

    _ResetCopyFeedback(btn) {
        try {
            if IsObject(this._copyLatestBtn) and btn.Hwnd = this._copyLatestBtn.Hwnd {
                btn.Value := this._AnswerCopyChoices().Length > 1
                    ? Strings.T("复制回答") . "…" : Strings.T("复制回答")
            } else if IsObject(this._copyAllBtn) and btn.Hwnd = this._copyAllBtn.Hwnd {
                btn.Value := Strings.T("复制全部")
            }
            btn.Opt("c" . UiTheme.GhostText)
        }
        if IsObject(this._copyFlashBtn) and this._copyFlashBtn.Hwnd = btn.Hwnd
            this._copyFlashBtn := ""
    }

    _SourceText(view) {
        for block in view["Blocks"] {
            if (block["Kind"] = "source")
                return block["Text"]
        }
        return ""
    }

    _IsSourceLong(source) {
        if (StrLen(source) > AiChatPopup.SourceCollapseChars)
            return true
        return this._LineCount(source) > AiChatPopup.MaxSourceLines
    }

    _LineCount(source) {
        if (source = "")
            return 1
        clean := StrReplace(StrReplace(source, "`r`n", "`n"), "`r", "`n")
        count := 1
        pos := 1
        while (idx := InStr(clean, "`n", , pos)) {
            count += 1
            pos := idx + 1
        }
        return count
    }

    _CollapsedSource(source) {
        out := source
        if (StrLen(out) > AiChatPopup.SourcePreviewChars)
            out := SubStr(out, 1, AiChatPopup.SourcePreviewChars)
        parts := this._SplitLines(out)
        if (parts.Length > AiChatPopup.MaxSourceLines) {
            out := ""
            loop AiChatPopup.MaxSourceLines
                out .= (A_Index > 1 ? "`n" : "") . parts[A_Index]
        }
        if (out != source)
            out .= "…"
        return out
    }

    _SplitLines(str) {
        clean := StrReplace(str, "`r`n", "`n")
        clean := StrReplace(clean, "`r", "`n")
        parts := []
        pos := 1
        while (idx := InStr(clean, "`n", , pos)) {
            parts.Push(SubStr(clean, pos, idx - pos))
            pos := idx + 1
        }
        parts.Push(SubStr(clean, pos))
        return parts
    }

    _SetRichText(rtf) {
        global AiRtfBuffer, AiRtfPtr, AiRtfLen, AiRtfPos
        if not IsObject(this._rich)
            return
        buf := Buffer(StrPut(rtf, "CP0"))
        StrPut(rtf, buf, "CP0")
        AiRtfBuffer := buf
        AiRtfPtr := buf.Ptr
        AiRtfLen := StrLen(rtf)
        AiRtfPos := 0
        cb := CallbackCreate(AiRtfStreamProc, "", 4)
        es := Buffer(A_PtrSize * 2 + 4, 0)
        NumPut("UInt", 0, es, A_PtrSize)
        NumPut("Ptr", cb, es, A_PtrSize + 4)
        DllCall("user32\SendMessageW", "Ptr", this._rich.Hwnd, "UInt", 0x449, "Ptr", 2, "Ptr", es.Ptr, "Ptr")
        CallbackFree(cb)
    }

    _BuildContent(textWidthPx) {
        scale := this._scale
        dpi := this._dpi
        view := this._view
        blocks := view["Blocks"]
        streaming := view.Has("Streaming") and view["Streaming"]

        this._measureHdc := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
        fontH := -Round(10 * dpi / 72)
        this._measureFont := DllCall("gdi32\CreateFontW", "Int", fontH, "Int", 0, "Int", 0, "Int", 0, "Int", 400,
            "Int", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "WStr", "Microsoft YaHei", "Ptr")
        oldFont := DllCall("gdi32\SelectObject", "Ptr", this._measureHdc, "Ptr", this._measureFont, "Ptr")
        this._measureCache := Map()
        this._measureFonts := Map()
        measureMarkdown := this._MeasureToken.Bind(this)

        targetIdx := -1
        status := view["Status"]
        if (status = "ready") {
            loop blocks.Length {
                index := blocks.Length - A_Index + 1
                block := blocks[index]
                if (block["Kind"] = "ai" and not (block.Has("Pending") and block["Pending"])) {
                    targetIdx := index
                    break
                }
            }
        } else {
            loop blocks.Length {
                index := blocks.Length - A_Index + 1
                block := blocks[index]
                if (block["Kind"] = "source" or block["Kind"] = "followup" or block["Kind"] = "ask") {
                    targetIdx := index
                    break
                }
            }
        }

        rtf := "{\rtf1\ansi\deff0{\fonttbl{\f0\fnil\fcharset0 Microsoft YaHei;}{\f1\fmodern\fcharset0 Consolas;}}"
        rtf .= "{\colortbl;"
        rtf .= AiChatPopup._RtfColor(UiTheme.AiText) . ";"
        rtf .= AiChatPopup._RtfColor(UiTheme.AiSourceText) . ";"
        rtf .= AiChatPopup._RtfColor(UiTheme.TextMuted) . ";"
        rtf .= AiChatPopup._RtfColor(UiTheme.AiAccent) . ";"
        rtf .= AiChatPopup._RtfColor(UiTheme.AiCode) . ";"
        rtf .= AiChatPopup._RtfColor(UiTheme.TextError) . ";"
        rtf .= AiChatPopup._RtfColor(UiTheme.AiCodeBg) . ";"
        rtf .= AiChatPopup._RtfColor(UiTheme.AiTableHeaderBg) . ";"
        rtf .= AiChatPopup._RtfColor(UiTheme.AiTableBorder) . ";}"
        rtf .= "\viewkind4\uc1\f0\fs20\cf1 "

        totalTw := 0
        targetTw := 0
        followW := Min(Round(340 * scale), textWidthPx)
        for index, block in blocks {
            if (index = targetIdx)
                targetTw := totalTw
            kind := block["Kind"]
            roundLabel := ""
            if (block.Has("Round") and block["Round"] != "")
                roundLabel := Format(Strings.T("第 {} 轮"), block["Round"])
            if (kind = "source") {
                bodyText := block["Text"]
                if this._sourceCollapsible and this._sourceCollapsed
                    bodyText := this._CollapsedSource(bodyText)
                lines := this._WrapText(bodyText, Max(1, textWidthPx - Round(4 * scale)))
                rtf .= this._LabelSource()
                rtf .= this._BodyPara("ql", "2", lines, false)
                totalTw += 300 + lines.Length * 315 + 180
            } else if (kind = "ai") {
                pending := block.Has("Pending") and block["Pending"]
                rtf .= this._LabelAi(roundLabel)
                if pending {
                    partial := block.Has("Text") ? block["Text"] : ""
                    if (Trim(partial) != "") {
                        lines := this._WrapText(partial, Max(1, textWidthPx - Round(4 * scale)))
                        rtf .= this._BodyPara("ql", "1", lines, false)
                        totalTw += 300 + lines.Length * 315 + 180
                    } else {
                        lines := [Strings.T("正在生成...")]
                        rtf .= this._BodyPara("ql", "3", lines, true)
                        totalTw += 300 + lines.Length * 315 + 180
                    }
                } else {
                    markdown := MarkdownRtf.Render(block["Text"],
                        Max(1, textWidthPx - Round(4 * scale)), measureMarkdown, dpi)
                    rtf .= markdown["Rtf"]
                    totalTw += 300 + markdown["Height"]
                }
            } else if (kind = "followup") {
                lines := this._WrapText(block["Text"], Max(1, followW - Round(4 * scale)))
                rtf .= this._LabelFollow(roundLabel)
                rtf .= this._BodyPara("qr", "1", lines, false)
                totalTw += 300 + lines.Length * 315 + 180
            } else if (kind = "ask") {
                lines := this._WrapText(block["Text"], Max(1, followW - Round(4 * scale)))
                rtf .= this._LabelAsk(roundLabel)
                rtf .= this._BodyPara("qr", "1", lines, false)
                totalTw += 300 + lines.Length * 315 + 180
            } else if (kind = "context") {
                lines := this._WrapText(block["Text"], Max(1, textWidthPx - Round(4 * scale)))
                rtf .= this._LabelContext()
                rtf .= this._BodyPara("ql", "3", lines, false)
                totalTw += 300 + lines.Length * 315 + 180
            } else if (kind = "error") {
                lines := this._WrapText(block["Text"], Max(1, textWidthPx - Round(4 * scale)))
                rtf .= this._LabelError()
                rtf .= this._BodyPara("ql", "1", lines, false)
                totalTw += 300 + lines.Length * 315 + 180
            } else if (kind = "sources") {
                lines := []
                sourceNo := 0
                for sourceItem in block["Items"] {
                    if not IsObject(sourceItem)
                        continue
                    url := Trim("" . (sourceItem.Has("Url") ? sourceItem["Url"] : ""))
                    if (url = "")
                        continue
                    sourceNo += 1
                    title := Trim("" . (sourceItem.Has("Title") ? sourceItem["Title"] : ""))
                    if (title = "" or title = url)
                        lines.Push(sourceNo . ". " . url)
                    else {
                        lines.Push(sourceNo . ". " . title)
                        lines.Push("   " . url)
                    }
                }
                if (lines.Length > 0) {
                    rtf .= this._LabelSources()
                    wrappedSources := []
                    for line in lines
                        for wrappedLine in this._WrapText(line, Max(1, textWidthPx - Round(4 * scale)))
                            wrappedSources.Push(wrappedLine)
                    rtf .= this._BodyPara("ql", "3", wrappedSources, false)
                    totalTw += 300 + wrappedSources.Length * 315 + 180
                }
            }
        }
        if streaming
            targetTw := totalTw
        rtf .= "}"

        DllCall("gdi32\SelectObject", "Ptr", this._measureHdc, "Ptr", oldFont, "Ptr")
        DllCall("gdi32\DeleteObject", "Ptr", this._measureFont)
        for style, font in this._measureFonts
            DllCall("gdi32\DeleteObject", "Ptr", font)
        DllCall("gdi32\DeleteDC", "Ptr", this._measureHdc)
        this._measureHdc := 0
        this._measureFont := 0
        this._measureFonts := ""
        this._measureCache := ""

        heightPx := Round(totalTw * dpi / 1440) + Round(2 * scale)
        targetPx := Round(targetTw * dpi / 1440)
        return Map("Rtf", rtf, "Height", heightPx, "Target", targetPx)
    }

    _LabelSource() {
        return "\pard\ql\sa30\sl-270\fs18\cf3 {\b " . AiChatPopup.EscapeRtf(Strings.T("原文")) . "}\par "
    }

    static _RtfColor(hex) {
        return "\red" . Integer("0x" . SubStr(hex, 1, 2)) . "\green" . Integer("0x" . SubStr(hex, 3, 2)) . "\blue" . Integer("0x" . SubStr(hex, 5, 2))
    }

    _LabelAi(roundLabel) {
        out := "\pard\ql\sa30\sl-270\fs18 {\b\cf4 AI}"
        if (roundLabel != "")
            out .= "{\b0\cf3 " . AiChatPopup.EscapeRtf(" · ") . AiChatPopup.EscapeRtf(roundLabel) . "}"
        return out . "\par "
    }

    _LabelFollow(roundLabel) {
        out := "\pard\qr\sa30\sl-270\fs18 {\b\cf5 " . AiChatPopup.EscapeRtf(Strings.T("追问")) . "}"
        if (roundLabel != "")
            out .= "{\b0\cf3 " . AiChatPopup.EscapeRtf(" · ") . AiChatPopup.EscapeRtf(roundLabel) . "}"
        return out . "\par "
    }

    _LabelAsk(roundLabel) {
        out := "\pard\qr\sa30\sl-270\fs18 {\b\cf5 " . AiChatPopup.EscapeRtf(Strings.T("你")) . "}"
        if (roundLabel != "")
            out .= "{\b0\cf3 " . AiChatPopup.EscapeRtf(" · ") . AiChatPopup.EscapeRtf(roundLabel) . "}"
        return out . "\par "
    }

    _LabelContext() {
        return "\pard\ql\sa30\sl-270\fs18\cf3 {\b " . AiChatPopup.EscapeRtf(Strings.T("上下文")) . "}\par "
    }

    _LabelError() {
        return "\pard\ql\sa30\sl-270\fs18 {\b\cf6 " . AiChatPopup.EscapeRtf(Strings.T("错误")) . "}\par "
    }

    _LabelSources() {
        return "\pard\ql\sa30\sl-270\fs18\cf3 {\b " . AiChatPopup.EscapeRtf(Strings.T("来源")) . "}\par "
    }

    _BodyPara(align, color, lines, italic) {
        out := "\pard\" . align . "\sa180\sl-315\fs20\cf" . color . " "
        if italic
            out .= "{\i "
        out .= AiChatPopup.RtfLines(lines)
        if italic
            out .= "}"
        return out . "\par "
    }

    _WrapText(text, maxWidthPx) {
        paragraphs := this._SplitLines(text)
        lines := []
        for paragraph in paragraphs {
            paraLines := this._WrapParagraph(paragraph, maxWidthPx)
            for line in paraLines
                lines.Push(line)
        }
        if (lines.Length = 0)
            lines.Push("")
        return lines
    }

    _WrapParagraph(paragraph, maxWidthPx) {
        if (paragraph = "")
            return [""]
        tokens := []
        token := ""
        loop StrLen(paragraph) {
            ch := SubStr(paragraph, A_Index, 1)
            if (ch = " " or ch = "`t") {
                if (token != "") {
                    tokens.Push(token)
                    token := ""
                }
                tokens.Push(" ")
            } else if AiChatPopup.IsBreakChar(ch) {
                if (token != "") {
                    tokens.Push(token)
                    token := ""
                }
                tokens.Push(ch)
            } else {
                token .= ch
            }
        }
        if (token != "")
            tokens.Push(token)

        lines := []
        line := ""
        lineW := 0
        for token in tokens {
            if (token = " ") {
                if (line = "")
                    continue
                spaceW := this._MeasureToken(" ")
                if (lineW + spaceW <= maxWidthPx) {
                    line .= " "
                    lineW += spaceW
                } else {
                    lines.Push(RTrim(line))
                    line := ""
                    lineW := 0
                }
                continue
            }
            tokenW := this._MeasureToken(token)
            if (line != "" and lineW + tokenW > maxWidthPx) {
                moved := ""
                if AiChatPopup.IsClosingPunct(token) and StrLen(line) > 1 {
                    lastChar := SubStr(line, StrLen(line), 1)
                    if (lastChar != " " and lastChar != "`t") {
                        moved := lastChar
                        line := SubStr(line, 1, StrLen(line) - 1)
                        lineW -= this._MeasureToken(lastChar)
                    }
                }
                trimmed := RTrim(line)
                if (trimmed != "")
                    lines.Push(trimmed)
                line := moved
                lineW := (moved != "") ? this._MeasureToken(moved) : 0
            }
            if (tokenW <= maxWidthPx) {
                line .= token
                lineW += tokenW
            } else {
                loop StrLen(token) {
                    ch := SubStr(token, A_Index, 1)
                    chW := this._MeasureToken(ch)
                    if (line != "" and lineW + chW > maxWidthPx) {
                        lines.Push(RTrim(line))
                        line := ""
                        lineW := 0
                    }
                    line .= ch
                    lineW += chW
                }
            }
        }
        if (line != "" or lines.Length = 0)
            lines.Push(RTrim(line))
        return lines
    }

    _MeasureToken(token, style := "body") {
        key := style . "`n" . token
        if this._measureCache.Has(key)
            return this._measureCache[key]
        selected := 0
        font := this._GetMeasureFont(style)
        if (font)
            selected := DllCall("gdi32\SelectObject", "Ptr", this._measureHdc, "Ptr", font, "Ptr")
        size := Buffer(8, 0)
        DllCall("gdi32\GetTextExtentPoint32W", "Ptr", this._measureHdc, "Ptr", StrPtr(token),
            "Int", StrLen(token), "Ptr", size.Ptr)
        if (selected)
            DllCall("gdi32\SelectObject", "Ptr", this._measureHdc, "Ptr", selected, "Ptr")
        width := NumGet(size, 0, "Int")
        this._measureCache[key] := width
        return width
    }

    _GetMeasureFont(style) {
        if (style = "body")
            return 0
        if this._measureFonts.Has(style)
            return this._measureFonts[style]
        dpi := this._dpi
        point := 10
        weight := 400
        italic := 0
        face := "Microsoft YaHei"
        if (style = "bold") {
            weight := 700
        } else if (style = "italic") {
            italic := 1
        } else if (style = "bolditalic") {
            weight := 700
            italic := 1
        } else if (style = "code") {
            point := 9
            face := "Consolas"
        } else if (style = "h1") {
            point := 15
            weight := 700
        } else if (style = "h2") {
            point := 13
            weight := 700
        } else if (style = "h3") {
            point := 11
            weight := 700
        } else {
            return 0
        }
        font := DllCall("gdi32\CreateFontW", "Int", -Round(point * dpi / 72), "Int", 0,
            "Int", 0, "Int", 0, "Int", weight, "Int", italic, "Int", 0, "Int", 0,
            "Int", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "WStr", face, "Ptr")
        this._measureFonts[style] := font
        return font
    }

    static IsBreakChar(ch) {
        code := Ord(ch)
        return (code >= 0x2E80) or (code >= 0x2000 and code <= 0x206F)
    }

    static IsClosingPunct(ch) {
        static closers := "。、，．：；？！）］｝」』】〉》〕”’…"
        return InStr(closers, ch, true) > 0
    }

    static EscapeRtf(text) {
        out := ""
        loop StrLen(text) {
            ch := SubStr(text, A_Index, 1)
            code := Ord(ch)
            if (ch = "\" or ch = "{" or ch = "}")
                out .= "\" . ch
            else if (code = 10 or code = 13)
                continue
            else if (code = 9)
                out .= " "
            else if (code < 128)
                out .= ch
            else if (code > 0xFFFF) {
                code -= 0x10000
                hi := 0xD800 + (code >> 10)
                lo := 0xDC00 + (code & 0x3FF)
                out .= "\u" . (hi > 32767 ? hi - 65536 : hi) . "?\u" . (lo > 32767 ? lo - 65536 : lo) . "?"
            } else
                out .= "\u" . (code > 32767 ? code - 65536 : code) . "?"
        }
        return out
    }

    static RtfLines(lines) {
        out := ""
        for index, line in lines {
            if (index > 1)
                out .= "\line "
            out .= AiChatPopup.EscapeRtf(line)
        }
        return out
    }

    _EmbeddedControls() {
        return [this._chip, this._title, this._badge, this._toggle, this._webBtn, this._closeBtn, this._stopBtn,
            this._retryBtn, this._regenBtn, this._applyBtn, this._copyLatestBtn, this._copyAllBtn,
            this._headerDivider, this._footerDivider, this._rich, this._composerBorder,
            this._composerPanel, this._composerChip, this._edit, this._placeholder, this._composerLimit,
            this._sendBtn, this._footHint, this._footNote]
    }

    _Dismiss(userInitiated) {
        if not IsObject(this._gui) and not this._shown
            return
        if this._msgOn {
            OnMessage(0x0100, this._keyHandler, 0)
            OnMessage(0x0007, this._focusMsgHandler, 0)
            OnMessage(0x0008, this._focusMsgHandler, 0)
            this._msgOn := false
        }
        this._tasks.Cancel("ai.popup.tick")
        this._tasks.Cancel("ai.popup.copy")
        this._copyFlashBtn := ""
        this._tasks.Cancel("ai.popup.fade")
        this._tasks.Cancel("ai.popup.resize")
        this._tasks.Cancel("ai.popup.finishpaint")
        this._resizing := false
        this._motionFrom := ""
        this._streamingActive := false
        this._streamingRichH := 0
        this._streamingTextW := 0
        this._streamingText := ""
        this._UnbindKeys()
        handler := ""
        if (userInitiated and IsObject(this._onDismiss))
            handler := this._onDismiss
        wasActive := false
        embeddedHost := ""
        if this._embedded {
            embeddedHost := this._embeddedHost
            for ctrl in this._EmbeddedControls()
                if IsObject(ctrl)
                    try {
                        if (not this._sharedEdit or ctrl.Hwnd != this._edit.Hwnd)
                            ctrl.Destroy()
                    }
            try UiDragRemove(this._gui.Hwnd)
        } else if IsObject(this._gui) {
            wasActive := (WinActive("ahk_id " . this._gui.Hwnd) = this._gui.Hwnd)
            UiDragRemove(this._gui.Hwnd)
            try this._gui.Destroy()
        }
        this._gui := ""
        this._rich := ""
        this._chip := ""
        this._title := ""
        this._badge := ""
        this._toggle := ""
        this._webBtn := ""
        this._closeBtn := ""
        this._stopBtn := ""
        this._retryBtn := ""
        this._regenBtn := ""
        this._applyBtn := ""
        this._copyLatestBtn := ""
        this._copyAllBtn := ""
        this._actionFocus := ""
        this._actionHandlers := ""
        this._focusRing := []
        this._composerBorder := ""
        this._composerPanel := ""
        this._composerChip := ""
        this._edit := ""
        this._placeholder := ""
        this._sendBtn := ""
        this._composerLimit := ""
        this._frameBorder := ""
        this._headerDivider := ""
        this._footerDivider := ""
        this._footHint := ""
        this._footNote := ""
        this._shown := false
        this._placedX := ""
        this._placedY := ""
        this._editFocused := false
        this._sendEnabled := false
        this._flatComposer := false
        this._applyVisible := false
        this._webAvailable := false
        this._webEnabled := false
        if this._embedded {
            this._embedded := false
            this._embeddedHost := ""
            this._restoreHwnd := 0
            if IsObject(embeddedHost)
                try embeddedHost.OnAiChatDismissed()
            if IsObject(handler)
                try handler.Call()
            return
        }
        restoreTo := this._restoreHwnd
        this._restoreHwnd := 0
        if (wasActive and restoreTo and WinExist("ahk_id " . restoreTo))
            try WinActivate("ahk_id " . restoreTo)
        if IsObject(handler)
            try handler.Call()
    }
}
