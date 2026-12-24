; Frozen-screen region selector. The current monitor is captured before the
; overlay appears; GDI owns the image pixels and no file or network I/O occurs.
class ScreenshotOverlay {
    static _current := ""
    static _clickHooksInstalled := false
    static MinSelection := 4

    _hotkeys := ""
    _reporter := ""
    _ocr := ""
    _aiStart := ""
    _shot := ""
    _left := 0
    _top := 0
    _width := 0
    _height := 0
    _gui := ""
    _selectionGui := ""
    _dimGui := ""
    _dimShown := false
    _infoGui := ""
    _infoSize := ""
    _infoSizeCaption := ""
    _infoLabel := ""
    _infoHint := ""
    _infoHintCaption := ""
    _infoCaption := ""
    _infoShown := false
    _helpGui := ""
    _helpShown := false
    _helpX := 0
    _helpY := 0
    _helpW := 0
    _helpH := 0
    _helpBody := ""
    _copyButton := ""
    _saveButton := ""
    _pinButton := ""
    _ocrButton := ""
    _aiButton := ""
    _cancelButton := ""
    _handleGuis := []
    _infoX := 0
    _infoY := 0
    _infoW := 0
    _infoH := 0
    _magGui := ""
    _magPicture := ""
    _magImage := ""
    _magShown := false
    _magSide := 0
    _lastHoverUpdate := 0
    _lastMagTick := 0
    _mouseLocalX := 0
    _mouseLocalY := 0
    _selection := ""
    _hasSelection := false
    _selectionVisible := false
    _dragging := false
    _dragMode := ""
    _moveStartX := 0
    _moveStartY := 0
    _movePointerX := 0
    _movePointerY := 0
    _resizeEdges := ""
    _resizeStart := ""
    _annotateButton := ""
    _annGui := ""
    _annLabel := ""
    _annButtons := Map()
    _annLabels := Map()
    _annUndoButton := ""
    _annDoneButton := ""
    _annPreviewGui := ""
    _annPreviewShown := false
    _annPreviewShape := ""
    _annotationMode := false
    _annotationDrawing := false
    _annotationCancelled := false
    _annotationTool := ""
    _annotations := []
    _editImage := ""
    _snapCandidates := []
    _snapIndex := -1
    _snapX := -99999
    _snapY := -99999
    _anchorX := 0
    _anchorY := 0
    _closed := false
    _ready := false
    _ocrBusy := false
    _ocrResultOpen := false
    _ocrResultGui := ""
    _ocrResultEdit := ""
    _ocrResultStatus := ""
    _ocrResultPicture := ""
    _ocrResultPreviewImage := ""
    _ocrResultShowingImage := false
    _ocrResultOutcome := ""
    _ocrResultSourceLabel := ""
    _ocrResultDirty := false
    _ocrResultCopyAllButton := ""
    _ocrResultCopySelectedButton := ""
    _ocrResultViewButton := ""
    _ocrResultAskAiButton := ""
    _ocrResultCloseButton := ""
    _ocrResultShortcutHint := ""
    _aiOpen := false
    _aiReturnLayer := ""
    _keys := []
    _hotkeyFns := Map()
    _visualLogged := false
    _visualError := ""

    __New(hotkeys, reporter, ocr := "", aiStart := "") {
        this._hotkeys := hotkeys
        this._reporter := reporter
        this._ocr := ocr
        this._aiStart := aiStart
    }

    static Start(hotkeys, reporter, ocr := "", aiStart := "") {
        if IsObject(ScreenshotOverlay._current) {
            ScreenshotOverlay._current.Cancel()
            return
        }
        ScreenshotOverlay._InstallClickHooks()
        ui := ScreenshotOverlay(hotkeys, reporter, ocr, aiStart)
        ScreenshotOverlay._current := ui
        try ui._Open()
        catch as err {
            ui.Cancel()
            reporter.Warn(Strings.T("截图失败：") . err.Message, "screenshot")
        }
    }

    _Px(logical) {
        return Ceil(logical * A_ScreenDPI / 96)
    }

    _InfoButtonOptions(logicalX, logicalW) {
        return Format("x{} y{} w{} h{}", this._Px(logicalX), this._Px(22),
            this._Px(logicalW), this._Px(19))
    }

    static NormalizeRect(x1, y1, x2, y2, width, height) {
        x1 := Max(0, Min(width, Integer(x1)))
        x2 := Max(0, Min(width, Integer(x2)))
        y1 := Max(0, Min(height, Integer(y1)))
        y2 := Max(0, Min(height, Integer(y2)))
        x := Min(x1, x2)
        y := Min(y1, y2)
        return {X: x, Y: y, W: Max(x1, x2) - x, H: Max(y1, y2) - y}
    }

    static _InstallClickHooks() {
        if ScreenshotOverlay._clickHooksInstalled
            return
        ScreenshotOverlay._clickHooksInstalled := true
        OnMessage(0x0201, (wParam, lParam, msg, hwnd) =>
            ScreenshotOverlay._OnBaseClick("left", hwnd))
        OnMessage(0x0204, (wParam, lParam, msg, hwnd) =>
            ScreenshotOverlay._OnBaseClick("right", hwnd))
        OnMessage(0x0200, (wParam, lParam, msg, hwnd) =>
            ScreenshotOverlay._OnBaseHover(hwnd, lParam))
        OnMessage(0x020A, (wParam, lParam, msg, hwnd) =>
            ScreenshotPin.HandleWheel(wParam, hwnd))
    }

    static _OnBaseClick(kind, hwnd) {
        ui := ScreenshotOverlay._current
        if not IsObject(ui) or ui._closed or not ui._ready or not IsObject(ui._gui) {
            if ScreenshotPin.HandleClick(kind, hwnd)
                return 0
            return ""
        }
        ui._Log("click kind=" . kind . " hwnd=" . hwnd . " base=" . ui._gui.Hwnd)
        ui._HideShortcutHelp()
        isSurface := ui._IsSurfaceWindow(hwnd)
        if (kind = "left" and ui._ocrBusy) {
            if (IsObject(ui._cancelButton) and hwnd = ui._cancelButton.Hwnd) {
                ui._Log("button_cancel_ocr")
                ui._CancelOcr()
                return 0
            }
            if isSurface
                return 0
        } else if (kind = "left" and ui._ocrResultOpen) {
            return isSurface ? 0 : ""
        } else if (kind = "left" and ui._aiOpen) {
            return isSurface ? 0 : ""
        }
        if (kind = "left") {
            if (IsObject(ui._copyButton) and hwnd = ui._copyButton.Hwnd) {
                ui._Log("button_copy")
                ui.CopySelection()
                return 0
            }
            if (IsObject(ui._saveButton) and hwnd = ui._saveButton.Hwnd) {
                ui._Log("button_save")
                ui.SaveSelection()
                return 0
            }
            if (IsObject(ui._ocrButton) and hwnd = ui._ocrButton.Hwnd) {
                ui._Log("button_ocr")
                ui._StartOcr()
                return 0
            }
            if (IsObject(ui._aiButton) and hwnd = ui._aiButton.Hwnd) {
                ui._Log("button_ai")
                ui._StartAi("image")
                return 0
            }
            if (IsObject(ui._pinButton) and hwnd = ui._pinButton.Hwnd) {
                ui._Log("button_pin")
                ui.PinSelection()
                return 0
            }
            if (IsObject(ui._cancelButton) and hwnd = ui._cancelButton.Hwnd) {
                ui._Log("button_cancel")
                ui.Cancel()
                return 0
            }
            if (IsObject(ui._annotateButton) and hwnd = ui._annotateButton.Hwnd) {
                ui._Log("button_annotate")
                ui._EnterAnnotationMode()
                return 0
            }
            for toolName, annButton in ui._annButtons {
                if (hwnd = annButton.Hwnd) {
                    ui._SetAnnotationTool(toolName)
                    return 0
                }
            }
            if (IsObject(ui._annUndoButton) and hwnd = ui._annUndoButton.Hwnd) {
                ui._UndoAnnotation()
                return 0
            }
            if (IsObject(ui._annDoneButton) and hwnd = ui._annDoneButton.Hwnd) {
                ui._ExitAnnotationMode()
                return 0
            }
        }
        if not isSurface
            return ""
        if (kind = "right")
            ui._Escape()
        else if ui._annotationMode
            ui._StartAnnotation()
        else
            ui._BeginDrag()
        return 0
    }

    static _OnBaseHover(hwnd, lParam) {
        ui := ScreenshotOverlay._current
        if not IsObject(ui) or ui._closed or not ui._ready or ui._dragging or ui._aiOpen
            or not IsObject(ui._gui)
            return ""
        if not ui._IsSurfaceWindow(hwnd)
            return ""
        point := Buffer(8, 0)
        DllCall("user32\GetCursorPos", "Ptr", point.Ptr)
        ui._UpdateCursor(NumGet(point, 0, "Int") - ui._left, NumGet(point, 4, "Int") - ui._top)
        if (A_TickCount - ui._lastHoverUpdate >= 30) {
            ui._lastHoverUpdate := A_TickCount
            ui._UpdateInfo()
        }
        return 0
    }

    _IsSurfaceWindow(hwnd) {
        if IsObject(this._gui) and hwnd = this._gui.Hwnd
            return true
        if IsObject(this._selectionGui) and hwnd = this._selectionGui.Hwnd
            return true
        if IsObject(this._dimGui) and hwnd = this._dimGui.Hwnd
            return true
        for handle in this._handleGuis {
            if (hwnd = handle.Hwnd)
                return true
        }
        return false
    }

    static MoveRect(selection, dx, dy, width, height) {
        x := Max(0, Min(width - selection.W, selection.X + Integer(dx)))
        y := Max(0, Min(height - selection.H, selection.Y + Integer(dy)))
        return {X: x, Y: y, W: selection.W, H: selection.H}
    }

    static ResizeRect(selection, edgeX, edgeY, width, height) {
        outW := Max(ScreenshotOverlay.MinSelection, Min(width - selection.X, selection.W + Integer(edgeX)))
        outH := Max(ScreenshotOverlay.MinSelection, Min(height - selection.Y, selection.H + Integer(edgeY)))
        return {X: selection.X, Y: selection.Y, W: outW, H: outH}
    }

    static ResizeByEdges(selection, edges, dx, dy, width, height) {
        left := selection.X
        top := selection.Y
        right := selection.X + selection.W
        bottom := selection.Y + selection.H
        if InStr(edges, "L")
            left := Max(0, Min(right - ScreenshotOverlay.MinSelection, left + Integer(dx)))
        if InStr(edges, "R")
            right := Min(width, Max(left + ScreenshotOverlay.MinSelection, right + Integer(dx)))
        if InStr(edges, "T")
            top := Max(0, Min(bottom - ScreenshotOverlay.MinSelection, top + Integer(dy)))
        if InStr(edges, "B")
            bottom := Min(height, Max(top + ScreenshotOverlay.MinSelection, bottom + Integer(dy)))
        return {X: left, Y: top, W: right - left, H: bottom - top}
    }

