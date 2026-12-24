#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class LauncherTestWindow {
    Items := []
    Quicks := []
    ActiveHwndValue := 424242
    MaximizedHwnds := []
    MovedWindows := []
    ClosedHwnds := []
    ListVisible() => this.Items
    QuickWindows() => this.Quicks
    ActiveExe() => "code.exe"
    ActiveHwnd() => this.ActiveHwndValue
    QWindowToggle(index) {
        this.LastQuick := index
    }
    ToggleMaximizeWindow(hwnd) {
        this.MaximizedHwnds.Push(hwnd)
    }
    MoveWindowToMonitor(hwnd, monitorIndex) {
        this.MovedWindows.Push([hwnd, monitorIndex])
    }
    CloseWindow(hwnd) {
        this.ClosedHwnds.Push(hwnd)
    }
}

class LauncherTestInput {
    Released := 0
    ReleaseForInput() {
        this.Released += 1
    }
    IsSuspended() => false
}

class LauncherTestHotkeys {
    TempBind(key, fn) {
    }
    TempUnbind(key) {
    }
}

class LauncherTestManaged {
    GetEntries() => []
}

class LauncherTestAi {
    EnabledValue := true
    WebSearchAvailable := false
    Enabled() => this.EnabledValue
    SupportsWebSearch() => this.WebSearchAvailable
    Actions() => [Map(
        "Id", "Summarize", "Label", "总结", "Prompt", "请用要点总结以下内容。",
        "Model", "", "MaxTokens", "", "Temperature", "", "Favorite", true
    )]
}

class LauncherTestDummyApp {
}

class LauncherTestAdapterRegistry {
    Calls := []
    Get(name) {
        return LauncherTestAiDescriptor(this, name)
    }
    Record(name, args) {
        this.Calls.Push(Map("Name", name, "Args", args.Clone()))
    }
}

class LauncherTestAiDescriptor {
    _registry := ""
    _name := ""
    __New(registry, name) {
        this._registry := registry
        this._name := name
    }
    Call(args) {
        this._registry.Record(this._name, args)
    }
}

class LauncherTestChatPopup {
    AttachCalls := 0
    AttachOwner := ""
    AttachGui := ""
    AttachTop := 0
    AttachBottom := 0
    Layout := ""
    _composerY := 0
    DismissCalls := 0
    OnEscCalls := 0
    IsShown() => false
    Dismiss() {
        this.DismissCalls += 1
    }
    AttachEmbedded(owner, gui, workTop, workBottom, layout := "") {
        this.AttachCalls += 1
        this.AttachOwner := owner
        this.AttachGui := gui
        this.AttachTop := workTop
        this.AttachBottom := workBottom
        this.Layout := layout
        return true
    }
    _OnEsc(*) {
        this.OnEscCalls += 1
        this._Dismiss(true)
    }
    _Dismiss(userInitiated) {
        this.DismissCalls += 1
        if (userInitiated and IsObject(this.AttachOwner))
            this.AttachOwner.OnAiChatDismissed()
    }
    _EmbeddedApplyMotion(motion, p) {
    }
}

class LauncherTestScanningIndex {
    State() => "scanning"
}

LauncherTestMakeItem(id, kind, title, subtitle, keywords, pinned := false, recent := 0) {
    return Map(
        "Id", id, "Kind", kind, "Title", title, "Subtitle", subtitle,
        "Keywords", keywords, "Pinned", pinned, "RecentRank", recent,
        "PinRank", pinned ? 1 : 0, "Badge", kind, "Stable", true, "Hint", ""
    )
}

LauncherTestFindId(rows, wanted) {
    for index, row in rows
        if (row["Id"] = wanted)
            return index
    return 0
}

LauncherTestRowPoint(ui, zeroBasedIndex) {
    WinGetClientPos(&clientX, &clientY, , , "ahk_id " . ui._gui.Hwnd)
    localY := ui._bodyTop + (zeroBasedIndex - ui._scroll) * ui._rowH + ui._rowH // 2
    return [clientX + 24, clientY + localY]
}

