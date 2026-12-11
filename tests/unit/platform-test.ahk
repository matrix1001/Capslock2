#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\keymap.ahk
#Include ..\..\lib\platform\window.ahk
#Include ..\..\lib\platform\system.ahk
#Include ..\..\lib\platform\http.ahk
#Include ..\..\lib\platform\hook.ahk
#Include ..\lib\assert.ahk

class FakeWinHttp {
    _state := 4
    Status := 200
    ResponseText := ""
    Aborted := false
    __New(state, status, text) {
        this._state := state
        this.Status := status
        this.ResponseText := text
    }
    WaitForResponse(timeout := 0) {
        return this._state >= 4
    }
    Abort() {
        this.Aborted := true
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    entry := WindowService.SplitSwitchEntry("notepad.exe")
    Assert.Equal(entry.Launch, "notepad.exe", "plain exe launch")
    Assert.Equal(entry.Title, "ahk_exe notepad.exe", "plain exe title")

    entry := WindowService.SplitSwitchEntry("C:\Windows\System32\taskmgr.exe")
    Assert.Equal(entry.Launch, "C:\Windows\System32\taskmgr.exe", "full path launch")
    Assert.Equal(entry.Title, "ahk_exe taskmgr.exe", "full path title")

    entry := WindowService.SplitSwitchEntry("Code.exe ahk_exe Code.exe ahk_class Chrome_WidgetWin_1")
    Assert.Equal(entry.Launch, "Code.exe", "mixed launch")
    Assert.Equal(entry.Title, "ahk_exe Code.exe ahk_class Chrome_WidgetWin_1", "mixed title")

    ; DllCall's implicit search covers only User32/Kernel32/ComCtl32/Gdi32;
    ; GetTokenInformation lives in advapi32, so this pins the explicit prefix.
    ; A bare name throws "Call to nonexistent function" instead of returning 0.
    elevated := WindowService.IsProcessElevated(DllCall("GetCurrentProcessId", "UInt"))
    Assert.True(elevated = 0 or elevated = 1, "elevation check returns a boolean")

    info := HookHost.Normalize(GetKeyVK("a"), GetKeySC("a"))
    Assert.Equal(info.Name, "a", "letter normalize")
    Assert.Equal(info.Kind, "key", "letter kind")

    info := HookHost.Normalize(GetKeyVK("Escape"), GetKeySC("Escape"))
    Assert.Equal(info.Name, "esc", "escape normalize")

    info := HookHost.Normalize(GetKeyVK("Left"), GetKeySC("Left"))
    Assert.Equal(info.Name, "left", "arrow normalize")

    info := HookHost.Normalize(GetKeyVK("LAlt"), GetKeySC("LAlt"))
    Assert.Equal(info.Kind, "modifier", "modifier kind")
    Assert.Equal(info.Name, "lalt", "modifier name")

    Assert.Equal(HookHost.ToIHKey("left"), "{Left}", "inputhook arrow")
    Assert.Equal(HookHost.ToIHKey("f5"), "{F5}", "inputhook function key")
    Assert.Equal(HookHost.ToIHKey("a"), "{a}", "inputhook letter")
    Assert.Equal(HookHost.ToIHKey("numpad0"), "{Numpad0}", "inputhook numpad")
    Assert.Equal(HookHost.ToIHKey("numpadenter"), "{NumpadEnter}", "inputhook numpad enter")
    Assert.Equal(HookHost.ToIHKey("f24"), "{F24}", "inputhook f24")
    Assert.Equal(HookHost.ToIHKey("media_next"), "{Media_Next}", "inputhook media key")
    Assert.Equal(HookHost.ToIHKey("volume_up"), "{Volume_Up}", "inputhook volume key")
    Assert.Equal(HookHost.ToIHKey("bogus"), "", "inputhook unknown key")

    fail := HttpClient.MapError(Error("0x80072EE2 timeout"))
    Assert.Equal(fail.Code, "timeout", "http timeout mapping")
    fail := HttpClient.MapError(Error("0x800C0005 name not resolved"))
    Assert.Equal(fail.Code, "network", "http dns mapping")

    ; Async requests are polled from a timer; Poll must never block and must
    ; classify completion, HTTP errors and cancellation.
    pending := HttpRequest(FakeWinHttp(2, 0, ""))
    Assert.Equal(pending.Poll().State, "pending", "async request pending")

    done := HttpRequest(FakeWinHttp(4, 200, "ok"))
    outcome := done.Poll()
    Assert.Equal(outcome.State, "done", "async request done")
    Assert.Equal(outcome.Text, "ok", "async body")

    limited := HttpRequest(FakeWinHttp(4, 429, ""))
    Assert.Equal(limited.Poll().Failure.Code, "api_limit", "async 429")

    failed := HttpRequest(FakeWinHttp(4, 503, ""))
    Assert.Equal(failed.Poll().Failure.Code, "http_status", "async 503")

    cancelled := HttpRequest(FakeWinHttp(4, 200, "late"))
    cancelled.Abort()
    Assert.Equal(cancelled.Poll().Failure.Code, "cancelled", "async abort")

    processes := ProcessService()
    res := processes.RunBounded("cmd /c exit 0", 5)
    Assert.True(res.Ok, "bounded command exits")

    res := processes.RunBounded("cmd /c ping -n 5 127.0.0.1", 1)
    Assert.False(res.Ok, "bounded command times out")
    Assert.Equal(res.Failure.Code, "timeout", "timeout code")

    Assert.Done()
}