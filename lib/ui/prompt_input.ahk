; Focused prompt input for the AI action menu's fixed prompt row. The menu
; itself never activates (so the selected text survives); this dialog is the
; one place that takes focus, and the selection has already been captured
; before it opens. Enter submits, Shift+Enter inserts a newline, Esc cancels,
; and Ctrl+Up/Down walks the persisted prompt history. The Enter check runs on
; the Edit's own WM_KEYDOWN so IME composition keeps its normal Enter handling.
class PromptDialog {
    _gui := ""
    _frameBorder := ""
    _edit := ""
    _handler := ""
    _tasks := ""
    _onSubmit := ""
    _prevHwnd := 0
    _msgOn := false
    _ai := ""
    _reporter := ""
    _history := []
    _histIndex := 0
    _histDraft := ""
    _saveDialog := ""
    _rememberHistory := true
    _onClosed := ""
    _restoreHwnd := 0

    ; The last submitted prompt is offered again during this app session.
    static _lastPrompt := ""

    __New(tasks, ai := "", reporterObj := "") {
        this._tasks := tasks
        this._ai := ai
        this._reporter := reporterObj
        this._handler := this._OnKeyDown.Bind(this)
    }

    Show(onSubmit, options := "") {
        this._Close(false)
        if not IsObject(onSubmit)
            return
        title := Strings.T("自定义提示词")
        subtitle := Strings.T("将作为系统提示词发送给模型")
        allowSave := true
        rememberHistory := true
        prefill := PromptDialog._lastPrompt
        restoreHwnd := 0
        onClosed := ""
        if IsObject(options) {
            if options.Has("Title")
                title := options["Title"]
            if options.Has("Subtitle")
                subtitle := options["Subtitle"]
            if options.Has("AllowSaveAction")
                allowSave := options["AllowSaveAction"]
            if options.Has("RememberHistory")
                rememberHistory := options["RememberHistory"]
            if options.Has("Prefill")
                prefill := options["Prefill"]
            if options.Has("RestoreHwnd")
                restoreHwnd := options["RestoreHwnd"]
            if options.Has("OnClosed")
                onClosed := options["OnClosed"]
        }
        this._onSubmit := onSubmit
        this._rememberHistory := rememberHistory
        this._onClosed := onClosed
        this._restoreHwnd := restoreHwnd
        this._prevHwnd := WinExist("A")
        this._history := []
        this._histIndex := 0
        this._histDraft := ""
        if IsObject(this._ai) {
            try this._history := this._ai.PromptHistory()
            catch {
            }
        }

        scale := A_ScreenDPI / 96
        pad := Round(16 * scale)
        width := Round(460 * scale)
        headerH := Round(42 * scale)
        editH := Round(104 * scale)
        footH := Round(28 * scale)
        gap := Round(10 * scale)
        height := pad + headerH + gap + editH + Round(2 * scale) + gap + footH + pad
        hasSave := IsObject(this._ai) and allowSave
        chipSize := Round(22 * scale)
        closeW := Round(22 * scale)
        closeX := width - pad - closeW
        saveW := Round(92 * scale)
        saveX := closeX - Round(10 * scale) - saveW
        contentRight := hasSave ? saveX - Round(8 * scale) : closeX - Round(8 * scale)
        titleX := pad + chipSize + Round(8 * scale)
        titleW := Max(Round(40 * scale), contentRight - titleX)

        g := Gui(, "Capslock2 AI")
        g.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale")
        g.BackColor := "c" . UiTheme.Bg
        g.MarginX := 0
        g.MarginY := 0

        g.SetFont("s8 bold c" . UiTheme.OnAccent, UiTheme.Font)
        chip := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x1 +0x80 Background{}", pad, pad + Round(2 * scale), chipSize, chipSize, UiTheme.Accent), "AI")
        this._RoundCtrl(chip, chipSize, chipSize, Round(5 * scale))

        g.SetFont("s10 bold c" . UiTheme.TextPrimary, UiTheme.Font)
        titleText := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 +0x4000 Background{}", titleX, pad, titleW, Round(24 * scale), UiTheme.Bg), title)

        g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        subtitleText := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 +0x4000 Background{}", titleX, pad + Round(24 * scale), contentRight - titleX, Round(16 * scale), UiTheme.Bg), subtitle)
        if hasSave {
            g.SetFont("s8 c" . UiTheme.GhostText, UiTheme.Font)
            saveBtn := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x1 +0x80 Background{}", saveX, pad, saveW, Round(24 * scale), UiTheme.GhostBg), Strings.T("保存为动作"))
            saveBtn.OnEvent("Click", (*) => this._OpenSaveActionDialog())
            this._RoundCtrl(saveBtn, saveW, Round(24 * scale), Round(6 * scale))
        }
        g.SetFont("s10 c" . UiTheme.TextMuted, UiTheme.Font)
        closeBtn := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x1 +0x80 Background{}", closeX, pad, closeW, Round(24 * scale), UiTheme.Bg), Chr(0x2715))
        closeBtn.OnEvent("Click", (*) => this._Close(true))

        inputY := pad + headerH + gap
        g.SetFont("s11 c" . UiTheme.TextPrimary, UiTheme.Font)
        g.Add("Text", Format("x{} y{} w{} h{} Background{}", pad, inputY, width - pad * 2, editH + Round(2 * scale), UiTheme.Divider), "")
        editOpts := Format("x{} y{} w{} h{} +Multi +Wrap +0x1000 -E0x200 +Backgroundc{}", pad + Round(1 * scale), inputY + Round(1 * scale), width - pad * 2 - Round(2 * scale), editH, UiTheme.ControlBg)
        this._edit := g.Add("Edit", editOpts, prefill)
        UiDark._Theme(this._edit.Hwnd, "DarkMode_Explorer")

        g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        footY := inputY + editH + Round(2 * scale) + gap
        sendW := Round(64 * scale)
        sendX := width - pad - sendW
        hintW := Max(Round(80 * scale), sendX - pad - Round(10 * scale))
        g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 Background{}", pad, footY, hintW, footH, UiTheme.Bg), Strings.T("Enter 发送 · Shift+Enter 换行 · Ctrl+↑/↓ 历史 · Esc 取消"))
        g.SetFont("s9 c" . UiTheme.OnAccent, UiTheme.Font)
        sendBtn := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x1 +0x80 Background{}", sendX, footY, sendW, footH, UiTheme.Accent), Strings.T("发送"))
        sendBtn.OnEvent("Click", (*) => this._Submit())
        this._RoundCtrl(sendBtn, sendW, footH, Round(6 * scale))
        g.OnEvent("Escape", (*) => this._Close(true))

        margin := Round(8 * scale)
        placed := UiPlacement.NearCursor(width, height, Round(12 * scale), Round(24 * scale), margin)
        this._frameBorder := UiFrameBorder(g, width, height, 0, UiTheme.Divider)
        g.Show(Format("x{} y{} w{} h{}", placed.X, placed.Y, width, height))
        UiDragSet(g.Hwnd, 0, 0, contentRight, pad + headerH)
        UiSurface.Round(g.Hwnd, width, height, Round(10 * scale))
        UiMotion.FadeIn(g.Hwnd, this._tasks, "prompt.fade")
        this._gui := g
        OnMessage(0x0100, this._handler, 1)
        this._msgOn := true
        WinActivate("ahk_id " . g.Hwnd)
        this._edit.Focus()
        ; EM_SETSEL 0, -1: select the prefilled prompt so typing replaces it.
        PostMessage(0xB1, 0, -1, , "ahk_id " . this._edit.Hwnd)
    }

