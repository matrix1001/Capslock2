#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\text.ahk
#Include ..\..\lib\platform\system.ahk
#Include ..\..\lib\services\launcher_snippets.ahk
#Include ..\..\lib\services\launcher_actions.ahk
#Include ..\..\lib\ui\ui_theme.ahk
#Include ..\..\lib\ui\ui_placement.ahk
#Include ..\..\lib\ui\ui_text.ahk
#Include ..\..\lib\ui\ui_motion.ahk
#Include ..\..\lib\ui\result_popup.ahk
#Include ..\..\lib\ui\action_menu.ahk
#Include ..\..\lib\app\adapters.ahk
#Include ..\lib\assert.ahk

class FakeClipboard {
    Text := "hello"
    Snapshot := "clipboard text"
    BlockedByPassword := false
    TextReads := 0
    SelectionReads := 0
    GetSelectedText() {
        this.SelectionReads += 1
        return this.Text
    }
    GetText() {
        this.TextReads += 1
        return this.Snapshot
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
    FailureValue := ""
    __New(state, text := "") {
        this.State := state
        this.Text := text
    }
    Poll() {
        if (this.State = "pending")
            return {State: "pending", Text: "", Failure: ""}
        if (this.State = "error")
            return {State: "error", Text: "", Failure: IsObject(this.FailureValue)
                ? this.FailureValue : Failure("network", "fake network", "http")}
        return {State: "done", Text: this.Text, Failure: ""}
    }
    Abort() {
        this.Aborted += 1
    }
}

class FakeHttp {
    Request := ""
    PostUrl := ""
    FirstStartFailure := ""
    __New(request) {
        this.Request := request
    }
    BeginGet(url, headers := "", timeout := 0, proxy := "") {
        return Result.Success(this.Request)
    }
    BeginPost(url, body, headers := "", timeout := 0, proxy := "") {
        this.PostUrl := url
        if IsObject(this.FirstStartFailure) {
            startFailure := this.FirstStartFailure
            this.FirstStartFailure := ""
            return Result.Fail(startFailure)
        }
        return Result.Success(this.Request)
    }
}

class FakePopup {
    Busy := 0
    Shown := ""
    Title := ""
    Dismissed := 0
    Updated := 0
    Open := false
    OnDismiss := ""
    OnCancel := ""
    EscSuspended := 0
    EscResumed := 0
    LastScroll := ""
    LastScrollOffset := 0
    SetOnDismiss(fn) {
        this.OnDismiss := fn
    }
    SetOnCancel(fn) {
        this.OnCancel := fn
    }
    IsShown() => this.Open
    SuspendEsc() {
        this.EscSuspended += 1
    }
    ResumeEsc() {
        this.EscResumed += 1
    }
    ScrollToBottom() {
        this.LastScroll := "bottom"
    }
    ScrollToOffset(offset) {
        this.LastScroll := "offset"
        this.LastScrollOffset := offset
    }
    ShowBusy(text := "", title := "", caption := "") {
        this.Busy += 1
        this.Show(text, title, caption)
    }
    Show(text, title := "", caption := "") {
        ; ResultPopup.Show resets these when it recreates the window.
        this.OnCancel := ""
        this.Shown := text
        this.Title := title
        this.Open := true
    }
    Update(text, title := "", caption := "") {
        if not this.Open {
            this.OnCancel := ""
        }
        this.Shown := text
        this.Title := title
        this.Updated += 1
        this.Open := true
    }
    Dismiss() {
        this.Dismissed += 1
        this.Open := false
        this.OnCancel := ""
    }
}

class FakeTasks {
    Fn := ""
    LastTimer := ""
    AfterCalls := 0
    Canceled := []
    Every(name, period, fn) {
        this.Fn := fn
        this.LastTimer := name
    }
    After(name, delay, fn) {
        this.Fn := fn
        this.LastTimer := name
        this.AfterCalls += 1
    }
    Cancel(name) {
        this.Canceled.Push(name)
    }
}

class FakeReporter {
    Warns := []
    Infos := []
    Logs := []
    Log(level, msg, context := "") {
        this.Logs.Push(msg)
    }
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

class FakeAi {
    EnabledValue := true
    Items := []
    BuildResult := ""
    ParseResult := ""
    Cached := ""
    Remembered := ""
    RememberCalls := 0
    LookupCalls := 0
    BuildCalls := 0
    BuiltMessages := ""
    BuiltAction := ""
    __New() {
        this.Items := [Map("Id", "Translate", "Label", "翻译", "Prompt", "p")]
        this.BuildResult := Result.Success({Url: "http://fake/ai", Body: "{}", Headers: Map(), Proxy: "", PlainHttpWarning: false})
        this.ParseResult := Result.Success({Text: "答案", Truncated: false})
    }
    Enabled() => this.EnabledValue
    Actions() => this.Items
    NewMessages(action, sourceText) {
        return [
            Map("role", "system", "content", action["Prompt"]),
            Map("role", "user", "content", Trim(sourceText))
        ]
    }
    FindAction(id) {
        for action in this.Items {
            if (StrLower(action["Id"]) = StrLower(id))
                return action
        }
        return ""
    }
    Lookup(action, text) {
        this.LookupCalls += 1
        return this.Cached
    }
    Remember(action, text, answer) {
        this.Remembered := answer
        this.RememberCalls += 1
    }
    Build(messages, action := "") {
        this.BuiltMessages := messages
        this.BuiltAction := action
        this.BuildCalls += 1
        return this.BuildResult
    }
    Parse(body) => this.ParseResult
}

class FakeConfig {
    Values := Map("AI.Timeout", 60, "AI.MaxTurns", 5)
    Get(section, key) => this.Values.Has(section . "." . key) ? this.Values[section . "." . key] : 0
}

class FakePrompt {
    Callback := ""
    Options := ""
    Shows := 0
    Show(onSubmit, options := "") {
        this.Callback := onSubmit
        this.Options := options
        this.Shows += 1
    }
}

class FakeInput {
    Released := 0
    ReleaseForInput() {
        this.Released += 1
    }
}

class FakeWindow {
    Hwnd := 4242
    ExeName := "code.exe"
    WindowTitle := "Script.ahk - Visual Studio Code"
    ExeCalls := 0
    TitleCalls := 0
    ActiveHwnd() => this.Hwnd
    ExeOf(hwnd) {
        this.ExeCalls += 1
        return this.ExeName
    }
    TitleOf(hwnd) {
        this.TitleCalls += 1
        return this.WindowTitle
    }
}

class FakeAiPopup {
    View := ""
    Shows := 0
    Dismissed := 0
    Open := false
    RestoreHwnd := 0
    Prefilled := ""
    PrefillCalls := 0
    OnDismiss := ""
    OnFollowUp := ""
    OnRegenerate := ""
    OnCancel := ""
    OnInputRequest := ""
    Focused := 0
    SetOnDismiss(fn) {
        this.OnDismiss := fn
    }
    SetOnFollowUp(fn) {
        this.OnFollowUp := fn
    }
    SetOnRegenerate(fn) {
        this.OnRegenerate := fn
    }
    SetOnCancel(fn) {
        this.OnCancel := fn
    }
    SetRestoreHwnd(hwnd) {
        this.RestoreHwnd := hwnd
    }
    SetOnInputRequest(fn) {
        this.OnInputRequest := fn
    }
    Show(view) {
        this.View := view
        this.Shows += 1
        this.Open := true
    }
    Dismiss() {
        this.Dismissed += 1
        this.Open := false
    }
    IsShown() => this.Open
    FocusComposer() {
        this.Focused += 1
    }
    PrefillComposer(text) {
        this.Prefilled := text
        this.PrefillCalls += 1
    }
}

class FakeApp {
    clipboard := ""
    translate := ""
    ai := ""
    http := ""
    popup := ""
    aiPopup := ""
    tasks := ""
    reporter := ""
    config := ""
    promptDialog := ""
    input := ""
    window := ""
    MenuHandler := ""
    ConfirmCalls := 0
    ConfirmResult := true
    ConfirmMessages := []
    ConfirmTitles := []
    ConfirmOwners := []
    __New(request) {
        this.clipboard := FakeClipboard()
        this.translate := FakeTranslate()
        this.ai := FakeAi()
        this.http := FakeHttp(request)
        this.popup := FakePopup()
        this.aiPopup := FakeAiPopup()
        this.tasks := FakeTasks()
        this.reporter := FakeReporter()
        this.config := FakeConfig()
        this.promptDialog := FakePrompt()
        this.input := FakeInput()
        this.window := FakeWindow()
    }
    ShowAiMenu(onChoose) {
        this.MenuHandler := onChoose
    }
    ConfirmAiContext(message, title, ownerHwnd := 0) {
        this.ConfirmCalls += 1
        this.ConfirmMessages.Push(message)
        this.ConfirmTitles.Push(title)
        this.ConfirmOwners.Push(ownerHwnd)
        return this.ConfirmResult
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

    ; Closing the translation popup cancels its request; a late poll must not
    ; reopen the window and a cached answer must close normally.
    app := FakeApp(FakeRequest("pending"))
    adapter := BuiltinAdapters(app)
    adapter.TranslateSelected([])
    Assert.True(IsObject(app.popup.OnCancel), "translation installs an Esc/cancel callback")
    Assert.True(IsObject(app.popup.OnDismiss), "translation installs a close callback")
    request := adapter._translateRequest
    app.popup.OnCancel.Call()
    Assert.Equal(request.Aborted, 1, "Esc cancels the in-flight translation")
    Assert.False(app.popup.Open, "Esc closes the translation popup")
    Assert.False(IsObject(adapter._translateRequest), "cancelled translation request is cleared")
    app.tasks.Fn.Call()
    Assert.False(app.popup.Open, "late translation poll does not reopen the popup")
    Assert.Equal(app.popup.Updated, 0, "late translation result is discarded")

    app := FakeApp(FakeRequest("pending"))
    adapter := BuiltinAdapters(app)
    adapter.TranslateSelected([])
    request := adapter._translateRequest
    app.popup.OnDismiss.Call()
    Assert.Equal(request.Aborted, 1, "close callback cancels the in-flight translation")
    Assert.False(IsObject(adapter._translateRequest), "closed translation request is cleared")

    app := FakeApp(FakeRequest("pending"))
    app.translate.Cached := "cached translation"
    adapter := BuiltinAdapters(app)
    adapter.TranslateSelected([])
    Assert.True(IsObject(app.popup.OnCancel), "cached translation installs an Esc handler")
    app.popup.OnCancel.Call()
    Assert.False(app.popup.Open, "Esc closes the cached translation popup")
    Assert.Equal(app.tasks.Fn, "", "cached translation has no poll timer")

    ; === AI adapters ===
    ; The menu does not take focus, so the selection is read after the user has
    ; picked an action. The adapter owns the conversation and hands the popup a
    ; structured view.
    app := FakeApp(FakeRequest("done", "ignored"))
    adapter := BuiltinAdapters(app)
    adapter.AiMenu([])
    Assert.True(IsObject(app.MenuHandler), "AI menu opens")
    app.clipboard.Text := "选中的文字"
    app.MenuHandler.Call("Translate")
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "busy", "AI busy view")
    Assert.Equal(view["Round"], 1, "first round")
    Assert.Equal(view["MaxTurns"], 5, "configured turn cap")
    Assert.Equal(view["Blocks"].Length, 2, "busy view has source and pending AI")
    Assert.Equal(view["Blocks"][1]["Kind"], "source", "source block first")
    Assert.Equal(view["Blocks"][1]["Text"], "选中的文字", "source text is in the view")
    Assert.True(view["Blocks"][2]["Pending"], "last block is the pending AI")
    Assert.True(IsObject(app.tasks.Fn), "AI poll timer registered")
    Assert.True(IsObject(app.aiPopup.OnFollowUp), "follow-up handler installed")
    Assert.True(IsObject(app.aiPopup.OnRegenerate), "regenerate handler installed")
    Assert.True(IsObject(app.aiPopup.OnDismiss), "dismiss handler installed")
    Assert.True(IsObject(app.aiPopup.OnCancel), "cancel handler installed")
    Assert.Equal(app.aiPopup.RestoreHwnd, 4242, "focus returns to the source window")
    Assert.True(IsObject(app.aiPopup.OnInputRequest), "focusing the inline input releases the Caps layer")
    app.aiPopup.OnInputRequest.Call()
    Assert.Equal(app.input.Released, 1, "input focus releases the layer hook")
    app.input.Released := 0
    Assert.Equal(app.ai.BuiltMessages.Length, 2, "first request contains system and user")
    Assert.Equal(app.ai.BuiltMessages[1]["role"], "system", "action prompt is the system message")
    Assert.Equal(app.ai.BuiltMessages[1]["content"], "p", "action prompt content")
    Assert.Equal(app.ai.BuiltMessages[2]["role"], "user", "selection is the user message")
    Assert.Equal(app.ai.BuiltMessages[2]["content"], "选中的文字", "selected text is sent")
    app.tasks.Fn.Call()
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "ready", "AI answer view")
    Assert.Equal(view["Blocks"].Length, 2, "ready view keeps source and answer")
    Assert.Equal(view["Blocks"][2]["Kind"], "ai", "second block is the answer")
    Assert.Equal(view["Blocks"][2]["Text"], "答案", "answer text is in the view")
    Assert.True(view["CanFollowUp"], "follow-up offered after the first answer")
    Assert.Equal(app.ai.Remembered, "答案", "AI answer cached")
    Assert.Equal(app.ai.RememberCalls, 1, "initial answer cached once")
    Assert.Equal(app.http.PostUrl, "http://fake/ai", "AI endpoint used")

