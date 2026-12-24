#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class ProtectedPasteTestReporter {
    Warnings := []
    Warn(msg, context := "") {
        this.Warnings.Push(msg)
    }
}

class ProtectedPasteTestService {
    Calls := []
    Outcome := ""
    Apply(sourceHwnd, sourcePid, text, context := "ai.apply") {
        this.Calls.Push(Map("Kind", "Apply", "Hwnd", sourceHwnd, "Pid", sourcePid,
            "Text", text, "Context", context))
        return this.Outcome
    }
    ApplyActive(text, context := "paste") {
        this.Calls.Push(Map("Kind", "Active", "Text", text, "Context", context))
        return this.Outcome
    }
}

TestMain()
TestMain() {
    Assert.Begin()
    Strings.Init("zh")

    hadClip := false
    priorClip := ""
    try {
        priorClip := ClipboardAll()
        hadClip := true
    }
    probeGui := 0
    try {
        sentinel := "capslock2-paste-sentinel-" . A_TickCount
        ClipboardService.SuppressHistory(0)
        A_Clipboard := sentinel

        service := ProtectedPasteService(WindowService())
        missing := service.Apply(0, 0, "do-not-paste")
        Assert.False(missing.Ok, "zero source is refused")
        Assert.Equal(missing.Failure.Code, "source_missing", "zero source failure code")
        Assert.Equal(A_Clipboard, sentinel, "zero source never touches the clipboard")

        gone := service.Apply(0x7FFFFFFF, 123, "do-not-paste")
        Assert.False(gone.Ok, "missing window is refused")
        Assert.Equal(gone.Failure.Code, "source_missing", "missing window failure code")
        Assert.Equal(A_Clipboard, sentinel, "missing window never touches the clipboard")

        ; A live window owned by a different PID must be rejected before any
        ; clipboard write or input. The hidden probe window never takes focus.
        probeGui := Gui("+ToolWindow -Caption", "Capslock2 protected paste test")
        probeGui.Show("Hide")
        DetectHiddenWindows(true)
        ownPid := DllCall("GetCurrentProcessId", "UInt")
        changed := service.Apply(probeGui.Hwnd, ownPid + 1, "do-not-paste")
        Assert.False(changed.Ok, "changed window owner is refused")
        Assert.Equal(changed.Failure.Code, "source_changed", "changed owner failure code")
        Assert.Equal(A_Clipboard, sentinel, "changed owner never touches the clipboard")
        probeGui.Destroy()
        probeGui := 0
        DetectHiddenWindows(false)

        ; Launcher paste: a failed guarded paste falls back to copy and reports
        ; the reason instead of sending Ctrl+V to an arbitrary foreground window.
        warnSink := ProtectedPasteTestReporter()
        stub := ProtectedPasteTestService()
        stub.Outcome := Result.FailWith("source_changed", "changed", "launcher.paste")
        A_Clipboard := "previous-clip"
        accepted := LauncherActions.PasteText("fallback-text", warnSink, stub, 123, 456)
        Assert.False(accepted, "failed guarded paste reports failure")
        Assert.Equal(stub.Calls.Length, 1, "guarded paste service called once")
        Assert.Equal(stub.Calls[1]["Hwnd"], 123, "recorded window passed to guarded paste")
        Assert.Equal(stub.Calls[1]["Pid"], 456, "recorded PID passed to guarded paste")
        Assert.Equal(A_Clipboard, "fallback-text", "failed guarded paste copies text as fallback")
        Assert.Equal(warnSink.Warnings.Length, 1, "failed guarded paste warns once")
        Assert.Contains(warnSink.Warnings[1], "原窗口已发生变化", "warning explains changed source")
        Assert.Contains(warnSink.Warnings[1], "内容已复制到剪贴板", "warning explains copy fallback")

        warnSink := ProtectedPasteTestReporter()
        stub := ProtectedPasteTestService()
        stub.Outcome := Result.Success(true)
        A_Clipboard := "success-sentinel"
        accepted := LauncherActions.PasteText("target-text", warnSink, stub, 11, 22)
        Assert.True(accepted, "guarded paste success is returned")
        Assert.Equal(A_Clipboard, "success-sentinel", "guarded success leaves clipboard alone (service owns restore)")
        Assert.Equal(warnSink.Warnings.Length, 0, "guarded success warns nothing")

        warnSink := ProtectedPasteTestReporter()
        stub := ProtectedPasteTestService()
        A_Clipboard := "identity-sentinel"
        accepted := LauncherActions.PasteText("identity-text", warnSink, stub, 0, 22)
        Assert.False(accepted, "missing source window fails closed")
        Assert.Equal(stub.Calls.Length, 0, "missing source identity never calls the paste service")
        Assert.Equal(A_Clipboard, "identity-text", "missing source copies the text instead")
        Assert.Contains(warnSink.Warnings[1], "无法确认目标窗口", "missing identity explains why")

        warnSink := ProtectedPasteTestReporter()
        stub := ProtectedPasteTestService()
        stub.Outcome := Result.FailWith("source_missing", "missing", "launcher.paste")
        A_Clipboard := "active-sentinel"
        accepted := LauncherActions.PasteActive("active-text", warnSink, stub)
        Assert.False(accepted, "active-source paste failure is reported")
        Assert.Equal(stub.Calls[1]["Kind"], "Active", "active-source path uses ApplyActive")
        Assert.Equal(A_Clipboard, "active-text", "active-source failure falls back to copy")
        Assert.Contains(warnSink.Warnings[1], "原窗口已关闭", "active-source failure explains why")

        warnSink := ProtectedPasteTestReporter()
        A_Clipboard := "no-service-sentinel"
        accepted := LauncherActions.PasteText("no-service-text", warnSink)
        Assert.False(accepted, "missing paste service fails closed")
        Assert.Equal(A_Clipboard, "no-service-text", "missing paste service still copies text")
        Assert.Contains(warnSink.Warnings[1], "无法确认目标窗口", "missing service explains why")
    } finally {
        if IsObject(probeGui)
            try probeGui.Destroy()
        if hadClip
            ClipboardService.Restore(priorClip, 3)
        else
            try A_Clipboard := ""
    }

    Assert.Done()
}
