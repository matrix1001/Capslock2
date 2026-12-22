#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\keymap.ahk
#Include ..\..\lib\vendor\json.ahk
#Include ..\..\lib\core\json.ahk
#Include ..\..\lib\platform\window.ahk
#Include ..\..\lib\platform\system.ahk
#Include ..\..\lib\platform\http.ahk
#Include ..\..\lib\platform\hook.ahk
#Include ..\..\lib\services\update_checker.ahk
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

; Same duck type as WinHttpRequest, minus ResponseText: the decoder must fall
; back to the raw UTF-8 bytes, which is the only path OpenAI-compatible servers
; exercise (their Content-Type has no charset).
class FakeBinaryWinHttp {
    Status := 200
    _body := ""
    __New(status, body) {
        this.Status := status
        this._body := body
    }
    ResponseBody => this._body
    WaitForResponse(timeout := 0) => true
}

class FakeTlsWinHttp {
    Status := 0
    WaitForResponse(timeout := 0) {
        throw Error("(0x80072F7D) 安全频道支持出错")
    }
    Abort() {
    }
}

class FakeRetry {
    NextRequest := ""
    Calls := 0
    __New(nextRequest) {
        this.NextRequest := nextRequest
    }
    Next() {
        this.Calls += 1
        return Result.Success(this.NextRequest)
    }
}

class FakeUpdateHttp {
    Request := ""
    StartFailure := ""
    Url := ""
    BeginGet(url, headers := "", timeoutMs := 0, proxyMode := "") {
        this.Url := url
        if IsObject(this.StartFailure)
            return Result.Fail(this.StartFailure)
        return Result.Success(this.Request)
    }
}