    _RoundCtrl(ctrl, w, h, radius) {
        try {
            hRgn := DllCall("gdi32\CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", w + 1, "Int", h + 1, "Int", radius * 2, "Int", radius * 2, "Ptr")
            if hRgn
                DllCall("user32\SetWindowRgn", "Ptr", ctrl.Hwnd, "Ptr", hRgn, "Int", 1)
        }
    }

    _OnKeyDown(wParam, lParam, msg, hwnd) {
        if not IsObject(this._edit) or hwnd != this._edit.Hwnd
            return
        if (wParam = 0x26 or wParam = 0x28) {
            if GetKeyState("Ctrl", "P") and not GetKeyState("Shift", "P") and not GetKeyState("Alt", "P") {
                direction := -1
                if (wParam = 0x28)
                    direction := 1
                ; Defer the work out of the OnMessage callback thread.
                this._tasks.Once(this._StepHistory.Bind(this, direction))
                return 0
            }
        }
        if (wParam = 0x0D) {
            if GetKeyState("Shift", "P")
                return
            ; Defer the work out of the OnMessage callback thread.
            this._tasks.Once(this._Submit.Bind(this))
            return 0
        }
        if (wParam = 0x1B) {
            this._tasks.Once(this._Cancel.Bind(this))
            return 0
        }
    }

    _Cancel(*) {
        this._Close(true)
    }

    _Submit() {
        if not IsObject(this._edit)
            return
        value := Trim(this._edit.Value)
        if (value = "") {
            this._edit.Focus()
            return
        }
        remember := this._rememberHistory
        if remember
            PromptDialog._lastPrompt := value
        callback := this._onSubmit
        historyApi := this._ai
        historyReporter := this._reporter
        this._Close(true)
        if (remember and IsObject(historyApi)) {
            remembered := historyApi.RememberPrompt(value)
            if not remembered.Ok and IsObject(historyReporter)
                historyReporter.Warn(Strings.T("保存提示词历史失败：") . remembered.Failure.Message, "ai")
        }
        if IsObject(callback)
            callback.Call(value)
    }

    _StepHistory(direction) {
        if not IsObject(this._edit) or this._history.Length = 0
            return
        if (this._histIndex = 0)
            this._histDraft := this._edit.Value
        if (direction < 0) {
            if (this._histIndex >= this._history.Length)
                return
            this._histIndex += 1
            this._SetPromptText(this._history[this._histIndex])
        } else {
            if (this._histIndex = 0)
                return
            this._histIndex -= 1
            next := (this._histIndex = 0) ? this._histDraft : this._history[this._histIndex]
            this._SetPromptText(next)
        }
    }

