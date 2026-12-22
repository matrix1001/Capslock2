#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class ChatIntWindow {
    ListVisible() => []
    QuickWindows() => []
    ActiveExe() => ""
    ActiveHwnd() => 0
    ToggleMaximizeWindow(hwnd) {
    }
    MoveWindowToMonitor(hwnd, monitorIndex) {
    }
    CloseWindow(hwnd) {
    }
    QWindowToggle(index) {
    }
}

class ChatIntInput {
    ReleaseForInput() {
    }
    IsSuspended() => false
}

class ChatIntHotkeys {
    TempBind(key, fn) {
    }
    TempUnbind(key) {
    }
}

class ChatIntManaged {
    GetEntries() => []
}

class ChatIntAi {
    Enabled() => true
    Actions() => []
}

class ChatIntDummy {
}

class ChatIntAiRegistry {
    Chat := ""
    Query := ""
    Answer := "AutoHotkey 是一款面向 Windows 的免费开源自动化脚本语言。"
    FollowUps := []
    CancelCalls := 0
    RegenerateCalls := 0
    __New(chat) {
        this.Chat := chat
    }
    Get(name) {
        return this
    }
    Call(args) {
        this.Query := args.Length ? "" . args[1] : ""
        this.SetHandlers()
        this.Chat.Show(this._View("busy", "", true))
        this.Chat.FocusComposer()
    }
    EmitPartial(text) {
        this.Chat.Show(this._View("busy", text, true))
    }
    EmitReady() {
        this.Chat.Show(this._View("ready", this.Answer, false))
    }
    EmitError() {
        this.Chat.Show(this._View("error", "", false))
    }
    EmitFollowUpBusy(question) {
        this.Chat.Show(Map("Session", 77, "Label", "小助手", "Round", 2, "MaxTurns", 5,
            "Status", "busy", "CanFollowUp", false, "Assistant", true, "Streaming", true,
            "Blocks", [
                Map("Kind", "ask", "Round", 1, "Text", this.Query),
                Map("Kind", "ai", "Round", 1, "Text", this.Answer),
                Map("Kind", "ask", "Round", 2, "Text", question),
                Map("Kind", "ai", "Round", 2, "Text", "", "Pending", true)
            ]))
    }
    _View(status, answerText, streaming) {
        blocks := [Map("Kind", "ask", "Round", 1, "Text", this.Query)]
        if (status = "busy")
            blocks.Push(Map("Kind", "ai", "Round", 1, "Text", answerText, "Pending", true))
        else if (status = "error")
            blocks.Push(Map("Kind", "error", "Text", "模拟请求失败"))
        else
            blocks.Push(Map("Kind", "ai", "Round", 1, "Text", answerText))
        view := Map("Session", 77, "Label", "小助手", "Round", 1, "MaxTurns", 5,
            "Status", status, "CanFollowUp", status = "ready" or status = "error",
            "Assistant", true, "Streaming", streaming, "Blocks", blocks)
        return view
    }
    SetHandlers() {
        this.Chat.SetOnDismiss((*) => 0)
        this.Chat.SetOnRegenerate(this._OnRegenerate.Bind(this))
        this.Chat.SetOnCancel(this._OnCancel.Bind(this))
        this.Chat.SetOnFollowUp(this._OnFollowUp.Bind(this))
        this.Chat.SetOnInputRequest((*) => 0)
    }
    _OnFollowUp(text) {
        this.FollowUps.Push(text)
    }
    _OnCancel(*) {
        this.CancelCalls += 1
    }
    _OnRegenerate(*) {
        this.RegenerateCalls += 1
        this.Chat.Show(this._View("busy", "", true))
    }
}

TestMain()

