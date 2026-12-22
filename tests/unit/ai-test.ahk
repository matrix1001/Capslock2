#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\version.ahk
#Include ..\..\lib\core\text.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\vendor\json.ahk
#Include ..\..\lib\core\json.ahk
#Include ..\..\lib\services\config_store.ahk
#Include ..\..\lib\services\ai.ahk
#Include ..\lib\assert.ahk

class FakeAiConfig {
    Values := Map()
    Actions := []
    Get(section, key) => this.Values.Has(section . "." . key) ? this.Values[section . "." . key] : ""
    GetAiActions() => this.Actions
}

class FakeTestHttp {
    Url := ""
    Body := ""
    Headers := ""
    Timeout := 0
    Proxy := ""
    Calls := 0
    Request := "fake-request"

    BeginPost(url, body, headers, timeoutMs, proxyMode) {
        this.Url := url
        this.Body := body
        this.Headers := headers
        this.Timeout := timeoutMs
        this.Proxy := proxyMode
        this.Calls += 1
        return Result.Success(this.Request)
    }
}

class SavedHook {
    Calls := 0
    Call() {
        this.Calls += 1
    }
}

TestMain()
TestMain() {
    Assert.Begin()
    Strings.Init("zh")

    ; === Action resolution ===
    config := MakeConfig()
    config.Actions := [
        Map("Id", "Translate", "Label", "", "Prompt", "", "Enabled", true),
        Map("Id", "todo", "Label", "提待办", "Prompt", "请提取待办事项", "Enabled", true),
        Map("Id", "empty", "Label", "", "Prompt", "", "Enabled", true),
        Map("Id", "Off", "Label", "", "Prompt", "x", "Enabled", false)
    ]
    service := AiService(config, "")
    actions := service.Actions()
    Assert.Equal(actions.Length, 2, "unusable actions are dropped")
    Assert.Equal(actions[1]["Label"], Strings.T("翻译"), "seed label comes from the string table")
    Assert.Equal(actions[2]["Label"], "提待办", "custom label wins")
    Assert.Equal(service.FindAction("TRANSLATE")["Id"], "Translate", "action lookup is case-insensitive")
    Assert.Equal(service.FindAction("nope"), "", "unknown action lookup")

    ; Favorites move to the front of the menu; remaining actions keep file order.
    favoriteConfig := MakeConfig()
    favoriteConfig.Actions := [
        Map("Id", "First", "Label", "First", "Prompt", "p1", "Enabled", true, "Favorite", 0),
        Map("Id", "Pinned", "Label", "Pinned", "Prompt", "p2", "Enabled", true, "Favorite", 1),
        Map("Id", "Second", "Label", "Second", "Prompt", "p3", "Enabled", true, "Favorite", 0)
    ]
    favoriteActions := AiService(favoriteConfig, "").Actions()
    Assert.Equal(favoriteActions.Length, 3, "favorite actions keep all enabled entries")
    Assert.Equal(favoriteActions[1]["Id"], "Pinned", "favorite action moves to the menu front")
    Assert.Equal(favoriteActions[2]["Id"], "First", "non-favorites keep file order")
    Assert.Equal(favoriteActions[3]["Id"], "Second", "non-favorites keep file order")

    ; === Build ===
    config := MakeConfig()
    service := AiService(config, "")
    action := service.FindAction("Translate")
    built := service.Build(service.NewMessages(action, "hello"))
    Assert.True(built.Ok, "build succeeds")
    if built.Ok {
        Assert.Equal(built.Value.Url, "https://api.deepseek.com/chat/completions", "endpoint")
        Assert.Equal(built.Value.Headers["Authorization"], "Bearer sk-test", "bearer auth")
        Assert.Equal(built.Value.Headers["Content-Type"], "application/json; charset=utf-8", "json content type")
        Assert.Contains(built.Value.Headers["User-Agent"], "Capslock2/", "user agent")
        Assert.False(built.Value.PlainHttpWarning, "https does not warn")

        parsed := Json.Parse(built.Value.Body)
        Assert.True(parsed.Ok, "request body is json")
        if parsed.Ok {
            Assert.Equal(parsed.Value["model"], "deepseek-flash", "model in body")
            Assert.Equal(parsed.Value["thinking"]["type"], "disabled", "official DeepSeek requests disable thinking")
            Assert.False(parsed.Value.Has("reasoning_effort"), "thinking is disabled without an effort override")
            Assert.Equal(parsed.Value["max_tokens"], 800, "max tokens in body")
            Assert.Equal(parsed.Value["messages"][1]["role"], "system", "prompt is the system message")
            Assert.Equal(parsed.Value["messages"][1]["content"], AiService.DefaultPrompt("Translate"), "default prompt used")
            Assert.Equal(parsed.Value["messages"][2]["role"], "user", "text is the user message")
            Assert.Equal(parsed.Value["messages"][2]["content"], "hello", "selected text in body")
            Assert.False(parsed.Value.Has("stream"), "stream is left at the provider default")
        }
    }

    imageContent := [
        Map("type", "text", "text", "看图"),
        Map("type", "image_url",
            "image_url", Map("url", "data:image/png;base64,AAAA", "detail", "high"))
    ]
    multimodal := [
        Map("role", "system", "content", "系统"),
        Map("role", "user", "content", imageContent)
    ]
    imageBuilt := service.Build(multimodal)
    Assert.True(imageBuilt.Ok, "image content blocks pass build validation")
    if imageBuilt.Ok {
        parsedImage := Json.Parse(imageBuilt.Value.Body)
        Assert.True(parsedImage.Ok, "image request body is json")
        if parsedImage.Ok {
            sentContent := parsedImage.Value["messages"][2]["content"]
            Assert.Equal(sentContent[1]["type"], "text", "first content block is question text")
            Assert.Equal(sentContent[2]["type"], "image_url", "second content block is image")
            Assert.Equal(sentContent[2]["image_url"]["url"], "data:image/png;base64,AAAA",
                "image data URL is sent unchanged")
        }
    }
    Assert.Equal(AiService.MessageText(imageContent), "看图", "text extraction ignores image blocks")
    imageTiny := MakeConfig()
    imageTiny.Values["AI.MaxInputChars"] := 2
    imageTinyBuilt := AiService(imageTiny, "").Build(multimodal)
    Assert.True(imageTinyBuilt.Ok, "image base64 bytes do not count toward MaxInputChars")

    ; Full conversations are sent as-is: system, user, assistant, user, ...
    history := service.NewMessages(action, "hello")
    history.Push(Map("role", "assistant", "content", "answer"))
    history.Push(Map("role", "user", "content", "follow up"))
    historyBuild := service.Build(history)
    Assert.True(historyBuild.Ok, "conversation build succeeds")
    if historyBuild.Ok {
        parsedHistory := Json.Parse(historyBuild.Value.Body)
        Assert.True(parsedHistory.Ok, "conversation body is json")
        if parsedHistory.Ok
            Assert.Equal(parsedHistory.Value["messages"].Length, 4, "all conversation messages are sent")
    }
    overrideAction := Map(
        "Id", "Translate", "Prompt", AiService.DefaultPrompt("Translate"),
        "Model", "deepseek-v4-pro", "MaxTokens", "512", "Temperature", "0.3"
    )
    overrideBuild := service.Build(service.NewMessages(overrideAction, "hello"), overrideAction)
    Assert.True(overrideBuild.Ok, "per-action overrides build")
    if overrideBuild.Ok {
        parsedOverride := Json.Parse(overrideBuild.Value.Body)
        Assert.True(parsedOverride.Ok, "override body is json")
        if parsedOverride.Ok {
            Assert.Equal(parsedOverride.Value["model"], "deepseek-v4-pro", "per-action model override")
            Assert.Equal(parsedOverride.Value["max_tokens"], 512, "per-action max tokens override")
            Assert.Equal(parsedOverride.Value["temperature"], 0.3, "per-action temperature override")
        }
    }
    fallbackAction := Map(
        "Id", "Translate", "Prompt", AiService.DefaultPrompt("Translate"),
        "Model", "", "MaxTokens", "99999", "Temperature", "3"
    )
    fallbackBuild := service.Build(service.NewMessages(fallbackAction, "hello"), fallbackAction)
    Assert.True(fallbackBuild.Ok, "invalid per-action overrides fall back")
    if fallbackBuild.Ok {
        parsedFallback := Json.Parse(fallbackBuild.Value.Body)
        Assert.True(parsedFallback.Ok, "fallback body is json")
        if parsedFallback.Ok {
            Assert.Equal(parsedFallback.Value["model"], "deepseek-flash", "blank model falls back to global")
            Assert.Equal(parsedFallback.Value["max_tokens"], 800, "invalid max tokens fall back to global")
            Assert.False(parsedFallback.Value.Has("temperature"), "invalid temperature is omitted")
        }
    }
    legacyConfig := MakeConfig()
    legacyConfig.Values["AI.Model"] := "deepseek-chat"
    legacyService := AiService(legacyConfig, "")
    legacyAction := legacyService.FindAction("Translate")
    for retiredModel in ["deepseek-chat", "deepseek-reasoner"] {
        legacyConfig.Values["AI.Model"] := retiredModel
        legacyBuild := legacyService.Build(legacyService.NewMessages(legacyAction, "hello"))
        Assert.True(legacyBuild.Ok, "retired official model still builds: " . retiredModel)
        if legacyBuild.Ok {
            legacyBody := Json.Parse(legacyBuild.Value.Body)
            Assert.Equal(legacyBody.Value["model"], "deepseek-flash",
                "retired official model maps to flash: " . retiredModel)
            Assert.Equal(legacyBody.Value["thinking"]["type"], "disabled",
                "retired official model still disables thinking: " . retiredModel)
        }
    }
    customConfig := MakeConfig()
    customConfig.Values["AI.BaseUrl"] := "https://api.example.com/v1"
    customConfig.Values["AI.Model"] := "deepseek-chat"
    customService := AiService(customConfig, "")
    customAction := customService.FindAction("Translate")
    customBuild := customService.Build(customService.NewMessages(customAction, "hello"))
    Assert.True(customBuild.Ok, "third-party build succeeds")
    if customBuild.Ok {
        customBody := Json.Parse(customBuild.Value.Body)
        Assert.Equal(customBody.Value["model"], "deepseek-chat", "third-party keeps its model name")
        Assert.False(customBody.Value.Has("thinking"), "third-party request gets no DeepSeek-only thinking field")
    }
    Assert.True(AiService.IsOfficialDeepSeek("https://api.deepseek.com/chat/completions"), "official DeepSeek URL is detected")
    Assert.False(AiService.IsOfficialDeepSeek("https://api.deepseek.com.evil.example/chat/completions"),
        "lookalike DeepSeek host is not official")
    Assert.Equal(AiService.ActionMaxTokens("512"), 512, "max tokens parser accepts a valid value")
    Assert.Equal(AiService.ActionMaxTokens("10"), "", "max tokens parser rejects a too-small value")
    Assert.Equal(AiService.ActionTemperature("0.3"), 0.3, "temperature parser accepts a valid value")
    Assert.Equal(AiService.ActionTemperature("2.1"), "", "temperature parser rejects an out-of-range value")
    Assert.Equal(CodeOf(service.Build([Map("role", "system", "content", "x")])), "empty", "a user message is required")

    ; Endpoint normalisation
    config.Values["AI.BaseUrl"] := "api.example.com/v1/"
    normalized := service.Build(service.NewMessages(action, "hello"))
    Assert.Equal(normalized.Value.Url, "https://api.example.com/v1/chat/completions", "scheme added and slash trimmed")

    config.Values["AI.BaseUrl"] := "ftp://api.example.com"
    Assert.Equal(CodeOf(service.Build(service.NewMessages(action, "hello"))), "bad_config", "non-http scheme rejected")

    ; Input and configuration limits
    config.Values["AI.BaseUrl"] := "https://api.deepseek.com"
    Assert.Equal(CodeOf(service.Build(service.NewMessages(action, "   "))), "empty", "empty input rejected")
    config.Values["AI.MaxInputChars"] := 10
    Assert.Equal(CodeOf(service.Build(service.NewMessages(action, "12345678901"))), "too_long", "input limit enforced")
    longHistory := service.NewMessages(action, "ok")
    longHistory.Push(Map("role", "assistant", "content", "12345678901234567890"))
    longHistory.Push(Map("role", "user", "content", "12345678901"))
    Assert.Equal(CodeOf(service.Build(longHistory)), "too_long", "the input limit applies to every user message")
    config.Values["AI.MaxInputChars"] := 4000

    config.Values["AI.Enabled"] := 0
    Assert.Equal(CodeOf(service.Build(service.NewMessages(action, "hello"))), "not_configured", "disabled service")
    config.Values["AI.Enabled"] := 1

    config.Values["AI.ApiKey"] := ""
    Assert.Equal(CodeOf(service.Build(service.NewMessages(action, "hello"))), "not_configured", "remote host needs a key")

    ; Local models need no key and get no Authorization header.
    localConfig := MakeConfig()
    localConfig.Values["AI.BaseUrl"] := "http://127.0.0.1:11434/v1"
    localConfig.Values["AI.ApiKey"] := ""
    localService := AiService(localConfig, "")
    localBuild := localService.Build(localService.NewMessages(localService.FindAction("Translate"), "hello"))
    Assert.True(localBuild.Ok, "loopback needs no key")
    if localBuild.Ok {
        Assert.False(localBuild.Value.Headers.Has("Authorization"), "loopback has no auth header")
        Assert.False(localBuild.Value.PlainHttpWarning, "loopback http does not warn")
    }
    Assert.True(AiService.IsLoopback("http://127.0.0.1:11434/v1"), "IPv4 loopback")
    Assert.True(AiService.IsLoopback("http://127.8.9.10/v1"), "127/8 loopback")
    Assert.True(AiService.IsLoopback("http://[::1]:11434/v1"), "bracketed IPv6 loopback")
    Assert.True(AiService.IsLoopback("http://localhost:8080/v1"), "localhost is loopback")
    Assert.False(AiService.IsLoopback("http://127.example.com/v1"), "127-prefixed hostname is not loopback")
    Assert.False(AiService.IsLoopback("http://127.0.0.1.example.com/v1"), "lookalike domain is not loopback")
    Assert.False(AiService.IsLoopback("http://127.0.0.999/v1"), "invalid 127 octet is not loopback")
    Assert.False(AiService.IsLoopback("http://128.0.0.1/v1"), "non-127 address is not loopback")

    spoofConfig := MakeConfig()
    spoofConfig.Values["AI.BaseUrl"] := "http://127.example.com/v1"
    spoofConfig.Values["AI.ApiKey"] := ""
    spoofService := AiService(spoofConfig, "")
    Assert.Equal(CodeOf(spoofService.Build(spoofService.NewMessages(spoofService.FindAction("Translate"), "hello"))),
        "not_configured", "127-prefixed remote hostname still requires an API key")

    ; Plain HTTP to a remote host warns exactly once per service instance.
    plainConfig := MakeConfig()
    plainConfig.Values["AI.BaseUrl"] := "http://192.168.1.5:1234/v1"
    plainService := AiService(plainConfig, "")
    plainAction := plainService.FindAction("Translate")
    firstAttempt := plainService.Build(plainService.NewMessages(plainAction, "hello"))
    secondAttempt := plainService.Build(plainService.NewMessages(plainAction, "hello"))
    Assert.True(firstAttempt.Ok, "plain http is allowed")
    Assert.True(firstAttempt.Value.PlainHttpWarning, "plain http warns first time")
    Assert.False(secondAttempt.Value.PlainHttpWarning, "plain http warns only once")

    ; === Parse ===
    config := MakeConfig()
    service := AiService(config, "")
    ok := service.Parse(OkBody("你好，世界", "stop"))
    Assert.True(ok.Ok, "parse success")
    if ok.Ok {
        Assert.Equal(ok.Value.Text, "你好，世界", "answer text")
        Assert.False(ok.Value.Truncated, "not truncated")
    }

    fence := Chr(96) . Chr(96) . Chr(96)
    fenced := service.Parse(OkBody(fence . "ahk`nMsgBox 1`n" . fence, "stop"))
    Assert.Equal(fenced.Value.Text, "MsgBox 1", "code fences stripped")

    truncated := service.Parse(OkBody("长的回答", "length"))
    Assert.True(truncated.Value.Truncated, "length finish marks truncation")

    longAnswer := "0123456789"
    while (StrLen(longAnswer) <= AiService.MaxOutputChars)
        longAnswer .= longAnswer
    longAnswer := SubStr(longAnswer, 1, AiService.MaxOutputChars + 100)
    capped := service.Parse(OkBody(longAnswer, "stop"))
    Assert.True(capped.Ok, "long answer with stop finish parses")
    if capped.Ok {
        Assert.True(capped.Value.Truncated, "local output cap marks truncation even when finish_reason is stop")
        Assert.Equal(StrLen(capped.Value.Text), AiService.MaxOutputChars, "long answer is capped at MaxOutputChars")
    }

    Assert.Equal(CodeOf(service.Parse(OkBody("", "stop"))), "empty", "empty content")
    reasoningOnly := service.Parse(OkBody("", "length", "thinking..."))
    Assert.Equal(CodeOf(reasoningOnly), "empty", "reasoning-only reply")
    Assert.Equal(reasoningOnly.Failure.Message, Strings.T("模型只返回了推理内容，可调大最大输出 tokens"), "reasoning hint")

    providerError := service.Parse('{"error":{"message":"Model Not Exist"}}')
    Assert.Equal(providerError.Failure.Code, "provider", "in-body error")
    Assert.Contains(providerError.Failure.Message, "Model Not Exist", "provider message kept")

    Assert.Equal(CodeOf(service.Parse("not json")), "parse", "malformed json")

    ; === Streaming ===
    streamBuild := service.Build(service.NewMessages(action, "hello"), action, true)
    Assert.True(streamBuild.Ok, "streaming build succeeds")
    if streamBuild.Ok {
        streamData := Json.Parse(streamBuild.Value.Body)
        Assert.True(streamData.Ok and streamData.Value.Has("stream"), "stream flag is added only to streaming requests")
        Assert.Contains(streamBuild.Value.Body, '"stream":true', "stream flag is serialized as a JSON boolean")
    }
    Assert.False(Json.Parse(service.Build(service.NewMessages(action, "hello")).Value.Body).Value.Has("stream"),
        "non-streaming build keeps its old payload")
    Assert.True(service.SupportsWebSearch(action), "official Flash supports server web tools")
    Assert.False(customService.SupportsWebSearch(customAction), "third-party endpoints cannot use DeepSeek web tools")

    webBuild := service.Build(service.NewMessages(action, "hello"), "", false, true)
    Assert.True(webBuild.Ok, "web-enabled build succeeds")
    if webBuild.Ok {
        webParsedRequest := Json.Parse(webBuild.Value.Body)
        webTools := webParsedRequest.Value["tools"]
        Assert.Equal(webTools.Length, 2, "web request declares two server tools")
        Assert.Equal(webTools[1]["type"], "deepseek_web_search", "web search server tool")
        Assert.Equal(webTools[2]["type"], "deepseek_read_url", "read-url server tool")
        Assert.False(webParsedRequest.Value.Has("tool_choice"), "web tools are never forced")
        Assert.Equal(webParsedRequest.Value["thinking"]["type"], "disabled", "web requests stay non-thinking")
    }
    webOffBuild := service.Build(service.NewMessages(action, "hello"), "", false, false)
    Assert.True(webOffBuild.Ok, "web-off build succeeds")
    if webOffBuild.Ok {
        webOffParsed := Json.Parse(webOffBuild.Value.Body)
        Assert.False(webOffParsed.Value.Has("tools"), "web flag off keeps the normal payload without tools")
    }
    foreignWebBuild := customService.Build(customService.NewMessages(customAction, "hello"), "", false, true)
    Assert.True(foreignWebBuild.Ok, "third-party web-flag build still succeeds")
    if foreignWebBuild.Ok {
        foreignWebParsed := Json.Parse(foreignWebBuild.Value.Body)
        Assert.False(foreignWebParsed.Value.Has("tools"), "third-party endpoint never receives DeepSeek web tools")
    }
    wireInput := [
        Map("role", "user", "content", "hi"),
        Map("role", "assistant", "content", "answer",
            "server_tool_calls", [Map("index", 0, "calls", [Map("type", "deepseek_web_search")])],
            "sources", [Map("Title", "Local only", "Url", "https://example.invalid/")])
    ]
    wireMessages := AiService.WireMessages(wireInput)
    Assert.Equal(wireMessages.Length, 2, "wire message count")
    Assert.True(wireMessages[2].Has("server_tool_calls"), "server tool calls survive wire cleanup")
    Assert.False(wireMessages[2].Has("sources"), "local citation display metadata is not sent to the API")

    decoder := AiStreamDecoder()
    streamText := 'data: {"choices":[{"delta":{"content":"你"},"finish_reason":null}]}' . "`n`n"
    streamText .= ': keepalive' . "`n`n"
    streamText .= 'data: {"choices":[{"delta":{"content":"好"},"finish_reason":null}]}' . "`n`n"
    streamText .= 'data: {"choices":[{"delta":{},"finish_reason":"stop"}]}' . "`n`n"
    streamText .= 'data: {"choices":[],"usage":{"total_tokens":5}}' . "`n`n"
    streamText .= "data: [DONE]`n`n"
    FeedAiText(decoder, streamText, 5)
    Assert.Equal(decoder.Answer(), "你好", "decoder accumulates content across split UTF-8 bytes")
    Assert.True(decoder.Done(), "decoder recognizes [DONE]")
    decoderResult := decoder.Finish()
    Assert.True(decoderResult.Ok, "SSE stream finishes")
    if decoderResult.Ok {
        Assert.Equal(decoderResult.Value.Text, "你好", "SSE stream final text")
        Assert.False(decoderResult.Value.Truncated, "normal SSE stream is not truncated")
    }

    decoder := AiStreamDecoder()
    FeedAiText(decoder, 'data: {"choices":[{"delta":{"content":"一"},"finish_reason":null}]}' . "`n`n")
    Assert.Equal(decoder.Answer(), "一", "partial answer is visible before completion")
    Assert.False(decoder.Done(), "partial stream is not done")

    fencedDecoder := AiStreamDecoder()
    FeedAiText(fencedDecoder, 'data: {"choices":[{"delta":{"content":"' . fence . 'ahk\nMsgBox 1\n' . fence . '"},"finish_reason":"stop"}]}' . "`n`n" . "data: [DONE]`n`n")
    fencedStream := fencedDecoder.Finish()
    Assert.Equal(fencedStream.Value.Text, "MsgBox 1", "SSE answer strips code fences")

    truncatedDecoder := AiStreamDecoder()
    FeedAiText(truncatedDecoder, 'data: {"choices":[{"delta":{"content":"长的回答"},"finish_reason":"length"}]}' . "`n`n")
    truncatedStream := truncatedDecoder.Finish()
    Assert.True(truncatedStream.Ok and truncatedStream.Value.Truncated, "SSE length finish marks truncation")

    errorDecoder := AiStreamDecoder()
    FeedAiText(errorDecoder, 'data: {"error":{"message":"Model Not Exist"}}' . "`n`n")
    errorStream := errorDecoder.Finish()
    Assert.Equal(CodeOf(errorStream), "provider", "SSE provider error")
    Assert.Contains(errorStream.Failure.Message, "Model Not Exist", "SSE provider error message")

    malformedDecoder := AiStreamDecoder()
    FeedAiText(malformedDecoder, "data: {bad}`n`n")
    Assert.Equal(CodeOf(malformedDecoder.Finish()), "parse", "malformed SSE payload")

    emptyDecoder := AiStreamDecoder()
    FeedAiText(emptyDecoder, "data: [DONE]`n`n")
    Assert.Equal(CodeOf(emptyDecoder.Finish()), "empty", "empty SSE response")

    jsonDecoder := AiStreamDecoder()
    FeedAiText(jsonDecoder, '{"choices":[{"message":{"content":"JSON 回答"},"finish_reason":"stop"}]}')
    jsonStream := jsonDecoder.Finish()
    Assert.True(jsonStream.Ok, "compatible non-SSE JSON body falls back to normal parsing")
    Assert.Equal(jsonStream.Value.Text, "JSON 回答", "JSON fallback answer")

    reasoningDecoder := AiStreamDecoder()
    FeedAiText(reasoningDecoder, 'data: {"choices":[{"delta":{"reasoning_content":"thinking"},"finish_reason":"length"}]}' . "`n`n")
    reasoningStream := reasoningDecoder.Finish()
    Assert.Equal(CodeOf(reasoningStream), "empty", "SSE reasoning-only response")
    Assert.Equal(reasoningStream.Failure.Message, Strings.T("模型只返回了推理内容，可调大最大输出 tokens"),
        "SSE reasoning-only hint")

    ; Server web tools: annotations become de-duplicated display sources and
    ; the raw server_tool_calls metadata is retained for later turns.
    webMessage := Map(
        "role", "assistant", "content", "联网回答",
        "annotations", [
            Map("type", "url_citation", "url_citation",
                Map("title", "Example A", "url", "https://a.test/", "start_index", 0, "end_index", 2)),
            Map("type", "url_citation", "url_citation",
                Map("title", "Example A again", "url", "https://a.test/", "start_index", 0, "end_index", 2)),
            Map("type", "url_citation", "url_citation",
                Map("title", "", "url", "https://b.test/", "start_index", 2, "end_index", 4))
        ],
        "server_tool_calls", [Map("index", 0, "calls", [Map("type", "deepseek_web_search")])]
    )
    webBody := Json.Stringify(Map("choices", [Map("finish_reason", "stop", "message", webMessage)]))
    webParsedBody := AiService.ParseBody(webBody)
    Assert.True(webParsedBody.Ok, "non-stream web response parses")
    if webParsedBody.Ok {
        Assert.Equal(webParsedBody.Value.Text, "联网回答", "web response text")
        Assert.Equal(webParsedBody.Value.ServerToolCalls.Length, 1, "non-stream retains server_tool_calls")
        Assert.Equal(webParsedBody.Value.Sources.Length, 2, "annotations are de-duplicated by URL")
        Assert.Equal(webParsedBody.Value.Sources[1]["Title"], "Example A", "source title retained")
        Assert.Equal(webParsedBody.Value.Sources[2]["Title"], "https://b.test/", "missing source title falls back to URL")
    }

    webDecoder := AiStreamDecoder()
    FeedAiText(webDecoder, "data: " . Json.Stringify(Map("choices", [Map("server_tool_event",
        Map("type", "step_reasoning_done", "step", 0))])) . "`n`n")
    Assert.Equal(webDecoder.Progress(), "", "step_reasoning_done does not start a web phase")
    FeedAiText(webDecoder, "data: " . Json.Stringify(Map("choices", [Map("server_tool_event",
        Map("type", "call_started", "step", 0, "call",
            Map("type", "deepseek_web_search", "action", Map("type", "search"))))])) . "`n`n")
    Assert.Equal(webDecoder.Progress(), "search", "call_started exposes search progress")
    FeedAiText(webDecoder, "data: " . Json.Stringify(Map("choices", [Map("server_tool_event",
        Map("type", "call_started", "step", 0, "call",
            Map("type", "deepseek_read_url", "action", Map("type", "read_link"))))])) . "`n`n")
    Assert.Equal(webDecoder.Progress(), "read", "read-link call exposes reading progress")
    FeedAiText(webDecoder, "data: " . Json.Stringify(Map("choices", [Map("delta", Map("content", "联网")),
        "finish_reason", ""])) . "`n`n")
    Assert.Equal(webDecoder.Progress(), "", "answer text clears the web progress phase")
    FeedAiText(webDecoder, "data: " . Json.Stringify(Map("choices", [Map("finish_reason", "stop",
        "delta", Map("annotations", webMessage["annotations"], "server_tool_calls", webMessage["server_tool_calls"]))])) . "`n`n")
    FeedAiText(webDecoder, "data: [DONE]`n`n")
    webStream := webDecoder.Finish()
    Assert.True(webStream.Ok, "web SSE stream finishes")
    if webStream.Ok {
        Assert.Equal(webStream.Value.Text, "联网", "web SSE final text")
        Assert.Equal(webStream.Value.ServerToolCalls.Length, 1, "SSE retains server_tool_calls")
        Assert.Equal(webStream.Value.Sources.Length, 2, "SSE annotations become de-duplicated sources")
    }

    ; === Cache ===
    cacheConfig := MakeConfig()
    cacheService := AiService(cacheConfig, "")
    cacheAction := cacheService.FindAction("Translate")
    Assert.Equal(cacheService.Lookup(cacheAction, "hello"), "", "cache starts empty")
    cacheService.Remember(cacheAction, "hello", "译文")
    Assert.Equal(cacheService.Lookup(cacheAction, "hello"), "译文", "cache hit")
    cacheConfig.Values["AI.BaseUrl"] := "https://api.deepseek.com/v1"
    Assert.Equal(cacheService.Lookup(cacheAction, "hello"), "", "cache key includes BaseUrl endpoint")
    cacheConfig.Values["AI.BaseUrl"] := "https://api.deepseek.com/"
    Assert.Equal(cacheService.Lookup(cacheAction, "hello"), "译文", "equivalent BaseUrl spelling still hits")
    cacheConfig.Values["AI.BaseUrl"] := "https://api.deepseek.com"
    alternateAction := Map(
        "Id", cacheAction["Id"], "Prompt", cacheAction["Prompt"],
        "Model", "deepseek-v4-pro", "MaxTokens", "", "Temperature", ""
    )
    Assert.Equal(cacheService.Lookup(alternateAction, "hello"), "", "cache key includes the effective model")
    Assert.Equal(cacheService.Cached(), 1, "cache size")
    cacheService.Remember(cacheAction, "bye", "再见")
    Assert.Equal(cacheService.Cached(), 2, "second cache entry")
    Assert.Equal(cacheService.ClearCache(), 2, "cache clear reports the count")
    Assert.Equal(cacheService.Cached(), 0, "cache is empty after clearing")
    Assert.Equal(cacheService.Lookup(cacheAction, "hello"), "", "cleared cache misses")

    cacheConfig.Values["AI.CacheSize"] := 0
    offService := AiService(cacheConfig, "")
    offService.Remember(cacheAction, "hello", "译文")
    Assert.Equal(offService.Lookup(cacheAction, "hello"), "", "cache can be disabled")

    ; === Prompt history ===
    dir := A_Temp . "\capslock2-ai-history-" . Random(100000, 999999)
    DirCreate(dir)
    historyPath := dir . "\Settings.ini"
    historyStore := ConfigStore({Path: historyPath, Explicit: true}, NullReporter())
    historyStore.Load()
    historyHook := SavedHook()
    historyService := AiService(historyStore, "", historyHook)
    Assert.Equal(historyService.PromptHistory().Length, 0, "prompt history starts empty")

    tricky := "第一行`n第二行 " . Chr(34) . "quoted" . Chr(34) . " 和 `t tab"
    remembered := historyService.RememberPrompt(tricky)
    Assert.True(remembered.Ok, "prompt history saves")
    Assert.Equal(historyHook.Calls, 1, "history save notifies the config watcher")
    Assert.Equal(historyService.PromptHistory().Length, 1, "prompt history has one entry")
    Assert.Equal(historyService.PromptHistory()[1], tricky, "newlines, tabs and quotes survive")

    reloadedStore := ConfigStore({Path: historyPath, Explicit: true}, NullReporter())
    reloadedStore.Load()
    Assert.Equal(AiService(reloadedStore, "").PromptHistory()[1], tricky, "prompt history survives a reload")

    loop 11
        historyService.RememberPrompt("prompt " . A_Index)
    capped := historyService.PromptHistory()
    Assert.Equal(capped.Length, 10, "prompt history keeps only the latest 10")
    Assert.Equal(capped[1], "prompt 11", "newest prompt comes first")
    Assert.Equal(capped[10], "prompt 2", "oldest prompt is dropped")

    historyService.RememberPrompt("prompt 5")
    deduped := historyService.PromptHistory()
    Assert.Equal(deduped.Length, 10, "reusing a prompt does not duplicate it")
    Assert.Equal(deduped[1], "prompt 5", "reused prompt moves to the front")

    cleared := historyService.ClearPromptHistory()
    Assert.True(cleared.Ok, "prompt history clears")
    Assert.Equal(cleared.Value, 10, "clear reports the previous count")
    Assert.Equal(historyService.PromptHistory().Length, 0, "prompt history is empty after clearing")
    Assert.Equal(historyHook.Calls, 14, "every history write notifies")
    clearedStore := ConfigStore({Path: historyPath, Explicit: true}, NullReporter())
    clearedStore.Load()
    Assert.Equal(AiService(clearedStore, "").PromptHistory().Length, 0, "cleared history is persisted")

    historyStore.Set("AI", "PromptHistory", "not json")
    Assert.Equal(historyService.PromptHistory().Length, 0, "malformed history is ignored")

    ; === New actions from the prompt dialog ===
    actionPath := dir . "\actions.ini"
    actionStore := ConfigStore({Path: actionPath, Explicit: true}, NullReporter())
    actionStore.Load()
    actionHook := SavedHook()
    actionService := AiService(actionStore, "", actionHook)
    Assert.Equal(actionService.SuggestActionId(), "custom1", "new action id starts at custom1")
    savedAction := actionService.SavePromptAction("提取待办", "todo", "请提取待办事项")
    Assert.True(savedAction.Ok, "prompt action saves")
    Assert.Equal(actionHook.Calls, 1, "action save notifies the config watcher")
    Assert.Equal(savedAction.Value["Id"], "todo", "saved action id")
    Assert.Equal(savedAction.Value["Label"], "提取待办", "saved action label")
    entries := actionStore.GetAiActions()
    Assert.Equal(entries.Length, 8, "new action is appended to the menu")
    Assert.Equal(entries[8]["Id"], "todo", "new action is last")
    Assert.True(entries[8]["Enabled"], "new action is enabled")
    Assert.Equal(entries[8]["Label"], "提取待办", "new action label persists")
    Assert.Equal(entries[8]["Prompt"], "请提取待办事项", "new action prompt persists")
    Assert.Contains(actionService.ActionIdError("TODO"), "已存在", "duplicate id is case-insensitive")
    Assert.Contains(actionService.ActionIdError("__prompt__"), "保留", "reserved prompt row id rejected")
    Assert.Contains(actionService.ActionIdError("bad name"), "只能用", "invalid id characters rejected")
    Assert.False(actionService.SavePromptAction("", "tag", "p").Ok, "empty label rejected")
    Assert.False(actionService.SavePromptAction("bad`nlabel", "tag", "p").Ok, "multiline label rejected")
    Assert.False(actionService.SavePromptAction("标签", "todo", "p").Ok, "duplicate id rejected")
    Assert.False(actionService.SavePromptAction("标签", "x", "").Ok, "empty prompt rejected")
    Assert.True(actionService.SavePromptAction("自定义一", "custom1", "提示词一").Ok, "custom action saves")
    Assert.Equal(actionService.SuggestActionId(), "custom2", "taken custom1 is skipped")
    actionReloaded := ConfigStore({Path: actionPath, Explicit: true}, NullReporter())
    actionReloaded.Load()
    Assert.Equal(actionReloaded.GetAiActions().Length, 9, "new actions survive a reload")

    ; === Test connection ===
    testConfig := MakeConfig()
    testHttp := FakeTestHttp()
    testService := AiService(testConfig, testHttp)
    testBuild := testService.BuildTest("https://api.deepseek.com/", "sk-test", "deepseek-flash", "")
    Assert.True(testBuild.Ok, "test request builds")
    Assert.Equal(testBuild.Value.Url, "https://api.deepseek.com/chat/completions", "test endpoint")
    Assert.Equal(testBuild.Value.Model, "deepseek-flash", "test model")
    Assert.False(testBuild.Value.PlainHttpWarning, "https test does not warn")
    testBody := Json.Parse(testBuild.Value.Body)
    Assert.True(testBody.Ok, "test body is json")
    if testBody.Ok {
        Assert.Equal(testBody.Value["max_tokens"], 1, "test request is minimal")
        Assert.Equal(testBody.Value["messages"][1]["content"], "ping", "test message")
        Assert.Equal(testBody.Value["thinking"]["type"], "disabled", "test request disables thinking")
    }
    legacyTest := testService.BuildTest("https://api.deepseek.com", "sk-test", "deepseek-chat", "")
    Assert.True(legacyTest.Ok, "legacy test model builds")
    if legacyTest.Ok
        Assert.Equal(legacyTest.Value.Model, "deepseek-flash", "legacy test model maps to flash")
    foreignTest := testService.BuildTest("https://api.example.com/v1", "sk-test", "deepseek-chat", "")
    Assert.True(foreignTest.Ok, "third-party test builds")
    if foreignTest.Ok {
        foreignBody := Json.Parse(foreignTest.Value.Body)
        Assert.Equal(foreignTest.Value.Model, "deepseek-chat", "third-party test keeps its model")
        Assert.False(foreignBody.Value.Has("thinking"), "third-party test gets no DeepSeek-only field")
    }
    Assert.Equal(CodeOf(testService.BuildTest("https://api.deepseek.com", "", "m")), "not_configured", "test needs a key")
    noKeyTest := testService.BuildTest("https://api.deepseek.com", "", "m")
    Assert.Equal(noKeyTest.Failure.Message, Strings.T("AI 缺少 API Key（设置 → AI）"), "missing key message")
    localTest := testService.BuildTest("http://127.0.0.1:11434/v1", "", "m")
    Assert.True(localTest.Ok, "loopback test needs no key")
    if localTest.Ok
        Assert.False(localTest.Value.Headers.Has("Authorization"), "loopback test has no auth header")

    testStart := testService.StartTest("https://api.deepseek.com", "sk-test", "deepseek-flash", "system", 12345)
    Assert.True(testStart.Ok, "test request starts")
    if testStart.Ok {
        Assert.True(testStart.Value.Request = "fake-request", "test request returned")
        Assert.Equal(testHttp.Calls, 1, "test uses the configured http client")
        Assert.Equal(testHttp.Url, "https://api.deepseek.com/chat/completions", "test request url")
        Assert.Equal(testHttp.Timeout, 12345, "test timeout follows the form")
        Assert.Equal(testHttp.Proxy, "system", "test proxy mode follows the form")
    }
    noHttpService := AiService(testConfig, "")
    Assert.False(noHttpService.StartTest("https://api.deepseek.com", "sk-test", "m").Ok, "missing http client is reported")

    testParse := AiService.ParseTest(OkBody("pong", "stop"))
    Assert.True(testParse.Ok, "valid completion counts as a successful test")
    Assert.True(AiService.ParseTest(OkBody("", "length")).Ok, "empty content still verifies connectivity")
    Assert.Equal(CodeOf(AiService.ParseTest('{"error":{"message":"bad key"}}')), "provider", "test provider error")
    Assert.Equal(CodeOf(AiService.ParseTest('{"choices":[]}')), "parse", "test response needs choices")
    Assert.Equal(CodeOf(AiService.ParseTest("not json")), "parse", "test response must be json")
    Assert.Equal(CodeOf(AiService.ParseTest("[]")), "parse", "test response must be an object")

    try DirDelete(dir, true)

    Assert.Done()
}

