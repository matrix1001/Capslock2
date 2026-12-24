; Caps+Space launcher: a focused search surface over applications, windows and
; Capslock2's own actions. The search field is a normal Edit control so IME
; input works; WM_KEYDOWN handling only takes navigation keys while composing
; is inactive. A succeeded item closes the surface before running its action,
; restoring the original foreground window for selection-dependent actions.
class LauncherUi {
    static Width := 600
    static MaxRows := 8
    static RowHeight := 46
    static HeaderHeight := 36
    static FooterHeight := 24
    static TopPad := 14
    static BottomPad := 12
    static EmptyHeight := 86
    static CacheMs := 300000
    static AppCacheVersion := 1
    static AppsRefreshDelayMs := 40
    static AppsRefreshAfterCloseMs := 150

    static _apps := []
    static _appsTick := 0
    static _appsVersion := 0
    static _scanJob := ""
    static _scanCallbacks := []
    static _scanCachePath := ""
    static _iconCache := Map()
    static ScreenReaderOverride := -1

    _tasks := ""
    _config := ""
    _reporter := ""
    _registry := ""
    _keymap := ""
    _window := ""
    _managed := ""
    _ai := ""
    _aiPopup := ""
    _closing := false
    _chatBaseControls := []
    _chatReturnQuery := ""
    _chatReturnMode := ""
    _chatReturnSelected := 0
    _chatReturnScroll := 0
    _chatReturnY := 0
    _chatBottom := 0
    _chatInputTop := 0
    _chatWorkTop := 0
    _chatWorkBottom := 0
    _chatEditX := 0
    _chatEditY := 0
    _chatEditW := 0
    _chatEditH := 0
    _chatChrome := ""
    _chatMotion := ""
    _chatFadeMode := false
    _chatFadeApplied := false
    _chatEscPending := false
    _chatInputOverlay := ""
    _chatInputOverlayBitmap := 0
    _commands := ""
    _input := ""
    _hotkeys := ""
    _onSaved := ""
    _fileIndex := ""
    _clipboardHistory := ""
    _gui := ""
    _edit := ""
    _searchBorder := ""
    _searchBg := ""
    _searchChip := ""
    _keyHandler := ""
    _msgOn := false
    _slots := []
    _useCanvasRows := false
    _canvas := ""
    _canvasHwnd := 0
    _canvasIcons := ""
    _canvasProc := ""
    _canvasProcCb := 0
    _canvasOldProc := 0
    _canvasPaintOn := false
    _canvasPaintCount := 0
    _canvasPaintTicks := 0
    _canvasLastClipTop := 0
    _canvasLastClipBottom := 0
    _canvasLastClipType := 0
    _canvasTitleFont := ""
    _canvasSmallFont := ""
    _canvasBadgeFont := ""
    _empty := ""
    _footer := ""
    _results := []
    _slotsVisible := 0
    _selected := 0
    _scroll := 0
    _mode := "home"
    _actionReturnQuery := ""
    _actionParent := ""
    _prevHwnd := 0
    _prevPid := 0
    _pasteService := ""
    _catalog := ""
    _catalogMap := ""
    _pins := []
    _recent := []
    _matchNotes := Map()
    _updating := false
    _hiddenMode := false
    _ctxHandler := ""
    _ctxOn := false
    _moveHandler := ""
    _moveOn := false
    _hoverHandler := ""
    _hoverOn := false
    _manualPosition := ""
    _placedX := 0
    _placedY := 0
    _savedPlacementUsed := false
    _uiShown := false
    _scale := 1
    _width := 0
    _height := 0
    _topPad := 0
    _bottomPad := 0
    _headerH := 0
    _footerH := 0
    _rowH := 0
    _pad := 0
    _gap := 0
    _bodyTop := 0
    _bodyAreaH := 0
    _footY := 0
    _footBg := ""
    _emptyHint := ""
    _countLabel := ""
    _scrollThumb := ""
    _scrollThumbTop := -1
    _scrollThumbH := -1
    _borderTop := ""
    _borderBottom := ""
    _borderLeft := ""
    _borderRight := ""
    _borderThickness := 1
    _frameBorder := ""
    _lastMx := -1
    _lastMy := -1
    _headerHoverIndex := -1
    _lastClickTick := 0
    _actionAll := []
    _actionReturnMode := "home"
    _actionReturnSelected := 0
    _actionReturnScroll := 0
    _recentFiles := []
    _appCachePath := ""
    _sourceExe := ""
    _catalogAppsVersion := 0
    _deferAppsRefresh := false

    __New(tasks, config, reporter, registry, keymap, windowSvc, managedSvc, aiSvc, commands, inputSvc, hotkeys, onSaved, fileIndex := "", clipboardHistory := "", aiPopup := "", appCachePath := "", pasteService := "") {
        this._tasks := tasks
        this._config := config
        this._reporter := reporter
        this._registry := registry
        this._keymap := keymap
        this._window := windowSvc
        this._managed := managedSvc
        this._ai := aiSvc
        this._commands := commands
        this._input := inputSvc
        this._hotkeys := hotkeys
        this._onSaved := onSaved
        this._fileIndex := fileIndex
        this._clipboardHistory := clipboardHistory
        this._aiPopup := aiPopup
        this._appCachePath := appCachePath
        this._pasteService := IsObject(pasteService) ? pasteService : ProtectedPasteService(windowSvc)
        this._keyHandler := this._OnKeyDown.Bind(this)
        this._ctxHandler := this._OnContextMenu.Bind(this)
        this._moveHandler := this._OnExitSizeMove.Bind(this)
        this._hoverHandler := this._OnMouseMove.Bind(this)
    }

    static PrewarmApps(cachePath := "") {
        apps := LauncherAppScanner.Scan()
        LauncherUi._apps := apps
        LauncherUi._appsTick := A_TickCount
        LauncherUi._appsVersion += 1
        if (cachePath != "")
            LauncherUi.SaveAppsCache(cachePath, apps)
    }

    ; Snapshot for the first frame: never scan synchronously here. A disk cache
    ; is validated on load; its age sets _appsTick so stale data is shown now
    ; and refreshed after the window has painted.
    static AppsSnapshot(cachePath := "") {
        if (LauncherUi._appsTick = 0 and cachePath != "")
            LauncherUi.LoadAppsCache(cachePath)
        return LauncherUi._apps
    }

    static AppsNeedRefresh() {
        return LauncherUi._appsTick = 0 or (A_TickCount - LauncherUi._appsTick) > LauncherUi.CacheMs
    }

    static AppsCacheValid(apps) {
        if not IsObject(apps) or not (apps is Array)
            return false
        fields := ["Title", "LaunchKind", "LaunchPath", "ExePath", "Args", "IconSource", "Id"]
        for appRow in apps {
            if not IsObject(appRow) or not (appRow is Map)
                return false
            for field in fields
                if not appRow.Has(field)
                    return false
            if not appRow.Has("Keywords") or not (appRow["Keywords"] is Array)
                return false
        }
        return true
    }

    static LoadAppsCache(path) {
        if (path = "" or not FileExist(path))
            return false
        try {
            parsed := Json.Parse(FileRead(path, "UTF-8"))
            if not parsed.Ok or not IsObject(parsed.Value) or not (parsed.Value is Map)
                return false
            data := parsed.Value
            if not data.Has("Version") or data["Version"] != LauncherUi.AppCacheVersion
                return false
            if not data.Has("Apps") or not LauncherUi.AppsCacheValid(data["Apps"])
                return false
            ageMs := 0
            try {
                ageSeconds := DateDiff("Seconds", FileGetTime(path, "M"), A_Now)
                if (ageSeconds > 0)
                    ageMs := ageSeconds * 1000
            } catch {
            }
            LauncherUi._apps := data["Apps"]
            LauncherUi._appsTick := A_TickCount - ageMs
            LauncherUi._appsVersion += 1
            return true
        } catch {
            return false
        }
    }

    static SaveAppsCache(path, apps) {
        if (path = "" or not LauncherUi.AppsCacheValid(apps))
            return false
        temp := path . ".tmp"
        try {
            SplitPath(path, , &dir)
            if (dir != "" and not DirExist(dir))
                DirCreate(dir)
            if FileExist(temp)
                FileDelete(temp)
            handle := FileOpen(temp, "w", "UTF-8-RAW")
            if not IsObject(handle)
                throw Error("cannot open " . temp)
            handle.Write(Json.Stringify(Map("Version", LauncherUi.AppCacheVersion, "Apps", apps)))
            handle.Close()
            FileMove(temp, path, 1)
            return true
        } catch {
            try {
                if FileExist(temp)
                    FileDelete(temp)
            }
            return false
        }
    }

    static AppsCached(cachePath := "") {
        if (LauncherUi._appsTick = 0 and cachePath != "")
            LauncherUi.LoadAppsCache(cachePath)
        if LauncherUi.AppsNeedRefresh() {
            try LauncherUi.PrewarmApps(cachePath)
            catch as e {
                if not IsObject(LauncherUi._apps)
                    LauncherUi._apps := []
                LauncherUi._appsTick := A_TickCount
            }
        }
        return LauncherUi._apps
    }

    ; One chunked scan can serve both the startup prewarm and an open launcher.
    ; Callers are notified after the result is installed and persisted.
    static RefreshAppsAsync(tasks, cachePath, onDone := "") {
        if not IsObject(tasks)
            return false
        if IsObject(LauncherUi._scanJob) {
            if IsObject(onDone)
                LauncherUi._scanCallbacks.Push(onDone)
            return true
        }
        LauncherUi._scanCallbacks := IsObject(onDone) ? [onDone] : []
        LauncherUi._scanCachePath := cachePath
        LauncherUi._scanJob := LauncherAppScanJob(tasks,
            (apps, errorMessage) => LauncherUi._FinishAppsScan(apps, errorMessage))
        LauncherUi._scanJob.Start()
        return true
    }

    static _FinishAppsScan(apps, errorMessage) {
        callbacks := LauncherUi._scanCallbacks
        cachePath := LauncherUi._scanCachePath
        LauncherUi._scanJob := ""
        LauncherUi._scanCallbacks := []
        LauncherUi._scanCachePath := ""
        if (errorMessage = "") {
            LauncherUi._apps := apps
            LauncherUi._appsTick := A_TickCount
            LauncherUi._appsVersion += 1
            if (cachePath != "")
                LauncherUi.SaveAppsCache(cachePath, apps)
        }
        for callback in callbacks
            try callback.Call(errorMessage = "", errorMessage)
    }

    Show(hidden := false) {
        try {
            this._Show(hidden)
        } catch as e {
            ; A failure after g.Show must not leave a half-built window covering
            ; the desktop with no key handlers; always tear down our state.
            try this._Close(false)
            throw e
        }
    }

    IsOpen() => IsObject(this._gui)

    _Show(hidden := false) {
        if IsObject(this._gui)
            this._Close(false)
        if IsObject(this._tasks)
            this._tasks.Cancel("launcher.appsRefresh")
        this._prevHwnd := WinExist("A")
        this._prevPid := 0
        this._input.ReleaseForInput()
        this._hiddenMode := hidden
        if hidden {
            this._prevHwnd := 0
        } else {
            if (this._prevHwnd) {
                try this._prevPid := this._window.PidOf(this._prevHwnd)
            }
            if IsObject(this._fileIndex)
                this._fileIndex.Warm()
        }
        this._pins := LauncherCatalog.DecodeIds(this._config.Get("Palette", "Pinned"))
        this._recent := LauncherCatalog.DecodeIds(this._config.Get("Palette", "Recent"))
        this._manualPosition := Trim(this._config.Get("Palette", "Position"))
        this._matchNotes := Map()
        this._useCanvasRows := LauncherUi.ResolveRenderer(
            this._config.Get("Palette", "Renderer"), LauncherUi._ScreenReaderActive()) != "classic"
        this._mode := "home"
        this._selected := 0
        this._scroll := 0
        this._actionParent := ""
        this._actionReturnQuery := ""
        this._deferAppsRefresh := false
        sourceExe := this._window.ActiveExe()
        this._sourceExe := sourceExe
        this._catalog := LauncherCatalog(this._commands, this._config, this._window,
            this._keymap, this._managed, this._ai, this._input, this._pins, this._recent)
        this._catalogMap := this._catalog.Build(LauncherUi.AppsSnapshot(this._appCachePath), sourceExe)
        this._catalogAppsVersion := LauncherUi._appsVersion
        this._results := this._HomeRows()
        this._canvasIcons := Map()
        this._canvasPaintCount := 0
        this._canvasPaintTicks := 0
        this._BuildUi()
        if IsObject(this._fileIndex) and IsObject(this._tasks)
            this._tasks.Every("launcher.indexHint", 300, this._UpdateFooter.Bind(this))
        if LauncherUi.AppsNeedRefresh() and IsObject(this._tasks) {
            if (LauncherUi._apps.Length > 0) {
                ; Keep the stale snapshot usable for this open. The first Shell
                ; enumeration still has an irreducible COM warm-up cost; do it
                ; after the launcher closes instead of pausing keyboard input.
                this._deferAppsRefresh := true
            } else {
                this._tasks.After("launcher.appsRefresh", LauncherUi.AppsRefreshDelayMs,
                    this._RefreshCatalogApps.Bind(this))
            }
        }
    }

    _RefreshCatalogApps() {
        if LauncherUi.AppsNeedRefresh() {
            LauncherUi.RefreshAppsAsync(this._tasks, this._appCachePath,
                this._OnAppsRefreshDone.Bind(this))
            return
        }
        this._SyncCatalogApps()
    }

    _OnAppsRefreshDone(ok, errorMessage) {
        if not ok {
            this._reporter.Warn(Strings.T("启动器预加载失败：") . errorMessage, "launcher")
            return
        }
        this._SyncCatalogApps()
    }

    _SyncCatalogApps() {
        if not IsObject(this._gui) or not IsObject(this._catalog)
            return
        if (this._catalogAppsVersion = LauncherUi._appsVersion)
            return
        this._catalogMap := this._catalog.Build(LauncherUi._apps, this._sourceExe)
        this._catalogAppsVersion := LauncherUi._appsVersion
        if (this._mode = "home" or this._mode = "search")
            this._RefreshResults()
    }