    _Open() {
        point := Buffer(8, 0)
        DllCall("user32\GetCursorPos", "Ptr", point.Ptr)
        mouseX := NumGet(point, 0, "Int")
        mouseY := NumGet(point, 4, "Int")
        monitor := ScreenshotOverlay._MonitorAt(mouseX, mouseY)
        this._left := monitor.Left
        this._top := monitor.Top
        this._width := monitor.Width
        this._height := monitor.Height
        this._Log(Format("open monitor={}x{} at {},{}", this._width, this._height, this._left, this._top))
        grabbed := ScreenImage.Capture(this._left, this._top, this._width, this._height)
        if not grabbed.Ok {
            this._Log("capture_failed " . grabbed.Failure.Message)
            this._reporter.Warn(Strings.T("截图失败：") . grabbed.Failure.Message, "screenshot")
            this.Cancel()
            return
        }
        this._shot := grabbed.Value
        this._Log("capture_ok bitmap=" . this._shot.HBitmap)
        this._gui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x08000000", "Capslock2 screenshot")
        this._gui.BackColor := "000000"
        this._gui.Opt("+E0x00080000")
        this._gui.Show(Format("NoActivate x{} y{} w{} h{} Hide",
            this._left, this._top, this._width, this._height))
        this._PresentImage(this._shot)
        this._gui.Show("NoActivate")

        this._selectionGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale", "Capslock2 screenshot selection")
        this._selectionGui.Opt("+Owner" . this._gui.Hwnd)
        this._selectionGui.BackColor := UiTheme.Accent
        this._selectionGui.Show("NoActivate x0 y0 w1 h1 Hide")

        this._dimGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x08000000",
            "Capslock2 screenshot dim")
        this._dimGui.Opt("+Owner" . this._gui.Hwnd)
        this._dimGui.BackColor := "000000"
        this._dimGui.Show("NoActivate x0 y0 w1 h1 Hide")
        try WinSetTransparent(70, this._dimGui.Hwnd)