TestMain() {
    Assert.Begin()
    DetectHiddenWindows(true)
    dir := A_Temp . "\capslock2-launcher-chat-integration-" . Random(100000, 999999)
    DirCreate(dir)
    store := ConfigStore({Path: dir . "\Settings.ini", Explicit: true}, NullReporter())
    store.Load()
    registry := AdapterRegistry()
    RegisterBuiltinAdapters(registry, ChatIntDummy())
    keymapSvc := KeymapService(registry, store, NullReporter())
    taskErrors := []
    tasks := TaskHost((msg) => taskErrors.Push(msg))
    LauncherUi._apps := []
    LauncherUi._appsTick := A_TickCount
    chat := AiChatPopup(tasks, ChatIntHotkeys())
    ui := LauncherUi(tasks, store, NullReporter(), registry, keymapSvc,
        ChatIntWindow(), ChatIntManaged(), ChatIntAi(), Map(), ChatIntInput(), ChatIntHotkeys(),
        (*) => true, "", "", chat)
    ui.Show(true)
    ui._registry := ChatIntAiRegistry(chat)
    ui._edit.Value := "autohotkey 是什么"
    ui._RefreshResults()
    ui._gui.GetPos(&winX, &winY)
    ui._edit.GetPos(&editX, &editY, &editW, &editH)
    ui._searchBorder.GetPos(&chromeX, &chromeY)
    editTopBefore := winY + editY
    borderTopBefore := winY + chromeY
    ui._ActivateSelected()
    Assert.False(tasks.Has("launcher.chat.clip"), "fade handoff schedules no clip reveal")
    Assert.False(ui._chatFadeMode, "fade handoff finishes before returning")
    Assert.False(ui._chatFadeApplied, "fade handoff restores the window opacity")
    Assert.False(IsObject(ui._chatInputOverlay), "input snapshot is removed after the fade")
    Assert.Equal(ui._chatInputOverlayBitmap, 0, "input snapshot bitmap is released after the fade")

    Assert.Equal(ui._mode, "chat", "real launcher enters chat with the real AiChatPopup")
    Assert.True(chat._shown, "the real chat popup is shown")
    Assert.Equal(chat._edit.Hwnd, ui._edit.Hwnd, "launcher and real chat share one native Edit")
    ui._gui.GetPos(&winX2, &winY2)
    ui._edit.GetPos(&editX2, &editY2, &editW2, &editH2)
    ui._searchBorder.GetPos(&chromeX2, &chromeY2)
    Assert.Equal(winY2 + editY2, editTopBefore, "shared Edit stays at the same screen top after intro")
    Assert.Equal(winY2 + chromeY2, borderTopBefore, "search-box border stays fixed after intro")
    Assert.Equal(editW2, editW, "shared Edit keeps its width after intro")
    Assert.Equal(editH2, editH, "shared Edit keeps its height after intro")
    Assert.True(ui._searchChip.Visible, "the original Caps badge remains visible in chat")
    Assert.False(chat._sendBtn.Visible, "embedded chat has no send button")
    Assert.True(ui._frameBorder.Top.Visible and ui._frameBorder.Bottom.Visible,
        "launcher window border stays visible in embedded chat")
    ui._frameBorder.Bottom.GetPos(, &launcherBorderY, &launcherBorderW, &launcherBorderH)
    Assert.Equal(launcherBorderY, ui._height - ui._frameBorder.Thickness,
        "launcher bottom border tracks the embedded chat height")
    Assert.Equal(launcherBorderW, ui._width, "launcher border spans the chat window width")
    Assert.True(chat._streamingActive, "the real embedded chat enters the streaming busy layout")
    Assert.False(chat._frameBorder.Top.Visible, "embedded chat uses the launcher border instead of a second frame")
    Assert.True(chat._stopBtn.Visible, "embedded busy chat shows a clickable stop button")
    Assert.Equal(chat._stopBtn.Value, Strings.T("停止"), "stop button uses the localized label")
    Assert.False(chat._retryBtn.Visible, "busy chat does not show retry")

    busyHeight := chat._winH
    ui._registry.EmitPartial("AutoHotkey 是一款")
    ui._gui.GetPos(&streamWinX, &streamWinY)
    ui._edit.GetPos(&streamEditX, &streamEditY)
    ui._searchBorder.GetPos(&streamChromeX, &streamChromeY)
    Assert.Equal(chat._winH, busyHeight, "first streaming text keeps the fixed busy height")
    Assert.Equal(streamWinY + streamEditY, editTopBefore,
        "shared Edit stays fixed when the first streaming text arrives")
    Assert.Equal(streamWinY + streamChromeY, borderTopBefore,
        "search-box border stays fixed when the first streaming text arrives")
    ui._registry.EmitPartial("AutoHotkey 是一款面向 Windows 的免费开源自动化脚本语言。")
    ui._gui.GetPos(&streamWinX2, &streamWinY2)
    ui._edit.GetPos(&streamEditX2, &streamEditY2)
    Assert.Equal(chat._winH, busyHeight, "appended streaming text keeps the fixed busy height")
    Assert.Equal(streamWinY2 + streamEditY2, editTopBefore,
        "shared Edit stays fixed through incremental streaming updates")

    ui._registry.EmitReady()
    tries := 0
    while (tries < 300 and tasks.Has("launcher.chat.resize")) {
        Sleep(10)
        tries += 1
    }
    Assert.False(tasks.Has("launcher.chat.resize"), "ready layout animation finishes")
    Assert.Equal(chat._winH, busyHeight, "embedded answer completion keeps the preset box height")
    ui._gui.GetPos(&readyWinX, &readyWinY)
    ui._edit.GetPos(&readyEditX, &readyEditY)
    ui._searchBorder.GetPos(&readyChromeX, &readyChromeY)
    Assert.Equal(readyWinY + readyEditY, editTopBefore,
        "shared Edit stays fixed after the streaming answer becomes ready")
    Assert.Equal(readyWinY + readyChromeY, borderTopBefore,
        "search-box border stays fixed after the streaming answer becomes ready")

    chat._edit.Value := "继续追问"
    ui._OnEditChange()
    Assert.True(chat._ComposerCanSubmit(), "shared Edit change routes to the chat composer")
    ; Enter is ignored by design while Shift is held or an IME composition is
    ; active. Wait out a foreground user keystroke before sending the test key.
    tries := 0
    while ((GetKeyState("Shift", "P") or UiText.IsComposing(chat._edit.Hwnd)) and tries < 300) {
        Sleep(10)
        tries += 1
    }
    chat._OnKeyDown(0x0D, 0, 0, chat._edit.Hwnd)
    tries := 0
    while (ui._registry.FollowUps.Length = 0 and tries < 300) {
        Sleep(10)
        tries += 1
    }
    if (ui._registry.FollowUps.Length = 0)
        Assert.Note("followup timeout composing=" . UiText.IsComposing(chat._edit.Hwnd)
            . " shift=" . GetKeyState("Shift", "P") . " cansubmit=" . chat._ComposerCanSubmit()
            . " val=" . chat._edit.Value . " tasks=" . tasks.Count())
    Assert.Equal(ui._registry.FollowUps.Length, 1, "Enter on the shared Edit submits a follow-up")
    if (ui._registry.FollowUps.Length > 0)
        Assert.Equal(ui._registry.FollowUps[1], "继续追问", "the follow-up contains the shared Edit text")
    Assert.True(IsObject(ui._gui), "the launcher remains after a follow-up submit")

    ui._registry.EmitFollowUpBusy(ui._registry.FollowUps[1])
    Assert.Equal(chat._winH, busyHeight, "follow-up streaming keeps the preset box height")
    Assert.True(chat._stopBtn.Visible, "follow-up busy view offers the stop button")
    Assert.False(chat._regenBtn.Visible, "follow-up busy view hides regenerate")
    ui._gui.GetPos(&followWinX, &followWinY)
    ui._edit.GetPos(&followEditX, &followEditY)
    Assert.Equal(followWinY + followEditY, editTopBefore,
        "shared Edit stays fixed while the follow-up is streaming")
    chat._stopBtn.GetPos(&stopX, , &stopW)
    chat._copyLatestBtn.GetPos(&copyX)
    Assert.True(stopX + stopW < copyX, "stop button does not overlap the copy actions")
    chat._OnStopButton()
    Assert.Equal(ui._registry.CancelCalls, 1, "the stop button invokes the cancel callback")
    ui._registry.EmitReady()
    Assert.Equal(chat._winH, busyHeight, "cancelling a follow-up keeps the preset box height")
    Assert.False(chat._stopBtn.Visible, "stop button hides after the view returns to ready")
    Assert.True(chat._regenBtn.Visible, "ready view offers regenerate after cancellation")

    ui._registry.EmitError()
    Assert.Equal(chat._winH, busyHeight, "error view keeps the preset box height")
    Assert.True(chat._retryBtn.Visible, "error view offers retry")
    Assert.False(chat._stopBtn.Visible, "error view hides the stop button")
    ui._gui.GetPos(&errorWinX, &errorWinY)
    ui._edit.GetPos(&errorEditX, &errorEditY)
    Assert.Equal(errorWinY + errorEditY, editTopBefore,
        "shared Edit stays fixed in the error view")
    chat._InvokeRegenerate()
    Assert.Equal(ui._registry.RegenerateCalls, 1, "retry invokes the regenerate callback")
    Assert.Equal(chat._winH, busyHeight, "retry busy view keeps the preset box height")
    Assert.True(chat._stopBtn.Visible, "retry busy view offers the stop button again")
    ui._gui.GetPos(&retryWinX, &retryWinY)
    ui._edit.GetPos(&retryEditX, &retryEditY)
    Assert.Equal(retryWinY + retryEditY, editTopBefore,
        "shared Edit stays fixed while retry is streaming")
    ui._registry.EmitReady()
    chat._InvokeRegenerate()
    Assert.Equal(ui._registry.RegenerateCalls, 2, "regenerate button invokes its callback")
    Assert.Equal(chat._winH, busyHeight, "regenerate busy view keeps the preset box height")
    Assert.True(chat._stopBtn.Visible, "regenerate busy view offers the stop button")
    ui._gui.GetPos(&regenWinX, &regenWinY)
    ui._edit.GetPos(&regenEditX, &regenEditY)
    Assert.Equal(regenWinY + regenEditY, editTopBefore,
        "shared Edit stays fixed while regenerating")
    ui._registry.EmitReady()
    Assert.Equal(chat._winH, busyHeight, "the completed regenerated answer keeps the preset box height")
    Assert.False(chat._stopBtn.Visible, "stop button hides after the regenerated answer is ready")
    ui._OnEscape()
    Sleep(100)
    Assert.False(IsObject(ui._gui), "Esc closes the launcher after the integration flow")
    Assert.Equal(taskErrors.Length, 0, "integration flow raises no task errors")
    DetectHiddenWindows(false)
    try DirDelete(dir, true)
    Assert.Done()
}