    ; Regenerate replays the current round without the old answer and never
    ; reads or writes the cache.
    buildCalls := app.ai.BuildCalls
    lookups := app.ai.LookupCalls
    app.aiPopup.OnRegenerate.Call()
    view := app.aiPopup.View
    Assert.Equal(app.ai.BuildCalls, buildCalls + 1, "regeneration builds a new request")
    Assert.Equal(app.ai.LookupCalls, lookups, "regeneration bypasses the cache")
    Assert.Equal(app.ai.BuiltMessages.Length, 2, "regeneration excludes the old answer")
    Assert.Equal(view["Status"], "busy", "regeneration shows the busy view")
    Assert.Equal(view["Blocks"].Length, 2, "regenerating round one has source and pending AI")
    Assert.True(view["Blocks"][2]["Pending"], "regenerating uses a pending AI block")
    app.tasks.Fn.Call()
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "ready", "regenerated answer view")
    Assert.Equal(view["Blocks"][2]["Text"], "答案", "regenerated answer shown")
    Assert.Equal(app.ai.RememberCalls, 1, "regeneration does not write the cache")
    Assert.True(view["CanFollowUp"], "regeneration keeps the conversation open")

    ; A follow-up is submitted from the inline composer. It does not open the
    ; separate prompt dialog and is not written to prompt history.
    submit := app.aiPopup.OnFollowUp
    Assert.True(IsObject(submit), "follow-up handler exists")
    followUpBuilds := app.ai.BuildCalls
    promptShows := app.promptDialog.Shows
    promptCallback := app.promptDialog.Callback
    releasedCount := app.input.Released
    submit.Call("再短一点")
    Assert.Equal(app.promptDialog.Shows, promptShows, "follow-up does not open the prompt dialog")
    Assert.Equal(app.promptDialog.Callback, promptCallback, "follow-up leaves the prompt dialog untouched")
    Assert.Equal(app.input.Released, releasedCount, "follow-up does not release the layer for a dialog")
    Assert.Equal(app.ai.BuildCalls, followUpBuilds + 1, "submitting a follow-up starts a request")
    view := app.aiPopup.View
    Assert.Equal(app.ai.LookupCalls, lookups, "follow-up bypasses the cache")
    Assert.Equal(app.ai.BuiltMessages.Length, 4, "follow-up sends the full history")
    Assert.Equal(app.ai.BuiltMessages[3]["content"], "答案", "the previous answer is in the history")
    Assert.Equal(app.ai.BuiltMessages[4]["content"], "再短一点", "the new instruction is in the history")
    Assert.Equal(view["Status"], "busy", "follow-up shows the busy view")
    Assert.Equal(view["Round"], 2, "follow-up advances the round")
    Assert.Equal(view["Blocks"].Length, 4, "busy follow-up view keeps the history")
    Assert.True(view["Blocks"][4]["Pending"], "busy follow-up ends with a pending AI block")
    app.tasks.Fn.Call()
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "ready", "follow-up answer view")
    Assert.Equal(view["Blocks"].Length, 4, "ready view keeps the whole conversation")
    Assert.Equal(view["Blocks"][3]["Kind"], "followup", "follow-up block is a follow-up")
    Assert.Equal(view["Blocks"][4]["Text"], "答案", "follow-up answer shown")
    Assert.Equal(app.ai.RememberCalls, 1, "follow-up does not write the cache")
    Assert.True(view["CanFollowUp"], "another follow-up is offered below the cap")

    ; Regeneration after a follow-up drops only the current answer and keeps the
    ; earlier rounds and the follow-up instruction.
    app.aiPopup.OnRegenerate.Call()
    Assert.Equal(app.ai.BuiltMessages.Length, 4, "regenerating a follow-up keeps the earlier context")
    Assert.Equal(app.ai.BuiltMessages[4]["role"], "user", "regeneration drops only the current answer")
    Assert.Equal(app.ai.BuiltMessages[4]["content"], "再短一点", "regeneration resends the same follow-up")
    app.tasks.Fn.Call()
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "ready", "regenerated follow-up view")
    Assert.Equal(view["Blocks"].Length, 4, "regenerated follow-up keeps the transcript")
    Assert.Equal(view["Blocks"][3]["Text"], "再短一点", "regenerated follow-up still shows the instruction")
    Assert.Equal(app.ai.RememberCalls, 1, "regenerating a follow-up does not write the cache")

    ; Canceling an in-flight follow-up keeps the earlier conversation.
    app.aiPopup.OnFollowUp.Call("这一段太长")
    pendingRequest := adapter._aiRequest
    Assert.True(IsObject(pendingRequest), "follow-up request is pending")
    app.aiPopup.OnCancel.Call()
    view := app.aiPopup.View
    Assert.Equal(pendingRequest.Aborted, 1, "Esc cancels only the follow-up request")
    Assert.Equal(view["Status"], "ready", "cancel restores the ready view")
    Assert.Equal(view["Blocks"].Length, 4, "the pending follow-up is removed after cancel")
    Assert.Equal(view["Blocks"][4]["Text"], "答案", "the earlier answer is restored")
    Assert.True(view["CanFollowUp"], "the conversation can continue after cancel")

    ; A failed follow-up can be dropped by sending new content.
    app := FakeApp(FakeRequest("done"))
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    app.tasks.Fn.Call()
    app.http.Request.State := "error"
    app.aiPopup.OnFollowUp.Call("失败的一轮")
    app.tasks.Fn.Call()
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "error", "failed follow-up shows the error view")
    Assert.True(view["CanFollowUp"], "failed follow-up can be replaced by new input")
    app.http.Request.State := "done"
    app.aiPopup.OnFollowUp.Call("新的追问")
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "busy", "new input after a failed follow-up starts a request")
    Assert.Equal(app.ai.BuiltMessages.Length, 4, "failed follow-up is dropped from the new request")
    Assert.Equal(app.ai.BuiltMessages[3]["content"], "答案", "confirmed answer stays in the history")
    Assert.Equal(app.ai.BuiltMessages[4]["content"], "新的追问", "new follow-up is in the history")
    Assert.Equal(view["Blocks"].Length, 4, "new request view drops the failed user block")
    Assert.Equal(view["Blocks"][3]["Text"], "新的追问", "new follow-up replaces the failed one")
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "ready", "follow-up after recovery can succeed")

    ; The configured limit caps the whole conversation, not just follow-ups.
    app := FakeApp(FakeRequest("done"))
    app.config.Values["AI.MaxTurns"] := 2
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    app.tasks.Fn.Call()
    Assert.True(app.aiPopup.View["CanFollowUp"], "follow-up offered at round one of two")
    app.aiPopup.OnFollowUp.Call("第二轮")
    app.tasks.Fn.Call()
    view := app.aiPopup.View
    Assert.False(view["CanFollowUp"], "no follow-up after reaching the turn limit")
    Assert.Equal(view["Round"], 2, "round tracks the final round")
    Assert.Equal(view["MaxTurns"], 2, "max turns is exposed to the popup")

    ; A failed request keeps the transcript and can be retried unchanged.
    app := FakeApp(FakeRequest("error"))
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    app.tasks.Fn.Call()
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "error", "request failure shows the error view")
    Assert.Equal(view["Blocks"].Length, 2, "error view keeps source and error")
    Assert.Equal(view["Blocks"][2]["Kind"], "error", "error block is last")
    Assert.Contains(view["Blocks"][2]["Text"], "fake network", "error text is preserved")
    Assert.Contains(view["Blocks"][1]["Text"], "hello", "error view keeps the source")
    failedBuilds := app.ai.BuildCalls
    app.http.Request.State := "done"
    app.aiPopup.OnRegenerate.Call()
    Assert.Equal(app.ai.BuildCalls, failedBuilds + 1, "retry rebuilds the same request")
    Assert.Equal(app.ai.BuiltMessages.Length, 2, "retry keeps the failed request messages")
    Assert.Equal(app.aiPopup.View["Status"], "busy", "retry shows the busy view")
    app.tasks.Fn.Call()
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "ready", "successful retry shows the answer")
    Assert.Equal(view["Blocks"].Length, 2, "retry keeps the source and answer")
    Assert.Equal(app.ai.RememberCalls, 1, "a retried first round is cached once")
    Assert.True(view["CanFollowUp"], "the conversation continues after a retry")

    ; New content after a failed first request replaces that request as the
    ; first user message, without keeping the failed source.
    app := FakeApp(FakeRequest("error"))
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    app.tasks.Fn.Call()
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "error", "failed first request shows the error view")
    Assert.True(view["CanFollowUp"], "failed first request can be replaced by new input")
    app.http.Request.State := "done"
    app.aiPopup.OnFollowUp.Call("替代的原文")
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "busy", "replacement starts a fresh request")
    Assert.Equal(app.ai.BuiltMessages.Length, 2, "replacement sends system and one user message")
    Assert.Equal(app.ai.BuiltMessages[2]["content"], "替代的原文", "new input becomes the first user message")
    Assert.Equal(view["Blocks"][1]["Text"], "替代的原文", "source block uses the replacement input")
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "ready", "replacement request can succeed")

    ; The menu's prompt row captures the selection before opening the focused
    ; input dialog, then starts the request with the typed prompt.
    app := FakeApp(FakeRequest("done", "ignored"))
    adapter := BuiltinAdapters(app)
    adapter.AiMenu([])
    app.clipboard.Text := "选中的文字"
    app.MenuHandler.Call(ActionMenu.PromptId)
    Assert.True(IsObject(app.promptDialog.Callback), "custom prompt asks for input")
    Assert.Equal(app.promptDialog.Options, "", "custom prompt uses the default dialog options")
    Assert.Equal(app.input.Released, 1, "Caps layer is released before the prompt dialog")
    Assert.Equal(app.aiPopup.View, "", "custom prompt does not show the chat before submit")
    Assert.Equal(app.reporter.Infos.Length, 0, "selection was found before the prompt opened")
    app.window.Hwnd := 4243
    app.promptDialog.Callback.Call("翻译成英文")
    Assert.Equal(app.aiPopup.View["Status"], "busy", "custom prompt starts the AI request")
    Assert.Equal(app.aiPopup.RestoreHwnd, 4242, "custom prompt keeps the pre-dialog source window")
    Assert.Equal(app.ai.BuiltMessages.Length, 2, "custom prompt sends system and user")
    Assert.Equal(app.ai.BuiltMessages[1]["content"], "翻译成英文", "typed text becomes the action prompt")
    Assert.Equal(app.ai.BuiltMessages[2]["content"], "选中的文字", "custom prompt uses the captured selection")
    Assert.Equal(app.aiPopup.View["Label"], Strings.T("自定义"), "custom prompt has its own label")
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "ready", "custom prompt answer view")

    ; Disabled AI warns once and never opens the menu.
    app := FakeApp(FakeRequest("pending"))
    app.ai.EnabledValue := false
    adapter := BuiltinAdapters(app)
    adapter.AiMenu([])
    adapter.AiMenu([])
    Assert.Equal(app.reporter.Warns.Length, 1, "disabled AI warns once")
    Assert.Equal(app.MenuHandler, "", "no menu when AI is disabled")

    ; Unknown ids warn and never start a request.
    app := FakeApp(FakeRequest("pending"))
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["nope"])
    Assert.Equal(app.aiPopup.View, "", "unknown AI action does not open the chat")
    Assert.Contains(app.reporter.Warns[1], "nope", "unknown AI action warns")
    Assert.Equal(app.ai.BuildCalls, 0, "unknown AI action starts nothing")

    app := FakeApp(FakeRequest("pending"))
    app.ai.Cached := "缓存答案"
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "ready", "AI cache hit shows the ready view")
    Assert.Equal(view["Blocks"][2]["Text"], "缓存答案", "AI cache hit answer")
    Assert.Equal(app.ai.BuildCalls, 0, "cache hit does not build a request")
    Assert.True(view["CanFollowUp"], "cache hit can be followed up")
    app.aiPopup.OnFollowUp.Call("继续")
    Assert.Equal(app.ai.BuiltMessages.Length, 4, "a cached answer seeds the follow-up history")
    Assert.Equal(app.ai.BuiltMessages[3]["content"], "缓存答案", "cached answer is reused as context")
    app.aiPopup.OnDismiss.Call()

    ; Context placeholders are explicit: only requested values are read.
    app := FakeApp(FakeRequest("pending"))
    app.ai.Items[1]["Prompt"] := "APP={{app}} WIN={{window}} CLIP={{clipboard}}"
    app.ai.Items[1]["Model"] := "deepseek-reasoner"
    app.ai.Items[1]["MaxTokens"] := "512"
    app.ai.Items[1]["Temperature"] := "0.3"
    app.window.ExeName := "code.exe"
    app.window.WindowTitle := "demo.ahk - VS Code"
    app.clipboard.Snapshot := "clip body"
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    Assert.Equal(app.ai.BuiltMessages[1]["content"], "APP=code.exe WIN=demo.ahk - VS Code CLIP=clip body", "context placeholders expand")
    Assert.Equal(app.ai.BuiltAction["Model"], "deepseek-reasoner", "action model reaches Build")
    Assert.Equal(app.ai.BuiltAction["MaxTokens"], "512", "action max tokens reach Build")
    Assert.Equal(app.ai.BuiltAction["Temperature"], "0.3", "action temperature reaches Build")
    Assert.Equal(app.window.ExeCalls, 1, "requested app is read once")
    Assert.Equal(app.window.TitleCalls, 1, "requested window title is read once")
    Assert.Equal(app.clipboard.TextReads, 1, "requested clipboard is read once")
    Assert.Equal(app.ConfirmCalls, 1, "clipboard context asks before sending")
    Assert.Contains(app.ConfirmMessages[1], "clip body", "confirmation previews the clipboard context")
    Assert.Equal(app.ConfirmOwners[1], 4242, "confirmation is owned by the source window")
    Assert.Equal(app.aiPopup.View["Blocks"].Length, 3, "source, context summary and pending answer")
    Assert.Equal(app.aiPopup.View["Blocks"][2]["Kind"], "context", "context summary block")
    Assert.Contains(app.aiPopup.View["Blocks"][2]["Text"], "code.exe", "summary names the app")
    Assert.Contains(app.aiPopup.View["Blocks"][2]["Text"], "clip body", "summary previews the clipboard")

    ; Unrequested context is not read.
    app := FakeApp(FakeRequest("pending"))
    app.ai.Items[1]["Prompt"] := "WIN={{window}}"
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    Assert.Equal(app.window.ExeCalls, 0, "app is not read unless requested")
    Assert.Equal(app.window.TitleCalls, 1, "requested window title is read")
    Assert.Equal(app.clipboard.TextReads, 0, "clipboard is not read unless requested")
    Assert.Equal(app.ConfirmCalls, 0, "non-clipboard context does not ask for confirmation")
    Assert.Equal(app.ai.BuiltMessages[1]["content"], "WIN=Script.ahk - Visual Studio Code", "window title expands")

    ; Context values are clipped by MaxInputChars.
    app := FakeApp(FakeRequest("pending"))
    app.ai.Items[1]["Prompt"] := "{{clipboard}}|{{window}}"
    app.config.Values["AI.MaxInputChars"] := 10
    app.clipboard.Snapshot := "0123456789ABCDEF"
    app.window.WindowTitle := "long title that gets clipped"
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    Assert.Equal(app.ai.BuiltMessages[1]["content"], "0123456...|long ti...", "context is clipped")

    ; Inserted context values are not expanded again.
    app := FakeApp(FakeRequest("pending"))
    app.ai.Items[1]["Prompt"] := "{{window}} {{clipboard}}"
    app.window.WindowTitle := "TITLE {{clipboard}}"
    app.clipboard.Snapshot := "CLIP"
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    Assert.Equal(app.ai.BuiltMessages[1]["content"], "TITLE {{clipboard}} CLIP", "context is single-pass")

    ; A follow-up callback bound to an old conversation cannot revive a
    ; finished session.
    app := FakeApp(FakeRequest("done"))
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    app.tasks.Fn.Call()
    staleFollowUp := app.aiPopup.OnFollowUp
    app.aiPopup.OnDismiss.Call()
    staleBuilds := app.ai.BuildCalls
    staleFollowUp.Call("迟到的追问")
    Assert.Equal(app.ai.BuildCalls, staleBuilds, "a stale follow-up callback starts nothing")
    adapter.AiAction(["Translate"])
    Assert.Equal(app.ai.BuiltMessages.Length, 2, "a new action starts a fresh conversation")

    ; Closing the popup while a request is pending aborts it.
    app := FakeApp(FakeRequest("pending"))
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    request := adapter._aiRequest
    Assert.True(IsObject(app.aiPopup.OnDismiss), "AI dismiss handler registered")
    app.aiPopup.OnDismiss.Call()
    Assert.Equal(request.Aborted, 1, "dismiss aborts the AI request")

    ; A cancelled clipboard confirmation sends nothing and opens no popup.
    app := FakeApp(FakeRequest("pending"))
    app.ai.Items[1]["Prompt"] := "CLIP={{clipboard}}"
    app.clipboard.Snapshot := "secret clip"
    app.ConfirmResult := false
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    Assert.Equal(app.ConfirmCalls, 1, "clipboard context asks exactly once")
    Assert.Contains(app.ConfirmMessages[1], "secret clip", "confirmation shows the clipboard text")
    Assert.Equal(app.ConfirmTitles[1], Strings.T("确认发送上下文"), "confirmation title")
    Assert.Equal(app.ai.BuildCalls, 0, "cancelled confirmation does not send")
    Assert.Equal(app.aiPopup.View, "", "cancelled confirmation opens no chat")
    Assert.Equal(app.input.Released, 1, "confirmation releases the Caps layer")

    ; A cache hit sends nothing, so it does not ask about clipboard context.
    app := FakeApp(FakeRequest("pending"))
    app.ai.Items[1]["Prompt"] := "CLIP={{clipboard}}"
    app.clipboard.Snapshot := "cached clip"
    app.ai.Cached := "缓存答案"
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    Assert.Equal(app.ConfirmCalls, 0, "cache hit does not ask to send clipboard")
    Assert.Equal(app.ai.BuildCalls, 0, "cache hit skips the request")
    Assert.Equal(app.aiPopup.View["Blocks"][2]["Kind"], "context", "cache hit keeps the context summary")
    Assert.Equal(app.aiPopup.View["Blocks"][3]["Text"], "缓存答案", "cache hit answer follows the summary")
    app.aiPopup.OnDismiss.Call()

    ; The dedicated assistant opens an empty chat, focuses its composer and
    ; sends the first message without reading a selection or using the cache.
    app := FakeApp(FakeRequest("done"))
    adapter := BuiltinAdapters(app)
    adapter.AiAssistant([])
    view := app.aiPopup.View
    Assert.Equal(app.aiPopup.Focused, 1, "assistant focuses the composer")
    Assert.Equal(app.input.Released, 1, "assistant releases the Caps layer")
    Assert.Equal(app.clipboard.SelectionReads, 0, "assistant does not read the selection")
    Assert.Equal(app.ai.BuildCalls, 0, "assistant opens without a request")
    Assert.Equal(app.ai.LookupCalls, 0, "assistant does not use the cache")
    Assert.Equal(view["Label"], Strings.T("小助手"), "assistant title")
    Assert.True(view["Assistant"], "assistant mode in the view")
    Assert.Equal(view["Status"], "ready", "assistant starts ready")
    Assert.Equal(view["Round"], 0, "assistant starts before the first round")
    Assert.Equal(view["Blocks"].Length, 0, "assistant starts empty")
    Assert.True(view["CanFollowUp"], "assistant composer is enabled")
    app.aiPopup.OnFollowUp.Call("你好")
    view := app.aiPopup.View
    Assert.Equal(app.ai.BuildCalls, 1, "first assistant message starts a request")
    Assert.Equal(app.ai.BuiltMessages.Length, 2, "first assistant request has system and user")
    Assert.Equal(app.ai.BuiltMessages[1]["content"], Strings.T("你是一个通用 AI 助手。请直接、准确、简洁地回答用户的问题，使用用户使用的语言；如果不确定，请说明。"), "assistant prompt")
    Assert.Equal(app.ai.BuiltMessages[2]["content"], "你好", "first assistant user message")
    Assert.Equal(view["Status"], "busy", "first assistant message is busy")
    Assert.Equal(view["Round"], 1, "first assistant round")
    Assert.Equal(view["Blocks"].Length, 2, "assistant user and pending blocks")
    Assert.Equal(view["Blocks"][1]["Kind"], "ask", "assistant user block kind")
    Assert.True(view["Blocks"][2]["Pending"], "assistant pending block")
    app.tasks.Fn.Call()
    view := app.aiPopup.View
    Assert.Equal(view["Status"], "ready", "assistant answer arrives")
    Assert.Equal(view["Blocks"].Length, 2, "assistant question and answer blocks")
    Assert.Equal(view["Blocks"][2]["Kind"], "ai", "assistant answer block")
    Assert.Equal(app.ai.RememberCalls, 0, "assistant answers are not cached")
    app.aiPopup.OnFollowUp.Call("继续")
    Assert.Equal(app.ai.BuiltMessages.Length, 4, "assistant follow-up resends the history")
    Assert.Equal(app.ai.BuiltMessages[4]["content"], "继续", "assistant follow-up message")
    Assert.Equal(app.aiPopup.View["Status"], "busy", "assistant follow-up busy")
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "ready", "assistant follow-up finishes")

    ; Launcher handoff can pass a first prompt: one arg prefills the composer
    ; without sending, while the second "send" arg begins the first round.
    app := FakeApp(FakeRequest("done"))
    adapter := BuiltinAdapters(app)
    adapter.AiAssistant(["帮我写一封请假邮件"])
    view := app.aiPopup.View
    Assert.Equal(app.aiPopup.Prefilled, "帮我写一封请假邮件",
        "assistant prefill carries the launcher query")
    Assert.Equal(app.aiPopup.PrefillCalls, 1, "assistant prefill called once")
    Assert.Equal(app.ai.BuildCalls, 0, "prefill opens the assistant without sending")
    Assert.Equal(view["Status"], "ready", "prefilled assistant starts ready")
    Assert.Equal(view["Round"], 0, "prefilled assistant has no round yet")
    Assert.Equal(view["Blocks"].Length, 0, "prefilled text is not a transcript block yet")
    Assert.Equal(app.aiPopup.Focused, 1, "prefilled assistant still focuses the composer")
    Assert.Equal(app.clipboard.SelectionReads, 0, "prefill does not read a selection")
    app.aiPopup.OnFollowUp.Call("帮我写一封请假邮件")
    Assert.Equal(app.ai.BuildCalls, 1, "sending prefilled text starts the request")
    Assert.Equal(app.ai.BuiltMessages[2]["content"], "帮我写一封请假邮件",
        "prefilled text becomes the first user message")
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "ready", "prefilled assistant answer arrives")

    app := FakeApp(FakeRequest("done"))
    adapter := BuiltinAdapters(app)
    adapter.AiAssistant(["今天天气怎么样", "send"])
    view := app.aiPopup.View
    Assert.Equal(app.aiPopup.PrefillCalls, 0, "direct-send handoff does not prefill")
    Assert.Equal(app.ai.BuildCalls, 1, "direct-send handoff starts a request")
    Assert.Equal(view["Status"], "busy", "direct-send handoff shows busy immediately")
    Assert.Equal(view["Round"], 1, "direct-send handoff starts at round one")
    Assert.Equal(view["Blocks"].Length, 2, "busy view has question and pending AI")
    Assert.Equal(view["Blocks"][1]["Kind"], "ask", "launcher question is an assistant ask block")
    Assert.Equal(view["Blocks"][1]["Text"], "今天天气怎么样", "launcher question is in the view")
    Assert.Equal(app.ai.BuiltMessages[2]["content"], "今天天气怎么样",
        "launcher question is the first user message")
    Assert.Equal(app.aiPopup.Focused, 1, "direct-send handoff keeps composer focus")
    Assert.Equal(app.clipboard.SelectionReads, 0, "direct-send handoff does not read a selection")
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "ready", "direct-send assistant answer arrives")

    ; Disabled AI warns once and never opens the assistant.
    app := FakeApp(FakeRequest("pending"))
    app.ai.EnabledValue := false
    adapter := BuiltinAdapters(app)
    adapter.AiAssistant([])
    adapter.AiAssistant([])
    Assert.Equal(app.reporter.Warns.Length, 1, "disabled assistant warns once")
    Assert.Equal(app.aiPopup.Shows, 0, "disabled assistant opens no popup")

    ; A transient failure retries once after a short delay, stays in the busy
    ; view, and keeps the resolved prompt/context instead of asking again.
    app := FakeApp(FakeRequest("error"))
    app.http.Request.FailureValue := Failure("network", "fake network", "http", true)
    app.ai.Items[1]["Prompt"] := "CLIP={{clipboard}}"
    app.clipboard.Snapshot := "clip body"
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    Assert.Equal(app.aiPopup.View["Status"], "busy", "transient AI failure starts busy")
    Assert.Equal(app.ConfirmCalls, 1, "initial clipboard context asks once")
    app.tasks.Fn.Call()
    Assert.Equal(app.tasks.LastTimer, "ai.retry", "transient AI failure schedules an automatic retry")
    Assert.Equal(app.tasks.AfterCalls, 1, "only one retry timer is scheduled")
    Assert.Equal(app.aiPopup.View["Status"], "busy", "automatic retry keeps the busy view")
    Assert.Equal(app.reporter.Warns.Length, 0, "automatic retry does not show the transient error")
    app.http.Request.State := "done"
    app.tasks.Fn.Call()
    Assert.Equal(app.tasks.LastTimer, "ai.poll", "automatic retry starts another poll")
    Assert.Equal(app.ai.BuildCalls, 2, "automatic retry rebuilds the request once")
    Assert.Equal(app.ConfirmCalls, 1, "automatic retry does not ask for clipboard context again")
    Assert.Equal(app.clipboard.TextReads, 1, "automatic retry does not re-read the clipboard")
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "ready", "automatic retry can succeed")
    Assert.Equal(app.ai.RememberCalls, 1, "a retried first round is cached once")

    ; Only one automatic retry is made. The manual Retry action then starts a
    ; fresh request with its own retry allowance.
    app := FakeApp(FakeRequest("error"))
    app.http.Request.FailureValue := Failure("network", "fake network", "http", true)
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    app.tasks.Fn.Call()
    app.tasks.Fn.Call()
    Assert.Equal(app.ai.BuildCalls, 2, "one automatic retry starts a second attempt")
    Assert.Equal(app.tasks.LastTimer, "ai.poll", "the second attempt is polled")
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "error", "a second transient failure shows the error view")
    Assert.Equal(app.ai.BuildCalls, 2, "automatic retry is limited to one attempt")
    Assert.Equal(app.aiPopup.View["Blocks"][2]["Kind"], "error", "the error block is shown after retry exhaustion")
    app.http.Request.State := "done"
    app.aiPopup.OnRegenerate.Call()
    Assert.Equal(app.aiPopup.View["Status"], "busy", "manual retry after automatic retry starts busy")
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "ready", "manual retry after automatic retry succeeds")

    ; The adapter's own deadline timeout is also retryable once.
    app := FakeApp(FakeRequest("pending"))
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    adapter._aiDeadline := A_TickCount - 1
    app.tasks.Fn.Call()
    Assert.Equal(app.tasks.LastTimer, "ai.retry", "timeout schedules an automatic retry")
    Assert.Equal(app.aiPopup.View["Status"], "busy", "timeout retry keeps the busy view")
    app.http.Request.State := "done"
    app.tasks.Fn.Call()
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "ready", "retry after timeout can succeed")

    ; A failure that prevents the request from starting can be retried too.
    app := FakeApp(FakeRequest("done"))
    app.http.FirstStartFailure := Failure("network", "start failed", "http", true)
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    Assert.Equal(app.tasks.LastTimer, "ai.retry", "transient start failure schedules an automatic retry")
    Assert.Equal(app.aiPopup.View["Status"], "busy", "start failure retry shows the busy view")
    app.tasks.Fn.Call()
    Assert.Equal(app.ai.BuildCalls, 2, "start retry rebuilds the request")
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "ready", "start retry can succeed")

    ; Non-retryable failures keep the immediate error behaviour.
    app := FakeApp(FakeRequest("error"))
    app.http.Request.FailureValue := Failure("auth", "fake auth", "http")
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    app.tasks.Fn.Call()
    Assert.Equal(app.aiPopup.View["Status"], "error", "non-retryable failure shows the error immediately")
    Assert.Equal(app.tasks.AfterCalls, 0, "non-retryable failure schedules no retry")

    ; Cancelling during the retry delay drops the pending attempt.
    app := FakeApp(FakeRequest("error"))
    app.http.Request.FailureValue := Failure("network", "fake network", "http", true)
    adapter := BuiltinAdapters(app)
    adapter.AiAction(["Translate"])
    app.tasks.Fn.Call()
    Assert.Equal(app.tasks.LastTimer, "ai.retry", "retry is pending before cancel")
    buildsBeforeCancel := app.ai.BuildCalls
    app.aiPopup.OnCancel.Call()
    Assert.False(app.aiPopup.Open, "cancelling the first round closes the popup")
    app.tasks.Fn.Call()
    Assert.Equal(app.ai.BuildCalls, buildsBeforeCancel, "a stale retry callback starts nothing")

    Assert.Done()
}