    _BuildUi() {
        scale := A_ScreenDPI / 96
        width := Round(LauncherUi.Width * scale)
        topPad := Round(LauncherUi.TopPad * scale)
        bottomPad := Round(LauncherUi.BottomPad * scale)
        headerH := Round(LauncherUi.HeaderHeight * scale)
        rowH := Round(LauncherUi.RowHeight * scale)
        footerH := Round(LauncherUi.FooterHeight * scale)
        pad := Round(14 * scale)
        gap := Round(8 * scale)
        margin := Round(8 * scale)

        mon := this._MonitorForWindow(this._prevHwnd)
        MonitorGetWorkArea(mon, &workLeft, &workTop, &workRight, &workBottom)
        workWidth := workRight - workLeft
        workHeight := workBottom - workTop
        width := Min(width, Max(1, workWidth - margin * 2))

        fixedH := topPad + headerH + gap + footerH + bottomPad + Round(4 * scale)
        maxRows := Floor((workHeight - margin * 2 - fixedH) / rowH)
        maxRows := Max(1, Min(LauncherUi.MaxRows, maxRows))
        bodyTop := topPad + headerH + gap
        initialTotal := this._results.Length
        initialRows := initialTotal > 0 ? Min(initialTotal, maxRows) : 0
        initialBodyH := initialRows > 0 ? initialRows * rowH : Round(LauncherUi.EmptyHeight * scale)
        footY := bodyTop + initialBodyH + Round(4 * scale)
        height := footY + footerH + bottomPad

        g := Gui(, Strings.T("Caps 启动器"))
        g.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale")
        g.OnEvent("Close", (*) => this._Close(false))
        g.BackColor := "c" . UiTheme.Bg
        g.MarginX := 0
        g.MarginY := 0

        ; Rounded search field: a one-pixel frame with a flat interior so the
        ; native Edit blends into the field without showing its hard rectangle.
        searchX := pad
        searchY := topPad
        searchW := width - pad * 2
        searchH := headerH
        searchBorder := g.Add("Text", Format("x{} y{} w{} h{} Background{}",
            searchX, searchY, searchW, searchH, UiTheme.Accent), "")
        this._RoundControl(searchBorder, searchW, searchH, Round(10 * scale))
        this._searchBorder := searchBorder
        searchBg := g.Add("Text", Format("x{} y{} w{} h{} Background{}",
            searchX + 1, searchY + 1, searchW - 2, searchH - 2, UiTheme.ControlBg), "")
        this._RoundControl(searchBg, searchW - 2, searchH - 2, Round(9 * scale))
        this._searchBg := searchBg

        chipW := Round(34 * scale)
        chipH := Round(22 * scale)
        chipX := searchX + Round(8 * scale)
        chipY := searchY + (searchH - chipH) // 2
        g.SetFont("s8 bold c" . UiTheme.OnBrand, UiTheme.Font)
        chip := g.Add("Text", Format("x{} y{} w{} h{} +0x1 +0x200 +0x80 Background{}",
            chipX, chipY, chipW, chipH, UiTheme.Brand), "Caps")
        this._RoundControl(chip, chipW, chipH, Round(5 * scale))
        this._searchChip := chip

        editX := searchX + Round(8 * scale) + chipW + Round(8 * scale)
        editH := Round(26 * scale)
        editY := searchY + (searchH - editH) // 2
        editW := Max(Round(80 * scale), searchX + searchW - Round(8 * scale) - editX)
        g.SetFont("s10 c" . UiTheme.TextPrimary, UiTheme.Font)
        this._edit := g.Add("Edit", Format("x{} y{} w{} h{} +Multi +VScroll +Wrap +0x1000 -E0x200 +Backgroundc{} c{}",
            editX, editY, editW, editH, UiTheme.ControlBg, UiTheme.TextPrimary), "")
        this._edit.OnEvent("Change", this._OnEditChange.Bind(this))
        this._edit.OnEvent("Focus", this._OnEditFocus.Bind(this))
        this._edit.OnEvent("LoseFocus", this._OnEditLoseFocus.Bind(this))
        if (UiTheme.CurrentTheme = "dark")
            try UiDark._Theme(this._edit.Hwnd, "DarkMode_Explorer")
        DllCall("user32\ShowScrollBar", "Ptr", this._edit.Hwnd, "Int", 1, "Int", 0)
        UiText.CenterEditText(this._edit)
        this._SetCue(Strings.T("搜索应用、窗口、命令或动作…"))

        divider := g.Add("Text", Format("x0 y{} w{} h{} Background{}",
            bodyTop - Round(4 * scale), width, Max(1, Round(1 * scale)), UiTheme.Divider), "")

        badgeW := Round(30 * scale)
        badgeH := Round(30 * scale)
        iconSize := Round(24 * scale)
        titleX := pad + badgeW + Round(10 * scale)
        hintW := Round(116 * scale)
        hintX := width - pad - hintW
        titleW := Max(Round(80 * scale), hintX - titleX - Round(8 * scale))
        slots := []
        if this._useCanvasRows {
            loop maxRows
                slots.Push(Map("IconPath", "", "IconShown", false, "IconSize", iconSize,
                    "StateKey", "", "RowKey", ""))
            rowCanvas := g.Add("Text", Format("x0 y{} w{} h{} +0x100 Background{}",
                bodyTop, width, maxRows * rowH, UiTheme.Bg), "")
            this._canvas := rowCanvas
        } else {
            loop maxRows {
                y := bodyTop + (A_Index - 1) * rowH
                bg := g.Add("Text", Format("x0 y{} w{} h{} Background{}", y, width, rowH, UiTheme.Bg), "")
                bar := g.Add("Text", Format("x0 y{} w{} h{} Background{}", y, Round(3 * scale), rowH, UiTheme.Bg), "")
                g.SetFont("s8 bold c" . UiTheme.BadgeText, UiTheme.Font)
                badge := g.Add("Text", Format("x{} y{} w{} h{} +0x1 +0x200 +0x80 Background{}",
                    pad, y + (rowH - badgeH) // 2, badgeW, badgeH, UiTheme.BadgeBg), "")
                this._RoundControl(badge, badgeW, badgeH, Round(6 * scale))
                g.SetFont("s10 c" . UiTheme.TextPrimary, UiTheme.Font)
                title := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 +0x4000 Background{}",
                    titleX, y + Round(3 * scale), titleW, Round(22 * scale), UiTheme.Bg), "")
                g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
                subtitle := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 +0x4000 Background{}",
                    titleX, y + Round(24 * scale), titleW, Round(18 * scale), UiTheme.Bg), "")
                hint := g.Add("Text", Format("x{} y{} w{} h{} +0x2 +0x200 +0x80 Background{}",
                    hintX, y + Round(3 * scale), hintW, Round(20 * scale), UiTheme.Bg), "")
                icon := g.Add("Picture", Format("x{} y{} w{} h{} +BackgroundTrans",
                    pad + (badgeW - iconSize) // 2, y + (rowH - iconSize) // 2, iconSize, iconSize), "")
                icon.Visible := false
                slot := Map(
                    "Bg", bg, "Bar", bar, "Badge", badge, "Title", title,
                    "Subtitle", subtitle, "Hint", hint, "Icon", icon,
                    "IconPath", "", "IconShown", false, "IconSize", iconSize, "StateKey", "", "RowKey", ""
                )
                clickFn := this._ClickSlot.Bind(this, A_Index)
                for ctrl in [bg, bar, badge, title, subtitle, hint, icon] {
                    ctrl.OnEvent("Click", clickFn)
                }
                slots.Push(slot)
            }
        }

        g.SetFont("s10 c" . UiTheme.TextMuted, UiTheme.Font)
        emptyTitle := g.Add("Text", Format("x{} y{} w{} h{} +0x1 +0x200 +0x80 Background{}",
            pad, bodyTop + Round(16 * scale), width - pad * 2, Round(28 * scale), UiTheme.Bg), "")
        g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        emptyHint := g.Add("Text", Format("x{} y{} w{} h{} +0x1 +0x200 +0x80 Background{}",
            pad, bodyTop + Round(46 * scale), width - pad * 2, Round(22 * scale), UiTheme.Bg), "")
        emptyTitle.Visible := false
        emptyHint.Visible := false

        footBg := g.Add("Text", Format("x0 y{} w{} h{} Background{}",
            footY - Round(4 * scale), width, footerH + Round(4 * scale) + bottomPad, UiTheme.Bg), "")
        countW := Round(72 * scale)
        countLabel := g.Add("Text", Format("x{} y{} w{} h{} +0x2 +0x200 +0x80 Background{}",
            width - pad - countW, footY, countW, footerH, UiTheme.Bg), "")
        countLabel.Visible := false
        g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        footer := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 Background{}",
            pad, footY, width - pad * 2 - countW - Round(8 * scale), footerH, UiTheme.Bg), "")

        thumbW := Max(2, Round(3 * scale))
        thumbX := width - Round(5 * scale) - thumbW
        thumb := g.Add("Text", Format("x{} y{} w{} h{} +E0x20 Background{}",
            thumbX, bodyTop, thumbW, rowH, UiTheme.Thumb), "")
        thumb.Visible := false

        this._frameBorder := UiFrameBorder(g, width, height, 0, UiTheme.Divider)
        borderThickness := this._frameBorder.Thickness
        borderTop := this._frameBorder.Top
        borderBottom := this._frameBorder.Bottom
        borderLeft := this._frameBorder.Left
        borderRight := this._frameBorder.Right

        this._gui := g
        this._canvasHwnd := (this._useCanvasRows and IsObject(this._canvas)) ? this._canvas.Hwnd : 0
        this._scale := scale
        this._width := width
        this._height := height
        this._topPad := topPad
        this._bottomPad := bottomPad
        this._headerH := headerH
        this._footerH := footerH
        this._rowH := rowH
        this._pad := pad
        this._gap := gap
        this._bodyTop := bodyTop
        this._slots := slots
        this._empty := emptyTitle
        this._emptyHint := emptyHint
        this._footer := footer
        this._footBg := footBg
        this._countLabel := countLabel
        this._scrollThumb := thumb
        this._scrollThumbTop := -1
        this._scrollThumbH := -1
        this._borderTop := borderTop
        this._borderBottom := borderBottom
        this._borderLeft := borderLeft
        this._borderRight := borderRight
        this._borderThickness := borderThickness
        this._slotsVisible := maxRows
        this._uiShown := false
        if this._useCanvasRows {
            this._canvasTitleFont := UiText.FontOf(this._edit)
            this._canvasBadgeFont := UiText.FontOf(chip)
            this._canvasSmallFont := UiText.FontOf(this._footer)
            this._canvasProc := this._CanvasWindowProc.Bind(this)
            this._canvasProcCb := CallbackCreate(this._canvasProc, "", 4)
            this._canvasOldProc := LauncherSetWindowProc(this._canvasHwnd, this._canvasProcCb)
            this._canvasPaintOn := true
        }
        this._UpdateFooter()
        this._Render()

        maxHeight := topPad + headerH + gap + maxRows * rowH + Round(4 * scale) + footerH + bottomPad
        placedX := workLeft + (workWidth - width) // 2
        ; Center the search field vertically in the work area. If showing the
        ; maximum result list from there would run below the work area, shift
        ; the whole launcher up just enough to fit it.
        placedY := Round(workTop + workHeight / 2 - topPad - headerH / 2)
        placedY := Min(placedY, workBottom - margin - maxHeight)
        placedY := Max(workTop + margin, placedY)
        placedY := Max(workTop + margin, Min(placedY, workBottom - this._height - margin))
        savedPlacement := this._SavedPlacement(width, this._height)
        if IsObject(savedPlacement) {
            placedX := savedPlacement["X"]
            placedY := savedPlacement["Y"]
            this._savedPlacementUsed := true
        } else {
            this._savedPlacementUsed := false
        }
        this._placedX := placedX
        this._placedY := placedY
        if this._hiddenMode
            g.Show(Format("Hide w{} h{}", width, this._height))
        else
            g.Show(Format("x{} y{} w{} h{}", placedX, placedY, width, this._height))
        this._uiShown := true
        UiSurface.Round(g.Hwnd, width, this._height, Round(12 * scale))
        if this._useCanvasRows
            this._InvalidateCanvas()
        if not this._hiddenMode {
            WinActivate("ahk_id " . g.Hwnd)
            this._edit.Focus()
        }
        UiPlacement.Cursor(&lastX, &lastY)
        this._lastMx := lastX
        this._lastMy := lastY

        OnMessage(0x0100, this._keyHandler, 1)
        this._msgOn := true
        OnMessage(0x0205, this._ctxHandler, 1)
        this._ctxOn := true
        OnMessage(0x0232, this._moveHandler, 1)
        this._moveOn := true
        OnMessage(0x0200, this._hoverHandler, 1)
        this._hoverOn := true
        UiDragSet(g.Hwnd, 0, 0, width, topPad,
            [{X: searchX, Y: searchY, W: editX - searchX, H: searchH}])
        if not this._hiddenMode {
            this._hotkeys.TempBind("WheelUp", this._Wheel.Bind(this, -1))
            this._hotkeys.TempBind("WheelDown", this._Wheel.Bind(this, 1))
            this._tasks.Every("launcher.focus", 90, this._WatchFocus.Bind(this))
        }
    }

    _MonitorForWindow(hwnd) {
        if (hwnd and WinExist("ahk_id " . hwnd)) {
            try {
                WinGetPos(&winX, &winY, &winW, &winH, "ahk_id " . hwnd)
                return UiPlacement.MonitorAt(winX + winW // 2, winY + winH // 2)
            }
        }
        cursorX := 0
        cursorY := 0
        UiPlacement.Cursor(&cursorX, &cursorY)
        return UiPlacement.MonitorAt(cursorX, cursorY)
    }

    _SavedPlacement(width, height) {
        if (Trim(this._manualPosition) = "")
            return ""
        parsed := Json.Parse(this._manualPosition)
        if (not parsed.Ok or not IsObject(parsed.Value) or not (parsed.Value is Array)
            or parsed.Value.Length < 2)
            return ""
        try {
            savedX := Integer(parsed.Value[1])
            savedY := Integer(parsed.Value[2])
        } catch {
            return ""
        }
        Loop MonitorGetCount() {
            MonitorGetWorkArea(A_Index, &left, &top, &right, &bottom)
            if (width > right - left or height > bottom - top)
                continue
            centerX := savedX + width // 2
            centerY := savedY + height // 2
            if (centerX < left or centerX >= right or centerY < top or centerY >= bottom)
                continue
            savedX := Max(left, Min(savedX, right - width))
            savedY := Max(top, Min(savedY, bottom - height))
            return Map("X", savedX, "Y", savedY)
        }
        return ""
    }

    _SetCue(cueText) {
        if not IsObject(this._edit)
            return
        try {
            cueBuf := Buffer(StrPut(cueText, "UTF-16") * 2, 0)
            StrPut(cueText, cueBuf, "UTF-16")
            SendMessage(0x1501, 1, cueBuf.Ptr, , "ahk_id " . this._edit.Hwnd)
        } catch {
        }
    }

    _ClearQuery(*) {
        if not IsObject(this._edit) or this._edit.Value = ""
            return
        this._edit.Value := ""
        this._edit.Focus()
    }

    _WindowHeightForTotal(total) {
        rows := total > 0 ? Min(total, this._slotsVisible) : 0
        bodyH := rows > 0 ? rows * this._rowH : Round(LauncherUi.EmptyHeight * this._scale)
        return this._bodyTop + bodyH + Round(4 * this._scale) + this._footerH + this._bottomPad
    }

    _ResizeWindowFor(total) {
        if not IsObject(this._gui)
            return
        rows := total > 0 ? Min(total, this._slotsVisible) : 0
        bodyH := rows > 0 ? rows * this._rowH : Round(LauncherUi.EmptyHeight * this._scale)
        footY := this._bodyTop + bodyH + Round(4 * this._scale)
        newHeight := footY + this._footerH + this._bottomPad
        this._bodyAreaH := bodyH
        this._footY := footY
        if (newHeight = this._height)
            return
        this._height := newHeight
        if this._uiShown {
            this._gui.Move(, , this._width, this._height)
            UiSurface.Round(this._gui.Hwnd, this._width, this._height, Round(12 * this._scale))
        }
        this._footer.Move(, footY)
        this._footBg.Move(, footY - Round(4 * this._scale))
        this._countLabel.Move(, footY)
        if IsObject(this._frameBorder)
            this._frameBorder.Resize(this._width, this._height)
    }

    _HomeRows() {
        out := []
        for group in LauncherCatalog.HomeGroups(this._catalogMap, this._pins, this._recent) {
            if (group["Items"].Length = 0)
                continue
            out.Push(this._HeaderItem(group["Title"], Format(Strings.T("{} 项"), group["Items"].Length)))
            for rowItem in group["Items"]
                out.Push(rowItem)
        }
        return out
    }

    _HeaderItem(title, subtitle) {
        return Map(
            "Id", "__header:" . title, "Kind", "header", "Badge", "",
            "Title", title, "Subtitle", subtitle, "Keywords", [],
            "Stable", false, "Pinned", false, "PinRank", 0, "RecentRank", 0, "Hint", ""
        )
    }

    _IsHeaderAt(index) {
        if (index < 0 or index >= this._results.Length)
            return false
        return this._results[index + 1]["Kind"] = "header"
    }

    _FirstSelectable(startIndex, direction) {
        index := startIndex
        while (index >= 0 and index < this._results.Length) {
            if not this._IsHeaderAt(index)
                return index
            index += direction
        }
        return -1
    }

    _NormalizeSelected() {
        total := this._results.Length
        if (total = 0) {
            this._selected := 0
            return false
        }
        if (this._selected >= 0 and this._selected < total and not this._IsHeaderAt(this._selected))
            return true
        start := Max(0, Min(this._selected, total - 1))
        found := this._FirstSelectable(start, 1)
        if (found < 0)
            found := this._FirstSelectable(start, -1)
        if (found < 0) {
            this._selected := 0
            return false
        }
        this._selected := found
        return true
    }

    _RowIndexAtScreen(screenX, screenY) {
        if not IsObject(this._gui)
            return -1
        WinGetClientPos(&clientX, &clientY, &clientW, &clientH, "ahk_id " . this._gui.Hwnd)
        localY := screenY - clientY
        localX := screenX - clientX
        if (localX < 0 or localX >= clientW)
            return -1
        if (localY < this._bodyTop or localY >= this._bodyTop + this._bodyAreaH)
            return -1
        index := this._scroll + Floor((localY - this._bodyTop) / this._rowH)
        if (index < 0 or index >= this._results.Length)
            return -1
        return index
    }

    _CountSelectable() {
        count := 0
        for rowItem in this._results {
            if (rowItem["Kind"] != "header")
                count += 1
        }
        return count
    }

    _UpdateChrome() {
        count := this._CountSelectable()
        if IsObject(this._countLabel) {
            wantCount := count > 0
            if (this._countLabel.Visible != wantCount)
                this._countLabel.Visible := wantCount
            if (count > 0) {
                countText := Format(Strings.T("{} 项"), count)
                if (this._countLabel.Value != countText)
                    this._countLabel.Value := countText
            }
        }
    }

    _UpdateScrollThumb(total) {
        maxRows := this._slotsVisible
        if (total <= maxRows or total = 0) {
            if this._scrollThumb.Visible
                this._scrollThumb.Visible := false
            return
        }
        trackTop := this._bodyTop + Round(2 * this._scale)
        trackH := this._bodyAreaH - Round(4 * this._scale)
        if (trackH <= 0) {
            if this._scrollThumb.Visible
                this._scrollThumb.Visible := false
            return
        }
        thumbH := Max(Round(this._rowH * 0.5), Round(trackH * maxRows / total))
        maxScroll := total - maxRows
        thumbY := trackTop + Round((trackH - thumbH) * this._scroll / Max(1, maxScroll))
        if (this._scrollThumb.Visible and this._scrollThumbTop = thumbY and this._scrollThumbH = thumbH)
            return
        this._scrollThumb.Move(, thumbY, , thumbH)
        this._scrollThumb.Visible := true
        this._scrollThumbTop := thumbY
        this._scrollThumbH := thumbH
    }

    _UpdateFooter() {
        if not IsObject(this._footer)
            return
        if (this._mode = "chat")
            return
        if (this._mode = "actions")
            footerText := Strings.T("↑↓ 选择动作 · Enter 执行 · Esc 返回")
        else
            footerText := Strings.T("↑↓ 选择 · Enter 执行 · Ctrl+K 更多 · 拖动顶部移动 · Esc 关闭")
        if (this._mode != "actions" and Trim(this._edit.Value) != "" and this._AiEnabled())
            footerText .= " · " . Strings.T("Ctrl+Enter 问 AI")
        if (this._mode != "actions" and IsObject(this._fileIndex)
            and this._fileIndex.State() = "scanning")
            footerText .= " · " . Strings.T("文件索引重建中（上一版结果）")
        if (this._footer.Value != footerText)
            this._footer.Value := footerText
    }

    _OnEditChange(*) {
        if (this._updating or not IsObject(this._gui))
            return
        if (this._mode = "chat") {
            if IsObject(this._aiPopup) and HasProp(this._aiPopup, "_shown")
                and this._aiPopup._shown
                try this._aiPopup._OnComposerChange()
            return
        }
        if (this._mode = "actions")
            this._RefreshActionResults()
        else
            this._RefreshResults()
    }

    _OnEditFocus(*) {
        if (this._mode = "chat" and IsObject(this._aiPopup)
            and HasProp(this._aiPopup, "_shown") and this._aiPopup._shown)
            try this._aiPopup._OnComposerFocus()
    }

    _OnEditLoseFocus(*) {
        if (this._mode = "chat" and IsObject(this._aiPopup)
            and HasProp(this._aiPopup, "_shown") and this._aiPopup._shown)
            try this._aiPopup._OnComposerLoseFocus()
    }

    _RefreshResults() {
        this._headerHoverIndex := -1
        rawQuery := Trim(this._edit.Value)
        fileFilters := LauncherSearch.ParseFileQuery(rawQuery)
        query := rawQuery
        if (rawQuery != "" and fileFilters.HasFilters)
            query := Trim(fileFilters.Text)
        this._matchNotes := Map()
        if (rawQuery = "") {
            this._mode := "home"
            this._results := this._HomeRows()
        } else if (fileFilters.HasFilters and query = "") {
            this._mode := "search"
            this._results := IsObject(this._fileIndex)
                ? this._fileIndex.SearchFiltered(fileFilters, 24, this._recentFiles) : []
        } else {
            this._mode := "search"
            webItem := LauncherTools.WebSearchItem(query, this._config)
            if IsObject(webItem) {
                this._results := [webItem]
            } else {
                searchItems := this._catalogMap["Items"]
                if IsObject(this._fileIndex) {
                    if fileFilters.HasFilters
                        fileItems := this._fileIndex.SearchFiltered(fileFilters, 24, this._recentFiles)
                    else
                        fileItems := this._fileIndex.SearchItems(query)
                    if (fileItems.Length > 0) {
                        withFiles := []
                        for fileItem in fileItems
                            withFiles.Push(fileItem)
                        for rowItem in searchItems
                            withFiles.Push(rowItem)
                        searchItems := withFiles
                    }
                }
                if IsObject(this._clipboardHistory) {
                    clipItems := this._clipboardHistory.SearchItems(query)
                    if (clipItems.Length > 0) {
                        withClips := []
                        for clipItem in clipItems
                            withClips.Push(clipItem)
                        for rowItem in searchItems
                            withClips.Push(rowItem)
                        searchItems := withClips
                    }
                }
                this._results := LauncherSearch.Search(searchItems, query)
                direct := LauncherCatalog.DirectItem(query)
                if IsObject(direct)
                    this._results.InsertAt(1, direct)
                toolItems := LauncherTools.QuickItems(query)
                if (toolItems.Length > 0) {
                    combined := []
                    for item in toolItems
                        combined.Push(item)
                    for rowItem in this._results
                        combined.Push(rowItem)
                    this._results := combined
                }
                for rowItem in this._results {
                    if (rowItem["Kind"] = "tool" or rowItem["Kind"] = "direct"
                        or rowItem["Kind"] = "file" or rowItem["Kind"] = "clip")
                        continue
                    note := LauncherSearch.MatchHint(rowItem, query)
                    if (note != "")
                        this._matchNotes[rowItem["Id"]] := note
                }
            }
        }
        if (this._mode = "search" and this._results.Length = 0 and rawQuery != ""
            and not fileFilters.HasFilters and this._AiEnabled())
            this._AppendAiAskRows(rawQuery)
        this._selected := this._FirstSelectable(0, 1)
        if (this._selected < 0)
            this._selected := 0
        this._scroll := 0
        this._UpdateFooter()
        this._Render()
    }

    _RefreshActionResults() {
        this._headerHoverIndex := -1
        query := Trim(this._edit.Value)
        this._matchNotes := Map()
        filtered := query = "" ? this._actionAll : LauncherSearch.Search(this._actionAll, query)
        if (filtered.Length = 0) {
            this._results := []
        } else {
            rows := [this._HeaderItem(Chr(0x2190) . " " . Strings.T("动作") . " · " . this._actionParent["Title"],
                Format(Strings.T("{} 项"), filtered.Length))]
            for action in filtered
                rows.Push(action)
            this._results := rows
        }
        this._selected := this._FirstSelectable(0, 1)
        if (this._selected < 0)
            this._selected := 0
        this._scroll := 0
        this._UpdateFooter()
        this._Render()
    }

    _Render() {
        if not IsObject(this._gui)
            return
        if (this._mode = "chat")
            return
        if this._useCanvasRows {
            this._RenderCanvas()
            return
        }
        total := this._results.Length
        this._ResizeWindowFor(total)
        this._UpdateChrome()
        if (total = 0) {
            this._selected := 0
            this._scroll := 0
            this._UpdateScrollThumb(0)
            if (this._mode = "actions") {
                emptyText := Strings.T("没有匹配的动作")
                emptyHintText := Strings.T("换个关键词，或按 Esc 返回")
            } else if (Trim(this._edit.Value) = "") {
                emptyText := Strings.T("输入以搜索应用、窗口和命令")
                emptyHintText := Strings.T("可以搜索应用、窗口、Capslock2 命令和 AI 动作")
            } else {
                emptyText := Strings.T("没有匹配项")
                emptyHintText := Strings.T("试试更短的关键词、应用名，或输入 URL / 路径")
            }
            if (this._empty.Value != emptyText)
                this._empty.Value := emptyText
            if (this._emptyHint.Value != emptyHintText)
                this._emptyHint.Value := emptyHintText
            if not this._empty.Visible
                this._empty.Visible := true
            if not this._emptyHint.Visible
                this._emptyHint.Visible := true
            for slot in this._slots {
                for ctrl in [slot["Bg"], slot["Bar"], slot["Badge"], slot["Title"], slot["Subtitle"], slot["Hint"], slot["Icon"]]
                    ctrl.Visible := false
                slot["StateKey"] := ""
                slot["RowKey"] := ""
            }
            return
        }
        if this._empty.Visible
            this._empty.Visible := false
        if this._emptyHint.Visible
            this._emptyHint.Visible := false
        this._NormalizeSelected()
        maxVisible := this._slots.Length
        if (this._selected < this._scroll)
            this._scroll := this._selected
        if (this._selected >= this._scroll + maxVisible)
            this._scroll := this._selected - maxVisible + 1
        this._scroll := Max(0, Min(this._scroll, Max(0, total - maxVisible)))
        loop maxVisible {
            slotIndex := A_Index
            slot := this._slots[slotIndex]
            index := this._scroll + slotIndex - 1
            if (index >= total) {
                this._ClearSlotIcon(slot)
                for ctrl in [slot["Bg"], slot["Bar"], slot["Badge"], slot["Title"], slot["Subtitle"], slot["Hint"], slot["Icon"]]
                    ctrl.Visible := false
                slot["StateKey"] := ""
                slot["RowKey"] := ""
                continue
            }
            rowItem := this._results[index + 1]
            selected := index = this._selected and this._headerHoverIndex < 0
            subtitleValue := rowItem["Subtitle"]
            if (this._matchNotes.Has(rowItem["Id"]))
                subtitleValue .= " · " . this._matchNotes[rowItem["Id"]]
            slot["DisplaySubtitle"] := subtitleValue
            rowKey := rowItem["Kind"] . "|" . rowItem["Id"] . "|" . rowItem["Title"]
                . "|" . subtitleValue . "|" . rowItem["Badge"] . "|" . rowItem["Hint"]
            headerHover := rowItem["Kind"] = "header" and this._mode = "actions"
                and index = this._headerHoverIndex
            stateKey := rowKey . "|" . (selected ? "1" : (headerHover ? "h" : "0"))
            if (slot["StateKey"] = stateKey)
                continue
            if (slot["RowKey"] = rowKey and rowItem["Kind"] != "header") {
                this._PaintSlotSelection(slot, selected)
                slot["StateKey"] := stateKey
                continue
            }
            slot["RowKey"] := rowKey
            slot["StateKey"] := stateKey
            if (rowItem["Kind"] = "header") {
                headerBg := headerHover ? UiTheme.Hover : UiTheme.Bg
                this._ClearSlotIcon(slot)
                slot["Bg"].Visible := true
                slot["Title"].Visible := true
                slot["Subtitle"].Visible := true
                slot["Bar"].Visible := headerHover
                slot["Badge"].Visible := false
                slot["Hint"].Visible := false
                slot["Icon"].Visible := false
                slot["Bg"].Opt("+Background" . headerBg)
                slot["Bar"].Opt("+Background" . UiTheme.Accent)
                slot["Title"].Opt("+Background" . headerBg . " c" . (headerHover ? UiTheme.TextPrimary : UiTheme.TextSecondary))
                slot["Title"].Value := rowItem["Title"]
                slot["Subtitle"].Opt("+Background" . headerBg . " c" . (headerHover ? UiTheme.AiText : UiTheme.TextMuted))
                slot["Subtitle"].Value := subtitleValue
                this._RedrawSlot(slot)
                continue
            }
            slot["Bg"].Visible := true
            slot["Bar"].Visible := true
            slot["Badge"].Visible := true
            slot["Title"].Visible := true
            slot["Subtitle"].Visible := true
            slot["Hint"].Visible := true
            slot["Icon"].Visible := true
            rowBg := selected ? UiTheme.Hover : UiTheme.Bg
            titleValue := rowItem["Title"]
            if rowItem["Pinned"]
                titleValue := Chr(0x2605) . " " . titleValue
            slot["Bg"].Opt("+Background" . rowBg)
            slot["Bar"].Opt("+Background" . (selected ? UiTheme.Accent : UiTheme.Bg))
            slot["Badge"].Opt("+Background" . (selected ? UiTheme.Accent : UiTheme.BadgeBg)
                . " c" . (selected ? UiTheme.OnAccent : UiTheme.BadgeText))
            slot["Badge"].Value := rowItem["Badge"]
            slot["Title"].Opt("+Background" . rowBg . " c" . UiTheme.TextPrimary)
            slot["Title"].Value := titleValue
            slot["Subtitle"].Opt("+Background" . rowBg . " c" . (selected ? UiTheme.AiText : UiTheme.TextMuted))
            slot["Subtitle"].Value := subtitleValue
            slot["Hint"].Opt("+Background" . rowBg . " c" . UiTheme.AiAccent)
            slot["Hint"].Value := rowItem["Hint"]
            hasIcon := this._SetSlotIcon(slot, rowItem)
            slot["Icon"].Visible := hasIcon
            slot["Badge"].Visible := not hasIcon
            this._RedrawSlot(slot)
        }
        this._UpdateScrollThumb(total)
    }

    _RenderCanvas() {
        if not IsObject(this._gui) or not IsObject(this._canvas)
            return
        total := this._results.Length
        this._ResizeWindowFor(total)
        this._UpdateChrome()
        if (total = 0) {
            this._selected := 0
            this._scroll := 0
            this._UpdateScrollThumb(0)
            if (this._mode = "actions") {
                emptyText := Strings.T("没有匹配的动作")
                emptyHintText := Strings.T("换个关键词，或按 Esc 返回")
            } else if (Trim(this._edit.Value) = "") {
                emptyText := Strings.T("输入以搜索应用、窗口和命令")
                emptyHintText := Strings.T("可以搜索应用、窗口、Capslock2 命令和 AI 动作")
            } else {
                emptyText := Strings.T("没有匹配项")
                emptyHintText := Strings.T("试试更短的关键词、应用名，或输入 URL / 路径")
            }
            if (this._empty.Value != emptyText)
                this._empty.Value := emptyText
            if (this._emptyHint.Value != emptyHintText)
                this._emptyHint.Value := emptyHintText
            if not this._empty.Visible
                this._empty.Visible := true
            if not this._emptyHint.Visible
                this._emptyHint.Visible := true
            for slot in this._slots {
                slot["StateKey"] := ""
                slot["RowKey"] := ""
                slot["IconPath"] := ""
                slot["IconShown"] := false
            }
            this._InvalidateCanvas()
            return
        }
        if this._empty.Visible
            this._empty.Visible := false
        if this._emptyHint.Visible
            this._emptyHint.Visible := false
        this._NormalizeSelected()
        maxVisible := this._slotsVisible
        if (this._selected < this._scroll)
            this._scroll := this._selected
        if (this._selected >= this._scroll + maxVisible)
            this._scroll := this._selected - maxVisible + 1
        this._scroll := Max(0, Min(this._scroll, Max(0, total - maxVisible)))
        changedSlots := []
        loop maxVisible {
            slot := this._slots[A_Index]
            index := this._scroll + A_Index - 1
            oldStateKey := slot["StateKey"]
            oldSubtitle := slot.Has("DisplaySubtitle") ? slot["DisplaySubtitle"] : ""
            oldIconPath := slot["IconPath"]
            oldIconShown := slot["IconShown"]
            if (index >= total) {
                slot["StateKey"] := ""
                slot["RowKey"] := ""
                slot["IconPath"] := ""
                slot["IconShown"] := false
                if (oldStateKey != "" or oldIconPath != "" or oldIconShown)
                    changedSlots.Push(A_Index)
                continue
            }
            rowItem := this._results[index + 1]
            subtitleValue := rowItem["Subtitle"]
            if (this._matchNotes.Has(rowItem["Id"]))
                subtitleValue .= " · " . this._matchNotes[rowItem["Id"]]
            rowKey := rowItem["Kind"] . "|" . rowItem["Id"] . "|" . rowItem["Title"]
                . "|" . subtitleValue . "|" . rowItem["Badge"] . "|" . rowItem["Hint"]
            headerHover := rowItem["Kind"] = "header" and this._mode = "actions"
                and index = this._headerHoverIndex
            selectedVisual := index = this._selected and this._headerHoverIndex < 0
            slot["StateKey"] := rowKey . "|" . (selectedVisual ? "1" : (headerHover ? "h" : "0"))
            slot["RowKey"] := rowKey
            slot["DisplaySubtitle"] := subtitleValue
            iconSource := this._CanvasIconSource(rowItem)
            slot["IconPath"] := iconSource
            slot["IconShown"] := iconSource != ""
                and this._CanvasIconHandle(iconSource, slot["IconSize"]) != 0
            if (slot["StateKey"] != oldStateKey or subtitleValue != oldSubtitle
                or iconSource != oldIconPath or slot["IconShown"] != oldIconShown)
                changedSlots.Push(A_Index)
        }
        this._UpdateScrollThumb(total)
        this._InvalidateCanvasRows(changedSlots)
    }

    _InvalidateCanvas() {
        if (this._canvasPaintOn and this._canvasHwnd)
            try DllCall("RedrawWindow", "Ptr", this._canvasHwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0101)
    }

    _InvalidateCanvasRows(slotIndexes) {
        if (not this._canvasPaintOn or not this._canvasHwnd or slotIndexes.Length = 0)
            return
        for slotIndex in slotIndexes {
            rect := Buffer(16, 0)
            top := (slotIndex - 1) * this._rowH
            NumPut("Int", 0, rect, 0)
            NumPut("Int", top, rect, 4)
            NumPut("Int", this._width, rect, 8)
            NumPut("Int", top + this._rowH, rect, 12)
            DllCall("user32\InvalidateRect", "Ptr", this._canvasHwnd, "Ptr", rect.Ptr, "Int", 0)
        }
        DllCall("user32\UpdateWindow", "Ptr", this._canvasHwnd)
    }

    _CanvasIconSource(rowItem) {
        if rowItem.Has("ExePath") and rowItem["ExePath"] != ""
            return rowItem["ExePath"]
        if rowItem.Has("IconPath") and rowItem["IconPath"] != ""
            return rowItem["IconPath"]
        return ""
    }

    _CanvasIconHandle(source, size) {
        if (source = "")
            return 0
        key := StrLower(source) . "|" . size
        if this._canvasIcons.Has(key)
            return this._canvasIcons[key]
        hIcon := LauncherUi._ExtractIcon(source, size)
        this._canvasIcons[key] := hIcon
        return hIcon
    }

    _CanvasWindowProc(hwnd, msg, wParam, lParam) {
        if (msg = 0x000F) {
            if (this._canvasPaintOn and hwnd = this._canvasHwnd)
                this._CanvasPaint(hwnd)
            return 0
        }
        if (msg = 0x0014 and hwnd = this._canvasHwnd)
            return 1
        if ((msg = 0x0201 or msg = 0x0202) and hwnd = this._canvasHwnd) {
            if (msg = 0x0201 and this._useCanvasRows) {
                y := (lParam >> 16) & 0xFFFF
                if (y >= 0 and y < this._slotsVisible * this._rowH)
                    this._ClickIndex(this._scroll + y // this._rowH)
            }
            return 0
        }
        return DllCall("user32\CallWindowProcW", "Ptr", this._canvasOldProc, "Ptr", hwnd,
            "UInt", msg, "UPtr", wParam, "Ptr", lParam, "Ptr")
    }

    _CanvasPaint(hwnd) {
        if (not this._canvasPaintOn or hwnd != this._canvasHwnd or not IsObject(this._gui))
            return
        rect := Buffer(16, 0)
        DllCall("user32\GetClientRect", "Ptr", hwnd, "Ptr", rect.Ptr)
        w := NumGet(rect, 8, "Int")
        h := NumGet(rect, 12, "Int")
        clipRect := Buffer(16, 0)
        hasUpdate := DllCall("user32\GetUpdateRect", "Ptr", hwnd, "Ptr", clipRect.Ptr, "Int", 0)
        clipTop := hasUpdate ? Max(0, NumGet(clipRect, 4, "Int")) : 0
        clipBottom := hasUpdate ? Min(h, NumGet(clipRect, 12, "Int")) : h
        this._canvasLastClipTop := clipTop
        this._canvasLastClipBottom := clipBottom
        this._canvasLastClipType := hasUpdate ? 2 : 1
        ps := Buffer(72, 0)
        hdc := DllCall("user32\BeginPaint", "Ptr", hwnd, "Ptr", ps.Ptr, "Ptr")
        if not hdc
            return 0
        paintStart := LauncherQpc()
        mem := DllCall("gdi32\CreateCompatibleDC", "Ptr", hdc, "Ptr")
        bmp := DllCall("gdi32\CreateCompatibleBitmap", "Ptr", hdc, "Int", w, "Int", h, "Ptr")
        oldBmp := DllCall("gdi32\SelectObject", "Ptr", mem, "Ptr", bmp, "Ptr")
        this._CanvasDrawSurface(mem, w, h, clipTop, clipBottom)
        DllCall("gdi32\BitBlt", "Ptr", hdc, "Int", 0, "Int", 0, "Int", w, "Int", h,
            "Ptr", mem, "Int", 0, "Int", 0, "UInt", 0x00CC0020)
        DllCall("gdi32\SelectObject", "Ptr", mem, "Ptr", oldBmp, "Ptr")
        DllCall("gdi32\DeleteObject", "Ptr", bmp)
        DllCall("gdi32\DeleteDC", "Ptr", mem)
        DllCall("user32\EndPaint", "Ptr", hwnd, "Ptr", ps.Ptr)
        this._canvasPaintTicks += LauncherQpc() - paintStart
        this._canvasPaintCount += 1
        return 0
    }

    _CanvasDrawSurface(hdc, width, height, clipTop := 0, clipBottom := 0) {
        if (clipBottom <= 0)
            clipBottom := height
        LauncherCanvasFill(hdc, 0, clipTop, width, clipBottom, UiTheme.Bg)
        visible := Min(this._slotsVisible, Max(0, this._results.Length - this._scroll))
        firstSlot := Max(1, clipTop // this._rowH + 1)
        lastSlot := Min(visible, (clipBottom - 1) // this._rowH + 1)
        if (lastSlot < firstSlot)
            return
        loop lastSlot - firstSlot + 1 {
            slotIndex := firstSlot + A_Index - 1
            index := this._scroll + slotIndex - 1
            rowItem := this._results[index + 1]
            this._CanvasDrawRow(hdc, index, rowItem, (slotIndex - 1) * this._rowH, width)
        }
    }

    _CanvasDrawRow(hdc, index, rowItem, top, width) {
        scale := this._scale
        rowH := this._rowH
        pad := this._pad
        titleX := pad + Round(30 * scale) + Round(10 * scale)
        hintW := Round(116 * scale)
        hintX := width - pad - hintW
        titleW := Max(Round(80 * scale), hintX - titleX - Round(8 * scale))
        subtitleValue := rowItem["Subtitle"]
        if (this._matchNotes.Has(rowItem["Id"]))
            subtitleValue .= " · " . this._matchNotes[rowItem["Id"]]
        if (rowItem["Kind"] = "header") {
            headerHover := this._mode = "actions" and index = this._headerHoverIndex
            headerBg := headerHover ? UiTheme.Hover : UiTheme.Bg
            LauncherCanvasFill(hdc, 0, top, width, top + rowH, headerBg)
            if headerHover
                LauncherCanvasFill(hdc, 0, top, Round(3 * scale), top + rowH, UiTheme.Accent)
            LauncherCanvasText(hdc, rowItem["Title"], titleX, top + Round(3 * scale), titleW,
                Round(22 * scale), this._canvasTitleFont, 0x00008824,
                headerHover ? UiTheme.TextPrimary : UiTheme.TextSecondary)
            LauncherCanvasText(hdc, subtitleValue, titleX, top + Round(24 * scale), titleW,
                Round(18 * scale), this._canvasSmallFont, 0x00008824,
                headerHover ? UiTheme.AiText : UiTheme.TextMuted)
            return
        }
        selected := index = this._selected and this._headerHoverIndex < 0
        rowBg := selected ? UiTheme.Hover : UiTheme.Bg
        LauncherCanvasFill(hdc, 0, top, width, top + rowH, rowBg)
        if selected
            LauncherCanvasFill(hdc, 0, top, Round(3 * scale), top + rowH, UiTheme.Accent)

        badgeW := Round(30 * scale)
        badgeH := Round(30 * scale)
        iconSize := Round(24 * scale)
        iconX := pad + (badgeW - iconSize) // 2
        iconY := top + (rowH - iconSize) // 2
        slotIndex := index - this._scroll + 1
        slot := (slotIndex >= 1 and slotIndex <= this._slotsVisible) ? this._slots[slotIndex] : ""
        source := IsObject(slot) ? slot["IconPath"] : ""
        hIcon := (IsObject(slot) and slot["IconShown"]) ? this._CanvasIconHandle(source, iconSize) : 0
        if hIcon {
            DllCall("user32\DrawIconEx", "Ptr", hdc, "Int", iconX, "Int", iconY,
                "Ptr", hIcon, "Int", iconSize, "Int", iconSize, "UInt", 0, "Ptr", 0, "UInt", 3)
        } else if (rowItem["Badge"] != "") {
            LauncherCanvasRoundFill(hdc, pad, top + (rowH - badgeH) // 2, pad + badgeW,
                top + (rowH + badgeH) // 2, Round(6 * scale),
                selected ? UiTheme.Accent : UiTheme.BadgeBg)
            LauncherCanvasText(hdc, rowItem["Badge"], pad, top + (rowH - badgeH) // 2,
                badgeW, badgeH, this._canvasBadgeFont, 0x00008825,
                selected ? UiTheme.OnAccent : UiTheme.BadgeText)
        }

        titleValue := rowItem["Title"]
        if rowItem["Pinned"]
            titleValue := Chr(0x2605) . " " . titleValue
        LauncherCanvasText(hdc, titleValue, titleX, top + Round(3 * scale), titleW,
            Round(22 * scale), this._canvasTitleFont, 0x00008824, UiTheme.TextPrimary)
        LauncherCanvasText(hdc, subtitleValue, titleX, top + Round(24 * scale), titleW,
            Round(18 * scale), this._canvasSmallFont, 0x00008824,
            selected ? UiTheme.AiText : UiTheme.TextMuted)
        LauncherCanvasText(hdc, rowItem["Hint"], hintX, top + Round(3 * scale), hintW,
            Round(20 * scale), this._canvasSmallFont, 0x00008826, UiTheme.AiAccent)
    }

    _PaintSlotSelection(slot, selected) {
        rowBg := selected ? UiTheme.Hover : UiTheme.Bg
        slot["Bg"].Opt("+Background" . rowBg)
        slot["Bar"].Opt("+Background" . (selected ? UiTheme.Accent : UiTheme.Bg))
        slot["Badge"].Opt("+Background" . (selected ? UiTheme.Accent : UiTheme.BadgeBg)
            . " c" . (selected ? UiTheme.OnAccent : UiTheme.BadgeText))
        slot["Title"].Opt("+Background" . rowBg . " c" . UiTheme.TextPrimary)
        slot["Subtitle"].Opt("+Background" . rowBg . " c" . (selected ? UiTheme.AiText : UiTheme.TextMuted))
        slot["Hint"].Opt("+Background" . rowBg . " c" . UiTheme.AiAccent)
        ; Selection changes colors; the icon still has to be repainted with the
        ; row, otherwise the transparent HICON disappears on the new highlight.
        this._RedrawSlot(slot)
    }

    _RedrawSlot(slot) {
        for ctrl in this._SlotControls(slot) {
            if ctrl.Visible
                this._RedrawControl(ctrl.Hwnd)
        }
    }

    _SlotControls(slot) {
        ; The icon must be invalidated too: when a scrolled slot changes from a
        ; no-icon row (or a different app) to an icon row, a new HICON value is
        ; set while the Picture control may still hold its previous paint.
        return [slot["Bg"], slot["Bar"], slot["Badge"], slot["Title"], slot["Subtitle"], slot["Hint"], slot["Icon"]]
    }

    _RedrawControl(hwnd) {
        ; RDW_INVALIDATE | RDW_UPDATENOW. The slot controls paint their own
        ; opaque background; erasing before every tiny hover repaint is what
        ; produced the bright flash instead of a single-color change.
        if hwnd
            try DllCall("user32\RedrawWindow", "Ptr", hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0101)
    }

    _SetSlotIcon(slot, rowItem) {
        iconSource := ""
        if rowItem.Has("ExePath") and rowItem["ExePath"] != "" and FileExist(rowItem["ExePath"])
            iconSource := rowItem["ExePath"]
        if (iconSource = "" and rowItem.Has("IconPath") and rowItem["IconPath"] != ""
            and FileExist(rowItem["IconPath"]))
            iconSource := rowItem["IconPath"]
        if (iconSource = "") {
            this._ClearSlotIcon(slot)
            return false
        }
        if (slot["IconPath"] = iconSource)
            return slot["IconShown"]
        this._ClearSlotIcon(slot)
        if rowItem.Has("IconPath") and iconSource = rowItem["IconPath"]
            hIcon := LauncherUi._ExtractFileIcon(iconSource, slot["IconSize"])
        else
            hIcon := LauncherUi._ExtractIcon(iconSource, slot["IconSize"])
        if not hIcon
            return false
        try {
            slot["Icon"].Value := "HICON:*" . hIcon
            slot["IconPath"] := iconSource
            slot["IconShown"] := true
            return true
        } catch {
            try DllCall("user32\DestroyIcon", "Ptr", hIcon)
            return false
        }
    }

    _ClearSlotIcon(slot) {
        if (slot["IconPath"] != "") {
            try slot["Icon"].Value := ""
        }
        slot["IconPath"] := ""
        slot["IconShown"] := false
    }

    static _ExtractIcon(pathValue, size) {
        hIcon := 0
        try count := DllCall("user32\PrivateExtractIconsW", "wstr", pathValue, "Int", 0,
            "Int", size, "Int", size, "Ptr*", &hIcon, "Ptr", 0, "UInt", 1, "UInt", 0, "UInt")
        catch
            count := 0
        if (count > 0 and hIcon)
            return hIcon
        if hIcon {
            try DllCall("user32\DestroyIcon", "Ptr", hIcon)
            hIcon := 0
        }
        try {
            sfi := Buffer(1024, 0)
            ok := DllCall("shell32\SHGetFileInfoW", "wstr", pathValue, "UInt", 0,
                "Ptr", sfi.Ptr, "UInt", sfi.Size, "UInt", 0x100, "UPtr")
            if ok
                return NumGet(sfi, 0, "Ptr")
        } catch {
        }
        return 0
    }

    static _ExtractFileIcon(pathValue, size) {
        key := StrLower(pathValue) . "|" . size
        if LauncherUi._iconCache.Has(key)
            return LauncherUi._iconCache[key]
        icon := LauncherUi._ExtractIcon(pathValue, size)
        if icon and LauncherUi._iconCache.Count < 256
            LauncherUi._iconCache[key] := icon
        return icon
    }

    _ClickSlot(slotNumber, *) {
        this._ClickIndex(this._scroll + slotNumber - 1)
    }

    _ClickIndex(index) {
        if not IsObject(this._gui)
            return
        if (index < 0 or index >= this._results.Length)
            return
        if (this._IsHeaderAt(index)) {
            if (this._mode = "actions")
                this._tasks.Once(this._LeaveActions.Bind(this))
            return
        }
        this._headerHoverIndex := -1
        this._selected := index
        this._Render()
        if (A_TickCount - this._lastClickTick < 250)
            return
        this._lastClickTick := A_TickCount
        this._tasks.Once(this._ActivateSelected.Bind(this))
    }

    _Wheel(direction, *) {
        if not IsObject(this._gui) or this._mode = "chat"
            return
        this._Move(direction * 3)
    }

    _Move(delta) {
        if not IsObject(this._gui) or this._results.Length = 0
            return
        this._headerHoverIndex := -1
        this._NormalizeSelected()
        direction := delta > 0 ? 1 : -1
        target := this._selected
        loop Abs(delta) {
            next := target + direction
            while (next >= 0 and next < this._results.Length and this._IsHeaderAt(next))
                next += direction
            if (next < 0 or next >= this._results.Length)
                break
            target := next
        }
        this._selected := target
        this._Render()
    }

    _Page(direction) {
        if not IsObject(this._gui) or this._results.Length = 0
            return
        this._Move(direction * Max(1, this._slotsVisible - 1))
    }

    _OnKeyDown(wParam, lParam, msg, hwnd) {
        if not this._msgOn or not IsObject(this._edit) or hwnd != this._edit.Hwnd
            return
        if (this._mode = "chat")
            return
        if LauncherUi._IsComposing(hwnd)
            return
        if (wParam = 0x26) {
            this._tasks.Once(this._Move.Bind(this, -1))
            return 0
        }
        if (wParam = 0x28) {
            this._tasks.Once(this._Move.Bind(this, 1))
            return 0
        }
        if (wParam = 0x21) {
            this._tasks.Once(this._Page.Bind(this, -1))
            return 0
        }
        if (wParam = 0x22) {
            this._tasks.Once(this._Page.Bind(this, 1))
            return 0
        }
        if (wParam = 0x0D) {
            if this._IsAskAiShortcut(GetKeyState("Ctrl", "P"),
                GetKeyState("Shift", "P"), GetKeyState("Alt", "P")) {
                this._tasks.Once(this._AskAiQuery.Bind(this, true))
                return 0
            }
            this._tasks.Once(this._ActivateSelected.Bind(this))
            return 0
        }
        if (wParam = 0x1B) {
            this._tasks.Once(this._OnEscape.Bind(this))
            return 0
        }
        if (wParam = 0x4B and GetKeyState("Ctrl", "P") and not GetKeyState("Alt", "P")) {
            if (this._mode != "actions")
                this._tasks.Once(this._EnterActions.Bind(this))
            return 0
        }
    }

    _OnContextMenu(wParam, lParam, msg, hwnd) {
        if not IsObject(this._gui)
            return
        if (this._mode = "chat")
            return 0
        if IsObject(this._edit) and hwnd = this._edit.Hwnd
            return
        if (this._mode = "actions")
            return 0
        point := Buffer(8, 0)
        NumPut("Int", lParam & 0xFFFF, point, 0)
        NumPut("Int", (lParam >> 16) & 0xFFFF, point, 4)
        if DllCall("user32\ClientToScreen", "Ptr", hwnd, "Ptr", point.Ptr) {
            mouseX := NumGet(point, 0, "Int")
            mouseY := NumGet(point, 4, "Int")
        } else {
            UiPlacement.Cursor(&mouseX, &mouseY)
        }
        index := this._RowIndexAtScreen(mouseX, mouseY)
        if (index < 0 or this._IsHeaderAt(index))
            return 0
        this._selected := index
        this._Render()
        this._tasks.After("launcher.actionOpen", 10, this._EnterActions.Bind(this))
        return 0
    }

    _OnExitSizeMove(wParam, lParam, msg, hwnd) {
        if not IsObject(this._gui) or hwnd != this._gui.Hwnd
            return
        this._gui.GetPos(&winX, &winY, &winW, &winH)
        this._placedX := winX
        this._placedY := winY
        if (this._mode = "chat") {
            this._height := winH
            this._chatBottom := winY + winH
            if IsObject(this._aiPopup)
                try this._chatInputTop := winY + this._aiPopup._composerY
            mon := this._MonitorForWindow(this._gui.Hwnd)
            MonitorGetWorkArea(mon, &monLeft, &monTop, &monRight, &monBottom)
            this._chatWorkTop := monTop
            this._chatWorkBottom := monBottom
            if IsObject(this._aiPopup) {
                this._aiPopup._workLeft := monLeft
                this._aiPopup._workTop := monTop
                this._aiPopup._workRight := monRight
                this._aiPopup._workBottom := monBottom
            }
        }
        this._savedPlacementUsed := true
        this._manualPosition := Json.Stringify([winX, winY])
        this._PersistState()
    }

    _OnEscape() {
        if (this._mode = "chat") {
            if IsObject(this._aiPopup) {
                if this._chatFadeMode {
                    ; The handoff is still creating or fading in the first view.
                    ; Remember Esc and run it only after the transition finishes;
                    ; closing re-entrantly would destroy the window mid-Show.
                    this._chatEscPending := true
                    return
                }
                try this._aiPopup._OnEsc()
            }
        } else if (this._mode = "actions")
            this._LeaveActions()
        else
            this._Close(true)
    }

    _EnterActions() {
        if not IsObject(this._gui) or this._results.Length = 0 or this._mode = "actions"
            return
        this._NormalizeSelected()
        rowItem := this._results[this._selected + 1]
        if (rowItem["Kind"] = "header")
            return
        actionList := this._BuildActions(rowItem)
        if (actionList.Length = 0) {
            this._reporter.Info(Strings.T("这个条目没有更多动作"))
            return
        }
        this._actionParent := rowItem
        this._actionReturnQuery := this._edit.Value
        this._actionReturnSelected := this._selected
        this._actionReturnScroll := this._scroll
        this._actionReturnMode := this._mode
        this._actionAll := actionList
        this._mode := "actions"
        this._headerHoverIndex := -1
        this._updating := true
        this._edit.Value := ""
        this._updating := false
        this._SetCue(Strings.T("筛选动作…"))
        this._UpdateFooter()
        this._RefreshActionResults()
        this._edit.Focus()
    }

    _LeaveActions() {
        if not IsObject(this._edit)
            return
        savedQuery := this._actionReturnQuery
        savedSelected := this._actionReturnSelected
        savedScroll := this._actionReturnScroll
        this._mode := this._actionReturnMode
        this._actionParent := ""
        this._headerHoverIndex := -1
        this._updating := true
        this._edit.Value := savedQuery
        this._updating := false
        this._SetCue(Strings.T("搜索应用、窗口、命令或动作…"))
        this._RefreshResults()
        if (savedSelected >= 0 and savedSelected < this._results.Length and not this._IsHeaderAt(savedSelected))
            this._selected := savedSelected
        this._scroll := savedScroll
        this._Render()
        this._edit.Focus()
    }

    _ActionItem(title, subtitle, badge, callback) {
        return Map(
            "Id", "action:" . title, "Kind", "action", "Badge", badge,
            "Title", title, "Subtitle", subtitle, "Keywords", [],
            "Stable", false, "Pinned", false, "RecentRank", 0, "Hint", "",
            "Callback", callback
        )
    }

    _BuildActions(rowItem) {
        actions := []
        if (rowItem["Kind"] = "tool") {
            if rowItem.Has("CopyText")
                actions.Push(this._ActionItem(Strings.T("复制结果"), rowItem["Title"], Strings.T("复制"),
                    this._CopyText.Bind(this, rowItem["CopyText"])))
            if rowItem.Has("ExtraCopyActions") {
                for copyAction in rowItem["ExtraCopyActions"]
                    actions.Push(this._ActionItem(copyAction["Title"], rowItem["Title"], copyAction["Badge"],
                        this._CopyText.Bind(this, copyAction["CopyText"])))
            }
            return actions
        }
        if (rowItem["Kind"] = "direct" and rowItem.Has("DirectKind")
            and rowItem["DirectKind"] = "websearch") {
            actions.Push(this._ActionItem(Strings.T("复制搜索链接"), rowItem["Title"], Strings.T("复制"),
                this._CopyText.Bind(this, rowItem["OpenTarget"])))
            return actions
        }
        if (rowItem["Kind"] = "snippet")
            actions.Push(this._ActionItem(Strings.T("复制片段"), rowItem["Title"], Strings.T("复制"),
                this._CopySnippetText.Bind(this, rowItem)))
        if (rowItem["Kind"] = "file") {
            actions.Push(this._ActionItem(Strings.T("打开所在位置"), rowItem["Title"], Strings.T("文件"),
                this._RevealFile.Bind(this, rowItem)))
            actions.Push(this._ActionItem(Strings.T("复制路径"), rowItem["FullPath"], Strings.T("复制"),
                this._CopyText.Bind(this, rowItem["FullPath"])))
            return actions
        }
        if (rowItem["Kind"] = "clip") {
            isFavorite := rowItem.Has("Favorite") and rowItem["Favorite"]
            favoriteTitle := isFavorite ? Strings.T("取消收藏") : Strings.T("收藏")
            actions.Push(this._ActionItem(favoriteTitle, rowItem["Title"], Strings.T("收藏"),
                this._ToggleClipFavorite.Bind(this, rowItem)))
            actions.Push(this._ActionItem(Strings.T("复制文本"), rowItem["Title"], Strings.T("复制"),
                this._CopyText.Bind(this, rowItem["ClipText"])))
            actions.Push(this._ActionItem(Strings.T("粘贴到来源窗口"), rowItem["Title"], Strings.T("粘贴"),
                this._PasteClipToSource.Bind(this, rowItem, this._prevHwnd, this._prevPid)))
            actions.Push(this._ActionItem(Strings.T("删除此条"), rowItem["Title"], Strings.T("删除"),
                this._RemoveClipItem.Bind(this, rowItem)))
            return actions
        }
        if rowItem["Stable"] {
            title := rowItem["Pinned"] ? Strings.T("取消固定到首页") : Strings.T("固定到首页")
            actions.Push(this._ActionItem(title, rowItem["Title"], Chr(0x2605), this._TogglePin.Bind(this, rowItem)))
        }
        pinIndex := this._FindPinIndex(rowItem)
        if (pinIndex > 1)
            actions.Push(this._ActionItem(Strings.T("上移固定项"), rowItem["Title"], Chr(0x2191),
                this._MovePinned.Bind(this, rowItem, -1)))
        if (pinIndex > 0 and pinIndex < this._pins.Length)
            actions.Push(this._ActionItem(Strings.T("下移固定项"), rowItem["Title"], Chr(0x2193),
                this._MovePinned.Bind(this, rowItem, 1)))
        if (rowItem["Stable"] and rowItem["RecentRank"] > 0 and not rowItem["Pinned"])
            actions.Push(this._ActionItem(Strings.T("从最近使用中移除"), rowItem["Title"],
                Chr(0x2212), this._RemoveRecent.Bind(this, rowItem)))
        if (rowItem["Kind"] = "app") {
            if (rowItem.Has("WindowHwnd") and rowItem["WindowHwnd"] and rowItem["CanLaunchNew"])
                actions.Push(this._ActionItem(Strings.T("打开新窗口"), rowItem["Title"], Strings.T("应用"),
                    this._LaunchApp.Bind(this, rowItem, false)))
            if (rowItem["CanAdmin"])
                actions.Push(this._ActionItem(Strings.T("以管理员身份运行"), rowItem["Title"], Strings.T("应用"),
                    this._LaunchApp.Bind(this, rowItem, true)))
            if (rowItem["CanReveal"])
                actions.Push(this._ActionItem(Strings.T("打开文件所在位置"), rowItem["ExePath"], Strings.T("应用"),
                    this._RevealApp.Bind(this, rowItem)))
        } else if (rowItem["Kind"] = "window") {
            actions.Push(this._ActionItem(Strings.T("切换窗口置顶"), rowItem["Title"], Strings.T("窗口"),
                this._ToggleTopWindow.Bind(this, rowItem)))
            actions.Push(this._ActionItem(Strings.T("最小化窗口"), rowItem["Title"], Strings.T("窗口"),
                this._MinimizeWindow.Bind(this, rowItem)))
            maxLabel := Strings.T("最大化窗口")
            try {
                if WinGetMinMax(rowItem["Hwnd"]) = 1
                    maxLabel := Strings.T("还原窗口")
            } catch {
            }
            actions.Push(this._ActionItem(maxLabel, rowItem["Title"], Strings.T("窗口"),
                this._ToggleMaximizeWindow.Bind(this, rowItem)))
            monitorCount := 1
            try monitorCount := MonitorGetCount()
            catch
                monitorCount := 1
            if (monitorCount > 1) {
                loop monitorCount
                    actions.Push(this._ActionItem(Format(Strings.T("移到显示器 {}"), A_Index),
                        rowItem["Title"], Strings.T("窗口"),
                        this._MoveWindowToMonitor.Bind(this, rowItem, A_Index)))
            }
            actions.Push(this._ActionItem(Strings.T("关闭窗口"), rowItem["Title"], Strings.T("窗口"),
                this._CloseWindow.Bind(this, rowItem)))
            actions.Push(this._ActionItem(Strings.T("复制窗口标题"), rowItem["Title"], Strings.T("窗口"),
                this._CopyWindowTitle.Bind(this, rowItem)))
        } else if (rowItem["Kind"] = "managed") {
            if (rowItem["HasOpenUI"])
                actions.Push(this._ActionItem(Strings.T("打开托管界面"), rowItem["Title"], Strings.T("托管"),
                    this._OpenManagedUi.Bind(this, rowItem)))
            actions.Push(this._ActionItem(Strings.T("打开后台托管面板"), rowItem["Title"], Strings.T("托管"),
                this._OpenManagedPanel.Bind(this)))
        }
        return actions
    }

    _ActivateSelected() {
        if not IsObject(this._gui)
            return
        if (this._results.Length = 0)
            return
        chosen := this._results[this._selected + 1]
        if (chosen["Kind"] = "header")
            return
        if (this._mode = "actions") {
            callback := chosen["Callback"]
            this._Close(false)
            if IsObject(callback)
                try callback.Call()
                catch as e
                    this._reporter.Error(Format(Strings.T("启动器动作失败：{}"), e.Message), "launcher")
            return
        }

        if (chosen["Kind"] = "ai" and chosen.Has("AiPrompt") and this._CanEmbedAiChat()) {
            webOverride := (chosen.Has("AiWebSearchExplicit") and chosen.Has("AiWebSearch"))
                ? chosen["AiWebSearch"] : -1
            this._StartLauncherChat(chosen["AiPrompt"], chosen["AiPromptSend"], webOverride)
            return
        }
        sourceHwnd := this._prevHwnd
        sourcePid := this._prevPid
        if (chosen["Stable"])
            this._Remember(chosen)
        this._Close(false)
        this._ActivateRow(chosen, sourceHwnd, sourcePid)
    }

    ; Execute a launcher row. The caller is responsible for closing any open
    ; launcher UI first; PalettePin uses this with the current foreground window
    ; as the source so a shortcut has the same effect as Enter on the row.
    _ActivateRow(chosen, sourceHwnd := 0, sourcePid := 0) {
        kind := chosen["Kind"]

        if (kind = "window" or kind = "quick") {
            hwnd := chosen["Hwnd"]
            if (kind = "quick") {
                try this._window.QWindowToggle(chosen["QuickIndex"])
            } else {
                this._ActivateWindow(hwnd)
            }
            return
        }
        if (kind = "named") {
            switchName := chosen["SwitchName"]
            try this._window.ActivateOrLaunch(this._config.GetRaw("Switch", switchName))
            catch as e
                this._reporter.Error(Format(Strings.T("启动失败：{}"), e.Message), "launcher")
            return
        }
        if (kind = "app") {
            if (chosen.Has("WindowHwnd") and chosen["WindowHwnd"] and WinExist("ahk_id " . chosen["WindowHwnd"]))
                this._ActivateWindow(chosen["WindowHwnd"])
            else
                this._LaunchApp(chosen, false)
            return
        }
        if (kind = "direct") {
            target := chosen["OpenTarget"]
            try Run(target)
            catch as e
                this._reporter.Error(Format(Strings.T("打开失败：{}"), e.Message), "launcher")
            return
        }
        if (kind = "file") {
            path := chosen["FullPath"]
            this._RememberFile(path)
            try Run('"' . path . '"')
            catch as e
                this._reporter.Error(Format(Strings.T("打开失败：{}"), e.Message), "launcher")
            return
        }

        ; Commands, AI actions, managed processes and keymap bindings need the
        ; original window focused again before the existing adapter runs.
        this._RestoreSource(sourceHwnd)
        this._tasks.After("launcher.after", 30, this._AfterCloseAction.Bind(this, chosen, sourceHwnd, sourcePid))
    }

    ; Run the Nth currently available pinned item without opening the palette.
    ; Missing/disabled pins are skipped just as they are in the Home pinned group.
    ActivatePinnedSlot(slot) {
        if not RegExMatch(Trim("" . slot), "^\d+$")
            return false
        index := Integer(slot)
        if (index < 1)
            return false
        pins := LauncherCatalog.DecodeIds(this._config.Get("Palette", "Pinned"))
        recents := LauncherCatalog.DecodeIds(this._config.Get("Palette", "Recent"))
        catalog := LauncherCatalog(this._commands, this._config, this._window,
            this._keymap, this._managed, this._ai, this._input, pins, recents)
        resultMap := catalog.Build(LauncherUi.AppsCached(this._appCachePath), this._window.ActiveExe())
        byId := resultMap["ById"]
        pinnedItems := []
        seen := Map()
        for pinId in pins {
            if byId.Has(pinId) and not seen.Has(pinId) {
                seen[pinId] := true
                pinnedItems.Push(byId[pinId])
            }
        }
        if (index > pinnedItems.Length)
            return false
        chosen := pinnedItems[index]
        if chosen["Stable"]
            this._Remember(chosen)
        sourceHwnd := 0
        sourcePid := 0
        try sourceHwnd := this._window.ActiveHwnd()
        catch
            sourceHwnd := 0
        try sourcePid := this._window.PidOf(sourceHwnd)
        catch
            sourcePid := 0
        this._ActivateRow(chosen, sourceHwnd, sourcePid)
        return true
    }

    _RememberFile(path) {
        if (path = "")
            return
        lowerPath := StrLower(path)
        updated := [path]
        for existing in this._recentFiles {
            if (StrLower(existing) != lowerPath and updated.Length < 32)
                updated.Push(existing)
        }
        this._recentFiles := updated
    }

    _AiEnabled() {
        try return IsObject(this._ai) and this._ai.Enabled()
        catch
            return false
    }

    _IsAskAiShortcut(ctrlDown, shiftDown, altDown) {
        if (this._mode = "actions" or this._mode = "chat"
            or Trim(this._edit.Value) = "" or not this._AiEnabled())
            return false
        return ctrlDown and not shiftDown and not altDown
    }

    _AppendAiAskRows(query) {
        supportsWeb := false
        try supportsWeb := this._ai.SupportsWebSearch()
        if not supportsWeb {
            this._results.Push(this._AiAskRow(query))
            return
        }
        defaultWeb := true
        try defaultWeb := this._config.Get("AI", "WebSearch") ? true : false
        this._results.Push(this._AiAskRow(query, defaultWeb, true))
        this._results.Push(this._AiAskRow(query, not defaultWeb, false))
    }

    _AiAskRow(query, webMode := -1, isDefault := false) {
        title := ""
        id := ""
        if (webMode = -1) {
            title := Format(Strings.T("问 AI：{}"), TextUtil.Truncate(query, 96))
            id := "aiask:" . StrLower(query)
        } else {
            if isDefault
                title := webMode
                    ? Format(Strings.T("问 AI（联网·默认）：{}"), TextUtil.Truncate(query, 96))
                    : Format(Strings.T("问 AI（不联网·默认）：{}"), TextUtil.Truncate(query, 96))
            else
                title := webMode
                    ? Format(Strings.T("问 AI（联网）：{}"), TextUtil.Truncate(query, 96))
                    : Format(Strings.T("问 AI（不联网）：{}"), TextUtil.Truncate(query, 96))
            id := "aiask:" . (webMode ? "web:" : "plain:") . StrLower(query)
        }
        rowItem := this._catalog._BaseItem(id, "ai", "AI", title,
            Strings.T("AI 小助手 · Enter 直接发送"), [])
        rowItem["Stable"] := false
        rowItem["Hint"] := "Enter"
        rowItem["AiAssistant"] := true
        rowItem["AiPrompt"] := query
        rowItem["AiPromptSend"] := true
        if (webMode != -1)
            rowItem["AiWebSearch"] := webMode ? true : false
        if (webMode != -1 and not isDefault)
            rowItem["AiWebSearchExplicit"] := true
        return rowItem
    }

    _CanEmbedAiChat() {
        return IsObject(this._aiPopup) and IsObject(this._gui) and this._mode != "chat"
    }

    _StartLauncherChat(query, sendNow := true, webOverride := -1) {
        query := Trim("" . query)
        if (query = "" or not this._CanEmbedAiChat())
            return
        if this._aiPopup.IsShown()
            try this._aiPopup.Dismiss()
        this._chatReturnQuery := this._edit.Value
        this._chatReturnMode := this._mode
        this._chatReturnSelected := this._selected
        this._chatReturnScroll := this._scroll
        WinGetPos(&winX, &winY, &winW, &winH, "ahk_id " . this._gui.Hwnd)
        this._placedX := winX
        this._placedY := winY
        this._chatReturnY := winY
        this._chatBottom := winY + winH
        this._chatInputTop := winY + this._topPad
        this._edit.GetPos(&sharedEditX, &sharedEditY, &sharedEditW, &sharedEditH)
        this._chatEditX := sharedEditX
        this._chatEditY := sharedEditY
        this._chatEditW := sharedEditW
        this._chatEditH := sharedEditH
        this._chatChrome := []
        for ctrl in [this._searchBorder, this._searchBg, this._searchChip] {
            if not IsObject(ctrl)
                continue
            ctrl.GetPos(&chromeX, &chromeY, &chromeW, &chromeH)
            this._chatChrome.Push({Ctrl: ctrl, X: chromeX, Y: chromeY,
                W: chromeW, H: chromeH, Delta: chromeY - sharedEditY})
        }
        mon := this._MonitorForWindow(this._gui.Hwnd)
        MonitorGetWorkArea(mon, &workLeft, &workTop, &workRight, &workBottom)
        this._chatWorkTop := workTop
        this._chatWorkBottom := workBottom
        ; Search -> chat dissolves around a fixed, fully opaque input bar
        ; instead of animating the window geometry. Fade out the old launcher,
        ; swap to the preset-size chat layout while invisible, then fade the
        ; new frame in below.
        this._chatFadeMode := true
        if UiMotion.animationsEnabled() {
            this._updating := true
            this._edit.Value := ""
            this._updating := false
            this._SetCue("")
            DllCall("user32\UpdateWindow", "Ptr", this._edit.Hwnd)
            Sleep(15)
            if not IsObject(this._gui) or not this._chatFadeMode
                return
            if not this._hiddenMode
                this._ShowChatInputOverlay()
            if not IsObject(this._gui) or not this._chatFadeMode
                return
        }
        overlayHwnd := IsObject(this._chatInputOverlay) ? this._chatInputOverlay.Hwnd : 0
        this._chatFadeApplied := UiMotion.FadeWindow(this._gui.Hwnd, 255, 0,
            UiTheme.FadeOutMs, overlayHwnd)
        ; Esc (or another close path) can run inside Sleep while the fade is
        ; in progress. Do not continue building a chat after the launcher was
        ; already destroyed/reset by that reentrant close.
        if not IsObject(this._gui) or not this._chatFadeMode
            return
        if not this._chatFadeApplied
            this._DestroyChatInputOverlay()
        ; While faded to transparent, intermediate control creation/layout is
        ; invisible; no window-region animation is needed.
        this._headerHoverIndex := -1
        this._mode := "chat"
        this._chatBaseControls := []
        keepHwnd := Map(this._edit.Hwnd, true, this._searchBorder.Hwnd, true,
            this._searchBg.Hwnd, true, this._searchChip.Hwnd, true)
        if IsObject(this._frameBorder)
            for borderCtrl in this._frameBorder.Controls
                keepHwnd[borderCtrl.Hwnd] := true
        for hwnd in WinGetControlsHwnd("ahk_id " . this._gui.Hwnd) {
            if keepHwnd.Has(hwnd)
                continue
            ctrl := ""
            try ctrl := GuiCtrlFromHwnd(hwnd)
            if not IsObject(ctrl)
                continue
            visible := ctrl.Visible
            this._chatBaseControls.Push({Ctrl: ctrl, Visible: visible})
            if visible
                ctrl.Visible := false
        }
        if not this._hiddenMode {
            this._hotkeys.TempUnbind("WheelUp")
            this._hotkeys.TempUnbind("WheelDown")
        }
        this._SetCue("")
        embeddedLayout := Map("Pad", this._pad, "ComposerH", this._headerH,
            "InputTop", this._chatInputTop, "ComposerLines", 1, "Edit", this._edit,
            "EditX", sharedEditX, "EditW", sharedEditW, "EditH", sharedEditH,
            "EditDY", sharedEditY - this._topPad)
        attached := false
        try attached := this._aiPopup.AttachEmbedded(
            this, this._gui, workTop, workBottom, embeddedLayout)
        catch as e {
            this._closing := true
            try this._aiPopup._Dismiss(true)
            this._closing := false
            this._RestoreLauncherAfterChat()
            this._reporter.Error(Format(Strings.T("启动器动作失败：{}"), e.Message), "launcher")
            return
        }
        if not attached {
            this._RestoreLauncherAfterChat()
            return
        }
        try {
            adapterArgs := [query]
            if sendNow
                adapterArgs.Push("send")
            if (webOverride != -1) {
                if not sendNow
                    adapterArgs.Push("")
                adapterArgs.Push(webOverride ? "web" : "noweb")
            }
            this._CallAdapter("AiAssistant", adapterArgs)
            if (this._mode = "chat" and IsObject(this._aiPopup)
                and HasProp(this._aiPopup, "_shown")) {
                if this._aiPopup._shown {
                    try this._aiPopup.SyncEmbeddedComposerFocus()
                } else {
                    throw Error("AI popup did not open")
                }
            }
        } catch as e {
            this._closing := true
            try this._aiPopup._Dismiss(true)
            this._closing := false
            this._RestoreLauncherAfterChat()
            this._reporter.Error(Format(Strings.T("启动器动作失败：{}"), e.Message), "launcher")
        }
        this._FinishChatFadeIn()
        if this._chatEscPending {
            this._chatEscPending := false
            if this._mode = "chat"
                this._OnEscape()
        }
    }

    OnAiChatLayout(height, motion := "") {
        if (not IsObject(this._gui) or this._mode != "chat")
            return
        this._chatMotion := motion
        height := Max(1, Round(height))
        WinGetPos(&curX, &curY, &curW, &curH, "ahk_id " . this._gui.Hwnd)
        targetY := this._chatInputTop - this._aiPopup._composerY
        if not this._hiddenMode {
            topLimit := this._chatWorkTop + Round(8 * this._scale)
            bottomLimit := this._chatWorkBottom - Round(8 * this._scale)
            if (targetY < topLimit)
                targetY := topLimit
            if (targetY + height > bottomLimit)
                targetY := bottomLimit - height
            if (targetY < topLimit)
                targetY := topLimit
        }
        this._chatBottom := targetY + height
        if (IsObject(motion) and motion.HasProp("Intro") and motion.Intro) {
            this._PlaceChatInstant(curX, targetY, height)
            return
        }
        startH := curH
        this._tasks.Cancel("launcher.chat.resize")
        if (IsObject(motion) and motion.HasProp("Instant") and motion.Instant) {
            this._chatMotion := ""
            this._ChatResizeStep(curX, curY, startH, targetY, height, 1)
            return
        }
        if (curY = targetY and startH = height) {
            if (IsObject(motion) and IsObject(this._aiPopup))
                try this._aiPopup._EmbeddedApplyMotion(motion, 1)
            this._RepaintChatWindow()
            return
        }
        if (startH != curH) {
            try this._gui.Move(curX, curY, this._width, startH)
            this._height := startH
            this._placedY := curY
            UiSurface.Round(this._gui.Hwnd, this._width, startH, Round(12 * this._scale))
        }
        this._RepaintChatWindow()
        UiMotion.Tween(this._tasks, "launcher.chat.resize", UiTheme.FadeInMs,
            this._ChatResizeStep.Bind(this, curX, curY, startH, targetY, height))
    }

    _PlaceChatInstant(startX, targetY, height) {
        this._tasks.Cancel("launcher.chat.resize")
        this._chatMotion := ""
        try this._gui.Move(startX, targetY, this._width, height)
        this._placedX := startX
        this._placedY := targetY
        this._height := height
        this._chatBottom := targetY + height
        if IsObject(this._frameBorder)
            this._frameBorder.Resize(this._width, height)
        UiSurface.ClearRegion(this._gui.Hwnd)
        UiSurface.Round(this._gui.Hwnd, this._width, height, Round(12 * this._scale))
        this._RepaintChatWindow()
    }

    _ChatResizeStep(startX, startY, startH, targetY, targetH, p) {
        if (not IsObject(this._gui) or this._mode != "chat")
            return
        y := Round(startY + (targetY - startY) * p)
        h := Round(startH + (targetH - startH) * p)
        try this._gui.Move(startX, y, this._width, h)
        this._placedX := startX
        this._placedY := y
        this._height := h
        if IsObject(this._frameBorder)
            this._frameBorder.Resize(this._width, h)
        UiSurface.Round(this._gui.Hwnd, this._width, h, Round(12 * this._scale))
        if (IsObject(this._chatMotion) and IsObject(this._aiPopup))
            try this._aiPopup._EmbeddedApplyMotion(this._chatMotion, p)
        this._RepaintChatWindow()
    }

    _RepaintChatWindow() {
        if not IsObject(this._gui)
            return
        try this._SyncSharedSearchChrome()
        try DllCall("user32\RedrawWindow", "Ptr", this._gui.Hwnd, "Ptr", 0, "Ptr", 0,
            "UInt", 0x0185)
    }

    _FinishChatFadeIn() {
        if not this._chatFadeMode
            return
        applied := this._chatFadeApplied
        this._chatFadeApplied := false
        if IsObject(this._gui) {
            overlayHwnd := IsObject(this._chatInputOverlay) ? this._chatInputOverlay.Hwnd : 0
            if applied
                UiMotion.FadeWindow(this._gui.Hwnd, 0, 255, UiTheme.FadeInMs, overlayHwnd)
            if IsObject(this._gui)
                try WinSetTransparent("Off", "ahk_id " . this._gui.Hwnd)
        }
        this._DestroyChatInputOverlay()
        this._chatFadeMode := false
    }

    ; Keep the input bar opaque while the rest of the window fades. A tiny
    ; topmost snapshot window sits over the real Edit during the dissolve; it
    ; is removed once the real window is fully visible again.
    _ShowChatInputOverlay() {
        this._DestroyChatInputOverlay()
        if not IsObject(this._gui) or not IsObject(this._searchBorder)
            return
        this._searchBorder.GetPos(&boxX, &boxY, &boxW, &boxH)
        if (boxW <= 0 or boxH <= 0)
            return
        point := Buffer(8, 0)
        DllCall("user32\ClientToScreen", "Ptr", this._gui.Hwnd, "Ptr", point.Ptr)
        screenX := NumGet(point, 0, "Int") + boxX
        screenY := NumGet(point, 4, "Int") + boxY
        screenDc := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
        if not screenDc
            return
        memDc := DllCall("gdi32\CreateCompatibleDC", "Ptr", screenDc, "Ptr")
        bitmap := DllCall("gdi32\CreateCompatibleBitmap", "Ptr", screenDc,
            "Int", boxW, "Int", boxH, "Ptr")
        if (memDc and bitmap) {
            oldBitmap := DllCall("gdi32\SelectObject", "Ptr", memDc, "Ptr", bitmap, "Ptr")
            DllCall("gdi32\BitBlt", "Ptr", memDc, "Int", 0, "Int", 0, "Int", boxW, "Int", boxH,
                "Ptr", screenDc, "Int", screenX, "Int", screenY, "UInt", 0x00CC0020)
            DllCall("gdi32\SelectObject", "Ptr", memDc, "Ptr", oldBitmap, "Ptr")
        }
        DllCall("gdi32\DeleteDC", "Ptr", memDc)
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDc, "Int")
        if not bitmap
            return
        overlay := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x08000020",
            "Capslock2 transition input")
        picture := overlay.Add("Picture", Format("x0 y0 w{} h{}", boxW, boxH))
        ; "*" makes AutoHotkey copy the bitmap; this transition keeps ownership
        ; of the original HBITMAP and frees it in _DestroyChatInputOverlay.
        picture.Value := "HBITMAP:*" . bitmap
        overlay.Show(Format("NoActivate x{} y{} w{} h{}", screenX, screenY, boxW, boxH))
        this._chatInputOverlay := overlay
        this._chatInputOverlayBitmap := bitmap
    }

    _DestroyChatInputOverlay() {
        if IsObject(this._chatInputOverlay) {
            try this._chatInputOverlay.Destroy()
        }
        this._chatInputOverlay := ""
        if this._chatInputOverlayBitmap {
            try DllCall("gdi32\DeleteObject", "Ptr", this._chatInputOverlayBitmap)
            this._chatInputOverlayBitmap := 0
        }
    }

    _SyncSharedSearchChrome() {
        if (this._mode != "chat" or not IsObject(this._chatChrome) or not IsObject(this._edit))
            return
        this._edit.GetPos(&nowEditX, &nowEditY)
        for item in this._chatChrome {
            if IsObject(item.Ctrl)
                try item.Ctrl.Move(item.X, nowEditY + item.Delta, item.W, item.H)
        }
    }

    OnAiChatDismissed() {
        if (this._closing or not IsObject(this._gui) or this._mode != "chat")
            return
        this._Close(true)
    }

    _RestoreLauncherAfterChat() {
        if (not IsObject(this._gui) or this._mode != "chat")
            return
        this._tasks.Cancel("launcher.chat.resize")
        this._chatEscPending := false
        this._chatMotion := ""
        this._mode := this._chatReturnMode != "" ? this._chatReturnMode : "search"
        for item in this._chatBaseControls
            if IsObject(item.Ctrl)
                try item.Ctrl.Visible := item.Visible
        this._chatBaseControls := []
        this._updating := true
        this._edit.Value := this._chatReturnQuery
        this._updating := false
        this._RefreshResults()
        this._placedY := this._chatReturnY
        this._gui.Move(this._placedX, this._placedY, this._width, this._height)
        if IsObject(this._edit) and this._chatEditW > 0 {
            try this._edit.Move(this._chatEditX, this._chatEditY, this._chatEditW, this._chatEditH)
            UiText.CenterEditText(this._edit)
        }
        if IsObject(this._chatChrome) {
            for item in this._chatChrome
                if IsObject(item.Ctrl)
                    try item.Ctrl.Move(item.X, item.Y, item.W, item.H)
            this._chatChrome := ""
        }
        this._SetCue(Strings.T("搜索应用、窗口、命令或动作…"))
        UiSurface.Round(this._gui.Hwnd, this._width, this._height, Round(12 * this._scale))
        if (this._chatReturnSelected >= 0 and this._chatReturnSelected < this._results.Length
            and not this._IsHeaderAt(this._chatReturnSelected))
            this._selected := this._chatReturnSelected
        this._scroll := this._chatReturnScroll
        this._Render()
        try {
            this._edit.GetPos(&editX)
            UiDragSet(this._gui.Hwnd, 0, 0, this._width, this._topPad,
                [{X: this._pad, Y: this._topPad, W: editX - this._pad, H: this._headerH}])
        }
        if not this._hiddenMode {
            this._hotkeys.TempBind("WheelUp", this._Wheel.Bind(this, -1))
            this._hotkeys.TempBind("WheelDown", this._Wheel.Bind(this, 1))
        }
        this._RepaintChatWindow()
        this._FinishChatFadeIn()
        try this._edit.Focus()
    }

    _AskAiQuery(sendNow := false) {
        if not IsObject(this._gui) or this._mode = "actions" or this._mode = "chat"
            return
        query := Trim(this._edit.Value)
        if (query = "" or not this._AiEnabled())
            return
        if this._CanEmbedAiChat() {
            this._StartLauncherChat(query, sendNow)
            return
        }
        rowItem := Map("Kind", "ai", "AiAssistant", true, "AiPrompt", query,
            "AiPromptSend", sendNow, "Stable", false)
        sourceHwnd := this._prevHwnd
        sourcePid := this._prevPid
        this._Close(false)
        this._ActivateRow(rowItem, sourceHwnd, sourcePid)
    }

    _AfterCloseAction(rowItem, sourceHwnd := 0, sourcePid := 0) {
        try {
            kind := rowItem["Kind"]
            if (kind = "snippet") {
                this._PasteText(LauncherSnippets.Expand(rowItem["SnippetText"]), sourceHwnd, sourcePid)
            } else if (kind = "tool") {
                if rowItem.Has("CopyText")
                    this._CopyText(rowItem["CopyText"])
            } else if (kind = "clip") {
                this._CopyText(rowItem["ClipText"])
            } else if (kind = "custom") {
                this._RunCustomCommand(rowItem)
            } else if (kind = "command") {
                commandId := rowItem["CommandId"]
                if this._commands.Has(commandId)
                    this._commands[commandId].Call()
            } else if (kind = "ai") {
                if (rowItem.Has("AiAssistant")) {
                    args := []
                    if (rowItem.Has("AiPrompt") and Trim("" . rowItem["AiPrompt"]) != "") {
                        args.Push(rowItem["AiPrompt"])
                        if (rowItem.Has("AiPromptSend") and rowItem["AiPromptSend"])
                            args.Push("send")
                    }
                    if (rowItem.Has("AiWebSearchExplicit") and rowItem.Has("AiWebSearch")) {
                        if (args.Length < 2)
                            args.Push("")
                        args.Push(rowItem["AiWebSearch"] ? "web" : "noweb")
                    }
                    this._CallAdapter("AiAssistant", args)
                }
                else if (rowItem.Has("AiCustom"))
                    this._CallAdapter("AiCustomPrompt", [])
                else
                    this._CallAdapter("AiAction", [rowItem["AiId"]])
            } else if (kind = "managed") {
                action := rowItem["ManagedAction"]
                if (action = "start")
                    this._commands["managedStart"].Call(rowItem["ManagedName"])
                else if (action = "stop")
                    this._commands["managedStop"].Call(rowItem["ManagedName"])
                else
                    this._commands["managedPanel"].Call()
            } else if (kind = "keymap") {
                rowItem["BindingObject"].Call()
            }
        } catch as e {
            this._reporter.Error(Format(Strings.T("启动器动作失败：{}"), e.Message), "launcher")
        }
    }

    _CallAdapter(name, args) {
        descriptor := this._registry.Get(name)
        if IsObject(descriptor)
            descriptor.Call(args)
    }

    _LaunchApp(rowItem, asAdmin) {
        try {
            launchKind := rowItem["LaunchKind"]
            launchPath := rowItem["LaunchPath"]
            if (launchKind = "aumid") {
                if asAdmin
                    return
                Run('explorer.exe "shell:AppsFolder\' . launchPath . '"')
            } else if (asAdmin) {
                Run('*RunAs "' . launchPath . '"')
            } else {
                Run('"' . launchPath . '"')
            }
        } catch as e {
            this._reporter.Error(Format(Strings.T("启动失败：{}"), e.Message), "launcher")
        }
    }

    _RunCustomCommand(rowItem) {
        LauncherActions.RunCustomRow(rowItem, this._reporter)
    }

    _RevealFile(rowItem) {
        try Run('explorer.exe /select,"' . rowItem["FullPath"] . '"')
        catch as e
            this._reporter.Warn(Format(Strings.T("打开失败：{}"), e.Message), "launcher")
    }

    _RevealApp(rowItem) {
        try Run('explorer.exe /select,"' . rowItem["ExePath"] . '"')
        catch as e
            this._reporter.Error(Format(Strings.T("打开失败：{}"), e.Message), "launcher")
    }

    _TogglePin(rowItem) {
        if not rowItem["Stable"]
            return
        wanted := StrLower(rowItem["Id"])
        found := false
        updated := []
        for pinId in this._pins {
            if (StrLower(pinId) = wanted) {
                found := true
                continue
            }
            updated.Push(pinId)
        }
        if not found
            updated.InsertAt(1, rowItem["Id"])
        this._pins := updated
        this._PersistState()
    }

    _FindPinIndex(rowItem) {
        wanted := StrLower(rowItem["Id"])
        for index, pinId in this._pins {
            if (StrLower(pinId) = wanted)
                return index
        }
        return 0
    }

    _MovePinned(rowItem, delta) {
        index := this._FindPinIndex(rowItem)
        target := index + delta
        if (index < 1 or target < 1 or target > this._pins.Length)
            return
        swapId := this._pins[index]
        this._pins[index] := this._pins[target]
        this._pins[target] := swapId
        this._PersistState()
    }

    _Remember(rowItem) {
        if not rowItem["Stable"]
            return
        wanted := StrLower(rowItem["Id"])
        updated := [rowItem["Id"]]
        for recentId in this._recent {
            if (StrLower(recentId) != wanted and updated.Length < 12)
                updated.Push(recentId)
        }
        this._recent := updated
        this._PersistState()
    }

    _RemoveRecent(rowItem) {
        if not rowItem["Stable"]
            return
        wanted := StrLower(rowItem["Id"])
        updated := []
        for recentId in this._recent {
            if (StrLower(recentId) != wanted)
                updated.Push(recentId)
        }
        this._recent := updated
        this._PersistState()
    }

    ResetSavedPosition() {
        this._manualPosition := ""
        this._PersistState()
    }

    _PersistState() {
        try {
            this._config.Set("Palette", "Pinned", LauncherCatalog.EncodeIds(this._pins))
            this._config.Set("Palette", "Recent", LauncherCatalog.EncodeIds(this._recent))
            this._config.Set("Palette", "Position", this._manualPosition)
            saved := this._config.Save()
            if not saved.Ok {
                this._reporter.Warn(Format(Strings.T("保存启动器状态失败：{}"), saved.Failure.Message), "launcher")
                return
            }
            if IsObject(this._onSaved)
                this._onSaved.Call()
        } catch as e {
            this._reporter.Warn(Format(Strings.T("保存启动器状态失败：{}"), e.Message), "launcher")
        }
    }

    _ToggleTopWindow(rowItem) {
        hwnd := rowItem["Hwnd"]
        if not WinExist("ahk_id " . hwnd)
            return
        try WinSetAlwaysOnTop(-1, "ahk_id " . hwnd)
    }

    _MinimizeWindow(rowItem) {
        hwnd := rowItem["Hwnd"]
        if WinExist("ahk_id " . hwnd)
            try WinMinimize("ahk_id " . hwnd)
    }

    _ToggleMaximizeWindow(rowItem) {
        try this._window.ToggleMaximizeWindow(rowItem["Hwnd"])
    }

    _MoveWindowToMonitor(rowItem, monitorIndex) {
        try this._window.MoveWindowToMonitor(rowItem["Hwnd"], monitorIndex)
    }

    _CloseWindow(rowItem) {
        try this._window.CloseWindow(rowItem["Hwnd"])
    }

    _CopyWindowTitle(rowItem) {
        tried := false
        try {
            A_Clipboard := rowItem["Title"]
            tried := true
        } catch {
        }
        if not tried
            this._reporter.Warn(Strings.T("复制窗口标题失败"), "launcher")
        else
            this._reporter.Info(Strings.T("已复制窗口标题"))
    }

    _CopyText(text) {
        if (text = "")
            return
        try {
            A_Clipboard := text
            this._reporter.Info(Strings.T("已复制结果"))
        } catch as e {
            this._reporter.Warn(Format(Strings.T("复制结果失败：{}"), e.Message), "launcher")
        }
    }

    _CopySnippetText(rowItem) {
        this._CopyText(LauncherSnippets.Expand(rowItem["SnippetText"]))
    }

    _PasteText(text, sourceHwnd := 0, sourcePid := 0) {
        LauncherActions.PasteText(text, this._reporter, this._pasteService, sourceHwnd, sourcePid)
    }

    _PasteClipToSource(rowItem, sourceHwnd, sourcePid := 0) {
        this._PasteText(rowItem["ClipText"], sourceHwnd, sourcePid)
    }

    _RemoveClipItem(rowItem) {
        if IsObject(this._clipboardHistory)
            this._clipboardHistory.Remove(rowItem["ClipText"])
    }

    _ToggleClipFavorite(rowItem) {
        if IsObject(this._clipboardHistory)
            this._clipboardHistory.ToggleFavorite(rowItem["ClipText"])
    }

    _OpenManagedUi(rowItem) {
        try this._commands["managedOpenUI"].Call(rowItem["ManagedName"])
        catch as e
            this._reporter.Error(Format(Strings.T("启动器动作失败：{}"), e.Message), "launcher")
    }

    _OpenManagedPanel() {
        try this._commands["managedPanel"].Call()
        catch as e
            this._reporter.Error(Format(Strings.T("启动器动作失败：{}"), e.Message), "launcher")
    }

    _ActivateWindow(hwnd) {
        try {
            if not hwnd or not WinExist("ahk_id " . hwnd)
                return
            if (WinGetMinMax(hwnd) = -1)
                WinRestore("ahk_id " . hwnd)
            WinActivate("ahk_id " . hwnd)
        } catch as e {
            this._reporter.Warn(Format(Strings.T("切换窗口失败：{}"), e.Message), "launcher")
        }
    }

    _RestoreSource(hwnd) {
        if (not hwnd or not WinExist("ahk_id " . hwnd))
            return
        try {
            if (WinGetMinMax(hwnd) = -1)
                WinRestore("ahk_id " . hwnd)
            WinActivate("ahk_id " . hwnd)
            WinWaitActive("ahk_id " . hwnd, , 0.2)
        }
    }

    _WatchFocus() {
        if not IsObject(this._gui)
            return
        if (DllCall("GetForegroundWindow", "Ptr") != this._gui.Hwnd) {
            this._Close(false)
            return
        }
        UiPlacement.Cursor(&mouseX, &mouseY)
        this._ApplyHover(mouseX, mouseY)
    }

    _OnMouseMove(wParam, lParam, msg, hwnd) {
        if not this._hoverOn or not IsObject(this._gui)
            return
        if (DllCall("GetForegroundWindow", "Ptr") != this._gui.Hwnd)
            return
        if (hwnd != this._gui.Hwnd and not DllCall("IsChild", "Ptr", this._gui.Hwnd, "Ptr", hwnd))
            return
        UiPlacement.Cursor(&mouseX, &mouseY)
        this._ApplyHover(mouseX, mouseY)
    }

    _ApplyHover(mouseX, mouseY) {
        if (this._mode = "chat")
            return false
        if (mouseX = this._lastMx and mouseY = this._lastMy)
            return false
        this._lastMx := mouseX
        this._lastMy := mouseY
        index := this._RowIndexAtScreen(mouseX, mouseY)
        if (this._mode = "actions" and index >= 0 and this._IsHeaderAt(index)) {
            if (this._headerHoverIndex = index)
                return false
            this._headerHoverIndex := index
            this._Render()
            return true
        }
        headerHoverChanged := false
        if (this._headerHoverIndex != -1) {
            this._headerHoverIndex := -1
            headerHoverChanged := true
        }
        if (index >= 0 and index != this._selected and not this._IsHeaderAt(index)) {
            this._selected := index
            this._Render()
            return true
        }
        if headerHoverChanged
            this._Render()
        return headerHoverChanged
    }

    _Close(restoreFocus := true) {
        sourceHwnd := this._prevHwnd
        deferAppsRefresh := this._deferAppsRefresh and LauncherUi.AppsNeedRefresh() and IsObject(this._tasks)
        this._deferAppsRefresh := false
        this._DestroyChatInputOverlay()
        oldGui := IsObject(this._gui) ? this._gui : ""
        wasActive := false
        if IsObject(oldGui)
            try wasActive := DllCall("GetForegroundWindow", "Ptr") = oldGui.Hwnd
        if this._msgOn {
            OnMessage(0x0100, this._keyHandler, 0)
            this._msgOn := false
        }
        if this._ctxOn {
            OnMessage(0x0205, this._ctxHandler, 0)
            this._ctxOn := false
        }
        if this._moveOn {
            OnMessage(0x0232, this._moveHandler, 0)
            this._moveOn := false
        }
        if this._hoverOn {
            OnMessage(0x0200, this._hoverHandler, 0)
            this._hoverOn := false
        }
        if this._canvasPaintOn {
            this._canvasPaintOn := false
            if this._canvasProcCb {
                if this._canvasHwnd and this._canvasOldProc
                    LauncherSetWindowProc(this._canvasHwnd, this._canvasOldProc)
                try CallbackFree(this._canvasProcCb)
                this._canvasProcCb := 0
                this._canvasOldProc := 0
                this._canvasProc := ""
            }
        }
        if IsObject(this._canvasIcons) {
            for source, hIcon in this._canvasIcons
                if hIcon
                    try DllCall("user32\DestroyIcon", "Ptr", hIcon)
            this._canvasIcons := ""
        }
        if IsObject(this._tasks) {
            this._tasks.Cancel("launcher.focus")
            this._tasks.Cancel("launcher.fade")
            this._tasks.Cancel("launcher.actionOpen")
            this._tasks.Cancel("launcher.indexHint")
            this._tasks.Cancel("launcher.chat.resize")
        }
        if IsObject(this._hotkeys) {
            this._hotkeys.TempUnbind("WheelUp")
            this._hotkeys.TempUnbind("WheelDown")
        }
        if (this._mode = "chat" and IsObject(this._aiPopup)) {
            this._closing := true
            try this._aiPopup._Dismiss(true)
            this._closing := false
        }
        ; Invalidate our own view of the controls before Destroy. Some controls
        ; may notify handlers while the window is being torn down; those
        ; handlers must see an empty state instead of half-destroyed controls.
        this._gui := ""
        this._canvas := ""
        this._canvasHwnd := 0
        this._canvasTitleFont := ""
        this._canvasSmallFont := ""
        this._canvasBadgeFont := ""
        this._edit := ""
        this._searchBorder := ""
        this._searchBg := ""
        this._searchChip := ""
        this._slots := []
        this._empty := ""
        this._footer := ""
        this._results := []
        this._matchNotes := Map()
        this._selected := 0
        this._scroll := 0
        this._mode := "home"
        this._actionParent := ""
        this._actionReturnQuery := ""
        this._actionReturnSelected := 0
        this._actionReturnScroll := 0
        this._actionReturnMode := "home"
        this._actionAll := []
        this._prevHwnd := 0
        this._prevPid := 0
        this._hiddenMode := false
        this._uiShown := false
        this._lastClickTick := 0
        this._lastMx := -1
        this._lastMy := -1
        this._headerHoverIndex := -1
        this._emptyHint := ""
        this._footBg := ""
        this._countLabel := ""
        this._scrollThumb := ""
        this._scrollThumbTop := -1
        this._scrollThumbH := -1
        this._borderTop := ""
        this._borderBottom := ""
        this._borderLeft := ""
        this._borderRight := ""
        this._frameBorder := ""
        this._chatBaseControls := []
        this._chatReturnQuery := ""
        this._chatReturnMode := ""
        this._chatReturnSelected := 0
        this._chatReturnScroll := 0
        this._chatReturnY := 0
        this._chatBottom := 0
        this._chatInputTop := 0
        this._chatWorkTop := 0
        this._chatWorkBottom := 0
        this._chatEditX := 0
        this._chatEditY := 0
        this._chatEditW := 0
        this._chatEditH := 0
        this._chatChrome := ""
        this._chatMotion := ""
        this._chatFadeMode := false
        this._chatFadeApplied := false
        this._chatEscPending := false
        this._closing := false
        if IsObject(oldGui) {
            try UiDragRemove(oldGui.Hwnd)
            try oldGui.Destroy()
        }
        if (restoreFocus and wasActive and sourceHwnd and WinExist("ahk_id " . sourceHwnd))
            try WinActivate("ahk_id " . sourceHwnd)
        if deferAppsRefresh
            this._tasks.After("launcher.appsRefresh", LauncherUi.AppsRefreshAfterCloseMs,
                this._RefreshCatalogApps.Bind(this))
    }

    _RoundControl(ctrl, w, h, radius) {
        try {
            hRgn := DllCall("gdi32\CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", w + 1, "Int", h + 1, "Int", radius * 2, "Int", radius * 2, "Ptr")
            if hRgn
                DllCall("user32\SetWindowRgn", "Ptr", ctrl.Hwnd, "Ptr", hRgn, "Int", 1)
        }
    }

    static ResolveRenderer(setting, screenReaderActive) {
        switch StrLower(setting) {
            case "classic": return "classic"
            case "canvas": return "canvas"
        }
        return screenReaderActive ? "classic" : "canvas"
    }

    static _ScreenReaderActive() {
        if (LauncherUi.ScreenReaderOverride != -1)
            return LauncherUi.ScreenReaderOverride != 0
        enabled := 0
        try {
            if DllCall("user32\SystemParametersInfoW", "UInt", 0x0046, "UInt", 0, "Int*", &enabled, "UInt", 0)
                return enabled != 0
        }
        return false
    }

    static _IsComposing(hwnd) {
        return UiText.IsComposing(hwnd)
    }
}

LauncherCanvasFill(hdc, left, top, right, bottom, hex) {
    rect := Buffer(16, 0)
    NumPut("Int", Round(left), rect, 0)
    NumPut("Int", Round(top), rect, 4)
    NumPut("Int", Round(right), rect, 8)
    NumPut("Int", Round(bottom), rect, 12)
    brush := DllCall("gdi32\CreateSolidBrush", "UInt", LauncherCanvasColorRef(hex), "Ptr")
    DllCall("user32\FillRect", "Ptr", hdc, "Ptr", rect.Ptr, "Ptr", brush)
    DllCall("gdi32\DeleteObject", "Ptr", brush)
}

LauncherCanvasRoundFill(hdc, left, top, right, bottom, radius, hex) {
    brush := DllCall("gdi32\CreateSolidBrush", "UInt", LauncherCanvasColorRef(hex), "Ptr")
    oldBrush := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", brush, "Ptr")
    oldPen := DllCall("gdi32\SelectObject", "Ptr", hdc,
        "Ptr", DllCall("gdi32\GetStockObject", "Int", 8, "Ptr"), "Ptr")
    DllCall("gdi32\RoundRect", "Ptr", hdc, "Int", Round(left), "Int", Round(top),
        "Int", Round(right), "Int", Round(bottom), "Int", Round(radius * 2), "Int", Round(radius * 2))
    DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldPen, "Ptr")
    DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldBrush, "Ptr")
    DllCall("gdi32\DeleteObject", "Ptr", brush)
}