    _SetPromptText(promptText) {
        if not IsObject(this._edit)
            return
        this._edit.Value := promptText
        this._edit.Focus()
        ; EM_SETSEL(-1, -1): put the caret at the end without selecting it.
        PostMessage(0xB1, -1, -1, , "ahk_id " . this._edit.Hwnd)
    }

    _OpenSaveActionDialog() {
        if not IsObject(this._ai) or not IsObject(this._gui) or not IsObject(this._edit)
            return
        promptText := Trim(this._edit.Value)
        if (promptText = "") {
            if IsObject(this._reporter)
                this._reporter.Warn(Strings.T("没有可保存的提示词"), "ai")
            this._edit.Focus()
            return
        }
        this._CloseSaveDialog(false)

        dialog := Gui("+Owner" . this._gui.Hwnd, Strings.T("保存为动作"))
        dialog.BackColor := "c" . UiTheme.Bg
        dialog.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        y := 10
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("标签："))
        labelEdit := dialog.Add("Edit", "x84 y" . (y - 2) . " w336", this._SuggestedActionLabel(promptText))
        y += 28
        dialog.Add("Text", "x10 y" . y . " w70", Strings.T("动作 ID："))
        idEdit := dialog.Add("Edit", "x84 y" . (y - 2) . " w336", this._ai.SuggestActionId())
        y += 28
        dialog.Add("Text", "x10 y" . y . " w410 c" . UiTheme.TextMuted, Strings.T("保存后立即启用，不会自动发送。"))
        y += 26
        status := dialog.Add("Edit", "x10 y" . y . " w410 h32 ReadOnly c" . UiTheme.TextError, "")
        y += 40
        okBtn := dialog.Add("Button", "x260 y" . y . " w70 Default", Strings.T("保存"))
        okBtn.OnEvent("Click", (*) => this._SaveActionFromDialog(promptText, labelEdit, idEdit, status))
        cancelBtn := dialog.Add("Button", "x340 y" . y . " w70", Strings.T("取消"))
        cancelBtn.OnEvent("Click", (*) => this._CloseSaveDialog(true))
        dialog.OnEvent("Escape", (*) => this._CloseSaveDialog(true))
        dialog.OnEvent("Close", (*) => this._CloseSaveDialog(true))
        this._saveDialog := dialog
        placed := UiPlacement.OwnerCenter(this._gui.Hwnd, 430, y + 34)
        UiDark.Apply(dialog)
        dialog.Show(Format("x{} y{} w430 h{}", placed.X, placed.Y, y + 34))
        UiDark.AfterShow(dialog)
        labelEdit.Focus()
        PostMessage(0xB1, 0, -1, , "ahk_id " . labelEdit.Hwnd)
    }

    _SaveActionFromDialog(promptText, labelEdit, idEdit, status) {
        if not IsObject(this._ai)
            return
        saved := this._ai.SavePromptAction(labelEdit.Value, idEdit.Value, promptText)
        if not saved.Ok {
            status.Value := saved.Failure.Message
            return
        }
        this._CloseSaveDialog(false)
        if IsObject(this._reporter)
            this._reporter.Info(Format(Strings.T("已保存为动作：{}"), saved.Value["Label"]))
        if IsObject(this._edit)
            this._edit.Focus()
    }

    _CloseSaveDialog(refocus := true) {
        if IsObject(this._saveDialog) {
            dialogObj := this._saveDialog
            this._saveDialog := ""
            try dialogObj.Destroy()
        }
        if (refocus and IsObject(this._edit))
            this._edit.Focus()
    }

    _SuggestedActionLabel(promptText) {
        for line in StrSplit(promptText, "`n", "`r") {
            clean := RegExReplace(Trim(line, " `t"), "\s+", " ")
            if (clean != "")
                return TextUtil.Truncate(clean, 20)
        }
        return Strings.T("自定义动作")
    }

    _Close(restoreFocus := true) {
        if IsObject(this._tasks)
            this._tasks.Cancel("prompt.fade")
        this._CloseSaveDialog(false)
        if this._msgOn {
            OnMessage(0x0100, this._handler, 0)
            this._msgOn := false
        }
        prev := this._prevHwnd
        restoreTo := this._restoreHwnd
        onClosed := this._onClosed
        this._restoreHwnd := 0
        this._onClosed := ""
        this._rememberHistory := true
        wasActive := false
        if IsObject(this._gui) {
            wasActive := WinActive("ahk_id " . this._gui.Hwnd) ? true : false
            UiDragRemove(this._gui.Hwnd)
            try this._gui.Destroy()
            this._gui := ""
        }
        this._edit := ""
        this._frameBorder := ""
        this._onSubmit := ""
        this._prevHwnd := 0
        target := prev
        if (restoreTo and WinExist("ahk_id " . restoreTo))
            target := restoreTo
        if (restoreFocus and wasActive and target and WinExist("ahk_id " . target))
            try WinActivate("ahk_id " . target)
        if IsObject(onClosed)
            try onClosed.Call()
    }
}
