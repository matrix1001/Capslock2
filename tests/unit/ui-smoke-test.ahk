#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\ui\strings.ahk
#Include ..\..\lib\ui\strings_settings.ahk
#Include ..\..\lib\ui\strings_panels.ahk
#Include ..\..\lib\ui\strings_app.ahk
#Include ..\..\lib\ui\strings_services.ahk
#Include ..\..\lib\ui\ui_theme.ahk
#Include ..\..\lib\ui\ui_placement.ahk
#Include ..\..\lib\ui\ui_text.ahk
#Include ..\..\lib\ui\ui_dark.ahk
#Include ..\..\lib\ui\ui_motion.ahk
#Include ..\..\lib\ui\markdown_rtf.ahk
#Include ..\..\lib\ui\ai_chat_popup.ahk
#Include ..\..\lib\app\tasks.ahk
#Include ..\..\lib\ui\managed_panel.ahk
#Include ..\..\lib\ui\tray.ahk
#Include ..\lib\assert.ahk

; tray.ahk references ProxyRegistry in handlers this smoke test never calls.
; A stub keeps the include free of the platform layer (and of its warnings).
class ProxyRegistry {
    static Enabled() => false
    static Server() => ""
}

class SmokeManaged {
    Entries := []
    CountsValue := Map("Running", 0, "Total", 0, "Error", 0, "Startable", 0, "Stoppable", 0)
    __New(entries := []) {
        this.Entries := entries
    }
    GetEntries() => this.Entries
    Counts() => this.CountsValue
}

class SmokeTasks {
    Timers := Map()
    Every(name, period, fn) {
        this.Timers[name] := fn
    }
    Cancel(name) {
        this.Timers.Delete(name)
    }
    Has(name) => this.Timers.Has(name)
}

class SmokeHotkeys {
    TempBind(key, fn) {
    }
    TempUnbind(key) {
    }
}

class TracingAiChatPopup extends AiChatPopup {
    Repaints := 0
    _RepaintFrame(hwnd) {
        this.Repaints += 1
        super._RepaintFrame(hwnd)
    }
}

class EmbeddedAiHostProbe {
    Height := 0
    Dismissed := 0
    Layouts := 0
    Motion := ""
    OnAiChatLayout(h, motion := "") {
        this.Height := h
        this.Layouts += 1
        this.Motion := motion
    }
    OnAiChatDismissed(*) {
        this.Dismissed += 1
    }
}

SmokeWaitResize(tasks) {
    deadline := A_TickCount + 1500
    while (tasks.Has("ai.popup.resize") and A_TickCount < deadline)
        Sleep(10)
    return not tasks.Has("ai.popup.resize")
}

class SmokeReporter {
    Warnings := []
    Warn(msg, context := "") {
        this.Warnings.Push(msg)
    }
    Info(msg, context := "") {
    }
    Error(msg, context := "") {
    }
}

class SmokeInput {
    Suspended := false
    IsSuspended() => this.Suspended
    CurrentLayer() => "base"
    HookStatus() => "idle"
    IsLatched() => false
}

class SmokeConfig {
    Path() => "C:\cfg\Settings.ini"
    Get(section, key) => 0
}

