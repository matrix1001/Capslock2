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
    FollowUps := []
    __New(chat) {
        this.Chat := chat
    }
    Get(name) {
        return this
    }
    Call(args) {
        this.Query := args.Length ? "" . args[1] : ""
        answer := "AutoHotkey 是一款面向 Windows 的免费开源自动化脚本语言。"
        view := Map("Session", 77, "Label", "小助手", "Round", 1, "MaxTurns", 5,
            "Status", "ready", "CanFollowUp", true, "Assistant", true,
            "Blocks", [
                Map("Kind", "ask", "Round", 1, "Text", this.Query),
                Map("Kind", "ai", "Round", 1, "Text", answer)
            ])
        this.Chat.SetOnDismiss((*) => 0)
        this.Chat.SetOnRegenerate((*) => 0)
        this.Chat.SetOnCancel((*) => 0)
        this.Chat.SetOnFollowUp(this._OnFollowUp.Bind(this))
        this.Chat.SetOnInputRequest((*) => 0)
        this.Chat.Show(view)
        this.Chat.FocusComposer()
    }
    _OnFollowUp(text) {
        this.FollowUps.Push(text)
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
    editTopBefore := winY + editY
    ui._ActivateSelected()

    Assert.Equal(ui._mode, "chat", "real launcher enters chat with the real AiChatPopup")
    Assert.True(chat._shown, "the real chat popup is shown")
    Assert.Equal(chat._edit.Hwnd, ui._edit.Hwnd, "launcher and real chat share one native Edit")
    tries := 0
    while (ui._chatIntroActive and tries < 300) {
        Sleep(10)
        tries += 1
    }
    Assert.False(ui._chatIntroActive, "the real region intro finishes")
    ui._gui.GetPos(&winX2, &winY2)
    ui._edit.GetPos(&editX2, &editY2, &editW2, &editH2)
    Assert.Equal(winY2 + editY2, editTopBefore, "shared Edit stays at the same screen top after intro")
    Assert.Equal(editW2, editW, "shared Edit keeps its width after intro")
    Assert.Equal(editH2, editH, "shared Edit keeps its height after intro")
    Assert.True(ui._searchChip.Visible, "the original Caps badge remains visible in chat")
    Assert.False(chat._sendBtn.Visible, "embedded chat has no send button")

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
    ui._OnEscape()
    Sleep(100)
    Assert.False(IsObject(ui._gui), "Esc closes the launcher after the integration flow")
    Assert.Equal(taskErrors.Length, 0, "integration flow raises no task errors")
    DetectHiddenWindows(false)
    try DirDelete(dir, true)
    Assert.Done()
}