TestMain()
TestMain() {
    Assert.Begin()
    Strings.Init("zh")
    LauncherUi.ScreenReaderOverride := 0
    Assert.Equal(LauncherUi.ResolveRenderer("auto", false), "canvas",
        "auto renderer uses canvas without a screen reader")
    Assert.Equal(LauncherUi.ResolveRenderer("auto", true), "classic",
        "auto renderer falls back for a running screen reader")
    Assert.Equal(LauncherUi.ResolveRenderer("canvas", true), "canvas",
        "explicit canvas renderer is respected")
    Assert.Equal(LauncherUi.ResolveRenderer("classic", false), "classic",
        "explicit classic renderer is respected")

    ; Search: exact/prefix beats substring, multi-token narrows, fuzzy is last.
    items := [
        LauncherTestMakeItem("app:code", "app", "Visual Studio Code", "应用程序", ["code", "vscode"]),
        LauncherTestMakeItem("cmd:settings", "command", "Capslock2 设置…", "配置", ["settings", "config", "设置"]),
        LauncherTestMakeItem("win:1", "window", "我的文档", "窗口 · notepad.exe", ["notepad"]),
        LauncherTestMakeItem("app:chrome", "app", "Google Chrome", "应用程序", ["chrome", "browser"])
    ]
    rows := LauncherSearch.Search(items, "code")
    Assert.Equal(rows.Length, 1, "search finds the code app")
    Assert.Equal(rows[1]["Id"], "app:code", "keyword and title both match")
    rows := LauncherSearch.Search(items, "设置")
    Assert.Equal(rows[1]["Id"], "cmd:settings", "Chinese substring matches")
    rows := LauncherSearch.Search(items, "我的文")
    Assert.Equal(rows[1]["Id"], "win:1", "window title matches")
    rows := LauncherSearch.Search(items, "chrome 应用")
    Assert.Equal(rows.Length, 1, "multiple tokens use AND matching")
    rows := LauncherSearch.Search(items, "vsc")
    Assert.True(LauncherTestFindId(rows, "app:code") > 0, "word initials match")
    rows := LauncherSearch.Search(items, "chorme")
    Assert.True(LauncherTestFindId(rows, "app:chrome") > 0, "single-edit typo matches")
    rows := LauncherSearch.Search(items, "no-such-thing-xyz")
    Assert.Equal(rows.Length, 0, "no result when nothing matches")
    Assert.Equal(LauncherSearch.MatchHint(items[2], "设置"), "", "visible title matches need no alias hint")
    Assert.Equal(LauncherSearch.MatchHint(items[2], "settings"), "别名 settings", "keyword match is explained")
    Assert.Equal(LauncherSearch.MatchHint(LauncherTestMakeItem("app:acronym", "app", "Visual Studio Code", "应用程序", []), "vsc"),
        "首字母缩写", "acronym match is explained")
    Assert.Equal(LauncherSearch.MatchHint(items[4], "chorme"), "近似匹配", "near spelling match is explained")

    ; Usage boosts tie-breaks but must not let a fuzzy/recent item defeat an
    ; obviously better exact title.
    usageItems := [
        LauncherTestMakeItem("cmd:old", "command", "设置代理", "配置", ["proxy"], false, 0),
        LauncherTestMakeItem("cmd:new", "command", "Capslock2 设置…", "配置", ["settings"], false, 1)
    ]
    rows := LauncherSearch.Search(usageItems, "设置代理")
    Assert.Equal(rows[1]["Id"], "cmd:old", "exact title beats recent partial match")
    pinnedItem := LauncherTestMakeItem("cmd:pinned", "command", "写文件", "配置", ["write"], true, 0)
    rows := LauncherSearch.Search([LauncherTestMakeItem("cmd:other", "command", "写文件备份", "配置", [], false, 0), pinnedItem], "写文件")
    Assert.Equal(rows[1]["Id"], "cmd:pinned", "pinned exact match is preferred")

    Assert.Equal(LauncherSearch.KeyLabel("space"), "Caps+Space", "space key label")
    Assert.Equal(LauncherSearch.KeyLabel("alt_1"), "Caps+Alt+1", "alt prefix label")
    Assert.Equal(LauncherSearch.KeyLabel("win_wheelup"), "Caps+Win+WheelUp", "win prefix label")
    Assert.Equal(LauncherSearch.KeyLabel("pgdn"), "Caps+PgDn", "page key label")

    decoded := LauncherCatalog.DecodeIds('["cmd:settings","ai:summarize"]')
    Assert.Equal(decoded.Length, 2, "decode persisted ids")
    Assert.Equal(decoded[1], "cmd:settings", "decode order")
    Assert.Equal(LauncherCatalog.DecodeIds("bad json").Length, 0, "bad state is ignored")
    Assert.Equal(LauncherCatalog.EncodeIds(["a", "b"]), '["a","b"]', "encode ids")
    direct := LauncherCatalog.DirectItem("https://example.com")
    Assert.Equal(direct["Kind"], "direct", "URL is a direct result")
    Assert.Equal(direct["OpenTarget"], "https://example.com", "URL is preserved")
    Assert.False(IsObject(LauncherCatalog.DirectItem("not a path at all")), "plain text is not a direct result")
    hasResetPosition := false
    hasClearClipboard := false
    hasRebuildFiles := false
    hasPauseClipboard := false
    for spec in LauncherCatalog.CommandSpecs() {
        if (spec["Id"] = "resetLauncherPosition")
            hasResetPosition := true
        if (spec["Id"] = "clearClipboardHistory")
            hasClearClipboard := true
        if (spec["Id"] = "rebuildFileIndex")
            hasRebuildFiles := true
        if (spec["Id"] = "toggleClipboardHistoryPause")
            hasPauseClipboard := true
    }
    Assert.True(hasResetPosition, "launcher command catalog includes reset position")
    Assert.True(hasClearClipboard, "launcher command catalog includes clipboard clear")
    Assert.True(hasRebuildFiles, "launcher command catalog includes file-index rebuild")
    Assert.True(hasPauseClipboard, "launcher command catalog includes clipboard pause")

    ; Full hidden UI flow with real config, keymap, search and task services.
    tmpDir := A_Temp . "\capslock2-launcher-test-" . Random(100000, 999999)
    DirCreate(tmpDir)
    tmpDir := LongTestPath(tmpDir)
    configPath := tmpDir . "\Settings.ini"
    store := ConfigStore({Path: configPath, Explicit: true}, NullReporter())
    store.Load()
    Assert.Equal(store.GetRaw("Keymap", "space"), "Palette", "default Caps+Space opens launcher")
    Assert.Equal(store.GetRaw("Keymap", "alt_space"), "WindowToggleOnTop", "Alt+Space keeps window-on-top")
    Assert.Equal(store.GetRaw("Palette", "Pinned"), "", "launcher pin state starts empty")
    Assert.Equal(store.GetRaw("Palette", "Recent"), "", "launcher recent state starts empty")
    Assert.Equal(store.GetRaw("Palette", "Position"), "", "launcher position starts automatic")

    registry := AdapterRegistry()
    RegisterBuiltinAdapters(registry, LauncherTestDummyApp())
    keymapSvc := KeymapService(registry, store, NullReporter())
    windowSvc := LauncherTestWindow()
    existingExe := A_AhkPath
    windowSvc.Items := [Map(
        "Hwnd", 424242, "Title", "test.ahk - Visual Studio Code",
        "Exe", "Code.exe", "ExePath", existingExe, "Class", "Chrome_WidgetWin_1"
    )]
    windowSvc.Quicks := []
    fakeApps := [Map(
        "Id", "app:link:c:\apps\code.lnk", "Title", "Visual Studio Code",
        "LaunchKind", "link", "LaunchPath", "C:\Apps\code.lnk",
        "ExePath", existingExe, "Args", "", "IconSource", "",
        "Keywords", ["Visual Studio Code", "Code.exe"]
    )]
    LauncherUi._apps := fakeApps
    LauncherUi._appsTick := A_TickCount

    hitList := []
    saved := Map("Count", 0)
    commands := Map(
        "settings", (*) => hitList.Push("settings"),
        "toggleSuspend", (*) => hitList.Push("toggleSuspend")
    )
    errors := []
    tasks := TaskHost((msg) => errors.Push(msg))
    input := LauncherTestInput()
    ui := LauncherUi(tasks, store, NullReporter(), registry, keymapSvc,
        windowSvc, LauncherTestManaged(), LauncherTestAi(), commands, input,
        LauncherTestHotkeys(), (*) => (saved["Count"] += 1))
    ui.Show(true)
    Assert.True(IsObject(ui._gui), "hidden launcher window was created")
    Assert.True(ui._useCanvasRows, "default auto resolves to the self-drawn row renderer")
    Assert.True(ui._hoverOn, "hover mouse-move handler is registered")
    Assert.True(input.Released >= 1, "launcher releases the Caps layer for typing")
    Assert.Equal(ui._results[1]["Kind"], "header", "Home starts with a group heading")
    Assert.Equal(ui._results[1]["Title"], "常用命令", "first-run Home suggests common commands")
    Assert.Equal(ui._results[2]["Id"], "cmd:settings", "available command appears in suggestions")
    Assert.Equal(ui._results[3]["Kind"], "header", "window group follows the suggestions")
    Assert.Equal(ui._results[3]["Title"], "已打开的窗口", "window group header")
    Assert.Equal(ui._selected, 1, "Home selection skips the heading")
    Assert.False(HasProp(ui, "_closeBtn"), "the input field has no close button")
    Assert.False(HasProp(ui, "_clearBtn"), "the input field has no clear button")
    initialHomeHeight := ui._height

    ui._edit.Value := "code"
    ui._RefreshResults()
    Assert.False(HasProp(ui, "_clearBtn"), "query text does not bring back an input-field button")
    Assert.Equal(ui._edit.Value, "code", "query text stays in the edit control")
    codeIndex := LauncherTestFindId(ui._results, "app:link:c:\apps\code.lnk")
    Assert.True(codeIndex > 0, "application result is searchable by exe name")
    Assert.True(ui._slots[1]["IconShown"], "application icon is loaded for the visible row")
    if ui._useCanvasRows {
        Assert.True(IsObject(ui._canvas) and DllCall("IsWindow", "Ptr", ui._canvasHwnd, "Int"),
            "default renderer uses the self-drawn row canvas")
        Assert.Equal(ui._slots.Length, 8, "canvas keeps eight metadata slots")
        Assert.Equal(WinGetControls("ahk_id " . ui._canvasHwnd).Length, 0,
            "self-drawn row canvas has no child controls")
        canvasStyle := DllCall("GetWindowLongPtrW", "Ptr", ui._canvasHwnd, "Int", -16, "Ptr")
        Assert.True(canvasStyle & 0x100,
            "self-drawn row canvas accepts mouse notifications (SS_NOTIFY)")
        hitTest := DllCall("SendMessageW", "Ptr", ui._canvasHwnd, "UInt", 0x0084,
            "UPtr", 0, "Ptr", (10 << 16) | 10, "Ptr")
        Assert.Equal(hitTest, 1, "self-drawn row canvas reports client hit-testing")
    } else {
        iconSlotControls := ui._SlotControls(ui._slots[1])
        Assert.Equal(iconSlotControls.Length, 7, "slot redraw covers every visual control")
        Assert.True(iconSlotControls[7].Hwnd = ui._slots[1]["Icon"].Hwnd,
            "slot redraw includes the icon Picture control")
    }
    for row in ui._results {
        if (row["Id"] = "app:link:c:\apps\code.lnk") {
            Assert.Equal(row["WindowHwnd"], 424242, "running app points at its most recent window")
            Assert.Equal(row["WindowCount"], 1, "running app window count")
        }
    }
    windowIndex := LauncherTestFindId(ui._results, "win:424242")
    Assert.True(windowIndex > 0, "window remains searchable by title")
    windowRow := ui._results[windowIndex]
    windowActions := ui._BuildActions(windowRow)
    hasMaximizeWindow := false
    hasCloseWindow := false
    hasMoveWindow := false
    for actionRow in windowActions {
        if (actionRow["Title"] = "最大化窗口" or actionRow["Title"] = "还原窗口")
            hasMaximizeWindow := true
        if (actionRow["Title"] = "关闭窗口")
            hasCloseWindow := true
        if (actionRow["Title"] = "移到显示器 1")
            hasMoveWindow := true
    }
    Assert.True(hasMaximizeWindow, "window action view can maximize or restore")
    Assert.True(hasCloseWindow, "window action view can close the target window")
    if MonitorGetCount() > 1
        Assert.True(hasMoveWindow, "multi-monitor action view offers display targets")
    ui._ToggleMaximizeWindow(windowRow)
    Assert.Equal(windowSvc.MaximizedHwnds[1], 424242, "maximize action targets the row window")
    ui._MoveWindowToMonitor(windowRow, 2)
    Assert.Equal(windowSvc.MovedWindows[1][2], 2, "move action passes the monitor index")
    ui._CloseWindow(windowRow)
    Assert.Equal(windowSvc.ClosedHwnds[1], 424242, "close action targets the row window")
    savedFileIndex := ui._fileIndex
    savedMode := ui._mode
    ui._fileIndex := LauncherTestScanningIndex()
    ui._mode := "search"
    ui._UpdateFooter()
    Assert.Contains(ui._footer.Value, "文件索引重建中（上一版结果）", "footer reports an in-progress file rebuild")
    ui._fileIndex := savedFileIndex
    ui._mode := savedMode
    ui._UpdateFooter()
    Assert.False(InStr(ui._footer.Value, "文件索引重建中（上一版结果）") > 0,
        "footer hint disappears when the index is not scanning")
    codeHeight := ui._height
    codeFootY := ui._footY
    firstRowKey := ui._slots[1]["StateKey"]
    thirdRowKey := ui._slots[3]["StateKey"]
    ui._Move(1)
    Assert.Equal(ui._height, codeHeight, "selection changes do not resize the launcher")
    Assert.Equal(ui._footY, codeFootY, "selection changes do not move the footer")
    Assert.Equal(ui._slots[3]["StateKey"], thirdRowKey, "unrelated rows keep their render state")
    Assert.True(ui._slots[1]["StateKey"] != firstRowKey, "the previously selected row is updated")
    Assert.True(ui._slots[1]["IconShown"], "selection repaint keeps the icon loaded")
    ui._gui.Show("NoActivate x-10000 y-10000")
    hoverPoint := LauncherTestRowPoint(ui, windowIndex - 1)
    ui._lastMx := -99999
    ui._lastMy := -99999
    Assert.True(ui._ApplyHover(hoverPoint[1], hoverPoint[2]),
        "hover coordinates update the selected row immediately")
    if ui._useCanvasRows {
        Sleep(50)
        Assert.True(ui._canvasPaintCount > 0, "self-drawn canvas has painted the visible rows")
    }
    Assert.Equal(ui._selected, windowIndex - 1, "hover selects the row under the pointer")
    hoverSlot := ui._slots[windowIndex - ui._scroll]
    Assert.True(hoverSlot["IconShown"], "hover highlight keeps the newly selected row's icon loaded")
    if ui._useCanvasRows {
        clickRow := 0
        while (clickRow < ui._results.Length and (ui._IsHeaderAt(clickRow) or clickRow = ui._selected))
            clickRow += 1
        if (clickRow < ui._results.Length and clickRow >= ui._scroll
            and clickRow < ui._scroll + ui._slotsVisible) {
            clickLocalY := (clickRow - ui._scroll) * ui._rowH + ui._rowH // 2
            ui._lastClickTick := A_TickCount
            DllCall("SendMessageW", "Ptr", ui._canvasHwnd, "UInt", 0x0201, "UPtr", 1,
                "Ptr", (clickLocalY << 16) | 20)
            Assert.Equal(ui._selected, clickRow, "canvas hit-test selects the clicked row")
        }
    }
    if ui._useCanvasRows {
        rightTarget := windowIndex - 1
        rightLocalY := (rightTarget - ui._scroll) * ui._rowH + ui._rowH // 2
        DllCall("PostMessageW", "Ptr", ui._canvasHwnd, "UInt", 0x0205, "UPtr", 0,
            "Ptr", (rightLocalY << 16) | 24)
        rightDeadline := A_TickCount + 2000
        while ui._mode != "actions" and A_TickCount < rightDeadline
            Sleep(10)
        Assert.Equal(ui._mode, "actions", "right-button up opens the canvas action page")
        Assert.Equal(ui._actionReturnSelected, rightTarget,
            "right-click action page remembers the clicked row")
        ui._LeaveActions()
        Assert.Equal(ui._selected, rightTarget, "leaving right-click actions restores the row")
    }
    ui._selected := codeIndex - 1
    ui._EnterActions()
    Assert.Equal(ui._mode, "actions", "Ctrl+K enters action mode for an application")
    Assert.Contains(ui._results[1]["Title"], "动作", "action view shows a breadcrumb header")
    codeActionCount := ui._results.Length
    Assert.True(codeActionCount >= 5, "application action view has multiple actions")
    actionSelected := ui._selected
    headerStateKey := ui._slots[1]["StateKey"]
    headerPoint := LauncherTestRowPoint(ui, 0)
    ui._lastMx := -99999
    ui._lastMy := -99999
    Assert.True(ui._ApplyHover(headerPoint[1], headerPoint[2]),
        "hovering the action back bar highlights it")
    Assert.Equal(ui._headerHoverIndex, 0, "action back bar has its own hover state")
    Assert.Equal(ui._selected, actionSelected, "back bar hover keeps keyboard selection")
    Assert.True(ui._slots[1]["StateKey"] != headerStateKey,
        "back bar hover invalidates its row")
    if ui._useCanvasRows {
        DllCall("SendMessageW", "Ptr", ui._canvasHwnd, "UInt", 0x0201, "UPtr", 1,
            "Ptr", (ui._rowH // 2) << 16 | 20)
    } else {
        ui._ClickIndex(0)
    }
    backDeadline := A_TickCount + 1000
    while ui._mode = "actions" and A_TickCount < backDeadline
        Sleep(10)
    Assert.Equal(ui._mode, "search", "clicking the back bar returns from actions")
    Assert.Equal(ui._edit.Value, "code", "back bar click restores the action query")
    ui._selected := codeIndex - 1
    ui._EnterActions()
    ui._edit.Value := "固定"
    ui._RefreshActionResults()
    Assert.True(ui._results.Length < codeActionCount, "typing filters the action view")
    ui._LeaveActions()
    Assert.Equal(ui._mode, "search", "Esc in action view returns to the result list")
    Assert.Equal(ui._edit.Value, "code", "action view restores the query")
    Assert.Equal(ui._selected, codeIndex - 1, "action view restores the selected result")
    Assert.True(LauncherTestFindId(ui._results, "app:link:c:\apps\code.lnk") > 0, "results return after leaving actions")

    scrollRows := []
    loop 20
        scrollRows.Push(LauncherTestMakeItem("scroll:test:" . A_Index, "command",
            "Scroll test " . A_Index, "滚动行", ["scroll"]))
    ui._results := scrollRows
    ui._selected := 0
    ui._scroll := 0
    ui._mode := "search"
    ui._matchNotes := Map()
    ui._Render()
    Assert.True(ui._results.Length > ui._slotsVisible, "scroll fixture exceeds the viewport")
    ui._Move(ui._slotsVisible + 2)
    Assert.True(ui._scroll > 0, "moving past the viewport scrolls")
    scrollClickRow := ui._scroll + 1
    scrollClickY := (scrollClickRow - ui._scroll) * ui._rowH + ui._rowH // 2
    ui._lastClickTick := A_TickCount
    DllCall("SendMessageW", "Ptr", ui._canvasHwnd, "UInt", 0x0201, "UPtr", 1,
        "Ptr", (scrollClickY << 16) | 24)
    Assert.Equal(ui._selected, scrollClickRow,
        "canvas click after scrolling resolves the logical row")
    scrollPoint := LauncherTestRowPoint(ui, scrollClickRow)
    Assert.Equal(ui._RowIndexAtScreen(scrollPoint[1], scrollPoint[2]), scrollClickRow,
        "screen-to-row hit-testing also follows the scroll offset")

    ui._edit.Value := "翻译"
    ui._RefreshResults()
    Assert.True(LauncherTestFindId(ui._results, "key:keymap:t") > 0, "effective keymap binding is searchable")
    ui._edit.Value := Strings.T("光标左移")
    ui._RefreshResults()
    leftIndex := LauncherTestFindId(ui._results, "key:keymap:h")
    Assert.True(leftIndex > 0, "readable keymap action labels are searchable")
    Assert.Equal(ui._results[leftIndex]["Title"], Strings.T("光标左移"),
        "keymap result uses the shared readable action label")
    ui._edit.Value := "总结"
    ui._RefreshResults()
    Assert.True(LauncherTestFindId(ui._results, "ai:summarize") > 0, "AI action is searchable")
    ui._edit.Value := "sz"
    ui._RefreshResults()
    Assert.True(LauncherTestFindId(ui._results, "cmd:settings") > 0, "pinyin initials find built-in commands")
    Assert.Equal(ui._matchNotes["cmd:settings"], "别名 sz", "match source is available to the renderer")
    Assert.Contains(ui._slots[1]["DisplaySubtitle"], "别名 sz", "alias hint is appended to the visible subtitle")

    ui._edit.Value := "zzzzzz-not-found"
    ui._RefreshResults()
    Assert.Equal(ui._results.Length, 1, "no local result becomes an AI fallback candidate")
    Assert.Equal(ui._results[1]["Kind"], "ai", "AI fallback keeps the AI row kind")
    Assert.True(ui._results[1]["AiAssistant"], "AI fallback opens the assistant")
    Assert.Equal(ui._results[1]["AiPrompt"], "zzzzzz-not-found", "AI fallback keeps the query as the prompt")
    Assert.True(ui._results[1]["AiPromptSend"], "Enter on the AI fallback sends without a second Enter")
    Assert.Contains(ui._results[1]["Title"], "zzzzzz-not-found", "AI fallback title includes the query")
    Assert.Contains(ui._results[1]["Subtitle"], "Enter 直接发送", "AI fallback explains one-Enter sending")
    Assert.Contains(ui._footer.Value, "Ctrl+Enter 问 AI", "footer advertises the AI handoff shortcut")
    Assert.True(ui._IsAskAiShortcut(true, false, false),
        "Ctrl+Enter is the explicit ask-AI shortcut for a non-empty query")
    Assert.False(ui._IsAskAiShortcut(false, false, false),
        "plain Enter does not use the ask-AI shortcut")
    Assert.False(ui._IsAskAiShortcut(true, true, false),
        "Ctrl+Shift+Enter does not use the ask-AI shortcut")

    aiRegistry := LauncherTestAdapterRegistry()
    originalRegistry := ui._registry
    ui._registry := aiRegistry
    ui._ActivateSelected()
    deadline := A_TickCount + 1000
    while aiRegistry.Calls.Length < 1 and A_TickCount < deadline
        Sleep(10)
    Assert.Equal(aiRegistry.Calls.Length, 1, "Enter handoff calls the assistant adapter")
    Assert.Equal(aiRegistry.Calls[1]["Name"], "AiAssistant", "Enter handoff uses the assistant adapter")
    Assert.Equal(aiRegistry.Calls[1]["Args"].Length, 2, "Enter handoff passes the send flag")
    Assert.Equal(aiRegistry.Calls[1]["Args"][1], "zzzzzz-not-found",
        "Enter handoff carries the launcher query")
    Assert.Equal(aiRegistry.Calls[1]["Args"][2], "send", "Enter handoff requests immediate send")
    Assert.False(IsObject(ui._gui), "Enter handoff closes the launcher")

    ui.Show(true)
    ui._edit.Value := "zzzzzz-not-found"
    ui._RefreshResults()
    ui._AskAiQuery(true)
    deadline := A_TickCount + 1000
    while aiRegistry.Calls.Length < 2 and A_TickCount < deadline
        Sleep(10)
    Assert.Equal(aiRegistry.Calls.Length, 2, "explicit AI handoff calls the assistant adapter")
    Assert.Equal(aiRegistry.Calls[2]["Args"].Length, 2, "explicit handoff passes the send flag")
    Assert.Equal(aiRegistry.Calls[2]["Args"][1], "zzzzzz-not-found",
        "explicit handoff carries the launcher query")
    Assert.Equal(aiRegistry.Calls[2]["Args"][2], "send", "explicit handoff requests immediate send")
    Assert.False(IsObject(ui._gui), "explicit handoff closes the launcher")
    ui.Show(true)
    ui._registry := originalRegistry

    ; A web-capable assistant shows the default-mode candidate first and the
    ; opposite mode second. The default candidate follows the config flag;
    ; choosing the alternate candidate passes its explicit mode to AiAssistant.
    ui._ai.WebSearchAvailable := true
    ui._registry := aiRegistry
    store.Set("AI", "WebSearch", "0")
    ui._edit.Value := "zzzzzz-not-found"
    ui._RefreshResults()
    Assert.Equal(ui._results.Length, 2, "web-capable launcher shows default and alternate AI modes")
    Assert.False(ui._results[1]["AiWebSearch"], "configured default off is the first AI candidate")
    Assert.True(ui._results[2]["AiWebSearch"], "the second AI candidate uses the opposite mode")
    Assert.Contains(ui._results[1]["Title"], "不联网·默认", "default candidate names its mode")
    Assert.Contains(ui._results[2]["Title"], "联网", "alternate candidate names the other mode")
    store.Set("AI", "WebSearch", "1")
    ui._RefreshResults()
    Assert.True(ui._results[1]["AiWebSearch"], "configured default on is the first AI candidate")
    Assert.False(ui._results[2]["AiWebSearch"], "default-on alternate candidate is off")
    defaultCalls := aiRegistry.Calls.Length
    ui._ActivateSelected()
    deadline := A_TickCount + 1000
    while aiRegistry.Calls.Length <= defaultCalls and A_TickCount < deadline
        Sleep(10)
    Assert.Equal(aiRegistry.Calls.Length, defaultCalls + 1, "default AI candidate hands off")
    Assert.Equal(aiRegistry.Calls[defaultCalls + 1]["Args"].Length, 2,
        "default candidate omits the override and follows the configured default")
    ui.Show(true)
    ui._registry := aiRegistry
    ui._edit.Value := "zzzzzz-not-found"
    ui._RefreshResults()
    ui._selected := 1
    alternateCalls := aiRegistry.Calls.Length
    ui._ActivateSelected()
    deadline := A_TickCount + 1000
    while aiRegistry.Calls.Length <= alternateCalls and A_TickCount < deadline
        Sleep(10)
    Assert.Equal(aiRegistry.Calls.Length, alternateCalls + 1, "alternate AI candidate hands off")
    Assert.Equal(aiRegistry.Calls[alternateCalls + 1]["Args"].Length, 3,
        "alternate candidate passes an explicit web override")
    Assert.Equal(aiRegistry.Calls[alternateCalls + 1]["Args"][3], "noweb",
        "default-on alternate candidate tells the assistant to skip web search")
    ui.Show(true)
    ui._registry := originalRegistry
    ui._ai.WebSearchAvailable := false

    chatStub := LauncherTestChatPopup()
    ui._aiPopup := chatStub
    ui._registry := aiRegistry
    ui._gui.Show("NoActivate x-10000 y-10000")
    ui._edit.Value := "zzzzzz-not-found"
    ui._RefreshResults()
    ui._ActivateSelected()
    Assert.Equal(ui._mode, "chat", "embedded handoff enters chat in the launcher window")
    Assert.Equal(chatStub.AttachCalls, 1, "handoff attaches the existing chat surface")
    Assert.True(chatStub.AttachBottom > ui._chatBottom,
        "chat receives the monitor work bottom for height calculations")
    Assert.True(ui._edit.Visible, "the shared native input Edit stays visible in chat mode")
    Assert.True(chatStub.Layout.Has("Edit") and chatStub.Layout["Edit"].Hwnd = ui._edit.Hwnd,
        "chat receives the same native input Edit instance")
    Assert.True(ui._searchBorder.Visible and ui._searchBg.Visible and ui._searchChip.Visible,
        "the Caps search field shell and badge stay visible in chat mode")
    Assert.False(ui._canvas.Visible, "result canvas is hidden in chat mode")
    inputTopBefore := ui._placedY + ui._topPad
    Assert.Equal(chatStub.Layout["InputTop"], inputTopBefore, "chat anchors at the search input top")
    Assert.Equal(chatStub.Layout["Pad"], ui._pad, "chat reuses the launcher input padding")
    Assert.Equal(chatStub.Layout["ComposerH"], ui._headerH, "chat reuses the launcher input height")
    chatTopBefore := ui._placedY
    chatBottomBefore := ui._placedY + ui._height
    chatTargetH := ui._height + 160
    chatStub._composerY := chatTargetH - 180
    ui.OnAiChatLayout(chatTargetH, {Old: [], New: [], Intro: true})
    Assert.Equal(ui._height, chatTargetH, "intro uses the final window geometry immediately")
    Assert.Equal(ui._placedY + chatStub._composerY, inputTopBefore,
        "intro leaves the search input rectangle anchored")
    Assert.True(ui._placedY < chatTopBefore, "the final window is already higher than the old launcher")
    WinGetPos(, , , &introWindowH, "ahk_id " . ui._gui.Hwnd)
    Assert.Equal(introWindowH, chatTargetH, "intro immediately uses the final window height")
    Assert.False(tasks.Has("launcher.chat.clip"), "intro no longer schedules a window-region reveal")
    Assert.False(tasks.Has("launcher.chat.resize"), "intro no longer animates window geometry")
    instantH := chatTargetH + 40
    chatStub._composerY := instantH - 180
    ui.OnAiChatLayout(instantH, {Instant: true})
    Assert.Equal(ui._height, instantH, "streaming layout applies its height without a tween")
    Assert.False(tasks.Has("launcher.chat.resize"), "streaming layout schedules no resize animation")
    ui._OnEscape()
    Assert.Equal(chatStub.OnEscCalls, 1, "Esc is delegated to the embedded chat")
    Assert.False(IsObject(ui._gui), "Esc in chat closes the launcher directly")
    ui._aiPopup := ""
    ui._registry := originalRegistry
    ui.Show(true)

    ui._ai.EnabledValue := false
    ui._edit.Value := "zzzzzz-not-found"
    ui._RefreshResults()
    Assert.Equal(ui._results.Length, 0, "no-results search without AI")
    Assert.True(ui._empty.Visible, "empty-state label is shown without AI")
    Assert.Equal(ui._empty.Value, "没有匹配项", "empty-state text")
    Assert.False(InStr(ui._footer.Value, "问 AI") > 0,
        "AI shortcut hint is absent when AI is disabled")
    Assert.False(ui._IsAskAiShortcut(true, false, false),
        "Ctrl+Enter does not ask AI while AI is disabled")
    ui._ai.EnabledValue := true

    ui._edit.Value := "https://example.com"
    ui._RefreshResults()
    Assert.Equal(ui._results[1]["Kind"], "direct", "URL result is first")

    ui._edit.Value := "设置"
    ui._RefreshResults()
    settingsIndex := LauncherTestFindId(ui._results, "cmd:settings")
    Assert.True(settingsIndex > 0, "command is searchable")
    Assert.True(ui._height < initialHomeHeight, "window height shrinks without extra rows")
    ui._selected := settingsIndex - 1
    ui._ActivateSelected()
    deadline := A_TickCount + 1500
    while hitList.Length = 0 and A_TickCount < deadline
        Sleep(10)
    Assert.Equal(hitList.Length, 1, "Enter runs the command once")
    Assert.Equal(hitList[1], "settings", "command closure ran")
    Assert.True(not IsObject(ui._gui), "launcher closes after running an item")
    Assert.Contains(store.GetRaw("Palette", "Recent"), "cmd:settings", "successful item is remembered")
    Assert.True(saved["Count"] >= 1, "state save callback was invoked")

    ; Reopen: recent items are on Home. Ctrl+K enters the action view and pinning
    ; is persisted in [Palette].
    ui.Show(true)
    Assert.True(LauncherTestFindId(ui._results, "cmd:settings") > 0, "recent command is on Home")
    Assert.Equal(ui._results[1]["Kind"], "header", "Home group heading precedes recent items")
    Assert.Equal(ui._results[1]["Title"], "最近使用", "recent group header")
    recentHomeHeight := ui._height
    ui._edit.Value := "设置"
    ui._RefreshResults()
    Assert.True(ui._height < recentHomeHeight, "fewer results use a shorter window")
    settingsIndex := LauncherTestFindId(ui._results, "cmd:settings")
    ui._selected := settingsIndex - 1
    ui._EnterActions()
    Assert.Equal(ui._mode, "actions", "Ctrl+K enters action mode")
    Assert.True(ui._results.Length >= 1, "action menu is populated")
    Assert.Equal(ui._results[1]["Kind"], "header", "action view identifies its parent item")
    Assert.True(IsObject(ui._actionParent), "action view keeps its parent")
    ui._LeaveActions()
    Assert.Equal(ui._mode, "search", "Esc in action view returns to the result list")
    Assert.Equal(ui._edit.Value, "设置", "action view restores the query")
    Assert.Equal(ui._selected, settingsIndex - 1, "action view restores the selected result")
    Assert.True(LauncherTestFindId(ui._results, "cmd:settings") > 0, "results return after leaving actions")
    ui._EnterActions()
    pinAction := ""
    for actionRow in ui._results {
        if (actionRow["Title"] = "固定到首页")
            pinAction := actionRow
    }
    Assert.True(IsObject(pinAction), "pin action exists")
    if IsObject(pinAction)
        pinAction["Callback"].Call()
    ui._Close(false)
    Assert.Contains(store.GetRaw("Palette", "Pinned"), "cmd:settings", "pin is persisted")

    ui.Show(true)
    Assert.Equal(ui._results[1]["Kind"], "header", "pinned group has a heading")
    Assert.Equal(ui._results[1]["Title"], "固定", "pinned group header")
    pinnedIndex := LauncherTestFindId(ui._results, "cmd:settings")
    Assert.True(pinnedIndex > 0, "pinned item remains on Home")
    Assert.True(ui._results[pinnedIndex]["Pinned"], "pinned item is marked")
    Assert.Equal(ui._selected, pinnedIndex - 1, "pinned item is the first selectable Home result")

    ; A second pinned item shows up first; Ctrl+K can move a pinned item upward.
    ui._edit.Value := "暂停"
    ui._RefreshResults()
    suspendIndex := LauncherTestFindId(ui._results, "cmd:toggleSuspend")
    Assert.True(suspendIndex > 0, "second command is searchable")
    ui._selected := suspendIndex - 1
    ui._EnterActions()
    pinSuspendAction := ""
    for actionRow in ui._results {
        if (actionRow["Title"] = "固定到首页")
            pinSuspendAction := actionRow
    }
    Assert.True(IsObject(pinSuspendAction), "second command can be pinned")
    if IsObject(pinSuspendAction)
        pinSuspendAction["Callback"].Call()
    ui._Close(false)

    ui.Show(true)
    suspendIndex := LauncherTestFindId(ui._results, "cmd:toggleSuspend")
    settingsIndex := LauncherTestFindId(ui._results, "cmd:settings")
    Assert.True(suspendIndex > 0 and settingsIndex > 0, "both pinned items are on Home")
    Assert.True(suspendIndex < settingsIndex, "newest pinned item starts at the top")
    ui._selected := settingsIndex - 1
    ui._EnterActions()
    moveUpAction := ""
    for actionRow in ui._results {
        if (actionRow["Title"] = "上移固定项")
            moveUpAction := actionRow
    }
    Assert.True(IsObject(moveUpAction), "pinned items can move up from the action view")
    if IsObject(moveUpAction)
        moveUpAction["Callback"].Call()
    ui._Close(false)

    ui.Show(true)
    suspendIndex := LauncherTestFindId(ui._results, "cmd:toggleSuspend")
    settingsIndex := LauncherTestFindId(ui._results, "cmd:settings")
    Assert.True(settingsIndex < suspendIndex, "moving a pinned item updates its Home position")
    Assert.True(InStr(store.GetRaw("Palette", "Pinned"), "cmd:settings") < InStr(store.GetRaw("Palette", "Pinned"), "cmd:toggleSuspend"),
        "new pinned order is persisted")
    ui._selected := settingsIndex - 1
    ui._EnterActions()
    moveDownAction := ""
    moveUpAgain := ""
    for actionRow in ui._results {
        if (actionRow["Title"] = "下移固定项")
            moveDownAction := actionRow
        if (actionRow["Title"] = "上移固定项")
            moveUpAgain := actionRow
    }
    Assert.True(IsObject(moveDownAction), "the first pinned item can move down")
    Assert.False(IsObject(moveUpAgain), "the first pinned item has no move-up action")
    ui._Close(false)
    hitCountBeforePin := hitList.Length
    Assert.True(ui.ActivatePinnedSlot(1), "PalettePin resolves the first pinned slot")
    deadline := A_TickCount + 1200
    while hitList.Length = hitCountBeforePin and A_TickCount < deadline
        Sleep(10)
    Assert.Equal(hitList.Length, hitCountBeforePin + 1, "pinned slot runs its default action once")
    Assert.Equal(hitList[hitList.Length], "settings", "pinned slot uses the current pinned order")
    Assert.False(ui.ActivatePinnedSlot(99), "out-of-range pinned slot is rejected")
    Assert.False(ui.ActivatePinnedSlot("x"), "non-numeric pinned slot is rejected")

    ; Manual window position: drag regions exist, the moved coordinates are
    ; persisted, restored on the next show, and can be cleared for auto-centering.
    ui.Show(true)
    Assert.False(ui._savedPlacementUsed, "automatic placement is used before any drag")
    MonitorGetWorkArea(MonitorGetPrimary(), &autoLeft, &autoTop, &autoRight, &autoBottom)
    inputCenterY := ui._placedY + ui._topPad + ui._headerH // 2
    workCenterY := autoTop + (autoBottom - autoTop) // 2
    scale := ui._scale
    margin := Round(8 * scale)
    maxHeight := ui._topPad + ui._headerH + ui._gap
        + ui._slotsVisible * ui._rowH + Round(4 * scale)
        + ui._footerH + ui._bottomPad
    centeredY := Round(autoTop + (autoBottom - autoTop) / 2 - ui._topPad - ui._headerH / 2)
    canCenter := centeredY >= autoTop + margin
        and centeredY + maxHeight <= autoBottom - margin
    if canCenter
        Assert.True(Abs(inputCenterY - workCenterY) <= 2,
            "automatic launcher placement centers the search field vertically")
    else
        Assert.True(ui._placedY >= autoTop + margin
            and ui._placedY + ui._height <= autoBottom - margin,
            "automatic launcher placement stays inside a small work area")
    searchRect := Buffer(16, 0)
    DllCall("user32\SendMessageW", "Ptr", ui._edit.Hwnd, "UInt", 0x00B2,
        "Ptr", 0, "Ptr", searchRect.Ptr, "Ptr", 0)
    Assert.True(NumGet(searchRect, 4, "Int") > 0,
        "the Caps+Space search Edit centers its text and caret vertically")
    Assert.True(UiDragRects.Has(ui._gui.Hwnd), "launcher registers a drag region")
    dragInfo := UiDragRects[ui._gui.Hwnd]
    Assert.Equal(dragInfo.Rects.Length, 2, "top strip and Caps chip are draggable")
    MonitorGetWorkArea(MonitorGetPrimary(), &workLeft, &workTop, &workRight, &workBottom)
    testX := workLeft + 10
    testY := workBottom - ui._height
    ui._gui.Move(testX, testY)
    DllCall("PostMessageW", "Ptr", ui._gui.Hwnd, "UInt", 0x0232, "UPtr", 0, "Ptr", 0)
    Sleep(50)
    position := Json.Parse(store.GetRaw("Palette", "Position"))
    Assert.True(position.Ok and (position.Value is Array) and position.Value.Length = 2,
        "moved window coordinates are persisted")
    if (position.Ok and (position.Value is Array) and position.Value.Length = 2) {
        Assert.Equal(position.Value[1], testX, "persisted position X")
        Assert.Equal(position.Value[2], testY, "persisted position Y")
    }
    ui._Close(false)
    ui.Show(true)
    Assert.True(ui._savedPlacementUsed, "saved position is restored on the next show")
    Assert.Equal(ui._placedX, testX, "restored position X")
    Assert.Equal(ui._placedY, testY, "restored position Y")
    ui.ResetSavedPosition()
    Assert.Equal(store.GetRaw("Palette", "Position"), "", "reset clears the saved position")
    ui._Close(false)
    ui.Show(true)
    Assert.False(ui._savedPlacementUsed, "reset returns to automatic placement")
    ui._Close(false)

    ; First-batch tools are prepended to ordinary results and can use the action page.
    ui.Show(true)
    ui._edit.Value := "2+3"
    ui._RefreshResults()
    Assert.Equal(ui._results[1]["Kind"], "tool", "calculator result is a tool item")
    Assert.Equal(ui._results[1]["Title"], "2+3 = 5", "calculator result title")
    Assert.Equal(ui._results[1]["CopyText"], "5", "calculator result copies its value")
    ui._EnterActions()
    hasCopyResult := false
    for actionRow in ui._results {
        if (actionRow["Title"] = "复制结果")
            hasCopyResult := true
    }
    Assert.True(hasCopyResult, "tool action page can copy the result")
    ui._LeaveActions()
    Assert.Equal(ui._selected, 0, "leaving tool actions restores the result selection")

    ui._edit.Value := "大写 1234.56"
    ui._RefreshResults()
    Assert.Equal(ui._results[1]["Kind"], "tool", "uppercase prefix result is a tool item")
    Assert.Equal(ui._results[1]["Badge"], "大写", "uppercase result badge")
    Assert.Equal(ui._results[1]["CopyText"], "壹仟贰佰叁拾肆元伍角陆分", "uppercase copy text")
    Assert.Equal(ui._results[1]["ExtraCopyActions"][1]["CopyText"],
        "人民币壹仟贰佰叁拾肆元伍角陆分", "RMB-prefixed alternative is available")
    ui._EnterActions()
    hasRmbCopy := false
    for actionRow in ui._results {
        if (actionRow["Title"] = "复制带人民币前缀")
            hasRmbCopy := true
    }
    Assert.True(hasRmbCopy, "uppercase action page offers the RMB-prefixed copy")
    ui._LeaveActions()

    ui._edit.Value := "10 km to mi"
    ui._RefreshResults()
    Assert.Equal(ui._results[1]["Kind"], "tool", "unit conversion is a tool item")
    Assert.Equal(ui._results[1]["CopyText"], "6.213711922 mi", "unit conversion copy text")

    ui._edit.Value := "g caps lock"
    ui._RefreshResults()
    Assert.Equal(ui._results.Length, 1, "explicit web prefix is exclusive")
    Assert.Equal(ui._results[1]["DirectKind"], "websearch", "web search is a direct result")
    Assert.Equal(ui._results[1]["OpenTarget"],
        "https://www.google.com/search?q=caps%20lock", "web search opens the encoded URL")
    ui._EnterActions()
    hasSearchLinkCopy := false
    for actionRow in ui._results {
        if (actionRow["Title"] = "复制搜索链接")
            hasSearchLinkCopy := true
    }
    Assert.True(hasSearchLinkCopy, "web search action page can copy its URL")
    ui._LeaveActions()
    Assert.Equal(ui._edit.Value, "g caps lock", "leaving web search actions restores its query")
    ui._Close(false)

    ; Text snippets from [Snippet.*] appear as stable search rows.
    store.Replace("Snippet.Mail", Map("Label", "我的邮箱", "Alias", "mail, email",
        "Text", "hello\nworld {{date}}", "Enabled", "1"))
    store.Replace("Snippet.Off", Map("Label", "关闭的片段", "Alias", "hidden-snippet",
        "Text", "secret", "Enabled", "0"))
    ui.Show(true)
    ui._edit.Value := "mail"
    ui._RefreshResults()
    snippetIndex := LauncherTestFindId(ui._results, "snippet:mail")
    Assert.True(snippetIndex > 0, "enabled snippet is searchable by alias")
    if (snippetIndex > 0) {
        snippetRow := ui._results[snippetIndex]
        Assert.Equal(snippetRow["Kind"], "snippet", "snippet row kind")
        Assert.Equal(snippetRow["Title"], "我的邮箱", "snippet label")
        Assert.Contains(snippetRow["Subtitle"], "hello", "snippet preview")
        Assert.Equal(snippetRow["SnippetText"], "hello`nworld {{date}}", "snippet text is decoded")
        ui._selected := snippetIndex - 1
        ui._EnterActions()
        hasCopySnippet := false
        for actionRow in ui._results {
            if (actionRow["Title"] = "复制片段")
                hasCopySnippet := true
        }
        Assert.True(hasCopySnippet, "snippet action page can copy the text")
        ui._LeaveActions()
    }
    ui._edit.Value := "hidden-snippet"
    ui._RefreshResults()
    Assert.Equal(LauncherTestFindId(ui._results, "snippet:off"), 0, "disabled snippet is not listed")
    ui._Close(false)

    ; Indexed file names appear inside normal search and expose file actions.
    fileRoot := tmpDir . "\files"
    DirCreate(fileRoot)
    probeFile := fileRoot . "\launcher-file-probe.txt"
    FileAppend("probe", probeFile, "UTF-8")
    store.Set("FileSearch", "Dirs", fileRoot)
    fileIndex := LauncherFileIndex(store, "", NullReporter())
    fileIndex.Warm()
    ui._fileIndex := fileIndex
    ui.Show(true)
    ui._edit.Value := "launcher-file-probe"
    ui._RefreshResults()
    fileIndexPos := LauncherTestFindId(ui._results, "file:" . StrLower(probeFile))
    Assert.True(fileIndexPos > 0, "indexed file name appears in launcher search")
    if (fileIndexPos > 0) {
        fileRow := ui._results[fileIndexPos]
        Assert.Equal(fileRow["Kind"], "file", "file result kind")
        Assert.True(fileRow["FullPath"] = probeFile, "file result keeps its full path")
        fileSlot := ui._slots[fileIndexPos - ui._scroll]
        Assert.True(fileSlot["IconShown"],
            "file result uses a real shell icon instead of the text badge")
        ui._selected := fileIndexPos - 1
        ui._EnterActions()
        hasOpenLocation := false
        hasCopyPath := false
        for actionRow in ui._results {
            if (actionRow["Title"] = "打开所在位置")
                hasOpenLocation := true
            if (actionRow["Title"] = "复制路径")
                hasCopyPath := true
        }
        Assert.True(hasOpenLocation, "file action page can reveal the location")
        Assert.True(hasCopyPath, "file action page can copy the path")
        ui._LeaveActions()
    }
    ui._RememberFile(probeFile)
    Assert.Equal(ui._recentFiles[1], probeFile, "opened file is remembered for this session")
    ui._edit.Value := "ext:txt launcher-file-probe"
    ui._RefreshResults()
    Assert.True(LauncherTestFindId(ui._results, "file:" . StrLower(probeFile)) > 0,
        "file extension filter works in the launcher")
    Assert.Equal(ui._results[1]["Kind"], "file", "filtered file results rank first")
    ui._edit.Value := "ext:txt"
    ui._RefreshResults()
    Assert.True(ui._results.Length > 0, "filter-only query lists files")
    for rowItem in ui._results
        Assert.Equal(rowItem["Kind"], "file", "filter-only query suppresses non-file categories")
    ui._edit.Value := "ext:txt mail"
    ui._RefreshResults()
    Assert.True(LauncherTestFindId(ui._results, "snippet:mail") > 0,
        "remaining words still search non-file categories")
    ui._Close(false)

    ; Clipboard history entries join search and expose copy/paste/delete actions.
    clipPath := tmpDir . "\clipboard-ui-history.json"
    clipHistory := ClipboardHistory(store, NullReporter(), clipPath, false)
    clipHistory.RecordText("clipboard-ui-probe")
    ui._clipboardHistory := clipHistory
    ui.Show(true)
    ui._edit.Value := "clipboard-ui-probe"
    ui._RefreshResults()
    clipPos := 0
    for index, rowItem in ui._results {
        if (rowItem["Kind"] = "clip" and rowItem["ClipText"] = "clipboard-ui-probe") {
            clipPos := index
            break
        }
    }
    Assert.True(clipPos > 0, "clipboard history entry appears in launcher search")
    if (clipPos > 0) {
        clipRow := ui._results[clipPos]
        Assert.Equal(clipRow["Kind"], "clip", "clipboard result kind")
        Assert.Equal(clipRow["ClipText"], "clipboard-ui-probe", "clipboard result keeps its text")
        ui._selected := clipPos - 1
        ui._EnterActions()
        hasCopyClip := false
        hasPasteClip := false
        hasDeleteClip := false
        hasFavoriteClip := false
        for actionRow in ui._results {
            if (actionRow["Title"] = "复制文本")
                hasCopyClip := true
            if (actionRow["Title"] = "粘贴到来源窗口")
                hasPasteClip := true
            if (actionRow["Title"] = "删除此条")
                hasDeleteClip := true
            if (actionRow["Title"] = "收藏")
                hasFavoriteClip := true
        }
        Assert.True(hasCopyClip, "clipboard action page can copy the text")
        Assert.True(hasPasteClip, "clipboard action page can paste into the source window")
        Assert.True(hasDeleteClip, "clipboard action page can delete the entry")
        Assert.True(hasFavoriteClip, "clipboard action page can favorite the entry")
        ui._LeaveActions()
        ui._ToggleClipFavorite(clipRow)
        Assert.Equal(clipHistory.FavoriteCount(), 1, "favorite action updates history")
        ui._RefreshResults()
        favoritePos := 0
        for index, rowItem in ui._results {
            if (rowItem["Kind"] = "clip" and rowItem["ClipText"] = "clipboard-ui-probe") {
                favoritePos := index
                break
            }
        }
        Assert.True(favoritePos > 0 and ui._results[favoritePos]["Favorite"],
            "favorite clipboard row remains searchable and marked")
        ui._RemoveClipItem(ui._results[favoritePos])
        Assert.Equal(clipHistory.Count(), 0, "removing a clipboard item updates history")
        Assert.Equal(clipHistory.FavoriteCount(), 0, "removing a favorite updates favorite count")
        ui._Close(false)
    } else {
        ui._Close(false)
    }

    ; Configured custom commands are searchable stable rows.
    store.Replace("LauncherCommand.OpenNotes", Map(
        "Label", "打开记事本", "Alias", "notes,notegui", "Program", "notepad.exe",
        "Arguments", "", "WorkingDir", tmpDir, "RunAsAdmin", "0", "Enabled", "1"))
    store.Replace("LauncherCommand.Off", Map(
        "Label", "关闭的自定义命令", "Alias", "offcustom", "Program", "calc.exe", "Enabled", "0"))
    ui.Show(true)
    ui._edit.Value := "notegui"
    ui._RefreshResults()
    customPos := LauncherTestFindId(ui._results, "custom:opennotes")
    Assert.True(customPos > 0, "custom command is searchable by alias")
    if (customPos > 0) {
        customRow := ui._results[customPos]
        Assert.Equal(customRow["Kind"], "custom", "custom command kind")
        Assert.Equal(customRow["Title"], "打开记事本", "custom command label")
        Assert.Equal(customRow["CustomProgram"], "notepad.exe", "custom command program")
        Assert.Equal(customRow["CustomWorkingDir"], tmpDir, "custom command working directory")
        Assert.True(customRow["Stable"], "custom command is a stable launcher row")
        ui._selected := customPos - 1
        ui._EnterActions()
        hasPinCustom := false
        for actionRow in ui._results {
            if (actionRow["Title"] = "固定到首页")
                hasPinCustom := true
        }
        Assert.True(hasPinCustom, "custom command can be pinned")
        ui._LeaveActions()
    }
    ui._edit.Value := "offcustom"
    ui._RefreshResults()
    Assert.Equal(LauncherTestFindId(ui._results, "custom:off"), 0, "disabled custom command is not listed")
    ui._Close(false)

    ; A window can be destroyed outside _Close (for example by shell/app
    ; shutdown). The next Caps+Space must not fail on stale Gui/control refs.
    ui.Show(true)
    ui._gui.Destroy()
    ui.Show(true)
    Assert.True(IsObject(ui._gui) and DllCall("IsWindow", "Ptr", ui._gui.Hwnd, "Int"),
        "Show rebuilds a window after its Gui was destroyed externally")
    oldEditHwnd := ui._edit.Hwnd
    DllCall("DestroyWindow", "Ptr", oldEditHwnd)
    ui.Show(true)
    Assert.True(IsObject(ui._gui) and IsObject(ui._edit)
        and DllCall("IsWindow", "Ptr", ui._edit.Hwnd, "Int"),
        "Show recovers from a destroyed child control")
    ui._Close(false)

    ; Classic renderer remains available as a one-setting rollback path.
    store.Set("Palette", "Renderer", "auto")
    LauncherUi.ScreenReaderOverride := 1
    ui.Show(true)
    Assert.False(ui._useCanvasRows,
        "auto renderer falls back to classic while a screen reader is running")
    Assert.True(IsObject(ui._slots[1]["Bg"]),
        "screen-reader fallback exposes per-row classic controls")
    ui._Close(false)
    LauncherUi.ScreenReaderOverride := 0
    store.Set("Palette", "Renderer", "classic")
    ui.Show(true)
    Assert.False(ui._useCanvasRows, "Palette.Renderer=classic selects the old renderer")
    Assert.True(IsObject(ui._slots[1]["Bg"]) and IsObject(ui._slots[1]["Icon"]),
        "classic renderer builds per-row child controls")
    Assert.False(ui._canvasPaintOn, "classic renderer does not install the canvas paint subclass")
    ui._edit.Value := "code"
    ui._RefreshResults()
    fallbackCodeIndex := LauncherTestFindId(ui._results, "app:link:c:\apps\code.lnk")
    Assert.True(fallbackCodeIndex > 0, "classic renderer still finds the fixture application")
    ui._selected := fallbackCodeIndex - 1
    ui._EnterActions()
    Assert.Equal(ui._mode, "actions", "classic renderer enters action mode")
    ui._gui.Show("NoActivate x-10000 y-10000")
    fallbackHeaderState := ui._slots[1]["StateKey"]
    fallbackPoint := LauncherTestRowPoint(ui, 0)
    ui._lastMx := -99999
    ui._lastMy := -99999
    Assert.True(ui._ApplyHover(fallbackPoint[1], fallbackPoint[2]),
        "classic renderer highlights the action back bar")
    Assert.Equal(ui._headerHoverIndex, 0, "classic back bar has hover state")
    Assert.True(ui._slots[1]["StateKey"] != fallbackHeaderState,
        "classic back bar hover invalidates its row")
    ui._ClickIndex(0)
    fallbackDeadline := A_TickCount + 1000
    while ui._mode = "actions" and A_TickCount < fallbackDeadline
        Sleep(10)
    Assert.Equal(ui._mode, "search", "classic back bar click returns from actions")
    ui._Move(1)
    Assert.True(ui._selected >= 0, "classic renderer remains operable")
    ui._Close(false)
    store.Set("Palette", "Renderer", "canvas")

    UiTheme.Apply("light")
    Assert.Equal(UiTheme.Bg, "F3F3F3", "light theme palette is active")
    ui.Show(true)
    Assert.True(ui._useCanvasRows, "canvas renderer works in the light theme")
    ui._gui.Show("NoActivate x-10000 y-10000")
    ui._InvalidateCanvas()
    Sleep(50)
    Assert.True(ui._canvasPaintCount > 0, "canvas paints under the light theme")
    ui._Close(false)
    UiTheme.Apply("dark")
    Assert.Equal(UiTheme.Bg, "282828", "dark theme palette is restored")

    ; Repeated hidden Show/Close must release the window-proc callback and all
    ; per-window HICONs instead of growing GDI/User handles every open.
    procHandle := DllCall("GetCurrentProcess", "Ptr")
    loop 3 {
        ui.Show(true)
        ui._edit.Value := "code"
        ui._RefreshResults()
        ui._Close(false)
    }
    gdiBefore := DllCall("GetGuiResources", "Ptr", procHandle, "UInt", 0, "UInt")
    userBefore := DllCall("GetGuiResources", "Ptr", procHandle, "UInt", 1, "UInt")
    loop 30 {
        ui.Show(true)
        ui._edit.Value := "code"
        ui._RefreshResults()
        Assert.True(ui._useCanvasRows and ui._canvasPaintOn, "canvas lifecycle opened")
        ui._Close(false)
        Assert.False(ui._canvasPaintOn or ui._canvasProcCb != 0 or IsObject(ui._canvasIcons),
            "canvas lifecycle released the WndProc and icon cache")
    }
    gdiAfter := DllCall("GetGuiResources", "Ptr", procHandle, "UInt", 0, "UInt")
    userAfter := DllCall("GetGuiResources", "Ptr", procHandle, "UInt", 1, "UInt")
    Assert.True(gdiAfter - gdiBefore <= 8,
        "repeated launcher Show/Close does not grow GDI handles")
    Assert.True(userAfter - userBefore <= 8,
        "repeated launcher Show/Close does not grow User handles")

    ; The settings launcher page loads the dynamic rows and switches sections.
    settingsCommands := Map("reload", (*) => true, "reloadScript", (*) => true)
    settingsHotkeys := LauncherTestHotkeys()
    ConfigCompare.ExampleOverride := A_ScriptDir . "\..\..\Settings.ini.example"
    settingsUi := SettingsGui(SettingsModel(store, registry, windowSvc), settingsCommands,
        NullReporter(), input, tasks, settingsHotkeys, "", fileIndex, clipHistory)
    settingsUi.Show(true)
    Assert.Equal(settingsUi._pageControls.Length, 8, "settings builds eight managed pages")
    Assert.Equal(settingsUi._pageDescriptions.Length, 8, "settings has one description per page")
    Assert.Equal(settingsUi._redrawDepth, 0, "page setup leaves window redraw enabled")
    Assert.Equal(settingsUi._pageHeading.Value, "基础", "settings shows the active page heading")
    Assert.True(settingsUi._pageDescription.Value != "", "settings shows the active page description")
    Assert.Equal(SettingsGui.ThemeMode(settingsUi._basic.Theme), "dark", "settings exposes the theme selector")
    Assert.Equal(settingsUi._nav.GetNext(), 1, "settings navigation selects the first page")
    Assert.Equal(settingsUi._nav.GetText(1, 1), "基础", "settings navigation labels have no bullet prefix")
    navStyle := DllCall("user32\GetWindowLongPtrW", "Ptr", settingsUi._nav.Hwnd, "Int", -16, "Ptr")
    Assert.True(navStyle & 0x8, "settings navigation keeps its selection highlight when unfocused")
    Assert.False(settingsUi._pageBuilt[7], "launcher page is built only when first selected")
    Assert.False(settingsUi._pageBuilt[6], "AI page is still unbuilt")
    originalDoubleTap := store.Get("Basic", "DoubleTapMs")
    originalAiEnabled := store.Get("AI", "Enabled")
    settingsUi._basic.DoubleTap.Value := "350"
    Assert.Equal(settingsUi._ApplyPending(settingsUi._model), "", "lazy page apply succeeds")
    Assert.Equal(store.Get("Basic", "DoubleTapMs"), 350, "built Basic page is applied")
    Assert.Equal(store.Get("AI", "Enabled"), originalAiEnabled, "unbuilt AI page keeps its saved value")
    store.Set("Basic", "DoubleTapMs", originalDoubleTap)
    settingsUi._basic.DoubleTap.Value := "" . originalDoubleTap
    settingsUi._SelectPage(7)
    Assert.True(not UiDark._available or UiDark._listHeaders.Has(settingsUi._launcherSnippetList.Hwnd),
        "lazy launcher snippet ListView receives the dark theme")
    listExStyle := SendMessage(0x1037, 0, 0, settingsUi._launcherSnippetList.Hwnd)
    Assert.True(listExStyle & 0x10000, "launcher management ListView uses double buffering")
    Assert.Equal(settingsUi._launcherSnippetRows.Length, 2, "settings loads snippet rows")
    Assert.True(settingsUi._launcherSnippetList.Visible, "snippet section is shown first")
    Assert.Equal(settingsUi._launcherShownSection, 1, "launcher subpage visibility is cached")
    Assert.Equal(settingsUi._launcherTabButtons.Length, 4, "launcher sections use four shared tab buttons")
    Assert.Equal(settingsUi._launcherTabButtons[1].Type, "Button", "launcher tabs are real buttons")
    Assert.Equal(UiSkin._controls[settingsUi._launcherTabButtons[1].Hwnd].Role, "primary",
        "active launcher tab uses the primary role")
    Assert.Equal(UiSkin._controls[settingsUi._launcherTabButtons[2].Hwnd].Role, "secondary",
        "inactive launcher tab uses the secondary role")
    Assert.False(settingsUi._launcherSectionsBuilt[2], "custom-command subpage is built lazily")
    originalFileSearchEnabled := store.Get("FileSearch", "Enabled")
    Assert.Equal(settingsUi._ApplyPending(settingsUi._model), "", "apply with partial launcher subpages succeeds")
    Assert.Equal(store.Get("FileSearch", "Enabled"), originalFileSearchEnabled,
        "unbuilt file-search subpage keeps its saved value")
    settingsUi._launcherSectionSelect.Value := 2
    settingsUi._ShowLauncherSection(2)
    Assert.True(not UiDark._available or UiDark._listHeaders.Has(settingsUi._launcherCommandList.Hwnd),
        "lazy launcher command ListView receives the dark theme")
    Assert.Equal(settingsUi._launcherCommandRows.Length, 2, "settings loads custom-command rows on first selection")
    Assert.True(settingsUi._launcherCommandList.Visible, "custom-command section becomes visible")
    Assert.False(settingsUi._launcherSnippetList.Visible, "snippet section is hidden after switching tabs")
    Assert.Equal(UiSkin._controls[settingsUi._launcherTabButtons[2].Hwnd].Role, "primary",
        "selected launcher tab role follows the active section")
    Assert.Equal(UiSkin._controls[settingsUi._launcherTabButtons[1].Hwnd].Role, "secondary",
        "previously active launcher tab returns to secondary")
    settingsUi._launcherSectionSelect.Value := 1
    settingsUi._ShowLauncherSection(1)
    Assert.Equal(settingsUi._pageHeading.Value, "启动器", "page heading follows the navigation selection")
    Assert.Equal(settingsUi._nav.GetNext(), 7, "navigation selection follows the launcher page")
    Assert.Equal(settingsUi._nav.GetText(7, 1), "启动器", "navigation label stays plain after switching")
    settingsUi._SelectPage(8)
    Assert.Equal(settingsUi._pageHeading.Value, "配置对比", "comparison page has its own heading")
    Assert.True(settingsUi._compareList.Visible, "comparison page shows its diff list")
    Assert.Equal(settingsUi._compareExampleError, "", "comparison page loads the shipped example")
    Assert.True(settingsUi._compareSummary.Value != "", "comparison page shows a summary")
    Assert.True(settingsUi._compareList.GetCount() > 0, "comparison page lists differences")
    allCompareRows := settingsUi._compareList.GetCount()
    compareSearchRow := settingsUi._compareVisibleRows[1]
    settingsUi._compareSearch.Value := "[" . compareSearchRow["Section"] . "] " . compareSearchRow["Key"]
    settingsUi._RebuildCompareList()
    Assert.Equal(settingsUi._compareList.GetCount(), 1, "comparison search matches one setting by section and key")
    settingsUi._compareSearch.Value := "not-a-configured-keyword"
    settingsUi._RebuildCompareList()
    Assert.Equal(settingsUi._compareList.GetCount(), 0, "comparison search hides non-matching rows")
    settingsUi._compareSearch.Value := ""
    settingsUi._RebuildCompareList()
    Assert.Equal(settingsUi._compareList.GetCount(), allCompareRows, "clearing comparison search restores the rows")
    settingsUi._SelectPage(1)
    Assert.Equal(settingsUi._launcherShownSection, 0, "leaving the launcher clears its subpage state")
    settingsUi._SelectPage(6)
    settingsUi._aiList.GetPos(&aiListX, &aiListY, &aiListW, &aiListH)
    Assert.True(aiListH > 100, "AI actions list has usable multi-row height")
    Assert.Equal(settingsUi._redrawDepth, 0, "page switching leaves redraw enabled")
    settingsUi._SelectPage(1)
    Assert.False(settingsUi._launcherSnippetList.Visible, "leaving the launcher tab hides its panel")
    settingsUi._SelectPage(7)
    Assert.True(settingsUi._launcherSnippetList.Visible, "returning restores the selected launcher section")
    settingsUi._launcherSectionSelect.Value := 3
    settingsUi._ShowLauncherSection(3)
    Assert.False(settingsUi._launcherSnippetList.Visible, "switching sections hides the snippet list")
    Assert.True(settingsUi._launcherFileControls.Dirs.Visible, "file search section becomes visible")
    settingsUi._launcherSectionSelect.Value := 4
    settingsUi._ShowLauncherSection(4)
    Assert.True(settingsUi._launcherClipControls.Limit.Visible, "clipboard section becomes visible")
    Assert.False(settingsUi._launcherFileControls.Dirs.Visible, "file search section is hidden")
    settingsUi._ShowLauncherSection(1)
    Assert.True(settingsUi._launcherSnippetList.Visible, "snippet section can be restored")
    setShortcut := LauncherShortcuts.Set(settingsUi._LauncherBaseKeymapRows(), "Snippet", "Mail", "alt_m")
    Assert.True(setShortcut.Ok, "settings can assign a pending snippet shortcut")
    settingsUi._SetLauncherBaseKeymapRows(setShortcut.Rows)
    settingsUi._RefreshLauncherShortcutColumns()
    mailRow := 0
    loop settingsUi._launcherSnippetList.GetCount() {
        if (settingsUi._launcherSnippetList.GetText(A_Index, 1) = "Mail")
            mailRow := A_Index
    }
    Assert.True(mailRow > 0, "snippet row remains visible after shortcut assignment")
    Assert.Equal(settingsUi._launcherSnippetList.GetText(mailRow, 5), "alt_m",
        "snippet list shows the pending shortcut")
    conflict := LauncherShortcuts.Set(settingsUi._LauncherBaseKeymapRows(), "LauncherCommand", "OpenNotes", "ALT_M")
    Assert.False(conflict.Ok, "settings shortcut helper blocks a conflicting chord")
    Assert.Equal(LauncherShortcuts.Keys(settingsUi._LauncherBaseKeymapRows(), "Snippet", "Mail")[1], "alt_m",
        "conflict does not mutate pending keymap rows")
    settingsUi._launcherSnippetList.Modify(mailRow, "Select Vis")
    settingsUi._ClearLauncherShortcut("Snippet")
    Assert.Equal(LauncherShortcuts.Keys(settingsUi._LauncherBaseKeymapRows(), "Snippet", "Mail").Length, 0,
        "clearing the selected snippet shortcut updates pending keymap")
    Assert.Equal(settingsUi._launcherSnippetList.GetText(mailRow, 5), "未设置",
        "snippet list reflects the cleared shortcut")

    ; Navigation clicks only let ListView paint its native selection first;
    ; the page swap is coalesced on the next task turn. This keeps rapid mouse
    ; clicks from queueing several whole-form visibility passes and leaving
    ; multiple highlighted rows on screen.
    settingsUi._SelectPage(1)
    settingsUi._nav.Modify(2, "Select Focus Vis")
    settingsUi._OnNavChange()
    Assert.Equal(settingsUi._activePage, 1, "navigation click defers the page switch")
    Assert.True(tasks.Has("settings.nav." . ObjPtr(settingsUi)), "navigation switch waits on TaskHost")
    Sleep(250)
    Assert.Equal(settingsUi._activePage, 2, "deferred navigation reaches the selected page")
    Assert.Equal(settingsUi._pageHeading.Value, "键位", "heading catches up with the selected navigation row")
    settingsUi._nav.Modify(3, "Select Focus Vis")
    settingsUi._OnNavChange()
    settingsUi._nav.Modify(4, "Select Focus Vis")
    settingsUi._OnNavChange()
    Sleep(250)
    Assert.Equal(settingsUi._activePage, 4, "rapid navigation changes coalesce to the latest selection")
    Assert.Equal(settingsUi._nav.GetNext(), 4, "native selection stays on the latest row")
    settingsUi._nav.Modify(5, "Select Focus Vis")
    settingsUi._OnNavChange()
    settingsUi._nav.Modify(4, "Select Focus Vis")
    settingsUi._OnNavChange()
    Sleep(250)
    Assert.Equal(settingsUi._activePage, 4, "returning to the active row cancels the pending switch")
    AssertSettingsPageLayout(settingsUi, "zh")
    settingsUi._Destroy()
    Strings.Init("en")
    englishSettings := SettingsGui(SettingsModel(store, registry, windowSvc), settingsCommands,
        NullReporter(), input, tasks, settingsHotkeys, "", fileIndex, clipHistory)
    englishSettings.Show(true)
    AssertSettingsPageLayout(englishSettings, "en")
    englishSettings._Destroy()
    ConfigCompare.ExampleOverride := ""
    Strings.Init("zh")

    ; App discovery is snapshotted to disk so a fresh process can paint the
    ; launcher immediately and refresh the list later. Validate the cache
    ; shape and freshness instead of trusting arbitrary JSON.
    cachePath := tmpDir . "\launcher-apps.json"
    Assert.True(LauncherUi.SaveAppsCache(cachePath, fakeApps), "launcher app cache saves")
    LauncherUi._apps := []
    LauncherUi._appsTick := 0
    Assert.True(LauncherUi.AppsNeedRefresh(), "missing in-memory apps need a refresh")
    snapshotApps := LauncherUi.AppsSnapshot(cachePath)
    Assert.Equal(snapshotApps.Length, fakeApps.Length, "launcher snapshot loads cached apps")
    Assert.Equal(snapshotApps[1]["Title"], fakeApps[1]["Title"], "snapshot preserves app titles")
    Assert.False(LauncherUi.AppsNeedRefresh(), "fresh disk cache avoids an immediate rescan")
    badCachePath := tmpDir . "\launcher-apps-bad.json"
    badHandle := FileOpen(badCachePath, "w", "UTF-8-RAW")
    badHandle.Write("{not valid json")
    badHandle.Close()
    LauncherUi._apps := []
    LauncherUi._appsTick := 0
    Assert.False(LauncherUi.LoadAppsCache(badCachePath), "malformed app cache is rejected")
    Assert.Equal(LauncherUi._apps.Length, 0, "malformed app cache does not replace the snapshot")
    LauncherUi._apps := fakeApps
    LauncherUi._appsTick := A_TickCount

    try DirDelete(tmpDir, true)
    LauncherUi.ScreenReaderOverride := -1
    Assert.Done()
}

AssertSettingsPageLayout(settingsUi, scopeName) {
    for pageIndex in [1, 2, 3, 4, 5, 6, 7, 8] {
        settingsUi._SelectPage(pageIndex)
        rects := []
        cardBottom := 0
        violations := ""
        for ctrl in settingsUi._pageControls[pageIndex] {
            try {
                if not ctrl.Visible
                    continue
                ctrl.GetPos(&x, &y, &w, &h)
            } catch
                continue
            kind := ctrl.Type
            if (kind = "Text" and h <= 2 and w > 100) {
                cardBottom := Max(cardBottom, y + h)
                continue
            }
            if (w <= 2 or h <= 2)
                continue
            rects.Push({Kind: kind, X: x, Y: y, W: w, H: h})
        }
        Assert.True(cardBottom > 0, scopeName . " page " . pageIndex . " has a card bottom border")
        for rect in rects {
            if (rect.Y + rect.H > cardBottom - 8)
                violations .= " lower " . rect.Kind . "@" . rect.X . "," . rect.Y . " " . rect.W . "x" . rect.H
            if (rect.X + rect.W > UiTheme.SettingsW - 8)
                violations .= " right " . rect.Kind . "@" . rect.X . "," . rect.Y . " " . rect.W . "x" . rect.H
        }
        loop rects.Length - 1 {
            first := rects[A_Index]
            secondIndex := A_Index + 1
            while (secondIndex <= rects.Length) {
                second := rects[secondIndex]
                overlapX := Min(first.X + first.W, second.X + second.W) - Max(first.X, second.X)
                overlapY := Min(first.Y + first.H, second.Y + second.H) - Max(first.Y, second.Y)
                if (overlapX > 2 and overlapY > 2)
                    violations .= " overlap " . first.Kind . "@" . first.X . "," . first.Y . " with " . second.Kind . "@" . second.X . "," . second.Y
                secondIndex += 1
            }
        }
        Assert.Equal(violations, "", scopeName . " settings page " . pageIndex . " layout fits")
        if (UiDark._available and UiTheme.CurrentTheme = "dark") {
            for ctrl in settingsUi._pageControls[pageIndex] {
                try {
                    if (ctrl.Type = "ListView" and not UiDark._listHeaders.Has(ctrl.Hwnd))
                        Assert.True(false, scopeName . " settings page " . pageIndex
                            . " lazy ListView receives the dark theme")
                }
            }
        }
    }
}

LongTestPath(path) {
    ; GitHub's Windows runner exposes TEMP through an 8.3 short name. File
    ; enumeration returns the long form, so tests compare paths in long form.
    capacity := 32768
    buf := Buffer(capacity * 2, 0)
    length := DllCall("kernel32\GetLongPathNameW", "Str", path, "Ptr", buf.Ptr,
        "UInt", capacity, "UInt")
    if (length = 0 or length >= capacity)
        return path
    return StrGet(buf, "UTF-16")
}