LauncherCanvasText(hdc, str, left, top, width, height, font, flags, hex) {
    rect := Buffer(16, 0)
    NumPut("Int", Round(left), rect, 0)
    NumPut("Int", Round(top), rect, 4)
    NumPut("Int", Round(left + width), rect, 8)
    NumPut("Int", Round(top + height), rect, 12)
    oldFont := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", font, "Ptr")
    DllCall("gdi32\SetBkMode", "Ptr", hdc, "Int", 1)
    DllCall("gdi32\SetTextColor", "Ptr", hdc, "UInt", LauncherCanvasColorRef(hex))
    DllCall("user32\DrawTextW", "Ptr", hdc, "Ptr", StrPtr(str), "Int", -1, "Ptr", rect.Ptr, "UInt", flags)
    if oldFont
        DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldFont, "Ptr")
}

LauncherCanvasColorRef(hex) {
    r := Integer("0x" . SubStr(hex, 1, 2))
    g := Integer("0x" . SubStr(hex, 3, 2))
    b := Integer("0x" . SubStr(hex, 5, 2))
    return (b << 16) | (g << 8) | r
}

LauncherSetWindowProc(hwnd, proc) {
    if (A_PtrSize = 8)
        return DllCall("user32\SetWindowLongPtrW", "Ptr", hwnd, "Int", -4, "Ptr", proc, "Ptr")
    return DllCall("user32\SetWindowLongW", "Ptr", hwnd, "Int", -4, "Ptr", proc, "Ptr")
}

LauncherQpc() {
    DllCall("kernel32\QueryPerformanceCounter", "Int64*", &ticks := 0)
    return ticks
}
