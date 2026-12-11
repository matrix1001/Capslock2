#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\text.ahk
#Include ..\..\lib\platform\system.ahk
#Include ..\..\lib\app\adapters.ahk
#Include ..\lib\assert.ahk

class FakeClipboard {
    Text := "hello"
    BlockedByPassword := false
    GetSelectedText() {
        return this.Text
    }
}

class FakeTranslate {
    Cached := ""
    Remembered := ""
    Parse(text) {
        return Result.Success("translated:" . text)
    }
    Build(source) {
        return Result.Success({Url: "http://fake/", Headers: Map(), Proxy: ""})
    }
    Lookup(text) {
        return this.Cached
    }
    Remember(source, translated) {
        this.Remembered := translated
    }
}

class FakeRequest {
    State := "done"
    Text := "{`"responseData`":{`"translatedText`":`"x`"},`"responseStatus`":200}"
    Aborted := 0
    __New(state, text := "") {
        this.State := state
        this.Text := text
    }
    Poll() {
        if (this.State = "pending")
            return {State: "pending", Text: "", Failure: ""}
        if (this.State = "error")
            return {State: "error", Text: "", Failure: Failure("network", "fake network", "http")}
        return {State: "done", Text: this.Text, Failure: ""}
    }
    Abort() {
        this.Aborted += 1
    }
}

class FakeHttp {
    Request := ""
    __New(request) {
        this.Request := request
    }
    BeginGet(url, headers := "", timeout := 0, proxy := "") {
        return Result.Success(this.Request)
    }
}

class FakePopup {
    Busy := 0
    Shown := ""
    Dismissed := 0
    ShowBusy(text := "") {
        this.Busy += 1
    }
    Show(text) {
        this.Shown := text
    }
    Dismiss() {
        this.Dismissed += 1
    }
}

class FakeTasks {
    Fn := ""
    Every(name, period, fn) {
        this.Fn := fn
    }
    Cancel(name) {
    }
}

class FakeReporter {
    Warns := []
    Infos := []
    Info(msg) {
        this.Infos.Push(msg)
    }
    Warn(msg, context := "") {
        this.Warns.Push(msg)
    }
    Error(msg, context := "") {
        this.Warns.Push("ERROR " . msg)
    }
}

class FakeApp {
    clipboard := ""
    translate := ""
    http := ""
    popup := ""
    tasks := ""
    reporter := ""
    __New(request) {
        this.clipboard := FakeClipboard()
        this.translate := FakeTranslate()
        this.http := FakeHttp(request)
        this.popup := FakePopup()
        this.tasks := FakeTasks()
        this.reporter := FakeReporter()
    }
    ReportFailure(failure, context) {
        this.reporter.Warn(failure.Message, context)
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    app := FakeApp(FakeRequest("done", "hello"))
    adapter := BuiltinAdapters(app)
    adapter.TranslateSelected([])
    Assert.Equal(app.popup.Busy, 1, "busy popup shown")
    Assert.True(IsObject(app.tasks.Fn), "poll timer registered")
    app.tasks.Fn.Call()
    Assert.Equal(app.popup.Shown, "translated:hello", "translated popup")
    Assert.Equal(app.reporter.Warns.Length, 0, "no warnings on success")
    Assert.Equal(app.translate.Remembered, "translated:hello", "successful result cached")

    ; A cache hit answers immediately and does not build a request.
    app := FakeApp(FakeRequest("pending"))
    app.translate.Cached := "cached translation"
    adapter := BuiltinAdapters(app)
    adapter.TranslateSelected([])
    Assert.Equal(app.popup.Shown, "cached translation", "cache hit shows without a request")
    Assert.Equal(app.popup.Busy, 0, "no busy popup on cache hit")
    Assert.Equal(app.tasks.Fn, "", "no poll timer on cache hit")

    app := FakeApp(FakeRequest("pending"))
    adapter := BuiltinAdapters(app)
    adapter.TranslateSelected([])
    adapter._translateDeadline := A_TickCount - 1
    app.tasks.Fn.Call()
    Assert.Equal(app.popup.Dismissed, 2, "busy popup dismissed on timeout")
    Assert.Equal(app.reporter.Warns.Length, 1, "timeout warned")
    Assert.Contains(app.reporter.Warns[1], "翻译超时", "timeout message")

    app := FakeApp(FakeRequest("error"))
    adapter := BuiltinAdapters(app)
    adapter.TranslateSelected([])
    app.tasks.Fn.Call()
    Assert.Equal(app.reporter.Warns.Length, 1, "network failure warned")

    ; A second request cancels the first one before starting another.
    app := FakeApp(FakeRequest("pending"))
    adapter := BuiltinAdapters(app)
    adapter.TranslateSelected([])
    first := adapter._translateRequest
    adapter.TranslateSelected([])
    Assert.Equal(first.Aborted, 1, "previous request aborted")

    ; A password field is refused with a specific message and no request.
    app := FakeApp(FakeRequest("done"))
    app.clipboard.Text := ""
    app.clipboard.BlockedByPassword := true
    adapter := BuiltinAdapters(app)
    adapter.TranslateSelected([])
    Assert.Equal(app.reporter.Infos.Length, 1, "password info shown")
    Assert.Contains(app.reporter.Infos[1], "密码框", "password message")
    Assert.Equal(app.popup.Busy, 0, "no busy popup for password")

    Assert.Done()
}
