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
#Include ..\..\lib\ui\ui_skin.ahk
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
    ResizeStartH := 0
    CopiedTexts := []
    _RepaintFrame(hwnd) {
        this.Repaints += 1
        super._RepaintFrame(hwnd)
    }
    _ResizeStep(hwnd, oldX, oldY, newX, newY, oldH, newH, oldControls, newControls, p) {
        this.ResizeStartH := oldH
        super._ResizeStep(hwnd, oldX, oldY, newX, newY, oldH, newH,
            oldControls, newControls, p)
    }
    _CopyAnswerText(text) {
        this.CopiedTexts.Push(text)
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

AiPopupRichText(popup) {
    length := DllCall("user32\SendMessageW", "Ptr", popup._rich.Hwnd, "UInt", 0x000E, "Ptr", 0, "Ptr", 0, "Ptr")
    buf := Buffer((length + 1) * 2, 0)
    DllCall("user32\SendMessageW", "Ptr", popup._rich.Hwnd, "UInt", 0x000D, "Ptr", length + 1, "Ptr", buf.Ptr, "Ptr")
    return StrGet(buf, "UTF-16")
}

AiPopupScrollPos(popup) {
    info := Buffer(28, 0)
    NumPut("UInt", 28, info, 0)
    NumPut("UInt", 0x00000003, info, 4)
    DllCall("user32\GetScrollInfo", "Ptr", popup._rich.Hwnd, "Int", 1, "Ptr", info.Ptr, "Int")
    return NumGet(info, 20, "Int")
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
    UiMotion.AnimationOverride := 0
    Assert.False(UiMotion.animationsEnabled(), "test override can turn off UI animations")
    UiMotion.AnimationOverride := -1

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
    applyCalls := 0
    cancelCalls := 0
    aiPopup.SetOnRegenerate((*) => aiPopup.Show(busyView))
    aiPopup.SetOnApply((*) => (applyCalls += 1))
    aiPopup.SetOnCancel((*) => (cancelCalls += 1))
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
    Assert.True(aiPopup._applyBtn.Visible, "a finished standalone answer offers paste to the original window")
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
    Assert.True(aiPopup._applyBound, "paste-back has a temporary shortcut while the answer is ready")
    aiPopup._InvokeApply()
    Assert.Equal(applyCalls, 1, "paste-back button invokes the installed callback")
    aiPopup._composerBorder.GetPos(, &composerBefore)
    animate := UiMotion.animationsEnabled()

    aiPopup._InvokeRegenerate()
    Assert.False(aiPopup._above, "regenerate pins the popup anchor")
    Assert.True(aiPopup._view["Status"] = "busy", "regenerate callback updates the view")
    Assert.True(aiPopup._stopBtn.Visible, "standalone busy view offers a clickable stop button")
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
    aiPopup._OnStopButton()
    Assert.Equal(cancelCalls, 1, "standalone stop button invokes the cancel callback")

    aiPopup.ResizeStartH := 0
    aiPopup.Show(readyView)
    if animate {
        deadline := A_TickCount + 500
        while (aiPopup.ResizeStartH = 0 and A_TickCount < deadline)
            Sleep(1)
        Assert.Equal(aiPopup.ResizeStartH, busyHeight, "new answer starts from the busy height")
    }
    Assert.True(SmokeWaitResize(aiTasks), "answer resize finishes")
    WinGetPos(&topAfterReady, , , &readyHeight, "ahk_id " . aiPopup._gui.Hwnd)
    Assert.Equal(topAfterReady, winY, "new answer keeps the fixed top")
    Assert.Equal(readyHeight, winH, "new answer restores the ready height")
    Assert.False(aiPopup._stopBtn.Visible, "standalone ready view hides the stop button")

    ; Copy success has a text label (not color alone), restores the correct
    ; label after switching buttons, and keeps the underlying button labels.
    aiPopup._FlashCopy(aiPopup._copyLatestBtn)
    Assert.Equal(aiPopup._copyLatestBtn.Value, Strings.T("已复制"),
        "copied answer shows text feedback")
    aiPopup._FlashCopy(aiPopup._copyAllBtn)
    Assert.Equal(aiPopup._copyLatestBtn.Value, Strings.T("复制回答"),
        "switching copy feedback restores the previous button label")
    Assert.Equal(aiPopup._copyAllBtn.Value, Strings.T("已复制"),
        "copy-all shows text feedback")
    aiPopup._ResetCopyFeedback(aiPopup._copyAllBtn)
    Assert.Equal(aiPopup._copyAllBtn.Value, Strings.T("复制全部"),
        "copy-all label returns after feedback")

    ; The custom Text buttons are keyboard reachable: Tab enters a focus ring,
    ; Enter/Space activate the focused action, and Tab wraps back to the edit.
    aiPopup._edit.Focus()
    tabConsumed := aiPopup._OnKeyDown(0x09, 0, 0x0100, aiPopup._edit.Hwnd)
    Assert.Equal(tabConsumed, 0, "Tab from the composer enters the action button ring")
    Assert.True(IsObject(aiPopup._actionFocus), "Tab focuses an AI action button")
    Assert.True(aiPopup._focusRing[1].Visible, "keyboard focus draws the action focus ring")
    focusRingLength := aiPopup._ActionTabRing().Length
    loop focusRingLength - 1
        aiPopup._OnKeyDown(0x09, 0, 0x0100, aiPopup._actionFocus.Hwnd)
    Assert.Equal(aiPopup._actionFocus, "", "Tab cycles back to the composer")
    Assert.False(aiPopup._focusRing[1].Visible, "focus ring hides when focus returns to the composer")
    aiPopup._OnActionFocusMessage(0, 0, 0x0007, aiPopup._copyLatestBtn.Hwnd)
    Assert.True(IsObject(aiPopup._actionFocus)
        and aiPopup._actionFocus.Hwnd = aiPopup._copyLatestBtn.Hwnd,
        "focusing a custom action button records its keyboard focus")
    copiesBefore := aiPopup.CopiedTexts.Length
    enterResult := aiPopup._OnKeyDown(0x0D, 0, 0x0100, aiPopup._copyLatestBtn.Hwnd)
    Assert.Equal(Type(enterResult), "Integer", "Enter on a focused action is consumed")
    Assert.Equal(aiPopup.CopiedTexts.Length, copiesBefore + 1,
        "Enter on the focused copy action copies the answer")
    Assert.Equal(aiPopup.CopiedTexts[aiPopup.CopiedTexts.Length], answer,
        "keyboard copy uses the same final answer")
    savedClipboard := ClipboardAll()
    aiPopup._copyAllBtn.Focus()
    aiPopup._OnKeyDown(0x20, 0, 0x0100, aiPopup._copyAllBtn.Hwnd)
    Assert.Contains(A_Clipboard, answer, "Space on a focused action copies the transcript")
    Assert.Equal(aiPopup._copyAllBtn.Value, Strings.T("已复制"),
        "Space on the focused copy action shows feedback")
    aiPopup._ResetCopyFeedback(aiPopup._copyAllBtn)
    A_Clipboard := savedClipboard

    ; Copy answer keeps its one-click behaviour for one final answer, but opens
    ; a round picker when a multi-round view has several final answers.
    copyPopup := TracingAiChatPopup(aiTasks, SmokeHotkeys())
    copyPopup._view := readyView
    copyPopup._CopyLatest()
    Assert.Equal(copyPopup.CopiedTexts.Length, 1, "single answer copy still copies immediately")
    Assert.Equal(copyPopup.CopiedTexts[1], answer, "single answer copy keeps the original Markdown")
    copyPopup._view := busyView
    Assert.Equal(copyPopup._AnswerCopyChoices().Length, 0, "pending answer is not offered for copying")
    multiCopyView := Map("Session", 9100, "Label", "测试", "Round", 2, "MaxTurns", 5,
        "Status", "busy", "CanFollowUp", false, "Assistant", true, "Streaming", true,
        "Blocks", [
            Map("Kind", "ask", "Round", 1, "Text", "第一问"),
            Map("Kind", "ai", "Round", 1, "Text", "**第一答**`n`t内容 & 更多"),
            Map("Kind", "ask", "Round", 2, "Text", "第二问"),
            Map("Kind", "ai", "Round", 2, "Text", "第二答"),
            Map("Kind", "ai", "Round", 2, "Text", "", "Pending", true)
        ])
    copyPopup._view := multiCopyView
    choices := copyPopup._AnswerCopyChoices()
    Assert.Equal(choices.Length, 2, "only final nonempty answers enter the copy picker")
    Assert.Equal(choices[1]["Round"], 1, "copy picker keeps the first answer round")
    Assert.Equal(choices[2]["Round"], 2, "copy picker keeps the second answer round")
    label := copyPopup._AnswerCopyLabel(choices[1], 1)
    Assert.Contains(label, "1. 第 1 轮", "copy picker labels the round")
    Assert.False(InStr(label, "`n") or InStr(label, "`t"), "copy picker preview is single-line")
    Assert.Contains(label, "&&", "copy picker escapes menu ampersands")
    copyPopup._CopyAnswerAt(1)
    copyPopup._CopyAnswerAt(2)
    Assert.Equal(copyPopup.CopiedTexts.Length, 3, "picker copies exactly the selected answer")
    Assert.Equal(copyPopup.CopiedTexts[2], "**第一答**`n`t内容 & 更多",
        "picker copies the first answer's raw Markdown")
    Assert.Equal(copyPopup.CopiedTexts[3], "第二答", "picker copies the second answer")

    Assert.True(IsObject(aiPopup._frameBorder) and aiPopup._frameBorder.Controls.Length = 4,
        "standalone AI result has a themed window border")
    aiPopup._frameBorder.Top.GetPos(&borderX, &borderY, &borderW, &borderH)
    Assert.Equal(borderY, 0, "AI window border starts at the top edge")
    Assert.Equal(borderW, aiPopup._winW, "AI window top border spans the full width")
    Assert.Equal(borderH, aiPopup._frameBorder.Thickness, "AI window border uses the shared thickness")
    aiPopup._frameBorder.Bottom.GetPos(&borderX, &borderBottomY, &borderW, &borderH)
    Assert.Equal(borderBottomY, aiPopup._winH - borderH, "AI window bottom border tracks the final height")
    Assert.True(aiPopup._frameBorder.Top.Visible, "AI window border is visible on a standalone result")

    ; A one-line answer can leave the frame height unchanged while the action
    ; row gains buttons and the composer placeholder. The layout must still
    ; repaint, then repaint once more after pending control paints settle.
    repaintsBeforeSameSize := aiPopup.Repaints
    aiPopup.Show(readyView)
    Assert.True(aiPopup.Repaints > repaintsBeforeSameSize,
        "same-size view update repaints buttons and placeholder")
    Assert.True(aiTasks.Has("ai.popup.finishpaint"),
        "same-size view schedules a settled repaint")
    repaintsBeforeSettled := aiPopup.Repaints
    Sleep(180)
    Assert.False(aiTasks.Has("ai.popup.finishpaint"), "settled repaint runs once")
    Assert.True(aiPopup.Repaints > repaintsBeforeSettled,
        "settled repaint repaints the completed layout")

    ; Streaming enters one fixed rich height with the busy placeholder, then
    ; replaces the placeholder once and appends later chunks in place without
    ; resizing or repainting the whole frame.
    streamBusyView := Map("Session", 9001, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "busy", "CanFollowUp", false, "Assistant", false, "Streaming", true,
        "Blocks", [sourceBlock, Map("Kind", "ai", "Round", 1, "Text", "", "Pending", true)])
    aiPopup.Show(busyView)
    Assert.True(SmokeWaitResize(aiTasks), "non-streaming busy view settles before comparing sizes")
    naturalBusyH := aiPopup._winH
    aiPopup.Show(streamBusyView)
    Assert.True(SmokeWaitResize(aiTasks), "entering streaming settles at a fixed frame height")
    Sleep(180)
    fixedStreamH := aiPopup._winH
    Assert.True(fixedStreamH <= naturalBusyH + Round(8 * aiPopup._scale),
        "starting streaming keeps the busy frame height instead of jumping larger")
    Assert.True(aiPopup._streamingActive, "streaming stays in its stable layout mode")
    Assert.Contains(AiPopupRichText(aiPopup), "正在生成", "streaming begins with the placeholder")
    streamView := Map("Session", 9001, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "busy", "CanFollowUp", false, "Assistant", false, "Streaming", true,
        "Blocks", [sourceBlock, Map("Kind", "ai", "Round", 1, "Text", "流式片段 A", "Pending", true)])
    repaintsBeforeStream := aiPopup.Repaints
    aiPopup.Show(streamView)
    Assert.False(aiTasks.Has("ai.popup.resize"), "streaming view updates without a size tween")
    Assert.Equal(aiPopup._winH, fixedStreamH, "streaming view keeps its fixed frame height")
    Assert.Equal(aiPopup.Repaints, repaintsBeforeStream, "streaming update does not repaint the whole frame")
    Assert.True(aiPopup._view["Streaming"], "streaming flag survives view preparation")
    Assert.Contains(AiPopupRichText(aiPopup), "流式片段 A",
        "partial stream text is shown instead of the generating placeholder")
    streamMoreText := "流式片段 A 和更多文字"
    loop 40
        streamMoreText .= "`n后续内容 " . A_Index
    streamMoreView := Map("Session", 9001, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "busy", "CanFollowUp", false, "Assistant", false, "Streaming", true,
        "Blocks", [sourceBlock, Map("Kind", "ai", "Round", 1, "Text", streamMoreText, "Pending", true)])
    aiPopup.Show(streamMoreView)
    Assert.Equal(aiPopup._winH, fixedStreamH, "appending text keeps the fixed frame height")
    Assert.Equal(aiPopup.Repaints, repaintsBeforeStream, "appending text stays inside the RichEdit")
    Assert.Contains(AiPopupRichText(aiPopup), "后续内容 40", "incremental text is appended in place")
    scrollInfo := Buffer(28, 0)
    NumPut("UInt", 28, scrollInfo, 0)
    NumPut("UInt", 0x00000003, scrollInfo, 4)
    DllCall("user32\GetScrollInfo", "Ptr", aiPopup._rich.Hwnd, "Int", 1, "Ptr", scrollInfo.Ptr, "Int")
    Assert.True(NumGet(scrollInfo, 12, "Int") > NumGet(scrollInfo, 16, "UInt"),
        "appended streaming lines become scrollable inside the fixed frame")
    aiPopup.Show(readyView)
    Assert.True(SmokeWaitResize(aiTasks), "finished stream returns to normal sizing")

    ; AI transcripts use the same RTF color table for both themes. The error
    ; and ask text must become dark on the light theme instead of retaining
    ; the dark theme's near-white text color.
    UiTheme.Apply("light")
    lightErrorView := Map("Session", 9003, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "error", "CanFollowUp", true, "Assistant", false,
        "Blocks", [Map("Kind", "ask", "Round", 1, "Text", "自然的死因"),
            Map("Kind", "error", "Text", "HTTP 422")])
    aiPopup._PrepareView(lightErrorView)
    lightPlan := aiPopup._BuildContent(Round(440 * aiPopup._scale))
    Assert.Contains(lightPlan["Rtf"], AiChatPopup._RtfColor("1A1A1A"), "light theme uses dark transcript text")
    Assert.Contains(lightPlan["Rtf"], AiChatPopup._RtfColor("B3261E"), "light theme keeps the error label readable")
    Assert.False(InStr(lightPlan["Rtf"], AiChatPopup._RtfColor("EEF0F3")),
        "light theme transcript contains no dark-theme near-white text")
    UiTheme.Apply("dark")
    aiPopup.Dismiss()
    DetectHiddenWindows(false)
    Assert.Equal(aiErrors.Length, 0, "AI popup animation timers produce no errors")

    ; Web-search toggle, progress footer and sources block. The source list is
    ; visual only and must never enter the answer-copy choices.
    webCalls := []
    webPopup := AiChatPopup(aiTasks, SmokeHotkeys())
    webPopup.SetOnWebSearch((enabled) => webCalls.Push(enabled))
    webPopup._Create()
    webSources := [Map("Title", "Example source", "Url", "https://example.test/source")]
    webAsk := Map("Kind", "ask", "Round", 1, "Text", "今天有什么新闻")
    webAnswer := Map("Kind", "ai", "Round", 1, "Text", "联网答案")
    webReadyView := Map("Session", 9201, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "ready", "CanFollowUp", true, "Assistant", true,
        "WebAvailable", true, "WebSearch", true, "WebPhase", "",
        "Blocks", [webAsk, webAnswer, Map("Kind", "sources", "Round", 1, "Items", webSources)])
    webPopup._PrepareView(webReadyView)
    webPopup._RefreshChrome()
    Assert.True(webPopup._webBtn.Visible, "web toggle is visible for a capable view")
    Assert.Equal(webPopup._webBtn.Value, Strings.T("联网：开"), "web toggle shows the on state")
    webPlan := webPopup._BuildContent(Round(440 * webPopup._scale))
    Assert.Contains(webPlan["Rtf"], "Example source", "sources block renders a title")
    Assert.Contains(webPlan["Rtf"], "https://example.test/source", "sources block renders its URL")
    Assert.Equal(webPopup._AnswerCopyChoices().Length, 1, "sources block is not an answer choice")
    webPopup._ToggleWebSearch()
    Assert.Equal(webCalls.Length, 1, "web toggle invokes its callback")
    Assert.False(webCalls[1], "web toggle can turn the current conversation off")
    Assert.Equal(webPopup._webBtn.Value, Strings.T("联网：关"), "web toggle shows the off state")
    webBusyView := Map("Session", 9202, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "busy", "CanFollowUp", false, "Assistant", true,
        "WebAvailable", true, "WebSearch", false, "WebPhase", "search",
        "Blocks", [webAsk, Map("Kind", "ai", "Round", 1, "Text", "", "Pending", true)])
    webPopup._PrepareView(webBusyView)
    webPopup._RefreshChrome()
    webPopup._UpdateFooterText()
    Assert.Contains(webPopup._footHint.Value, Strings.T("正在搜索…"), "busy footer shows search progress")
    webPopup._ToggleWebSearch()
    Assert.Equal(webCalls.Length, 1, "busy view ignores web toggle clicks")
    webReadView := Map("Session", 9202, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "busy", "CanFollowUp", false, "Assistant", true,
        "WebAvailable", true, "WebSearch", false, "WebPhase", "read",
        "Blocks", [webAsk, Map("Kind", "ai", "Round", 1, "Text", "", "Pending", true)])
    webPopup._PrepareView(webReadView)
    webPopup._RefreshChrome()
    webPopup._UpdateFooterText()
    Assert.Contains(webPopup._footHint.Value, Strings.T("正在读取网页…"), "busy footer shows reading progress")
    webReadyView["WebSearch"] := false
    webPopup._PrepareView(webReadyView)
    webPopup._RefreshChrome()
    webPopup._ToggleWebSearch()
    Assert.Equal(webCalls.Length, 2, "toggle works again after the answer is ready")
    Assert.True(webCalls[2], "web toggle can turn the conversation back on")
    webUnavailableView := Map("Session", 9203, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "ready", "CanFollowUp", true, "Assistant", true,
        "WebAvailable", false, "WebSearch", false, "Blocks", [webAsk])
    webPopup._PrepareView(webUnavailableView)
    webPopup._RefreshChrome()
    Assert.False(webPopup._webBtn.Visible, "web toggle is hidden for unsupported backends")
    webPopup.Dismiss()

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
    embedChat.SetOnApply((*) => (applyCalls += 1))
    Assert.True(embedChat.AttachEmbedded(hostProbe, hostGui, 0, 0),
        "chat view can attach to an existing host window")
    shortView := Map("Session", 9001, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "ready", "CanFollowUp", true, "Assistant", true,
        "Blocks", [Map("Kind", "ask", "Round", 1, "Text", "第一轮问题"),
            Map("Kind", "ai", "Round", 1, "Text", "短回答")])
    embedChat.Show(shortView)
    Assert.True(embedChat._embedded, "chat stays in embedded mode after Show")
    Assert.False(embedChat._applyBtn.Visible, "launcher-embedded chat has no paste-back action")
    Assert.True(embedChat._gui.Hwnd = hostGui.Hwnd, "embedded chat uses the host window")
    Assert.Equal(embedChat._winW, 600, "embedded chat uses the host width")
    Assert.True(embedChat._winH > 0, "embedded chat computes a layout height")
    Assert.Equal(hostProbe.Height, embedChat._winH, "embedded chat reports its height to the host")
    Assert.True(DllCall("IsWindow", "Ptr", hostBase.Hwnd, "Int"), "host controls remain")
    embedChat._edit.GetPos(, &embedEditBefore)
    oldEmbedH := embedChat._winH
    embedChat.Show(readyView)
    Assert.True(hostProbe.Layouts = 2, "embedded Show reports every layout to the host")
    Assert.Equal(embedChat._winH, oldEmbedH,
        "a longer embedded answer keeps the preset frame height")
    Assert.True(IsObject(hostProbe.Motion), "embedded Show still reports control geometry")
    embedChat._edit.GetPos(, &embedEditDuring)
    Assert.Equal(embedEditDuring, embedEditBefore,
        "the fixed embedded box keeps controls in place")
    embedChat._EmbeddedApplyMotion(hostProbe.Motion, 1)
    embedChat._edit.GetPos(, &embedEditAfter)
    Assert.Equal(embedEditAfter, embedEditBefore,
        "embedded motion does not move controls when the box size is fixed")
    layoutsBeforeStreaming := hostProbe.Layouts
    embedBusyStreamView := Map("Session", 9001, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "busy", "CanFollowUp", false, "Assistant", true, "Streaming", true,
        "Blocks", [Map("Kind", "ask", "Round", 1, "Text", "第一轮问题"),
            Map("Kind", "ai", "Round", 1, "Text", "", "Pending", true)])
    embedChat.Show(embedBusyStreamView)
    Assert.Equal(hostProbe.Layouts, layoutsBeforeStreaming + 1,
        "entering embedded streaming reports the fixed frame height once")
    Assert.True(IsObject(hostProbe.Motion), "entering embedded streaming animates once to its stable height")
    embedChat._EmbeddedApplyMotion(hostProbe.Motion, 1)
    fixedEmbedH := embedChat._winH
    embedStreamView := Map("Session", 9001, "Label", "测试", "Round", 1, "MaxTurns", 5,
        "Status", "busy", "CanFollowUp", false, "Assistant", true, "Streaming", true,
        "Blocks", [Map("Kind", "ask", "Round", 1, "Text", "第一轮问题"),
            Map("Kind", "ai", "Round", 1, "Text", "流式片段", "Pending", true)])
    embedChat.Show(embedStreamView)
    Assert.Equal(hostProbe.Layouts, layoutsBeforeStreaming + 1,
        "incremental embedded streaming does not report another layout")
    Assert.Equal(embedChat._winH, fixedEmbedH, "embedded streaming text keeps its fixed height")
    Assert.Contains(AiPopupRichText(embedChat), "流式片段", "embedded streaming appends into the shared chat")
    Assert.False(embedChat._embeddedStreaming, "embedded streaming flag is cleared after reporting layout")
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