        this._infoGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale", "Capslock2 screenshot info")
        this._infoGui.Opt("+Owner" . this._gui.Hwnd)
        this._infoGui.BackColor := UiTheme.Bg
        this._infoGui.SetFont("s12 bold c" . UiTheme.TextPrimary, "Segoe UI")
        this._infoSize := this._infoGui.Add("Text",
            Format("x{} y{} w{} h{}", this._Px(8), this._Px(1), this._Px(170), this._Px(24)), "")
        this._infoGui.SetFont("s9 c" . UiTheme.TextSecondary, "Segoe UI")
        this._infoLabel := this._infoGui.Add("Text",
            Format("x{} y{} w{} h{}", this._Px(8), this._Px(25), this._Px(170), this._Px(17.5)), "")
        this._infoGui.SetFont("s9 c" . UiTheme.TextMuted, "Segoe UI")
        this._infoHint := this._infoGui.Add("Text",
            Format("x{} y{} w{} h{}", this._Px(8), this._Px(43), this._Px(170), this._Px(18)), "")
        this._infoGui.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        this._copyButton := this._infoGui.Add("Button", this._InfoButtonOptions(185, 34), Strings.T("复制"))
        this._saveButton := this._infoGui.Add("Button", this._InfoButtonOptions(222, 34), Strings.T("保存"))
        this._annotateButton := this._infoGui.Add("Button", this._InfoButtonOptions(259, 34), Strings.T("标注"))
        this._ocrButton := this._infoGui.Add("Button", this._InfoButtonOptions(296, 64),
            Strings.T("OCR") . " (O)")
        this._aiButton := this._infoGui.Add("Button", this._InfoButtonOptions(363, 52),
            Strings.T("AI") . " (A)")
        this._pinButton := this._infoGui.Add("Button", this._InfoButtonOptions(418, 34), Strings.T("贴图"))
        this._cancelButton := this._infoGui.Add("Button", this._InfoButtonOptions(455, 34), Strings.T("取消"))
        UiSkin.Apply(this._infoGui)
        this._annGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale", "Capslock2 annotation bar")
        this._annGui.Opt("+Owner" . this._gui.Hwnd)
        this._annGui.BackColor := UiTheme.Bg
        this._annGui.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        for spec in [["rect", Strings.T("矩形")], ["arrow", Strings.T("箭头")], ["text", Strings.T("文字")],
            ["blur", Strings.T("模糊")]] {
            toolName := spec[1]
            toolText := spec[2]
            btnX := this._Px(6) + (this._annButtons.Count * this._Px(51))
            this._annLabels[toolName] := toolText
            this._annButtons[toolName] := this._annGui.Add("Button",
                Format("x{} y{} w{} h{}", btnX, this._Px(3.5), this._Px(48), this._Px(19)), toolText)
        }
        this._annUndoButton := this._annGui.Add("Button",
            Format("x{} y{} w{} h{}", this._Px(210), this._Px(3.5), this._Px(32), this._Px(19)),
            Strings.T("撤销"))
        this._annDoneButton := this._annGui.Add("Button",
            Format("x{} y{} w{} h{}", this._Px(246), this._Px(3.5), this._Px(64), this._Px(19)),
            Strings.T("完成标注"))
        UiSkin.Apply(this._annGui)
        this._annGui.Show("NoActivate x0 y0 w1 h1 Hide")
        this._annPreviewGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x08000000",
            "Capslock2 annotation preview")
        this._annPreviewGui.Opt("+Owner" . this._gui.Hwnd)
        this._annPreviewGui.BackColor := UiTheme.Brand
        this._annPreviewGui.Show("NoActivate x0 y0 w1 h1 Hide")
        try WinSetTransparent(90, this._annPreviewGui.Hwnd)
        this._handleGuis := []
        loop 8 {
            handle := Gui("-Caption +Border +AlwaysOnTop +ToolWindow -DPIScale +E0x08000020",
                "Capslock2 screenshot handle")
            handle.Opt("+Owner" . this._selectionGui.Hwnd)
            handle.BackColor := UiTheme.Brand
            handle.Show("NoActivate x0 y0 w1 h1 Hide")
            this._handleGuis.Push(handle)
        }
        this._magGui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x08000020",
            "Capslock2 screenshot magnifier")
        this._magGui.Opt("+Owner" . this._gui.Hwnd)
        this._magGui.BackColor := UiTheme.Accent
        this._magPicture := this._magGui.Add("Picture", "x2 y2 w1 h1")
        this._magGui.Show("NoActivate x0 y0 w1 h1 Hide")
        this._Log("windows base=" . this._gui.Hwnd . " selection=" . this._selectionGui.Hwnd
            . " info=" . this._infoGui.Hwnd . " ann=" . this._annGui.Hwnd)

        if IsObject(this._hotkeys) {
            this._BindKey("$Esc", this._Escape.Bind(this))
            this._BindKey("$Enter", this.CopySelection.Bind(this))
            this._BindKey("$^c", this.CopySelection.Bind(this))
            this._BindKey("$^s", this.SaveSelection.Bind(this))
            this._BindKey("$Backspace", this._ClearSelection.Bind(this))
            this._BindKey("$F1", this._ToggleShortcutHelp.Bind(this))
            this._BindKey("$Tab", this._CycleWindowSnap.Bind(this))
            this._BindKey("$c", this.CopyColor.Bind(this))
            this._BindKey("$o", this._StartOcr.Bind(this))
            this._BindKey("$a", this._StartAi.Bind(this, "image"))
            this._BindKey("$^+c", this._CopyOcrAll.Bind(this))
            this._BindKey("$^Enter", this._StartAi.Bind(this, "ocr"))
            this._BindKey("$Left", this._Nudge.Bind(this, -1, 0))
            this._BindKey("$Right", this._Nudge.Bind(this, 1, 0))
            this._BindKey("$Up", this._Nudge.Bind(this, 0, -1))
            this._BindKey("$Down", this._Nudge.Bind(this, 0, 1))
        }
        this._mouseLocalX := mouseX - this._left
        this._mouseLocalY := mouseY - this._top
        keyList := ""
        for key in this._keys
            keyList .= (keyList = "" ? "" : ",") . key
        this._Log("keys=" . this._keys.Length . " " . keyList)
        this._UpdateVisual()
        this._UpdateInfo()
        this._ready := true
    }

    static _MonitorAt(x, y) {
        count := MonitorGetCount()
        loop count {
            MonitorGet(A_Index, &monLeft, &monTop, &monRight, &monBottom)
            if (x >= monLeft and x < monRight and y >= monTop and y < monBottom)
                return {Left: monLeft, Top: monTop, Width: monRight - monLeft, Height: monBottom - monTop}
        }
        MonitorGet(1, &monLeft, &monTop, &monRight, &monBottom)
        return {Left: monLeft, Top: monTop, Width: monRight - monLeft, Height: monBottom - monTop}
    }

    _BindKey(key, fn) {
        this._keys.Push(key)
        this._hotkeyFns[key] := fn
        this._hotkeys.TempBind(key, fn)
    }

    _PauseKeys() {
        if not IsObject(this._hotkeys)
            return
        for key in this._keys
            try this._hotkeys.TempUnbind(key)
    }

    _ResumeKeys() {
        if not IsObject(this._hotkeys)
            return
        for key in this._keys
            try this._hotkeys.TempBind(key, this._hotkeyFns[key])
    }

    _BindOcrResultKeys() {
        if not IsObject(this._hotkeys)
            return
        try this._hotkeys.TempBind("$^+c", this._CopyOcrAll.Bind(this))
        try this._hotkeys.TempBind("$^Enter", this._StartAi.Bind(this, "ocr"))
        try this._hotkeys.TempBind("$Esc", this._Escape.Bind(this))
    }

    _ToggleShortcutHelp(*) {
        if this._closed
            return
        if this._helpShown {
            this._HideShortcutHelp()
            return
        }
        this._EnsureShortcutHelp()
        this._helpGui.Show(Format("NoActivate x{} y{} w{} h{}",
            this._helpX, this._helpY, this._helpW, this._helpH))
        this._helpShown := true
    }

    _HideShortcutHelp() {
        if not this._helpShown
            return
        this._helpShown := false
        if IsObject(this._helpGui)
            try this._helpGui.Hide()
    }

    _EnsureShortcutHelp() {
        if IsObject(this._helpGui)
            return
        scale := A_ScreenDPI / 96
        pad := Round(18 * scale)
        helpW := Min(Round(560 * scale), Max(Round(300 * scale), this._width - Round(24 * scale)))
        g := Gui("-Caption +AlwaysOnTop +ToolWindow -SysMenu -DPIScale +E0x08000020",
            "Capslock2 screenshot shortcuts")
        g.Opt("+Owner" . this._gui.Hwnd)
        g.BackColor := "c" . UiTheme.Bg
        g.SetFont("s10 bold c" . UiTheme.TextPrimary, UiTheme.Font)
        g.Add("Text", Format("x{} y{} w{} h{}", pad, pad, helpW - pad * 2, Round(22 * scale)),
            Strings.T("截图快捷键"))
        g.SetFont("s10 c" . UiTheme.TextPrimary, UiTheme.Font)
        body := Strings.T("F1 显示或关闭本帮助") . "`n"
        body .= Strings.T("方向键 微调选区     Tab 吸附窗口边界     C 复制光标处颜色") . "`n"
        body .= Strings.T("Enter / Ctrl+C 复制     Ctrl+S 保存 PNG     Backspace 清除选区") . "`n"
        body .= Strings.T("O 识别文字     A 问 AI") . "`n"
        body .= Strings.T("标注模式：Esc 或右键返回选区，Backspace 撤销当前标注")
        this._helpBody := body
        bodyCtrl := g.Add("Text",
            Format("x{} y{} w{} +Wrap", pad, pad + Round(30 * scale), helpW - pad * 2), body)
        bodyH := Max(Round(90 * scale),
            UiText.TextHeight(body, UiText.FontOf(bodyCtrl), helpW - pad * 2) + Round(4 * scale))
        bodyCtrl.Move(, , , bodyH)
        helpH := pad + Round(30 * scale) + bodyH + pad
        UiFrameBorder(g, helpW, helpH, 0, UiTheme.Divider)
        mon := UiPlacement.MonitorAt(this._left + this._width // 2, this._top + this._height // 2)
        MonitorGetWorkArea(mon, &wl, &wt, &wr, &wb)
        this._helpW := helpW
        this._helpH := helpH
        this._helpX := wl + (wr - wl - helpW) // 2
        this._helpY := wt + (wb - wt - helpH) // 2
        this._helpGui := g
    }

    _HideForDialog() {
        if IsObject(this._gui)
            try this._gui.Hide()
        if IsObject(this._infoGui)
            try this._infoGui.Hide()
        if IsObject(this._selectionGui)
            try this._selectionGui.Hide()
        this._selectionVisible := false
        if IsObject(this._dimGui)
            try this._dimGui.Hide()
        this._dimShown := false
        if IsObject(this._magGui)
            try this._magGui.Hide()
        this._magShown := false
        if IsObject(this._annGui)
            try this._annGui.Hide()
        this._HideAnnotationPreview()
        for handle in this._handleGuis
            try handle.Hide()
    }

    _RestoreAfterDialog() {
        if IsObject(this._gui) {
            this._gui.Show(Format("NoActivate x{} y{} w{} h{}",
                this._left, this._top, this._width, this._height))
        }
        this._infoShown := false
        this._UpdateVisual()
        if this._annotationMode {
            if IsObject(this._magGui)
                try this._magGui.Hide()
            this._ShowAnnotationBar()
        } else
            this._UpdateInfo()
    }

    _Log(message) {
        if IsObject(this._reporter)
            this._reporter.Log("WARN", "[shot] " . message, "screenshot")
    }

    _Escape(*) {
        if this._helpShown {
            this._HideShortcutHelp()
            return
        }
        if this._annotationDrawing {
            this._annotationCancelled := true
            this._HideAnnotationPreview()
            return
        }
        if this._aiOpen
            return
        if this._ocrResultOpen {
            this._CloseOcrResult()
            return
        }
        if this._ocrBusy {
            this._CancelOcr()
            return
        }
        if this._annotationMode {
            this._ExitAnnotationMode()
            return
        }
        this.Cancel()
    }

    _BeginDrag(*) {
        if (this._closed or this._dragging or this._ocrBusy or this._ocrResultOpen or this._aiOpen)
            return
        if this._annotations.Length > 0 {
            this._Log("selection_locked")
            return
        }
        this._ReadCursor()
        this._Log(Format("drag_start x={} y={} button={}", this._mouseLocalX, this._mouseLocalY,
            GetKeyState("LButton", "P")))
        if (this._hasSelection and IsObject(this._selection)) {
            edges := this._HitEdges(this._mouseLocalX, this._mouseLocalY)
            if (edges != "") {
                this._dragMode := "resize"
                this._resizeEdges := edges
                this._resizeStart := {X: this._selection.X, Y: this._selection.Y,
                    W: this._selection.W, H: this._selection.H}
                this._movePointerX := this._mouseLocalX
                this._movePointerY := this._mouseLocalY
                this._dragging := true
                this._Log("resize_start edges=" . edges)
                while (not this._closed and GetKeyState("LButton", "P")) {
                    Sleep(10)
                    if this._closed
                        break
                    this._ReadCursor()
                    this._selection := ScreenshotOverlay.ResizeByEdges(this._resizeStart,
                        this._resizeEdges, this._mouseLocalX - this._movePointerX,
                        this._mouseLocalY - this._movePointerY, this._width, this._height)
                    this._UpdateVisual()
                    this._UpdateInfo()
                }
                this._dragging := false
                if not this._closed {
                    this._UpdateVisual()
                    this._UpdateInfo()
                }
                this._Log("resize_end")
                return
            }
        }
        if (this._hasSelection and IsObject(this._selection)
            and this._mouseLocalX >= this._selection.X
            and this._mouseLocalX <= this._selection.X + this._selection.W
            and this._mouseLocalY >= this._selection.Y
            and this._mouseLocalY <= this._selection.Y + this._selection.H) {
            this._dragMode := "move"
            this._moveStartX := this._selection.X
            this._moveStartY := this._selection.Y
            this._movePointerX := this._mouseLocalX
            this._movePointerY := this._mouseLocalY
            this._dragging := true
            this._Log("move_start")
            while (not this._closed and GetKeyState("LButton", "P")) {
                Sleep(10)
                if this._closed
                    break
                this._ReadCursor()
                this._selection := ScreenshotOverlay.MoveRect(
                    {X: this._moveStartX, Y: this._moveStartY,
                        W: this._selection.W, H: this._selection.H},
                    this._mouseLocalX - this._movePointerX,
                    this._mouseLocalY - this._movePointerY, this._width, this._height)
                this._UpdateVisual()
                this._UpdateInfo()
            }
            this._dragging := false
            if not this._closed {
                this._UpdateVisual()
                this._UpdateInfo()
            }
            this._Log("move_end")
            return
        }
        this._dragMode := "select"
        this._dragging := true
        this._hasSelection := false
        this._anchorX := this._mouseLocalX
        this._anchorY := this._mouseLocalY
        this._selection := {X: this._anchorX, Y: this._anchorY, W: 0, H: 0}
        this._UpdateVisual()
        this._UpdateInfo()
        tickLogged := false
        while (not this._closed and GetKeyState("LButton", "P")) {
            Sleep(10)
            if this._closed
                break
            this._ReadCursor()
            this._selection := ScreenshotOverlay.NormalizeRect(this._anchorX, this._anchorY,
                this._mouseLocalX, this._mouseLocalY, this._width, this._height)
            this._UpdateVisual()
            this._UpdateInfo()
            if not tickLogged {
                tickLogged := true
                this._Log(Format("drag_tick x={} y={} selection={}x{}", this._mouseLocalX,
                    this._mouseLocalY, this._selection.W, this._selection.H))
            }
        }
        this._Log("drag_end closed=" . this._closed . " selection="
            . (IsObject(this._selection) ? this._selection.W . "x" . this._selection.H : "none"))
        if this._closed
            return
        this._dragging := false
        if (this._selection.W < ScreenshotOverlay.MinSelection
            or this._selection.H < ScreenshotOverlay.MinSelection) {
            this._selection := ""
            this._hasSelection := false
        } else {
            this._hasSelection := true
        }
        this._UpdateVisual()
        this._UpdateInfo()
    }

    _ReadCursor() {
        point := Buffer(8, 0)
        DllCall("user32\GetCursorPos", "Ptr", point.Ptr)
        this._mouseLocalX := Max(0, Min(this._width, NumGet(point, 0, "Int") - this._left))
        this._mouseLocalY := Max(0, Min(this._height, NumGet(point, 4, "Int") - this._top))
    }

    _HitEdges(x, y) {
        if not this._hasSelection or not IsObject(this._selection)
            return ""
        sel := this._selection
        tolerance := Max(6, Round(6 * A_ScreenDPI / 96))
        nearL := Abs(x - sel.X) <= tolerance and y >= sel.Y - tolerance and y <= sel.Y + sel.H + tolerance
        nearR := Abs(x - (sel.X + sel.W)) <= tolerance and y >= sel.Y - tolerance and y <= sel.Y + sel.H + tolerance
        nearT := Abs(y - sel.Y) <= tolerance and x >= sel.X - tolerance and x <= sel.X + sel.W + tolerance
        nearB := Abs(y - (sel.Y + sel.H)) <= tolerance and x >= sel.X - tolerance and x <= sel.X + sel.W + tolerance
        if (nearL and nearT)
            return "LT"
        if (nearR and nearT)
            return "RT"
        if (nearL and nearB)
            return "LB"
        if (nearR and nearB)
            return "RB"
        if nearL
            return "L"
        if nearR
            return "R"
        if nearT
            return "T"
        if nearB
            return "B"
        return ""
    }

    _UpdateCursor(mouseX, mouseY) {
        if this._annotationMode {
            cursorHandle := DllCall("user32\LoadCursorW", "Ptr", 0, "Ptr", 32515, "Ptr")
            if cursorHandle
                DllCall("user32\SetCursor", "Ptr", cursorHandle, "Ptr")
            return
        }
        if this._annotations.Length > 0 {
            cursorHandle := DllCall("user32\LoadCursorW", "Ptr", 0, "Ptr", 32515, "Ptr")
            if cursorHandle
                DllCall("user32\SetCursor", "Ptr", cursorHandle, "Ptr")
            return
        }
        edges := this._HitEdges(mouseX, mouseY)
        cursorId := 32515
        if (edges = "L" or edges = "R")
            cursorId := 32644
        else if (edges = "T" or edges = "B")
            cursorId := 32645
        else if (edges = "LT" or edges = "RB")
            cursorId := 32642
        else if (edges = "RT" or edges = "LB")
            cursorId := 32643
        else if (this._hasSelection and IsObject(this._selection)
            and mouseX >= this._selection.X and mouseX <= this._selection.X + this._selection.W
            and mouseY >= this._selection.Y and mouseY <= this._selection.Y + this._selection.H)
            cursorId := 32646
        cursorHandle := DllCall("user32\LoadCursorW", "Ptr", 0, "Ptr", cursorId, "Ptr")
        if cursorHandle
            DllCall("user32\SetCursor", "Ptr", cursorHandle, "Ptr")
    }

    _Nudge(dx, dy, *) {
        if this._ocrBusy or this._ocrResultOpen or this._aiOpen or not this._hasSelection
            return
        if this._annotations.Length > 0
            return
        if GetKeyState("Ctrl", "P")
            this._selection := ScreenshotOverlay.ResizeRect(this._selection, dx, dy, this._width, this._height)
        else
            this._selection := ScreenshotOverlay.MoveRect(this._selection, dx, dy, this._width, this._height)
        this._UpdateVisual()
        this._UpdateInfo()
    }

    _UpdateVisual() {
        if not IsObject(this._selectionGui)
            return
        sel := this._selection
        hasRect := IsObject(sel) and sel.W > 0 and sel.H > 0
        if not hasRect {
            try WinHide("ahk_id " . this._selectionGui.Hwnd)
            this._selectionVisible := false
            this._UpdateHandles("")
            this._UpdateDim("")
            this._visualLogged := false
            return
        }
        try {
            frame := 2
            outerW := sel.W + frame * 2
            outerH := sel.H + frame * 2
            outer := DllCall("gdi32\CreateRectRgn", "Int", 0, "Int", 0,
                "Int", outerW, "Int", outerH, "Ptr")
            inner := DllCall("gdi32\CreateRectRgn", "Int", frame, "Int", frame,
                "Int", outerW - frame, "Int", outerH - frame, "Ptr")
            DllCall("gdi32\CombineRgn", "Ptr", outer, "Ptr", outer, "Ptr", inner, "Int", 3)
            DllCall("gdi32\DeleteObject", "Ptr", inner)
            if not this._selectionVisible {
                this._selectionVisible := true
                DllCall("user32\SetWindowRgn", "Ptr", this._selectionGui.Hwnd, "Ptr", outer, "Int", 1)
                this._selectionGui.Show(Format("NoActivate x{} y{} w{} h{}",
                    this._left + sel.X - frame, this._top + sel.Y - frame, outerW, outerH))
                if (this._infoShown and IsObject(this._infoGui))
                    DllCall("user32\SetWindowPos", "Ptr", this._infoGui.Hwnd, "Ptr", -1,
                        "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013)
            } else {
                WinMove(this._left + sel.X - frame, this._top + sel.Y - frame,
                    outerW, outerH, "ahk_id " . this._selectionGui.Hwnd)
                DllCall("user32\SetWindowRgn", "Ptr", this._selectionGui.Hwnd, "Ptr", outer, "Int", 1)
            }
            if this._hasSelection and not this._annotationMode and this._ocrResultOpen = false
                and not this._aiOpen and this._annotations.Length = 0
                this._UpdateHandles(sel)
            this._UpdateDim(sel)
            if not this._visualLogged {
                this._visualLogged := true
                this._Log(Format("selection_shown x={} y={} w={} h={}", this._left + sel.X,
                    this._top + sel.Y, sel.W, sel.H))
            }
            this._visualError := ""
        } catch as err {
            if (err.Message != this._visualError) {
                this._visualError := err.Message
                this._Log("selection_show_failed " . err.Message)
            }
        }
    }

    _UpdateDim(sel) {
        if not IsObject(this._dimGui)
            return
        if not this._hasSelection or not IsObject(sel) or sel.W <= 0 or sel.H <= 0 {
            if this._dimShown {
                try this._dimGui.Hide()
                this._dimShown := false
            }
            return
        }
        full := DllCall("gdi32\CreateRectRgn", "Int", 0, "Int", 0,
            "Int", this._width, "Int", this._height, "Ptr")
        hole := DllCall("gdi32\CreateRectRgn", "Int", sel.X, "Int", sel.Y,
            "Int", sel.X + sel.W, "Int", sel.Y + sel.H, "Ptr")
        DllCall("gdi32\CombineRgn", "Ptr", full, "Ptr", full, "Ptr", hole, "Int", 4)
        DllCall("gdi32\DeleteObject", "Ptr", hole)
        DllCall("user32\SetWindowRgn", "Ptr", this._dimGui.Hwnd, "Ptr", full, "Int", 1)
        if not this._dimShown {
            this._dimGui.Show(Format("NoActivate x{} y{} w{} h{}",
                this._left, this._top, this._width, this._height))
            this._dimShown := true
            DllCall("user32\SetWindowPos", "Ptr", this._dimGui.Hwnd, "Ptr", this._selectionGui.Hwnd,
                "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x0013)
        }
    }

    _UpdateHandles(sel) {
        if not IsObject(this._handleGuis) or this._handleGuis.Length < 8
            return
        if not IsObject(sel) or sel.W <= 0 or sel.H <= 0 {
            for handle in this._handleGuis
                try WinHide("ahk_id " . handle.Hwnd)
            return
        }
        size := Max(8, Round(8 * A_ScreenDPI / 96))
        half := size // 2
        centers := [
            [sel.X, sel.Y], [sel.X + sel.W // 2, sel.Y], [sel.X + sel.W, sel.Y],
            [sel.X, sel.Y + sel.H // 2], [sel.X + sel.W, sel.Y + sel.H // 2],
            [sel.X, sel.Y + sel.H], [sel.X + sel.W // 2, sel.Y + sel.H],
            [sel.X + sel.W, sel.Y + sel.H]
        ]
        for index, point in centers {
            handle := this._handleGuis[index]
            try handle.Show(Format("NoActivate x{} y{} w{} h{}",
                this._left + point[1] - half, this._top + point[2] - half, size, size))
        }
    }

    _UpdateInfo() {
        if this._annotationMode
            return
        if this._ocrResultOpen
            return
        if this._aiOpen
            return
        if not IsObject(this._infoGui) or not IsObject(this._infoLabel) or not IsObject(this._shot)
            return
        sizeText := ""
        metaText := ""
        hint := ""
        if this._dragging or this._hasSelection {
            sel := this._selection
            if IsObject(sel) and sel.W > 0 and sel.H > 0 {
                pixelX := Max(0, Min(this._width - 1, this._mouseLocalX))
                pixelY := Max(0, Min(this._height - 1, this._mouseLocalY))
                sizeText := Format("{} × {}", sel.W, sel.H)
                metaText := Format("X {}   Y {}   ·   #{}", pixelX, pixelY,
                    this._shot.HexAt(pixelX, pixelY))
            }
        }
        if (metaText = "") {
            localX := Max(0, Min(this._width - 1, this._mouseLocalX))
            localY := Max(0, Min(this._height - 1, this._mouseLocalY))
            metaText := Format("X {}   Y {}   ·   #{}", localX, localY,
                this._shot.HexAt(localX, localY))
        }
        if (sizeText = "")
            sizeText := Strings.T("拖动框选")
        if this._ocrBusy
            hint := Strings.T("正在识别文字… · Esc 取消识别")
        else if this._dragging
            hint := Strings.T("松开完成 · Esc 取消")
        else if (this._hasSelection and IsObject(this._selection)) {
            if this._annotations.Length > 0
                hint := Strings.T("选区已锁定 · 可继续标注")
            else
                hint := Strings.T("方向键微调 · F1 快捷键")
        } else
            hint := Strings.T("Esc 取消 · F1 快捷键")
        if IsObject(this._infoSize) and (sizeText != this._infoSizeCaption) {
            this._infoSize.Value := sizeText
            this._infoSizeCaption := sizeText
        }
        if IsObject(this._infoHint) and (hint != this._infoHintCaption) {
            this._infoHint.Value := hint
            this._infoHintCaption := hint
        }
        if (metaText != this._infoCaption) {
            this._infoLabel.Value := metaText
            this._infoCaption := metaText
        }
        if IsObject(this._copyButton)
            this._copyButton.Enabled := this._hasSelection and not this._ocrBusy
        if IsObject(this._saveButton)
            this._saveButton.Enabled := this._hasSelection and not this._ocrBusy
        if IsObject(this._pinButton)
            this._pinButton.Enabled := this._hasSelection and not this._ocrBusy
        if IsObject(this._ocrButton)
            this._ocrButton.Enabled := this._hasSelection and IsObject(this._ocr) and not this._ocrBusy
        if IsObject(this._aiButton)
            this._aiButton.Enabled := this._hasSelection and IsObject(this._aiStart)
                and not this._ocrBusy
        if IsObject(this._annotateButton) {
            this._annotateButton.Enabled := this._hasSelection and not this._ocrBusy
        }
        infoW := Min(this._Px(497), Max(this._Px(150), this._width - this._Px(12)))
        infoH := this._Px(63)
        if (this._hasSelection and IsObject(this._selection)) {
            sel := this._selection
            x := this._left + sel.X + sel.W - infoW
            x := Max(this._left + this._Px(4),
                Min(this._left + this._width - infoW - this._Px(4), x))
            y := this._top + sel.Y + sel.H + this._Px(6)
            if (y + infoH > this._top + this._height - this._Px(4))
                y := this._top + sel.Y - infoH - this._Px(6)
            y := Max(this._top + this._Px(4),
                Min(this._top + this._height - infoH - this._Px(4), y))
        } else {
            x := this._left + (this._width - infoW) // 2
            y := this._top + this._height - infoH - this._Px(12)
        }
        if not this._infoShown {
            this._infoGui.Show(Format("NoActivate x{} y{} w{} h{}", x, y, infoW, infoH))
            this._infoShown := true
            this._infoX := x
            this._infoY := y
            this._infoW := infoW
            this._infoH := infoH
        } else if (x != this._infoX or y != this._infoY or infoW != this._infoW or infoH != this._infoH) {
            try WinMove(x, y, infoW, infoH, "ahk_id " . this._infoGui.Hwnd)
            this._infoX := x
            this._infoY := y
            this._infoW := infoW
            this._infoH := infoH
        }
        this._UpdateMagnifier()
    }

    _UpdateMagnifier() {
        if not IsObject(this._magGui) or not IsObject(this._magPicture) or not IsObject(this._shot)
            return
        if not this._dragging {
            if this._magShown {
                try this._magGui.Hide()
                this._magShown := false
            }
            return
        }
        if (A_TickCount - this._lastMagTick < 30)
            return
        this._lastMagTick := A_TickCount
        side := Max(120, Round(120 * A_ScreenDPI / 96))
        if (side >= this._width or side >= this._height)
            return
        innerSide := side - 4
        if (this._magSide != side) {
            this._magPicture.Move(2, 2, innerSide, innerSide)
            this._magSide := side
        }
        srcSide := Max(15, Round(innerSide / 6))
        cx := Max(0, Min(this._width - 1, this._mouseLocalX))
        cy := Max(0, Min(this._height - 1, this._mouseLocalY))
        sx := Max(0, Min(this._width - srcSide, cx - srcSide // 2))
        sy := Max(0, Min(this._height - srcSide, cy - srcSide // 2))
        zoomed := ScreenImage(innerSide, innerSide)
        DllCall("gdi32\SetStretchBltMode", "Ptr", zoomed.HDC, "Int", 3)
        DllCall("gdi32\StretchBlt", "Ptr", zoomed.HDC, "Int", 0, "Int", 0, "Int", innerSide,
            "Int", innerSide, "Ptr", this._shot.HDC, "Int", sx, "Int", sy, "Int", srcSide,
            "Int", srcSide, "UInt", 0x00CC0020, "Int")
        sel := this._selection
        if IsObject(sel) and sel.W > 0 and sel.H > 0 {
            frame := 2
            hxStart := Max(sx, sel.X - frame)
            hxEnd := Min(sx + srcSide - 1, sel.X + sel.W + frame - 1)
            if (hxStart <= hxEnd) {
                hdxStart := Ceil((hxStart - sx) * innerSide / srcSide - 0.5)
                hdxEnd := Ceil((hxEnd + 1 - sx) * innerSide / srcSide - 0.5) - 1
                for band in [[sel.Y - frame, sel.Y - 1],
                    [sel.Y + sel.H, sel.Y + sel.H + frame - 1]] {
                    byStart := Max(sy, band[1])
                    byEnd := Min(sy + srcSide - 1, band[2])
                    if (byStart <= byEnd) {
                        dyStart := Ceil((byStart - sy) * innerSide / srcSide - 0.5)
                        dyEnd := Ceil((byEnd + 1 - sy) * innerSide / srcSide - 0.5) - 1
                        loop dyEnd - dyStart + 1 {
                            dy := dyStart + A_Index - 1
                            zoomed.DrawLine(hdxStart, dy, hdxEnd, dy, 0x4DA3FF, 1)
                        }
                    }
                }
            }
            vyStart := Max(sy, sel.Y - frame)
            vyEnd := Min(sy + srcSide - 1, sel.Y + sel.H + frame - 1)
            if (vyStart <= vyEnd) {
                vdyStart := Ceil((vyStart - sy) * innerSide / srcSide - 0.5)
                vdyEnd := Ceil((vyEnd + 1 - sy) * innerSide / srcSide - 0.5) - 1
                for band in [[sel.X - frame, sel.X - 1],
                    [sel.X + sel.W, sel.X + sel.W + frame - 1]] {
                    bxStart := Max(sx, band[1])
                    bxEnd := Min(sx + srcSide - 1, band[2])
                    if (bxStart <= bxEnd) {
                        dxStart := Ceil((bxStart - sx) * innerSide / srcSide - 0.5)
                        dxEnd := Ceil((bxEnd + 1 - sx) * innerSide / srcSide - 0.5) - 1
                        loop dxEnd - dxStart + 1 {
                            dx := dxStart + A_Index - 1
                            zoomed.DrawLine(dx, vdyStart, dx, vdyEnd, 0x4DA3FF, 1)
                        }
                    }
                }
            }
        }
        zoomed.MakeOpaque()
        mx := this._left + cx
        my := this._top + cy
        x := mx + 24
        y := my + 24
        if (x + side > this._left + this._width - 8)
            x := mx - side - 24
        if (y + side > this._top + this._height - 8)
            y := my - side - 24
        x := Max(this._left + 8, Min(this._left + this._width - side - 8, x))
        y := Max(this._top + 8, Min(this._top + this._height - side - 8, y))
        if this._magShown
            try WinMove(x, y, side, side, "ahk_id " . this._magGui.Hwnd)
            catch {
                this._magGui.Show(Format("NoActivate x{} y{} w{} h{}", x, y, side, side))
            }
        else
            this._magGui.Show(Format("NoActivate x{} y{} w{} h{}", x, y, side, side))
        this._magShown := true
        DllCall("user32\SendMessageW", "Ptr", this._magGui.Hwnd, "UInt", 0x000B, "Ptr", 0, "Ptr", 0)
        this._magPicture.Value := "HBITMAP:*" . zoomed.HBitmap
        oldMagImage := this._magImage
        this._magImage := zoomed
        DllCall("user32\SendMessageW", "Ptr", this._magGui.Hwnd, "UInt", 0x000B, "Ptr", 1, "Ptr", 0)
        DllCall("user32\RedrawWindow", "Ptr", this._magGui.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x185)
        if IsObject(oldMagImage)
            oldMagImage.Destroy()
    }

    _ClearSelection(*) {
        if this._ocrBusy or this._ocrResultOpen or this._aiOpen
            return
        if this._annotationMode {
            this._UndoAnnotation()
            return
        }
        if this._annotations.Length > 0
            return
        if not this._hasSelection
            return
        this._selection := ""
        this._hasSelection := false
        this._UpdateVisual()
        this._UpdateInfo()
    }

    _CycleWindowSnap(*) {
        if this._ocrBusy or this._ocrResultOpen or this._aiOpen or this._annotationMode
            or this._dragging
            or this._annotations.Length > 0
            or not IsObject(this._shot)
            return
        this._ReadCursor()
        cursorX := this._mouseLocalX
        cursorY := this._mouseLocalY
        if (cursorX != this._snapX or cursorY != this._snapY) {
            this._snapX := cursorX
            this._snapY := cursorY
            this._snapIndex := -1
            this._snapCandidates := this._WindowsAtCursor(cursorX, cursorY)
        }
        if this._snapCandidates.Length = 0
            return
        this._snapIndex := Mod(this._snapIndex + 1, this._snapCandidates.Length)
        windowRect := this._snapCandidates[this._snapIndex + 1]
        snapped := ScreenshotOverlay.NormalizeRect(windowRect.X - this._left,
            windowRect.Y - this._top, windowRect.X + windowRect.W - this._left,
            windowRect.Y + windowRect.H - this._top, this._width, this._height)
        if (snapped.W < ScreenshotOverlay.MinSelection or snapped.H < ScreenshotOverlay.MinSelection)
            return
        this._selection := snapped
        this._hasSelection := true
        this._UpdateVisual()
        this._UpdateInfo()
        this._Log(Format("window_snap hwnd={} x={} y={} w={} h={}", windowRect.Hwnd,
            snapped.X, snapped.Y, snapped.W, snapped.H))
    }

    _WindowsAtCursor(localX, localY) {
        out := []
        screenX := this._left + localX
        screenY := this._top + localY
        ownPid := ProcessExist()
        for hwnd in WinGetList() {
            try {
                if not DllCall("user32\IsWindowVisible", "Ptr", hwnd, "Int")
                    continue
                if WinGetMinMax("ahk_id " . hwnd) = -1
                    continue
                if WinGetPID("ahk_id " . hwnd) = ownPid
                    continue
                cls := WinGetClass("ahk_id " . hwnd)
                if (cls = "Progman" or cls = "WorkerW" or cls = "Shell_TrayWnd")
                    continue
                WinGetPos(&wx, &wy, &ww, &wh, "ahk_id " . hwnd)
                if (ww < 20 or wh < 20)
                    continue
                if (screenX >= wx and screenX < wx + ww and screenY >= wy and screenY < wy + wh)
                    out.Push({Hwnd: hwnd, X: wx, Y: wy, W: ww, H: wh})
            } catch {
                continue
            }
        }
        return out
    }

    _EnterAnnotationMode() {
        if this._ocrBusy or this._ocrResultOpen or this._aiOpen or not this._hasSelection
            or not IsObject(this._selection) or not IsObject(this._shot)
            return
        this._HideShortcutHelp()
        this._annotationMode := true
        if IsObject(this._infoGui)
            try this._infoGui.Hide()
        this._infoShown := false
        if IsObject(this._magGui)
            try this._magGui.Hide()
        this._magShown := false
        this._UpdateHandles("")
        this._SetAnnotationTool("rect")
        this._UpdateAnnotationActions()
        this._ShowAnnotationBar()
        this._Log("annotation_mode_enter")
    }

    _ExitAnnotationMode() {
        if not this._annotationMode
            return
        this._annotationMode := false
        this._annotationTool := ""
        if IsObject(this._annGui)
            try this._annGui.Hide()
        this._HideAnnotationPreview()
        this._infoShown := false
        this._UpdateVisual()
        this._UpdateInfo()
        this._Log("annotation_mode_exit")
    }

    _SetAnnotationTool(toolName) {
        if not this._annotationMode or not this._annLabels.Has(toolName)
            return
        this._annotationTool := toolName
        DllCall("user32\SendMessageW", "Ptr", this._annGui.Hwnd, "UInt", 0x000B, "Ptr", 0, "Ptr", 0)
        for name, toolButton in this._annButtons
            DllCall("user32\SendMessageW", "Ptr", toolButton.Hwnd, "UInt", 0x000B, "Ptr", 0, "Ptr", 0)
        for name, toolButton in this._annButtons {
            selected := (name = toolName)
            UiSkin.SetRole(toolButton, selected ? "primary" : "secondary")
            toolButton.SetFont(selected ? "s9 bold" : "s9 norm", "Segoe UI")
        }
        for name, toolButton in this._annButtons {
            DllCall("user32\SendMessageW", "Ptr", toolButton.Hwnd, "UInt", 0x000B, "Ptr", 1, "Ptr", 0)
            DllCall("user32\RedrawWindow", "Ptr", toolButton.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0185)
        }
        DllCall("user32\SendMessageW", "Ptr", this._annGui.Hwnd, "UInt", 0x000B, "Ptr", 1, "Ptr", 0)
        DllCall("user32\RedrawWindow", "Ptr", this._annGui.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0185)
        this._Log("annotation_tool " . toolName)
    }

    _UpdateAnnotationActions() {
        if IsObject(this._annUndoButton)
            this._annUndoButton.Enabled := this._annotations.Length > 0
    }

    _ShowAnnotationBar() {
        if not IsObject(this._annGui) or not this._hasSelection or not IsObject(this._selection)
            return
        annW := this._Px(316)
        annH := this._Px(26)
        sel := this._selection
        x := this._left + sel.X + sel.W - annW
        x := Max(this._left + this._Px(4),
            Min(this._left + this._width - annW - this._Px(4), x))
        y := this._top + sel.Y + sel.H + this._Px(6)
        if (y + annH > this._top + this._height - this._Px(4))
            y := this._top + sel.Y - annH - this._Px(6)
        y := Max(this._top + this._Px(4),
            Min(this._top + this._height - annH - this._Px(4), y))
        this._annGui.Show(Format("NoActivate x{} y{} w{} h{}", x, y, annW, annH))
    }

    _StartAnnotation() {
        if this._ocrBusy or this._ocrResultOpen or this._aiOpen or not this._annotationMode
            or not this._hasSelection or not IsObject(this._selection)
            return
        this._ReadCursor()
        sel := this._selection
        startX := this._mouseLocalX
        startY := this._mouseLocalY
        if (startX < sel.X or startX > sel.X + sel.W or startY < sel.Y or startY > sel.Y + sel.H) {
            this._Log("annotation_outside")
            return
        }
        toolName := this._annotationTool
        if (toolName = "text") {
            this._Log("annotation_text_prompt")
            this._PauseKeys()
            this._HideForDialog()
            outcome := UiDialog.Input(Strings.T("输入要标注的文字："), Strings.T("Capslock2 截图"), "", 0)
            if this._closed
                return
            this._ResumeKeys()
            this._RestoreAfterDialog()
            if outcome.Ok and Trim(outcome.Value) != "" {
                this._CommitAnnotation({Type: "text", X: startX, Y: startY, Text: outcome.Value})
                this._Log("annotation_add text")
            }
            return
        }
        this._Log("annotation_start " . toolName)
        this._annotationDrawing := true
        this._annotationCancelled := false
        while (not this._closed and not this._annotationCancelled and GetKeyState("LButton", "P")) {
            Sleep(10)
            if this._closed
                break
            this._ReadCursor()
            previewX := Max(sel.X, Min(sel.X + sel.W, this._mouseLocalX))
            previewY := Max(sel.Y, Min(sel.Y + sel.H, this._mouseLocalY))
            if (toolName = "arrow") {
                this._ShowArrowAnnotationPreview(startX, startY, previewX, previewY)
            } else {
                pRect := ScreenshotOverlay.NormalizeRect(startX, startY, previewX, previewY,
                    this._width, this._height)
                this._ShowAnnotationPreview(pRect.X, pRect.Y, pRect.W, pRect.H)
            }
        }
        this._annotationDrawing := false
        if this._closed {
            this._HideAnnotationPreview()
            return
        }
        if this._annotationCancelled {
            this._annotationCancelled := false
            this._HideAnnotationPreview()
            this._Log("annotation_cancel")
            return
        }
        this._ReadCursor()
        endX := Max(sel.X, Min(sel.X + sel.W, this._mouseLocalX))
        endY := Max(sel.Y, Min(sel.Y + sel.H, this._mouseLocalY))
        newAnn := ""
        if (toolName = "arrow") {
            if (Abs(endX - startX) + Abs(endY - startY) < 5) {
                this._HideAnnotationPreview()
                return
            }
            newAnn := {Type: "arrow", X1: startX, Y1: startY, X2: endX, Y2: endY}
        } else {
            bounds := ScreenshotOverlay.NormalizeRect(startX, startY, endX, endY, this._width, this._height)
            minSize := (toolName = "blur") ? 8 : 4
            if (bounds.W < minSize or bounds.H < minSize) {
                this._HideAnnotationPreview()
                return
            }
            newAnn := {Type: toolName, X: bounds.X, Y: bounds.Y,
                W: bounds.W, H: bounds.H}
        }
        this._CommitAnnotation(newAnn)
        this._HideAnnotationPreview()
        this._Log("annotation_add " . toolName)
    }

    _ShowAnnotationPreview(x, y, width, height) {
        if not IsObject(this._annPreviewGui)
            return
        if (width <= 0 or height <= 0) {
            this._HideAnnotationPreview()
            return
        }
        try {
            if (this._annPreviewShape = "arrow") {
                DllCall("user32\SetWindowRgn", "Ptr", this._annPreviewGui.Hwnd, "Ptr", 0, "Int", 1)
                this._annPreviewShape := ""
            }
            if this._annPreviewShown
                WinMove(this._left + x, this._top + y, width, height, "ahk_id " . this._annPreviewGui.Hwnd)
            else {
                this._annPreviewGui.Show(Format("NoActivate x{} y{} w{} h{}",
                    this._left + x, this._top + y, width, height))
                this._annPreviewShown := true
            }
        }
    }

    _ShowArrowAnnotationPreview(x1, y1, x2, y2) {
        if not IsObject(this._annPreviewGui)
            return
        dx := x2 - x1
        dy := y2 - y1
        length := Sqrt(dx * dx + dy * dy)
        if (length < 2) {
            this._HideAnnotationPreview()
            return
        }
        ux := dx / length
        uy := dy / length
        px := -uy
        py := ux
        dpiScale := Max(1, A_ScreenDPI / 96)
        halfWidth := Max(2, Round(1.5 * dpiScale))
        headHalf := Max(6, Round(4.5 * dpiScale))
        headLen := Min(Max(12, Round(10 * dpiScale)), Max(4, length * 0.45))
        baseX := x2 - ux * headLen
        baseY := y2 - uy * headLen
        pts := [
            [x1 + px * halfWidth, y1 + py * halfWidth],
            [baseX + px * halfWidth, baseY + py * halfWidth],
            [baseX + px * headHalf, baseY + py * headHalf],
            [x2, y2],
            [baseX - px * headHalf, baseY - py * headHalf],
            [baseX - px * halfWidth, baseY - py * halfWidth],
            [x1 - px * halfWidth, y1 - py * halfWidth]
        ]
        minX := pts[1][1]
        maxX := pts[1][1]
        minY := pts[1][2]
        maxY := pts[1][2]
        for point in pts {
            minX := Min(minX, point[1])
            maxX := Max(maxX, point[1])
            minY := Min(minY, point[2])
            maxY := Max(maxY, point[2])
        }
        originX := Floor(minX)
        originY := Floor(minY)
        width := Max(1, Ceil(maxX) - originX + 1)
        height := Max(1, Ceil(maxY) - originY + 1)
        pointsBuf := Buffer(pts.Length * 8, 0)
        for i, point in pts {
            NumPut("Int", Round(point[1]) - originX, pointsBuf, (i - 1) * 8)
            NumPut("Int", Round(point[2]) - originY, pointsBuf, (i - 1) * 8 + 4)
        }
        region := DllCall("gdi32\CreatePolygonRgn", "Ptr", pointsBuf.Ptr,
            "Int", pts.Length, "Int", 2, "Ptr")
        if not region
            return
        try {
            if this._annPreviewShown
                WinMove(this._left + originX, this._top + originY, width, height,
                    "ahk_id " . this._annPreviewGui.Hwnd)
            else {
                this._annPreviewGui.Show(Format("NoActivate x{} y{} w{} h{}",
                    this._left + originX, this._top + originY, width, height))
                this._annPreviewShown := true
            }
            if not DllCall("user32\SetWindowRgn", "Ptr", this._annPreviewGui.Hwnd,
                "Ptr", region, "Int", 1, "Int") {
                DllCall("gdi32\DeleteObject", "Ptr", region)
                return
            }
            this._annPreviewShape := "arrow"
        }
    }

    _HideAnnotationPreview() {
        if not IsObject(this._annPreviewGui) or not this._annPreviewShown
            return
        if (this._annPreviewShape = "arrow") {
            DllCall("user32\SetWindowRgn", "Ptr", this._annPreviewGui.Hwnd, "Ptr", 0, "Int", 1)
            this._annPreviewShape := ""
        }
        try this._annPreviewGui.Hide()
        this._annPreviewShown := false
    }

    _UndoAnnotation() {
        if not this._annotationMode or this._annotations.Length = 0
            return
        this._annotations.Pop()
        this._RenderAnnotations()
        this._Log("annotation_undo")
    }

    _CommitAnnotation(ann) {
        this._annotations.Push(ann)
        if not IsObject(this._editImage)
            this._editImage := this._shot.Clone()
        this._DrawAnnotation(ann)
        if IsObject(this._selection)
            this._editImage.MakeOpaque(this._selection.X, this._selection.Y,
                this._selection.W, this._selection.H)
        this._PresentImage(this._editImage)
        this._UpdateAnnotationActions()
    }

    _DrawAnnotation(ann) {
        switch ann.Type {
            case "rect":
                this._editImage.DrawRect(ann.X, ann.Y, ann.W, ann.H, 0xFF5A36, 3)
            case "arrow":
                this._editImage.DrawArrow(ann.X1, ann.Y1, ann.X2, ann.Y2, 0xFF5A36, 3)
            case "text":
                this._editImage.DrawText(ann.Text, ann.X, ann.Y, 26, 0xFFFFFF)
            case "blur":
                this._editImage.Blur(ann.X, ann.Y, ann.W, ann.H, 10)
        }
    }

    _RenderAnnotations() {
        if not IsObject(this._shot)
            return
        if not IsObject(this._editImage)
            this._editImage := this._shot.Clone()
        else
            DllCall("gdi32\BitBlt", "Ptr", this._editImage.HDC, "Int", 0, "Int", 0,
                "Int", this._width, "Int", this._height, "Ptr", this._shot.HDC,
                "Int", 0, "Int", 0, "UInt", 0x00CC0020, "Int")
        for ann in this._annotations
            this._DrawAnnotation(ann)
        if this._annotations.Length > 0 and IsObject(this._selection)
            this._editImage.MakeOpaque(this._selection.X, this._selection.Y,
                this._selection.W, this._selection.H)
        this._PresentImage(this._editImage)
        this._UpdateAnnotationActions()
    }

    _PresentImage(image) {
        if not IsObject(this._gui) or not IsObject(image)
            return
        screenDC := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
        ptDst := Buffer(8, 0)
        NumPut("Int", this._left, ptDst, 0)
        NumPut("Int", this._top, ptDst, 4)
        size := Buffer(8, 0)
        NumPut("Int", this._width, size, 0)
        NumPut("Int", this._height, size, 4)
        ptSrc := Buffer(8, 0)
        blend := Buffer(4, 0)
        NumPut("UChar", 0, blend, 0)
        NumPut("UChar", 0, blend, 1)
        NumPut("UChar", 255, blend, 2)
        NumPut("UChar", 1, blend, 3)
        DllCall("user32\UpdateLayeredWindow", "Ptr", this._gui.Hwnd, "Ptr", screenDC,
            "Ptr", ptDst.Ptr, "Ptr", size.Ptr, "Ptr", image.HDC, "Ptr", ptSrc.Ptr,
            "UInt", 0, "Ptr", blend.Ptr, "UInt", 2, "Int")
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDC, "Int")
    }

    CopyColor(*) {
        if this._ocrBusy or this._ocrResultOpen or this._aiOpen
            return
        if not IsObject(this._shot)
            return
        point := Buffer(8, 0)
        DllCall("user32\GetCursorPos", "Ptr", point.Ptr)
        pixelX := Max(0, Min(this._width - 1, NumGet(point, 0, "Int") - this._left))
        pixelY := Max(0, Min(this._height - 1, NumGet(point, 4, "Int") - this._top))
        hex := "#" . this._shot.HexAt(pixelX, pixelY)
        A_Clipboard := hex
        this._reporter.Info(Strings.T("颜色已复制：") . hex)
    }

    CopySelection(*) {
        if this._ocrBusy or this._ocrResultOpen or this._aiOpen
            return
        this._HideShortcutHelp()
        if not this._hasSelection or not IsObject(this._selection) or not IsObject(this._shot) {
            this._Log("copy_skipped hasSelection=" . this._hasSelection)
            return
        }
        this._Log("copy_begin")
        sel := this._selection
        sourceShot := IsObject(this._editImage) ? this._editImage : this._shot
        cropped := ""
        try cropped := sourceShot.Crop(sel.X, sel.Y, sel.W, sel.H)
        catch as err {
            this._reporter.Warn(Strings.T("截图失败：") . err.Message, "screenshot")
            return
        }
        copied := cropped.CopyToClipboard()
        cropped.Destroy()
        if not copied.Ok {
            this._reporter.Warn(Strings.T("截图复制失败：") . copied.Failure.Message, "screenshot")
            return
        }
        this.Cancel()
        this._Log("copy_ok")
        this._reporter.Info(Format(Strings.T("截图已复制：{} × {}"), sel.W, sel.H))
    }

    _StartOcr(*) {
        if this._ocrBusy or this._ocrResultOpen or this._aiOpen or this._closed or this._annotationMode
            or not this._hasSelection
            or not IsObject(this._selection) or not IsObject(this._shot) or not IsObject(this._ocr)
            return
        this._Log("ocr_begin")
        sel := this._selection
        sourceShot := IsObject(this._editImage) ? this._editImage : this._shot
        cropped := ""
        try cropped := sourceShot.Crop(sel.X, sel.Y, sel.W, sel.H)
        catch as err {
            this._reporter.Warn(Strings.T("截图失败：") . err.Message, "screenshot")
            return
        }
        this._ocrBusy := true
        if not this._ocr.Recognize(cropped, this._OnOcrResult.Bind(this)) {
            cropped.Destroy()
            this._ocrBusy := false
            this._reporter.Warn(Strings.T("OCR 正忙，请稍后再试"), "screenshot")
            return
        }
        if not this._closed
            this._UpdateInfo()
    }

    _OnOcrResult(outcome) {
        if this._closed
            return
        this._ocrBusy := false
        if not outcome.Ok {
            this._UpdateInfo()
            this._reporter.Warn(Strings.T("OCR 失败：") . outcome.Message, "screenshot")
            return
        }
        count := StrLen(outcome.Text)
        this._Log(Format("ocr_ok source={} chars={} fallback={}", outcome.Source, count,
            outcome.Fallback ? 1 : 0))
        if outcome.Fallback
            this._Log("ocr_fallback reason=" . outcome.CloudError)
        this._ShowOcrResult(outcome)
    }

    _ShowOcrResult(outcome) {
        if this._closed or this._ocrResultOpen or this._aiOpen or not IsObject(this._selection)
            return
        this._HideShortcutHelp()
        scale := A_ScreenDPI / 96
        sel := this._selection
        resW := Min(Round(540 * scale), this._width - 32)
        maxResH := Min(Round(360 * scale), this._height - 48)
        pad := Round(18 * scale)
        titleY := Round(14 * scale)
        titleH := Round(34 * scale)
        metaY := titleY + titleH
        metaH := Round(26 * scale)
        editY := metaY + metaH + Round(8 * scale)
        btnH := Round(24 * scale)
        btnGap := Round(10 * scale)
        hintH := Round(18 * scale)
        hintGap := Round(6 * scale)
        hintFromEdit := Round(10 * scale)
        editW := resW - pad * 2
        maxEditH := Max(1, maxResH - Round(16 * scale) - btnH - hintH - hintGap
            - hintFromEdit - editY)
        measureGui := Gui("-DPIScale")
        measureGui.SetFont("s10 c" . UiTheme.TextPrimary, "Segoe UI")
        measureEdit := measureGui.Add("Edit",
            "x0 y0 w10 h10 +Multi +VScroll +Wrap -E0x200 +0x1000", "")
        measuredEditH := UiText.EditHeight(outcome.Text, UiText.FontOf(measureEdit),
            Max(1, editW - Round(24 * scale)))
        measureGui.Destroy()
        desiredEditH := Max(Round(70 * scale), measuredEditH + Round(10 * scale))
        editH := Min(maxEditH, desiredEditH)
        resH := editY + editH + hintFromEdit + hintH + hintGap + btnH + Round(16 * scale)
        btnY := resH - Round(16 * scale) - btnH
        hintY := editY + editH + hintFromEdit
        x := this._left + sel.X + sel.W - resW
        x := Max(this._left + 12, Min(this._left + this._width - resW - 12, x))
        y := this._top + sel.Y + sel.H + 12
        if (y + resH > this._top + this._height - 12)
            y := this._top + sel.Y - resH - 12
        y := Max(this._top + 12, Min(this._top + this._height - resH - 12, y))

        this._ocrResultOutcome := outcome
        this._ocrResultDirty := false
        this._ocrResultShowingImage := false
        this._ocrResultSourceLabel := this._OcrSourceLabel(outcome)
        this._ocrResultOpen := true
        if IsObject(this._infoGui) {
            try this._infoGui.Hide()
            this._infoShown := false
        }
        this._UpdateHandles("")

        g := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale", "Capslock2 OCR result")
        g.Opt("+Owner" . this._gui.Hwnd)
        g.BackColor := UiTheme.Bg
        g.MarginX := 0
        g.MarginY := 0
        g.SetFont("s11 c" . UiTheme.TextPrimary . " bold", "Segoe UI")
        g.Add("Text", Format("x{} y{} w{} h{}", pad, titleY, editW, titleH),
            Strings.T("OCR 识别结果"))
        g.SetFont("s9 c" . UiTheme.TextMuted, "Segoe UI")
        this._ocrResultStatus := g.Add("Text",
            Format("x{} y{} w{} h{}", pad, metaY, editW, metaH), this._OcrMetaText())
        g.SetFont("s10 c" . UiTheme.TextPrimary, "Segoe UI")
        this._ocrResultEdit := g.Add("Edit",
            Format("x{} y{} w{} h{} +Multi +VScroll +Wrap -E0x200 +0x1000 +Backgroundc{} c{}",
                pad, editY, editW, editH, UiTheme.ControlBg, UiTheme.TextPrimary), outcome.Text)
        this._ocrResultEdit.OnEvent("Change", this._OnOcrResultEditChanged.Bind(this))
        DllCall("user32\SendMessageW", "Ptr", this._ocrResultEdit.Hwnd, "UInt", 0x00B1,
            "Ptr", 0, "Ptr", 0, "Ptr")
        needEditScroll := measuredEditH + Round(10 * scale) > editH
        DllCall("user32\ShowScrollBar", "Ptr", this._ocrResultEdit.Hwnd, "Int", 1,
            "Int", needEditScroll ? 1 : 0)
        this._ocrResultPicture := g.Add("Picture",
            Format("x{} y{} w{} h{} +Backgroundc{}", pad, editY, editW, editH, UiTheme.ControlBg), "")
        this._ocrResultPicture.Visible := false
        g.SetFont("s9 c" . UiTheme.TextMuted, "Segoe UI")
        this._ocrResultShortcutHint := g.Add("Text",
            Format("x{} y{} w{} h{}", pad, hintY, editW, hintH),
            Strings.T("Ctrl+Shift+C 复制全文 · Ctrl+Enter 问 AI · Esc 关闭"))
        g.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        viewW := Round(92 * scale)
        this._ocrResultViewButton := g.Add("Button",
            Format("x{} y{} w{} h{}", pad, btnY, viewW, btnH), Strings.T("查看原图"))
        this._ocrResultViewButton.OnEvent("Click", this._ToggleOcrPreview.Bind(this))
        askAiW := Round(76 * scale)
        this._ocrResultAskAiButton := g.Add("Button",
            Format("x{} y{} w{} h{}", pad + viewW + btnGap, btnY, askAiW, btnH),
            Strings.T("问 AI"))
        this._ocrResultAskAiButton.OnEvent("Click", this._StartAi.Bind(this, "ocr"))
        if not IsObject(this._aiStart)
            this._ocrResultAskAiButton.Enabled := false
        copySelW := Round(96 * scale)
        copyAllW := Round(96 * scale)
        closeW := Round(64 * scale)
        closeX := resW - pad - closeW
        copySelX := closeX - btnGap - copySelW
        copyAllX := copySelX - btnGap - copyAllW
        this._ocrResultCopyAllButton := g.Add("Button",
            Format("x{} y{} w{} h{}", copyAllX, btnY, copyAllW, btnH), Strings.T("复制全文"))
        this._ocrResultCopyAllButton.OnEvent("Click", this._CopyOcrAll.Bind(this))
        this._ocrResultCopySelectedButton := g.Add("Button",
            Format("x{} y{} w{} h{}", copySelX, btnY, copySelW, btnH), Strings.T("复制所选"))
        this._ocrResultCopySelectedButton.OnEvent("Click", this._CopyOcrSelection.Bind(this))
        this._ocrResultCloseButton := g.Add("Button",
            Format("x{} y{} w{} h{}", closeX, btnY, closeW, btnH), Strings.T("关闭"))
        this._ocrResultCloseButton.OnEvent("Click", this._CloseOcrResult.Bind(this))
        UiFrameBorder(g, resW, resH, 0, UiTheme.CardBorder)
        UiSkin.Apply(g)
        this._ocrResultGui := g
        try g.Show(Format("NoActivate x{} y{} w{} h{}", x, y, resW, resH))
        catch as err {
            this._ocrResultOpen := false
            this._DestroyOcrResultWindow()
            this._UpdateVisual()
            this._infoShown := false
            this._UpdateInfo()
            this._reporter.Warn(Strings.T("无法显示 OCR 结果：") . err.Message, "screenshot")
            return
        }
        g.OnEvent("Close", this._CloseOcrResult.Bind(this))
        g.OnEvent("Escape", this._CloseOcrResult.Bind(this))
        this._UpdateOcrResultScroll()
        UiSurface.Round(g.Hwnd, resW, resH, Round(10 * scale))
        UiDragSet(g.Hwnd, 0, 0, resW, Round(70 * scale))
        this._PauseKeys()
        this._BindOcrResultKeys()
        this._Log(Format("ocr_result_open w={} h={} source={}", resW, resH, outcome.Source))
    }

    _OcrSourceLabel(outcome) {
        if outcome.Source = "cloud"
            return "DeepSeek OCR"
        label := Strings.T("本机") . " OCR"
        if outcome.Fallback
            label .= " · " . Strings.T("云端失败，已回退")
        return label
    }

    _OcrMetaText() {
        if not IsObject(this._ocrResultOutcome)
            return ""
        value := IsObject(this._ocrResultEdit)
            ? this._ocrResultEdit.Value : this._ocrResultOutcome.Text
        state := this._ocrResultDirty
            ? Strings.T("{} 字 · 已修改，尚未复制")
            : Strings.T("{} 字 · 尚未复制")
        meta := this._ocrResultSourceLabel . "  ·  " . Format(state, StrLen(value))
        if this._ocrResultOutcome.Truncated
            meta .= "  ·  " . Strings.T("可能不完整")
        meta .= "  ·  " . Strings.T("Esc 返回截图")
        return meta
    }

    _OnOcrResultEditChanged(*) {
        if not this._ocrResultOpen
            return
        if not this._ocrResultDirty {
            this._ocrResultDirty := true
            if IsObject(this._ocrResultStatus)
                this._ocrResultStatus.Value := this._OcrMetaText()
        }
        this._UpdateOcrResultScroll()
    }

    _UpdateOcrResultScroll() {
        if not IsObject(this._ocrResultEdit)
            return
        this._ocrResultEdit.GetPos(&editX, &editY, &editW, &editH)
        scale := A_ScreenDPI / 96
        measured := UiText.EditHeight(this._ocrResultEdit.Value,
            UiText.FontOf(this._ocrResultEdit), Max(1, editW - Round(24 * scale)))
        needScroll := measured + Round(10 * scale) > editH
        DllCall("user32\ShowScrollBar", "Ptr", this._ocrResultEdit.Hwnd, "Int", 1,
            "Int", needScroll ? 1 : 0)
    }

    _CopyOcrAll(*) {
        if not this._ocrResultOpen or not IsObject(this._ocrResultEdit)
            return
        value := this._ocrResultEdit.Value
        if (Trim(value) = "") {
            this._ocrResultStatus.Value := Strings.T("没有可复制的文字")
            return
        }
        try A_Clipboard := value
        catch as err {
            this._ocrResultStatus.Value := Strings.T("复制失败：") . err.Message
            return
        }
        count := StrLen(value)
        label := this._ocrResultSourceLabel
        this._CloseOcrResult()
        this._reporter.Info(Format(Strings.T("OCR 文字已复制：{} 字（{}）"), count, label))
        this._Log("ocr_copy_all")
    }

    _GetOcrSelection() {
        startBuf := Buffer(4, 0)
        endBuf := Buffer(4, 0)
        DllCall("user32\SendMessageW", "Ptr", this._ocrResultEdit.Hwnd, "UInt", 0x00B0,
            "Ptr", startBuf.Ptr, "Ptr", endBuf.Ptr, "Ptr")
        return {Start: NumGet(startBuf, 0, "UInt"), End: NumGet(endBuf, 0, "UInt")}
    }

    _CopyOcrSelection(*) {
        if not this._ocrResultOpen or not IsObject(this._ocrResultEdit)
            return
        selInfo := this._GetOcrSelection()
        if (selInfo.End <= selInfo.Start) {
            this._ocrResultStatus.Value := Strings.T("未选中文字")
            return
        }
        DllCall("user32\SendMessageW", "Ptr", this._ocrResultEdit.Hwnd, "UInt", 0x0301,
            "Ptr", 0, "Ptr", 0, "Ptr")
        count := selInfo.End - selInfo.Start
        label := this._ocrResultSourceLabel
        this._CloseOcrResult()
        this._reporter.Info(Format(Strings.T("OCR 文字已复制：{} 字（{}）"), count, label))
        this._Log("ocr_copy_selected")
    }

    _ToggleOcrPreview(*) {
        if not this._ocrResultOpen or not IsObject(this._ocrResultPicture)
            return
        if this._ocrResultShowingImage {
            this._ocrResultShowingImage := false
            this._ocrResultPicture.Visible := false
            this._ocrResultEdit.Visible := true
            this._ocrResultViewButton.Text := Strings.T("查看原图")
            return
        }
        if not this._BuildOcrPreview()
            return
        this._ocrResultShowingImage := true
        this._ocrResultEdit.Visible := false
        this._ocrResultPicture.Visible := true
        this._ocrResultViewButton.Text := Strings.T("返回文字")
    }

    _BuildOcrPreview() {
        if IsObject(this._ocrResultPreviewImage)
            return true
        sourceShot := IsObject(this._editImage) ? this._editImage : this._shot
        sel := this._selection
        if not IsObject(sourceShot) or not IsObject(sel)
            return false
        cropped := ""
        try cropped := sourceShot.Crop(sel.X, sel.Y, sel.W, sel.H)
        catch
            return false
        this._ocrResultPicture.GetPos(&picX, &picY, &picW, &picH)
        ratio := Min(picW / cropped.Width, picH / cropped.Height, 1)
        dstW := Max(1, Round(cropped.Width * ratio))
        dstH := Max(1, Round(cropped.Height * ratio))
        scaled := ""
        try scaled := ScreenImage(dstW, dstH)
        catch {
            cropped.Destroy()
            return false
        }
        DllCall("gdi32\SetStretchBltMode", "Ptr", scaled.HDC, "Int", 4)
        DllCall("gdi32\SetBrushOrgEx", "Ptr", scaled.HDC, "Int", 0, "Int", 0, "Ptr", 0, "Int")
        DllCall("gdi32\StretchBlt", "Ptr", scaled.HDC, "Int", 0, "Int", 0,
            "Int", dstW, "Int", dstH, "Ptr", cropped.HDC, "Int", 0, "Int", 0,
            "Int", cropped.Width, "Int", cropped.Height, "UInt", 0x00CC0020, "Int")
        cropped.Destroy()
        scaled.MakeOpaque()
        this._ocrResultPreviewImage := scaled
        this._ocrResultPicture.Move(picX + (picW - dstW) // 2,
            picY + (picH - dstH) // 2, dstW, dstH)
        this._ocrResultPicture.Value := "HBITMAP:*" . scaled.HBitmap
        return true
    }

    _CloseOcrResult(*) {
        if not this._ocrResultOpen
            return
        this._ocrResultOpen := false
        this._DestroyOcrResultWindow()
        if not this._closed {
            this._ResumeKeys()
            this._UpdateVisual()
            this._infoShown := false
            this._UpdateInfo()
        }
        this._Log("ocr_result_closed")
    }

    _DestroyOcrResultWindow() {
        if IsObject(this._ocrResultGui) {
            try UiDragRemove(this._ocrResultGui.Hwnd)
            try this._ocrResultGui.Destroy()
        }
        if IsObject(this._ocrResultPreviewImage)
            this._ocrResultPreviewImage.Destroy()
        this._ocrResultPreviewImage := ""
        this._ocrResultGui := ""
        this._ocrResultEdit := ""
        this._ocrResultStatus := ""
        this._ocrResultPicture := ""
        this._ocrResultOutcome := ""
        this._ocrResultSourceLabel := ""
        this._ocrResultDirty := false
        this._ocrResultShowingImage := false
        this._ocrResultCopyAllButton := ""
        this._ocrResultCopySelectedButton := ""
        this._ocrResultViewButton := ""
        this._ocrResultAskAiButton := ""
        this._ocrResultCloseButton := ""
        this._ocrResultShortcutHint := ""
    }

    _CancelOcr(*) {
        if not this._ocrBusy
            return
        this._Log("ocr_cancel")
        if IsObject(this._ocr)
            try this._ocr.Cancel()
        this._ocrBusy := false
        if not this._closed
            this._UpdateInfo()
    }

    _MakeAiContext(kind) {
        if (kind = "ocr") {
            if not this._ocrResultOpen or not IsObject(this._ocrResultEdit)
                return ""
            contextText := this._ocrResultEdit.Value
            if (Trim(contextText) = "") {
                this._ocrResultStatus.Value := Strings.T("没有可发送的 OCR 文本")
                return ""
            }
            return Map("Kind", "ocr", "Text", contextText, "Edited", this._ocrResultDirty)
        }
        sourceShot := IsObject(this._editImage) ? this._editImage : this._shot
        sel := this._selection
        if not IsObject(sourceShot) or not IsObject(sel)
            return ""
        cropped := ""
        try cropped := sourceShot.Crop(sel.X, sel.Y, sel.W, sel.H)
        catch as err {
            this._reporter.Warn(Strings.T("截图失败：") . err.Message, "screenshot")
            return ""
        }
        dataUrl := cropped.ToPngDataUrl()
        cropped.Destroy()
        if not dataUrl.Ok {
            this._reporter.Warn(Strings.T("AI 截图编码失败：") . dataUrl.Failure.Message, "screenshot")
            return ""
        }
        return Map("Kind", "image", "DataUrl", dataUrl.Value, "Width", sel.W, "Height", sel.H)
    }

    _StartAi(kind, *) {
        if this._closed or this._aiOpen or this._ocrBusy or this._annotationMode or not this._hasSelection
            or not IsObject(this._selection) or not IsObject(this._shot) or not IsObject(this._aiStart)
            return
        this._HideShortcutHelp()
        if (kind = "ocr" and not this._ocrResultOpen) or (kind = "image" and this._ocrResultOpen)
            return
        context := this._MakeAiContext(kind)
        if not IsObject(context)
            return
        this._aiReturnLayer := kind = "ocr" ? "ocr" : "selection"
        this._aiOpen := true
        if (kind = "ocr") {
            if IsObject(this._ocrResultGui)
                try this._ocrResultGui.Hide()
        } else {
            if IsObject(this._infoGui) {
                try this._infoGui.Hide()
                this._infoShown := false
            }
            this._UpdateHandles("")
        }
        this._PauseKeys()
        started := false
        try started := this._aiStart.Call(context, this._OnAiClosed.Bind(this))
        catch as err {
            started := false
            this._reporter.Warn(Strings.T("无法打开 AI 对话：") . err.Message, "screenshot")
        }
        if not started
            this._RestoreAfterAi()
        else
            this._Log("ai_open kind=" . kind)
    }

    _OnAiClosed(*) {
        if not this._aiOpen
            return
        this._RestoreAfterAi()
    }

    _RestoreAfterAi() {
        if not this._aiOpen
            return
        this._aiOpen := false
        returnLayer := this._aiReturnLayer
        this._aiReturnLayer := ""
        if this._closed
            return
        if (returnLayer = "ocr" and this._ocrResultOpen and IsObject(this._ocrResultGui)) {
            try this._ocrResultGui.Show("NoActivate")
            this._PauseKeys()
            this._BindOcrResultKeys()
            this._Log("ai_return_ocr_result")
            return
        }
        this._ResumeKeys()
        this._UpdateVisual()
        this._infoShown := false
        this._UpdateInfo()
        this._Log("ai_return_selection")
    }

    PinSelection(*) {
        if this._ocrBusy or this._ocrResultOpen or this._aiOpen
            return
        this._HideShortcutHelp()
        if not this._hasSelection or not IsObject(this._selection) or not IsObject(this._shot) {
            this._Log("pin_skipped hasSelection=" . this._hasSelection)
            return
        }
        this._Log("pin_begin")
        sel := this._selection
        sourceShot := IsObject(this._editImage) ? this._editImage : this._shot
        cropped := ""
        try cropped := sourceShot.Crop(sel.X, sel.Y, sel.W, sel.H)
        catch as err {
            this._reporter.Warn(Strings.T("截图失败：") . err.Message, "screenshot")
            return
        }
        pin := ScreenshotPin.Show(cropped, this._left + sel.X, this._top + sel.Y, this._reporter)
        if not IsObject(pin) {
            this._Log("pin_failed")
            return
        }
        this.Cancel()
        this._Log("pin_ok")
    }

    SaveSelection(*) {
        if this._ocrBusy or this._ocrResultOpen or this._aiOpen
            return
        this._HideShortcutHelp()
        if not this._hasSelection or not IsObject(this._selection) or not IsObject(this._shot) {
            this._Log("save_skipped hasSelection=" . this._hasSelection)
            return
        }
        this._Log("save_dialog_open")
        this._PauseKeys()
        this._HideForDialog()
        saveRoot := EnvGet("USERPROFILE") . "\Pictures"
        if not DirExist(saveRoot)
            saveRoot := A_MyDocuments
        defaultPath := saveRoot . "\Capslock2-" . FormatTime(, "yyyyMMdd-HHmmss") . ".png"
        target := FileSelect("S", defaultPath, Strings.T("保存截图"), "PNG (*.png)")
        if this._closed
            return
        if (target = "") {
            this._ResumeKeys()
            this._RestoreAfterDialog()
            this._Log("save_dialog_cancelled")
            return
        }
        if not RegExMatch(StrLower(target), "\.png$")
            target .= ".png"
        sel := this._selection
        sourceShot := IsObject(this._editImage) ? this._editImage : this._shot
        cropped := ""
        try cropped := sourceShot.Crop(sel.X, sel.Y, sel.W, sel.H)
        catch as err {
            this._ResumeKeys()
            this._RestoreAfterDialog()
            this._reporter.Warn(Strings.T("截图保存失败：") . err.Message, "screenshot")
            return
        }
        saved := cropped.SavePng(target)
        cropped.Destroy()
        if not saved.Ok {
            this._ResumeKeys()
            this._RestoreAfterDialog()
            this._reporter.Warn(Strings.T("截图保存失败：") . saved.Failure.Message, "screenshot")
            return
        }
        this.Cancel()
        this._Log("save_ok")
        this._reporter.Info(Strings.T("截图已保存：") . target)
    }

    Cancel(*) {
        if this._closed
            return
        this._closed := true
        this._ready := false
        if IsObject(this._ocr) and this._ocrBusy
            this._ocr.Cancel()
        this._ocrBusy := false
        if this._ocrResultOpen {
            this._ocrResultOpen := false
            this._DestroyOcrResultWindow()
        }
        this._aiOpen := false
        this._aiReturnLayer := ""
        if IsObject(this._hotkeys) {
            for key in this._keys {
                try this._hotkeys.TempUnbind(key)
            }
        }
        this._keys := []
        for handle in this._handleGuis {
            try handle.Destroy()
        }
        this._handleGuis := []
        for name in ["_helpGui", "_annPreviewGui", "_annGui", "_magGui", "_infoGui", "_dimGui", "_selectionGui", "_gui"] {
            ownedWindow := this.%name%
            if IsObject(ownedWindow) {
                try ownedWindow.Destroy()
            }
        }
        this._infoGui := ""
        this._helpGui := ""
        this._helpShown := false
        this._infoLabel := ""
        this._infoCaption := ""
        this._infoShown := false
        this._magGui := ""
        this._magPicture := ""
        this._magShown := false
        this._copyButton := ""
        this._saveButton := ""
        this._pinButton := ""
        this._ocrButton := ""
        this._cancelButton := ""
        this._annotateButton := ""
        this._annGui := ""
        this._annPreviewGui := ""
        this._annPreviewShown := false
        this._annLabel := ""
        this._annButtons := Map()
        this._annUndoButton := ""
        this._annDoneButton := ""
        this._annotations := []
        this._annotationMode := false
        this._annotationDrawing := false
        this._annotationCancelled := false
        this._annotationTool := ""
        this._annPreviewShape := ""
        this._selectionGui := ""
        this._dimGui := ""
        this._dimShown := false
        this._gui := ""
        if IsObject(this._shot)
            this._shot.Destroy()
        this._shot := ""
        if IsObject(this._magImage)
            this._magImage.Destroy()
        this._magImage := ""
        if IsObject(this._editImage)
            this._editImage.Destroy()
        this._editImage := ""
        if (ScreenshotOverlay._current = this)
            ScreenshotOverlay._current := ""
    }
}