TestMain()
TestMain() {
    Assert.Begin()

    ; Managed panel: builds hidden, fills one row per entry, owns one timer,
    ; and cancels it on close.
    entries := [Map("Name", "SSHD", "State", "Running", "Detail", "PID 1")]
    tasks := SmokeTasks()
    panel := ManagedPanelUi(SmokeManaged(entries), tasks, SmokeReporter(), Map())
    panel.Show(true)
    Assert.True(tasks.Has("managed.panel"), "panel registers one timer")
    Assert.Equal(panel._list.GetCount(), 1, "panel fills one row")
    panel.Close()
    Assert.False(tasks.Has("managed.panel"), "panel cancels its timer")
    panel.Refresh()
    Assert.True(true, "refresh after close is a no-op")

    ; Tray labels and command dispatch (menu objects are not touched).
    hits := []
    commands := Map(
        "settings", (*) => hits.Push("settings"),
        "diagnostics", (*) => hits.Push("diagnostics"),
        "toggleSuspend", (*) => hits.Push("toggleSuspend"),
        "managedStartAll", (*) => hits.Push("managedStartAll"),
        "managedToggle", (name) => hits.Push("toggle:" . name),
        "setMsgLevel", (level) => hits.Push("level:" . level)
    )
    managed := SmokeManaged(entries)
    managed.CountsValue["Running"] := 1
    managed.CountsValue["Total"] := 2
    tray := TrayUi(commands, SmokeConfig(), managed, SmokeInput(), SmokeReporter())

    Assert.Equal(tray._ManagedLabel(entries[1]), Chr(0x25CF) . " SSHD", "running marker")
    Assert.Equal(tray._ManagedLabel(Map("Name", "x", "State", "Stopped")), Chr(0x25CB) . " x", "stopped marker")
    Assert.Equal(tray._ManagedMenuText(), "后台托管（1/2）", "managed counts")
    Assert.Equal(tray._SuspendText(), "暂停 Capslock2", "suspend label")

    ; Menu items carry their command, so dispatch never depends on label text.
    tray._Run("settings")
    tray._Run("diagnostics")
    tray._Run("toggleSuspend")
    tray._Run("managedStartAll")
    tray._OnManagedEntry("SSHD")
    tray._OnLevel(1)
    Assert.Equal(hits.Length, 6, "six menu commands dispatched")
    Assert.Equal(hits[1], "settings", "settings command")
    Assert.Equal(hits[2], "diagnostics", "diagnostics command")
    Assert.Equal(hits[3], "toggleSuspend", "suspend command")
    Assert.Equal(hits[4], "managedStartAll", "start-all command")
    Assert.Equal(hits[5], "toggle:SSHD", "managed entry command")
    Assert.Equal(hits[6], "level:1", "msg level is zero-based")

    longPath := "C:\Users\someone\AppData\Roaming\SomeFolder\SomeNestedFolder\Settings.ini"
    short := TrayUi.ShortPath(longPath, 40)
    Assert.Equal(StrLen(short), 40, "short path respects the limit")
    Assert.True(InStr(short, "...") > 0, "short path gets an ellipsis")

    ; Tray labels follow the active language; a Rebuild is enough to switch.
    Strings.Init("en")
    tray := TrayUi(commands, SmokeConfig(), managed, SmokeInput(), SmokeReporter())
    Assert.Equal(tray._SuspendText(), "Suspend Capslock2", "english suspend label")
    Assert.Equal(tray._ManagedMenuText(), "Managed (1/2)", "english managed label")
    Assert.Equal(Strings.Layer("win"), "Win", "english layer name")
    Strings.Init("zh")

    ; AI popup resizing: a regenerate click pins the frame to its current top
    ; and animates the frame, transcript and composer toward the new geometry.
    ; The window stays hidden; only the geometry and a real TaskHost timer run.
    aiErrors := []
    aiTasks := TaskHost((msg) => aiErrors.Push(msg))
    aiPopup := TracingAiChatPopup(aiTasks, SmokeHotkeys())
    answer := ""
    loop 28
        answer .= Format("第 {} 行：重新生成时窗口不应跳动的测试内容。`n", A_Index)
    sourceBlock := Map("Kind", "source", "Round", 1, "Text", "来源文本")
    readyBlocks := [sourceBlock, Map("Kind", "ai", "Round", 1, "Text", answer)]
    busyBlocks := [sourceBlock, Map("Kind", "ai", "Round", 1, "Text", "", "Pending", true)]
    readyView := Map("Session", 9001, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "ready", "CanFollowUp", true, "Assistant", false, "Blocks", readyBlocks)
    busyView := Map("Session", 9001, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "busy", "CanFollowUp", false, "Assistant", false, "Blocks", busyBlocks)
    aiPopup.SetOnRegenerate((*) => aiPopup.Show(busyView))
    aiPopup._Create()

    ; Markdown answers use the same RTF transcript and leave the source text
    ; untouched for the copy actions.
    mdAnswer := "## Markdown`n`n**bold** item`n`n| Key | Value |`n| :--- | ---: |`n| alpha | 1 |`n`n- one`n- two`n`n~~~js`nconst n = 1`n~~~"
    mdView := Map("Session", 9002, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "ready", "CanFollowUp", true, "Assistant", false,
        "Blocks", [sourceBlock, Map("Kind", "ai", "Round", 1, "Text", mdAnswer)])
    aiPopup._PrepareView(mdView)
    aiPopup.PrefillComposer("来自启动器的草稿")
    Assert.Equal(aiPopup._edit.Value, "来自启动器的草稿",
        "PrefillComposer places launcher handoff text in the composer")
    aiPopup.PrefillComposer("")
    mdPlan := aiPopup._BuildContent(Round(440 * aiPopup._scale))
    Assert.Contains(mdPlan["Rtf"], "\fs26", "popup renders a markdown heading")
    Assert.Contains(mdPlan["Rtf"], "\trowd", "popup renders a markdown table")
    Assert.Contains(mdPlan["Rtf"], "\u8226?", "popup renders a markdown list")
    Assert.Contains(mdPlan["Rtf"], "\f1\fs18", "popup renders a markdown code block")
    Assert.True(mdPlan["Height"] > 0, "markdown plan has a positive height")
    Assert.Equal(mdView["Blocks"][2]["Text"], mdAnswer, "markdown rendering keeps the source text")
    aiPopup._SetRichText(mdPlan["Rtf"])
    mdTextLen := DllCall("user32\SendMessageW", "Ptr", aiPopup._rich.Hwnd, "UInt", 0x000E, "Ptr", 0, "Ptr", 0, "Ptr")
    mdBuf := Buffer((mdTextLen + 1) * 2, 0)
    DllCall("user32\SendMessageW", "Ptr", aiPopup._rich.Hwnd, "UInt", 0x000D, "Ptr", mdTextLen + 1, "Ptr", mdBuf.Ptr, "Ptr")
    mdRendered := StrGet(mdBuf, "UTF-16")
    Assert.Contains(mdRendered, "Markdown", "RichEdit accepts the markdown RTF heading")
    Assert.Contains(mdRendered, "alpha", "RichEdit accepts the markdown table cells")
    Assert.Contains(mdRendered, "const n = 1", "RichEdit accepts the markdown RTF code block")
    Assert.False(InStr(mdRendered, "**"), "markdown emphasis markers are not shown literally")

    aiPopup._PrepareView(readyView)
    aiPopup._ApplyLayout(false)
    Assert.True(IsObject(aiPopup._composerChip) and aiPopup._composerChip.Visible,
        "the standalone result window uses the same Caps-badged input bar")
    Assert.Equal(aiPopup._composerChip.Value, "Caps", "standalone input badge is Caps")
    Assert.False(aiPopup._sendBtn.Visible, "the standalone result window has no send button")
    Assert.Equal(aiPopup._composerVisibleLines, 1, "standalone composer shows one line")
    standaloneRect := Buffer(16, 0)
    DllCall("user32\SendMessageW", "Ptr", aiPopup._edit.Hwnd, "UInt", 0x00B2,
        "Ptr", 0, "Ptr", standaloneRect.Ptr, "Ptr", 0)
    Assert.True(NumGet(standaloneRect, 4, "Int") > 0,
        "standalone composer centers its text and caret vertically")
    DetectHiddenWindows(true)
    margin := Round(8 * aiPopup._scale)
    aiPopup._gui.Show(Format("Hide x{} y{} w{} h{}", aiPopup._workLeft + margin,
        aiPopup._workTop + margin, aiPopup._winW, aiPopup._winH))
    aiPopup._shown := true
    aiPopup._above := true
    WinGetPos(&winX, &winY, , &winH, "ahk_id " . aiPopup._gui.Hwnd)
    aiPopup._placedX := winX
    aiPopup._placedY := winY
    aiPopup._anchorX := winX + aiPopup._winW // 2
    aiPopup._anchorY := winY + aiPopup._winH
    aiPopup._ApplyRegion()
    aiPopup._ApplyScrollBarState()
    aiPopup._ApplyComposerScrollBarState()
    aiPopup._ApplyScroll()
    aiPopup._SyncKeys()
    aiPopup._composerBorder.GetPos(, &composerBefore)
    animate := UiMotion.animationsEnabled()

    aiPopup._InvokeRegenerate()
    Assert.False(aiPopup._above, "regenerate pins the popup anchor")
    Assert.True(aiPopup._view["Status"] = "busy", "regenerate callback updates the view")
    if animate {
        WinGetPos(, , , &heightAtClick, "ahk_id " . aiPopup._gui.Hwnd)
        aiPopup._composerBorder.GetPos(, &composerAtClick)
        Assert.Equal(heightAtClick, winH, "resize animation starts from the old height")
        Assert.Equal(composerAtClick, composerBefore, "resize animation starts from the old controls")
    }
    Assert.True(SmokeWaitResize(aiTasks), "regenerate resize finishes")
    WinGetPos(&topAfterBusy, , , &busyHeight, "ahk_id " . aiPopup._gui.Hwnd)
    aiPopup._composerBorder.GetPos(, &composerBusy)
    Assert.Equal(topAfterBusy, winY, "regenerate keeps the frame top fixed")
    Assert.True(busyHeight != winH, "regenerate changes the frame height")
    Assert.True(composerBusy != composerBefore, "regenerate moves the lower controls")
    Assert.True(aiPopup.Repaints > 0, "animated resizing repaints the frame and its children")

    aiPopup.Show(readyView)
    if animate {
        WinGetPos(, , , &heightAtReady, "ahk_id " . aiPopup._gui.Hwnd)
        Assert.Equal(heightAtReady, busyHeight, "new answer starts from the busy height")
    }
    Assert.True(SmokeWaitResize(aiTasks), "answer resize finishes")
    WinGetPos(&topAfterReady, , , &readyHeight, "ahk_id " . aiPopup._gui.Hwnd)
    Assert.Equal(topAfterReady, winY, "new answer keeps the fixed top")
    Assert.Equal(readyHeight, winH, "new answer restores the ready height")
    aiPopup.Dismiss()
    DetectHiddenWindows(false)
    Assert.Equal(aiErrors.Length, 0, "AI popup animation timers produce no errors")

    ; The same chat view can live inside an existing host window for the
    ; launcher's search-to-chat morph. The host window still owns its controls
    ; and must survive an embedded chat dismissal.
    DetectHiddenWindows(true)
    hostGui := Gui(, "embedded host probe")
    hostGui.Opt("+AlwaysOnTop +ToolWindow -Caption -DPIScale")
    hostGui.BackColor := "c" . UiTheme.Bg
    hostGui.MarginX := 0
    hostGui.MarginY := 0
    hostBase := hostGui.Add("Text", "x0 y0 w80 h20", "base")
    hostGui.Show("Hide x-10000 y-10000 w600 h240")
    hostProbe := EmbeddedAiHostProbe()
    embedChat := AiChatPopup(aiTasks, SmokeHotkeys())
    Assert.True(embedChat.AttachEmbedded(hostProbe, hostGui, 0, 0),
        "chat view can attach to an existing host window")
    shortView := Map("Session", 9001, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "ready", "CanFollowUp", true, "Assistant", true,
        "Blocks", [Map("Kind", "ask", "Round", 1, "Text", "第一轮问题"),
            Map("Kind", "ai", "Round", 1, "Text", "短回答")])
    embedChat.Show(shortView)
    Assert.True(embedChat._embedded, "chat stays in embedded mode after Show")
    Assert.True(embedChat._gui.Hwnd = hostGui.Hwnd, "embedded chat uses the host window")
    Assert.Equal(embedChat._winW, 600, "embedded chat uses the host width")
    Assert.True(embedChat._winH > 0, "embedded chat computes a layout height")
    Assert.Equal(hostProbe.Height, embedChat._winH, "embedded chat reports its height to the host")
    Assert.True(DllCall("IsWindow", "Ptr", hostBase.Hwnd, "Int"), "host controls remain")
    embedChat._edit.GetPos(, &embedEditBefore)
    oldEmbedH := embedChat._winH
    embedChat.Show(readyView)
    Assert.True(hostProbe.Layouts = 2, "embedded Show reports every layout to the host")
    Assert.False(hostProbe.Motion.Intro, "later embedded layouts animate from the shown controls")
    Assert.True(embedChat._winH > oldEmbedH, "a longer embedded answer needs more height")
    Assert.True(IsObject(hostProbe.Motion), "embedded Show supplies control motion to the host")
    embedChat._edit.GetPos(, &embedEditDuring)
    Assert.Equal(embedEditDuring, embedEditBefore,
        "animated controls start at their old relative positions")
    embedChat._EmbeddedApplyMotion(hostProbe.Motion, 1)
    embedChat._edit.GetPos(, &embedEditAfter)
    Assert.True(embedEditAfter != embedEditDuring,
        "embedded motion moves controls to the new layout at the end")
    embedChat.Dismiss()
    Assert.Equal(hostProbe.Dismissed, 1, "embedded dismiss notifies the host")
    Assert.False(IsObject(embedChat._gui), "embedded dismiss releases its host reference")
    Assert.True(DllCall("IsWindow", "Ptr", hostGui.Hwnd, "Int"),
        "embedded dismiss does not destroy the host")

    ; With the launcher's input-top supplied, the first embedded layout is an
    ; upward reveal from the already-positioned final controls.
    introLayout := Map("Pad", 24, "ComposerH", 70, "InputTop", -10000, "ComposerLines", 1)
    introChat := AiChatPopup(aiTasks, SmokeHotkeys())
    Assert.True(introChat.AttachEmbedded(hostProbe, hostGui, 0, 0, introLayout),
        "embedded chat accepts a first-frame intro layout")
    introChat.Show(shortView)
    Assert.True(IsObject(hostProbe.Motion) and hostProbe.Motion.Intro,
        "first embedded layout starts as an upward reveal")
    Assert.Equal(hostProbe.Motion.Old.Length, hostProbe.Motion.New.Length,
        "intro motion keeps all controls in the same order")
    introChat._EmbeddedApplyMotion(hostProbe.Motion, 1)
    introChat.Dismiss()

    ; The launcher passes its own input-bar geometry. The composer must use
    ; exactly that rectangle, and a short room above it must cap the transcript
    ; instead of moving the input downward.
    embedLayout := Map("Pad", 24, "ComposerH", 70, "InputTop", 400, "ComposerLines", 1)
    layoutChat := AiChatPopup(aiTasks, SmokeHotkeys())
    Assert.True(layoutChat.AttachEmbedded(hostProbe, hostGui, 0, 0, embedLayout),
        "embedded chat accepts the host input-bar layout")
    layoutChat.Show(readyView)
    Assert.Equal(layoutChat._layoutPad, 24, "embedded chat uses the host input padding")
    Assert.Equal(layoutChat._layoutComposerH, 70, "embedded chat uses the host input height")
    layoutChat._composerBorder.GetPos(, , &layoutBorderW, &layoutBorderH)
    Assert.Equal(layoutBorderH, 70, "embedded composer border matches the host input height")
    Assert.Equal(layoutBorderW, layoutChat._winW - 48,
        "embedded composer border matches the host input width")
    editRect := Buffer(16, 0)
    DllCall("user32\SendMessageW", "Ptr", layoutChat._edit.Hwnd, "UInt", 0x00B2,
        "Ptr", 0, "Ptr", editRect.Ptr, "Ptr", 0)
    Assert.True(NumGet(editRect, 4, "Int") > 0,
        "single-line embedded composer centers its text and caret vertically")
    layoutMargin := Round(8 * layoutChat._scale)
    Assert.True(layoutChat._composerY <= 400 - layoutChat._workTop - layoutMargin,
        "limited space above the fixed input caps the transcript height")
    layoutChat.Dismiss()

    ; When the host supplies its existing search Edit, the chat must use that
    ; exact native control/geometry and must not destroy it on dismissal.
    sharedHostEdit := hostGui.Add("Edit", "x50 y80 w300 h52 +Multi +VScroll +Wrap +0x1000 -E0x200", "")
    sharedLayout := Map("Pad", 24, "ComposerH", 70, "ComposerLines", 1,
        "Edit", sharedHostEdit, "EditX", 50, "EditW", 300, "EditH", 52, "EditDY", 10)
    sharedChat := AiChatPopup(aiTasks, SmokeHotkeys())
    Assert.True(sharedChat.AttachEmbedded(hostProbe, hostGui, 0, 0, sharedLayout),
        "embedded chat accepts the host's existing native Edit")
    sharedChat.Show(shortView)
    Assert.True(sharedChat._edit.Hwnd = sharedHostEdit.Hwnd,
        "embedded chat reuses the same native Edit control")
    Assert.False(sharedChat._composerBorder.Visible, "shared chat leaves the host's field border visible")
    Assert.False(sharedChat._composerPanel.Visible, "shared chat leaves the host's field interior visible")
    Assert.False(sharedChat._sendBtn.Visible, "shared chat has no send button")
    sharedHostEdit.GetPos(&sharedEditX2, &sharedEditY2, &sharedEditW2, &sharedEditH2)
    Assert.Equal(sharedEditW2, 300, "shared Edit keeps its host-supplied width")
    Assert.Equal(sharedEditH2, 52, "shared Edit keeps its host-supplied height")
    sharedChat._composerBorder.GetPos(&sharedBorderX2, &sharedBorderY2)
    Assert.Equal(sharedEditY2 - sharedBorderY2, 10, "shared Edit keeps its host-supplied inset")
    sharedRect := Buffer(16, 0)
    DllCall("user32\SendMessageW", "Ptr", sharedHostEdit.Hwnd, "UInt", 0x00B2,
        "Ptr", 0, "Ptr", sharedRect.Ptr, "Ptr", 0)
    Assert.True(NumGet(sharedRect, 4, "Int") > 0, "shared Edit centers its text and caret")
    sharedChat.Dismiss()
    Assert.True(DllCall("IsWindow", "Ptr", sharedHostEdit.Hwnd, "Int"),
        "dismissing embedded chat keeps the shared native Edit alive")

    earlyChat := AiChatPopup(aiTasks, SmokeHotkeys())
    Assert.True(earlyChat.AttachEmbedded(hostProbe, hostGui, 0, 0),
        "embedded chat can attach before its first Show")
    earlyChat.Dismiss()
    Assert.False(earlyChat._embedded, "dismiss before Show releases the embedded attachment")
    Assert.False(IsObject(earlyChat._gui), "dismiss before Show releases the host reference")
    Assert.True(DllCall("IsWindow", "Ptr", hostGui.Hwnd, "Int"),
        "dismiss before Show keeps the host window alive")

    hostGui.Destroy()
    DetectHiddenWindows(false)

    Assert.Done()
}