MakeConfig() {
    fake := FakeAiConfig()
    fake.Values["AI.Enabled"] := 1
    fake.Values["AI.BaseUrl"] := "https://api.deepseek.com"
    fake.Values["AI.Model"] := "deepseek-flash"
    fake.Values["AI.ApiKey"] := "sk-test"
    fake.Values["AI.Timeout"] := 60
    fake.Values["AI.MaxInputChars"] := 4000
    fake.Values["AI.MaxTokens"] := 800
    fake.Values["AI.CacheSize"] := 20
    fake.Values["Basic.Proxy"] := ""
    fake.Actions := [Map("Id", "Translate", "Label", "", "Prompt", "", "Enabled", true)]
    return fake
}

CodeOf(resultValue) {
    return resultValue.Failure.Code
}

FeedAiText(decoder, text, chunkBytes := 0) {
    size := Max(StrPut(text, "UTF-8"), 1)
    bytes := Buffer(size, 0)
    StrPut(text, bytes, "UTF-8")
    total := size - 1
    if (chunkBytes <= 0)
        chunkBytes := Max(total, 1)
    offset := 0
    while (offset < total) {
        count := Min(chunkBytes, total - offset)
        decoder.Feed(bytes.Ptr + offset, count)
        offset += count
    }
}

OkBody(content, finish, reasoning := "") {
    message := Map("role", "assistant", "content", content)
    if (reasoning != "")
        message["reasoning_content"] := reasoning
    return Json.Stringify(Map(
        "id", "chatcmpl-test",
        "choices", [Map("index", 0, "message", message, "finish_reason", finish)]
    ))
}