class FakeUpdateTasks {
    Fn := ""
    LastTimer := ""
    Canceled := []
    Every(name, period, fn) {
        this.LastTimer := name
        this.Fn := fn
    }
    After(name, delay, fn) {
        this.LastTimer := name
        this.Fn := fn
    }
    Cancel(name) {
        this.Canceled.Push(name)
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
    Assert.True(fail.Retryable, "timeout failures are retryable")
    fail := HttpClient.MapError(Error("0x800C0005 name not resolved"))
    Assert.Equal(fail.Code, "network", "http dns mapping")
    Assert.True(fail.Retryable, "network failures are retryable")

    ; Async requests are polled from a timer; Poll must never block and must
    ; classify completion, HTTP errors and cancellation.
    pending := HttpRequest(FakeWinHttp(2, 0, ""))
    Assert.Equal(pending.Poll().State, "pending", "async request pending")

    done := HttpRequest(FakeWinHttp(4, 200, "ok"))
    outcome := done.Poll()
    Assert.Equal(outcome.State, "done", "async request done")
    Assert.Equal(outcome.Text, "ok", "async body")

    limited := HttpRequest(FakeWinHttp(4, 429, ""))
    limitedOutcome := limited.Poll()
    Assert.Equal(limitedOutcome.Failure.Code, "api_limit", "async 429")
    Assert.True(limitedOutcome.Failure.Retryable, "429 is retryable")

    failed := HttpRequest(FakeWinHttp(4, 503, ""))
    failedOutcome := failed.Poll()
    Assert.Equal(failedOutcome.Failure.Code, "http_status", "async 503")
    Assert.True(failedOutcome.Failure.Retryable, "503 is retryable")

    cancelled := HttpRequest(FakeWinHttp(4, 200, "late"))
    cancelled.Abort()
    Assert.Equal(cancelled.Poll().Failure.Code, "cancelled", "async abort")

    ; WinHTTP secure-channel failures get one TLS 1.2 retry, then give up.
    Assert.True(HttpClient.IsTlsError("(0x80072F7D) 安全频道支持出错"), "tls channel error recognized")
    Assert.True(HttpClient.IsTlsError("0x80072EFE connection failed"), "legacy secure channel error recognized")
    Assert.False(HttpClient.IsTlsError("0x80072EE2 timeout"), "timeout is not a tls error")

    retryA := FakeRetry(FakeWinHttp(4, 200, "fallback ok"))
    tlsRetryA := HttpRequest(FakeTlsWinHttp(), retryA.Next.Bind(retryA))
    Assert.Equal(tlsRetryA.Poll().State, "pending", "tls fallback schedules retry")
    Assert.Equal(retryA.Calls, 1, "tls fallback retried once")
    retriedOutcome := tlsRetryA.Poll()
    Assert.Equal(retriedOutcome.State, "done", "tls fallback request completes")
    Assert.Equal(retriedOutcome.Text, "fallback ok", "tls fallback response text")
    Assert.Equal(retryA.Calls, 1, "completed retry is not repeated")

    retryB := FakeRetry(FakeTlsWinHttp())
    tlsRetryB := HttpRequest(FakeTlsWinHttp(), retryB.Next.Bind(retryB))
    Assert.Equal(tlsRetryB.Poll().State, "pending", "tls fallback starts")
    failedRetry := tlsRetryB.Poll()
    Assert.Equal(failedRetry.State, "error", "failed tls fallback reports error")
    Assert.Equal(retryB.Calls, 1, "tls fallback is attempted only once")

    ; UTF-8 body decoding: JSON is UTF-8, but servers often omit the charset,
    ; which makes WinHTTP decode ResponseText as Latin-1. Raw bytes win.
    bytes := HttpClient.Utf8Bytes("中文")
    Assert.Equal(bytes.MaxIndex() + 1, 6, "utf-8 byte array length")

    decoded := HttpRequest(FakeBinaryWinHttp(200, HttpClient.Utf8Bytes("你好，世界"))).Poll()
    Assert.Equal(decoded.State, "done", "utf-8 body done")
    Assert.Equal(decoded.Text, "你好，世界", "utf-8 body decoded")
    Assert.Equal(decoded.Status, 200, "status reported on success")

    plain := HttpRequest(FakeWinHttp(4, 200, "fallback text")).Poll()
    Assert.Equal(plain.Text, "fallback text", "response text fallback")
    Assert.Equal(plain.Status, 200, "status reported on fallback")

    unauthorized := HttpRequest(FakeBinaryWinHttp(401, HttpClient.Utf8Bytes("{}"))).Poll()
    Assert.Equal(unauthorized.Failure.Code, "auth", "401 maps to auth")
    Assert.False(unauthorized.Failure.Retryable, "401 is not retryable")

    forbidden := HttpClient.ReadResponse(FakeBinaryWinHttp(403, HttpClient.Utf8Bytes("{}")))
    Assert.Equal(forbidden.Failure.Code, "auth", "403 maps to auth")
    Assert.False(forbidden.Failure.Retryable, "403 is not retryable")
    badRequest := HttpClient.ReadResponse(FakeBinaryWinHttp(422,
        HttpClient.Utf8Bytes('{"error":{"message":"stream is not supported"}}')))
    Assert.Equal(badRequest.Failure.Code, "http_status", "422 maps to http_status")
    Assert.Contains(badRequest.Failure.Message, "HTTP 422", "HTTP status remains in the message")
    Assert.Contains(badRequest.Failure.Message, "stream is not supported", "provider error detail is shown")
    Assert.False(badRequest.Failure.Retryable, "422 is not retryable")
    Assert.Equal(HttpClient.ErrorDetail('{"message":"bad field"}'), "bad field", "provider message detail")
    Assert.Contains(HttpClient.ErrorDetail('{"detail":[{"loc":["body","stream"]}]}'), '"body"', "structured detail is serialized")
    Assert.Equal(HttpClient.ErrorDetail("<html>Bad Gateway</html>"), "", "HTML error bodies are hidden")

    emptyBody := HttpClient.ReadResponse(FakeBinaryWinHttp(200, HttpClient.Utf8Bytes("")))
    Assert.Equal(emptyBody.State, "done", "empty body is not an error")
    Assert.Equal(emptyBody.Text, "", "empty body decodes to empty text")

    urlParts := HttpClient.ParseHttpUrl("https://api.example.com/v1/chat?x=1#fragment")
    Assert.True(urlParts.Ok, "https URL parses")
    if urlParts.Ok {
        Assert.Equal(urlParts.Value["Host"], "api.example.com", "URL host")
        Assert.Equal(urlParts.Value["Port"], 443, "default HTTPS port")
        Assert.Equal(urlParts.Value["Path"], "/v1/chat?x=1", "URL path keeps the query and drops the fragment")
        Assert.True(urlParts.Value["Secure"], "HTTPS is secure")
    }
    ipv6Parts := HttpClient.ParseHttpUrl("http://[::1]:11434/v1")
    Assert.True(ipv6Parts.Ok, "IPv6 URL parses")
    if ipv6Parts.Ok {
        Assert.Equal(ipv6Parts.Value["Host"], "::1", "IPv6 brackets are stripped for WinHttpConnect")
        Assert.Equal(ipv6Parts.Value["Port"], 11434, "explicit port")
    }
    Assert.False(HttpClient.ParseHttpUrl("ftp://example.com/x").Ok, "non-HTTP URL rejected")
    networkFailure := HttpClient.MapWinHttpError(12029)
    Assert.Equal(networkFailure.Code, "network", "WinHTTP connection error maps to network")
    Assert.True(networkFailure.Retryable, "WinHTTP connection errors are retryable")
    Assert.Equal(HttpClient.MapWinHttpError(12002).Code, "timeout", "WinHTTP timeout maps to timeout")
    Assert.Equal(HttpClient.MapWinHttpError(12017).Code, "cancelled", "WinHTTP cancel maps to cancelled")
    if (A_PtrSize = 8) {
        bridgeCode := WinHttpStreamRequest._BuildEventCode()
        Assert.Equal(bridgeCode.Size, 78, "WinHTTP event bridge machine code is decoded")
    }

    ; Manual update checks parse GitHub Releases without requiring a newer
    ; version, and never trust a release URL outside this repository.
    Assert.Equal(UpdateChecker.CompareVersions("3.4.0", "3.4.1"), -1, "older version compares lower")
    Assert.Equal(UpdateChecker.CompareVersions("v3.5.0", "3.4.9"), 1, "leading v and minor versions compare")
    Assert.Equal(UpdateChecker.CompareVersions("3.4.0", "3.4.0"), 0, "same version compares equal")
    releaseBody := '{"tag_name":"v3.4.1","html_url":"https://github.com/matrix1001/Capslock2/releases/tag/v3.4.1","body":"notes"}'
    release := UpdateChecker.ParseRelease(releaseBody, "3.4.0")
    Assert.True(release.Ok, "release response parses")
    Assert.True(release.Value.Newer, "newer release detected")
    Assert.Equal(release.Value.Version, "3.4.1", "release version normalized")
    Assert.Equal(release.Value.Body, "notes", "release notes kept")
    sameRelease := UpdateChecker.ParseRelease(releaseBody, "3.4.1")
    Assert.False(sameRelease.Ok ? sameRelease.Value.Newer : true, "current release is not newer")
    badUrl := UpdateChecker.ParseRelease('{"tag_name":"v9.9.9","html_url":"https://example.invalid/x"}', "3.4.0")
    Assert.Equal(badUrl.Value.Url, UpdateChecker.FallbackUrl, "external release URL is rejected")
    Assert.False(UpdateChecker.ParseRelease('{"tag_name":"nightly"}', "3.4.0").Ok, "non-semver release rejected")
    Assert.False(UpdateChecker.ParseRelease("not json", "3.4.0").Ok, "malformed release payload rejected")

    updateHttp := FakeUpdateHttp()
    updateHttp.Request := HttpRequest(FakeWinHttp(4, 200, releaseBody))
    updateTasks := FakeUpdateTasks()
    checker := UpdateChecker(updateHttp, updateTasks)
    updateOutcomes := []
    checker.Check("3.4.0", "system", (outcome) => updateOutcomes.Push(outcome))
    Assert.Equal(updateHttp.Url, UpdateChecker.LatestUrl, "manual check uses the release API")
    Assert.Equal(updateOutcomes.Length, 0, "update check reports asynchronously")
    updateTasks.Fn.Call()
    Assert.Equal(updateOutcomes.Length, 1, "update check reports once")
    Assert.True(updateOutcomes[1].Ok and updateOutcomes[1].Value.Newer, "new release offered to older version")
    Assert.Equal(updateTasks.LastTimer, "update.poll", "update poll runs through TaskHost")

    pendingHttp := FakeUpdateHttp()
    pendingHttp.Request := HttpRequest(FakeWinHttp(2, 0, ""))
    pendingTasks := FakeUpdateTasks()
    pendingChecker := UpdateChecker(pendingHttp, pendingTasks)
    pendingOutcomes := []
    pendingChecker.Check("3.4.0", "", (outcome) => pendingOutcomes.Push(outcome))
    pendingChecker._deadline := A_TickCount - 1
    pendingTasks.Fn.Call()
    Assert.Equal(pendingOutcomes.Length, 1, "pending update check times out once")
    Assert.Equal(pendingOutcomes[1].Failure.Code, "timeout", "update timeout reported")

    startFailHttp := FakeUpdateHttp()
    startFailHttp.StartFailure := Failure("network", "offline", "http")
    startFailOutcomes := []
    UpdateChecker(startFailHttp, FakeUpdateTasks()).Check("3.4.0", "", (outcome) => startFailOutcomes.Push(outcome))
    Assert.Equal(startFailOutcomes.Length, 1, "update start failure reports immediately")
    Assert.False(startFailOutcomes[1].Ok, "update start failure is an error")

    processes := ProcessService()
    res := processes.RunBounded("cmd /c exit 0", 5)
    Assert.True(res.Ok, "bounded command exits")

    res := processes.RunBounded("cmd /c ping -n 5 127.0.0.1", 1)
    Assert.False(res.Ok, "bounded command times out")
    Assert.Equal(res.Failure.Code, "timeout", "timeout code")
    Assert.True(res.Failure.HasProp("Terminated"), "timeout reports kill confirmation")
    Assert.True(res.Failure.Terminated, "timed-out process tree is confirmed dead")

    ; Capture the real tree before termination. This exercises the direct
    ; ProcessClose fallback when taskkill is denied, and ensures children
    ; recorded from the Toolhelp snapshot do not outlive the bounded command.
    treePid := processes.Spawn("cmd /c ping -n 8 127.0.0.1")
    Assert.True(treePid != 0, "process tree spawned")
    treeDeadline := A_TickCount + 2000
    treeChildren := []
    while A_TickCount < treeDeadline {
        treeChildren := processes._DescendantProcessIds(treePid)
        if treeChildren.Length > 0
            break
        Sleep(30)
    }
    Assert.True(treeChildren.Length > 0, "process descendants enumerated")
    treeKilled := processes.KillTree(treePid, 5)
    Assert.True(treeKilled, "process tree kill confirmed")
    Assert.False(ProcessExist(treePid), "process tree root exited")
    for treeChild in treeChildren
        Assert.False(ProcessExist(treeChild), "process tree child exited")

    Assert.Done()
}
