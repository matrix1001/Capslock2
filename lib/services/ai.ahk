; AI actions: prompt assembly, request/response handling, error mapping and the
; answer cache. Async polling, the menu and the popup live in the adapters so
; this class stays synchronous and testable.
class AiService {
    ; Reserved in the cache key, like TranslateService.Provider.
    static Provider := "deepseek"
    static MaxOutputChars := 20000
    static PromptHistoryLimit := 10

    _config := ""
    _http := ""
    _onSaved := ""
    _cache := Map()
    _order := []
    _plainHttpWarned := false

    __New(config, http, onSaved := "") {
        this._config := config
        this._http := http
        this._onSaved := onSaved
    }

    Configure(config) {
        this._config := config
    }

    Enabled() => this._config.Get("AI", "Enabled") = 1

    ; The seven seeded actions. Users can delete or add sections; this list is
    ; only used for defaults, templates and the "restore" button.
    static DefaultActions() {
        return ["Translate", "TranslateEn", "Explain", "Summarize", "Polish", "Reply", "Review"]
    }

    static DefaultLabel(id) {
        switch StrLower(id) {
            case "translate":
                return Strings.T("翻译")
            case "translateen":
                return Strings.T("译成英文")
            case "explain":
                return Strings.T("解释")
            case "summarize":
                return Strings.T("总结")
            case "polish":
                return Strings.T("润色")
            case "reply":
                return Strings.T("回复")
            case "review":
                return Strings.T("审查")
        }
        return ""
    }

    ; Empty Prompt in the INI means "use the localized default for this id", so
    ; the seeded actions stay bilingual without storing text in the config.
    static DefaultPrompt(id) {
        switch StrLower(id) {
            case "translate":
                return Strings.T("请把以下内容翻译成中文。只输出译文，保留原文的格式、代码块和专有名词，不要解释，也不要加“以下是译文”之类的前后缀。")
            case "translateen":
                return Strings.T("请把以下内容翻译成英文。只输出译文，保留原文的格式、代码块和专有名词，不要解释，也不要加“Here is the translation”之类的前后缀。")
            case "explain":
                return Strings.T("请解释以下内容：先用一句话说明它是什么，再列出关键点和容易误解的地方。如果是代码，讲清它的逻辑和潜在问题；如果是报错，说明原因和修复办法。用中文回答。")
            case "summarize":
                return Strings.T("请用要点总结以下内容，保留关键数字、结论和前提条件，不要加入原文没有的信息。用中文回答。")
            case "polish":
                return Strings.T("请润色以下内容：保持原意、语言和格式不变，让表达更通顺、专业。只输出润色后的文本，不要解释改了什么。")
            case "reply":
                return Strings.T("请为以下内容起草一段可以直接发送的回复，语气得体、简洁，使用与原文相同的语言。只输出回复正文，不要解释思路。")
            case "review":
                return Strings.T("请审查以下内容，找出问题、风险和可以改进的地方，按严重程度排序。如果是代码，重点看 bug、边界条件和可读性；如果是文字，重点看事实错误和逻辑漏洞。用中文回答。")
        }
        return ""
    }

    ; Resolved menu actions: pinned actions first, then file order. Entries
    ; without a usable prompt are dropped (a custom action whose Prompt is still
    ; empty cannot do anything).
    Actions() {
        favorites := []
        others := []
        for entry in this._config.GetAiActions() {
            if not entry["Enabled"]
                continue
            promptText := entry["Prompt"]
            if (promptText = "")
                promptText := AiService.DefaultPrompt(entry["Id"])
            if (promptText = "")
                continue
            label := entry["Label"]
            if (label = "")
                label := AiService.DefaultLabel(entry["Id"])
            if (label = "")
                label := entry["Id"]
            favorite := false
            if entry.Has("Favorite")
                favorite := entry["Favorite"] ? true : false
            item := Map(
                "Id", entry["Id"], "Label", label, "Prompt", promptText,
                "Model", entry.Has("Model") ? entry["Model"] : "",
                "MaxTokens", entry.Has("MaxTokens") ? entry["MaxTokens"] : "",
                "Temperature", entry.Has("Temperature") ? entry["Temperature"] : "",
                "Favorite", favorite
            )
            if favorite
                favorites.Push(item)
            else
                others.Push(item)
        }
        ; Pinned actions come first, in file order; the rest keep file order.
        for item in others
            favorites.Push(item)
        return favorites
    }

    FindAction(id) {
        want := StrLower(Trim(id))
        if (want = "")
            return ""
        for action in this.Actions() {
            if (StrLower(action["Id"]) = want)
                return action
        }
        return ""
    }

    ; === Prompt history ===
    ; Persisted as a single-line JSON array in [AI] PromptHistory, newest first.
    ; Malformed data is treated as empty so a hand-edited INI cannot break the
    ; prompt dialog.
    PromptHistory() {
        raw := this._config.Get("AI", "PromptHistory")
        if (Trim(raw) = "")
            return []
        parsed := Json.Parse(raw)
        if not parsed.Ok or not IsObject(parsed.Value) or not (parsed.Value is Array)
            return []

        out := []
        seen := Map()
        for item in parsed.Value {
            if (Type(item) != "String")
                continue
            entry := Trim(item)
            if (entry = "" or seen.Has(entry))
                continue
            seen[entry] := true
            out.Push(entry)
            if (out.Length >= AiService.PromptHistoryLimit)
                break
        }
        return out
    }

    RememberPrompt(promptText) {
        entry := Trim(promptText)
        if (entry = "")
            return Result.FailWith("empty", Strings.T("没有可保存的提示词"), "ai")
        next := [entry]
        for item in this.PromptHistory() {
            if (item != entry)
                next.Push(item)
        }
        while (next.Length > AiService.PromptHistoryLimit)
            next.Pop()
        return this._SavePromptHistory(next)
    }

    ClearPromptHistory() {
        count := this.PromptHistory().Length
        cleared := this._SavePromptHistory([])
        if not cleared.Ok
            return cleared
        return Result.Success(count)
    }

    _SavePromptHistory(items) {
        previous := this._config.Get("AI", "PromptHistory")
        set := this._config.Set("AI", "PromptHistory", Json.Stringify(items))
        if not set.Ok
            return set
        saved := this._config.Save()
        if not saved.Ok {
            ; Keep the in-memory value in step with the file after a failed save.
            this._config.Set("AI", "PromptHistory", previous)
            return saved
        }
        this._NotifySaved()
        return Result.Success(items.Length)
    }

    ; The app injects this so its own writes can advance the config watcher's
    ; baseline without triggering a full config reload (and its info toast).
    _NotifySaved() {
        if not IsObject(this._onSaved)
            return
        try this._onSaved.Call()
        catch {
        }
    }

    ; === New actions from the prompt dialog ===
    SuggestActionId() {
        taken := Map()
        for entry in this._config.GetAiActions()
            taken[StrLower(entry["Id"])] := true
        loop 1000 {
            candidate := "custom" . A_Index
            if not taken.Has(StrLower(candidate))
                return candidate
        }
        return "custom"
    }

    ActionIdError(id) {
        id := Trim(id)
        if (id = "")
            return Strings.T("动作 ID 不能为空")
        if not RegExMatch(id, "^[A-Za-z0-9_-]{1,32}$")
            return Format(Strings.T("动作 ID 只能用字母、数字、_ 或 -（最多 32 个）：{}"), id)
        if (StrLower(id) = "__prompt__")
            return Format(Strings.T("这个动作 ID 是保留的：{}"), id)
        for entry in this._config.GetAiActions() {
            if (StrLower(entry["Id"]) = StrLower(id))
                return Format(Strings.T("动作 ID 已存在：{}"), id)
        }
        return ""
    }

    ; Adds an enabled action at the end of the menu without running it.
    SavePromptAction(label, id, promptText) {
        label := Trim(label)
        id := Trim(id)
        promptText := Trim(promptText)
        if (label = "")
            return Result.FailWith("bad_label", Strings.T("标签不能为空"), "ai")
        if InStr(label, "`r") or InStr(label, "`n")
            return Result.FailWith("bad_label", Strings.T("标签不能换行"), "ai")
        if (promptText = "")
            return Result.FailWith("empty", Strings.T("没有可保存的提示词"), "ai")
        problem := this.ActionIdError(id)
        if (problem != "")
            return Result.FailWith("bad_config", problem, "ai")

        this._config.Replace("AI.Action." . id, Map(
            "Enabled", "1",
            "Label", label,
            "Prompt", promptText
        ))
        saved := this._config.Save()
        if not saved.Ok {
            this._config.RemoveSection("AI.Action." . id)
            return saved
        }
        this._NotifySaved()
        return Result.Success(Map("Id", id, "Label", label))
    }

    ; Initial messages for an action: the action prompt is the system message,
    ; the selected text is the first user message. Follow-up turns append user
    ; and assistant messages to this history.
    NewMessages(action, sourceText) {
        return [
            Map("role", "system", "content", action["Prompt"]),
            Map("role", "user", "content", Trim(sourceText))
        ]
    }

    static ActionMaxTokens(value) {
        text := Trim(value . "")
        if (text = "" or not RegExMatch(text, "^\d+$"))
            return ""
        tokens := Integer(text)
        if (tokens < 64 or tokens > 8192)
            return ""
        return tokens
    }

    static ActionTemperature(value) {
        text := Trim(value . "")
        if (text = "" or not RegExMatch(text, "^\d+(\.\d+)?$"))
            return ""
        temperature := text + 0
        if (temperature < 0 or temperature > 2)
            return ""
        return temperature
    }

    _ActionModel(action) {
        if IsObject(action) and action.Has("Model") {
            override := Trim(action["Model"] . "")
            if (override != "")
                return override
        }
        model := Trim(this._config.Get("AI", "Model") . "")
        return (model != "") ? model : "deepseek-chat"
    }

    _ActionMaxTokens(action) {
        if IsObject(action) and action.Has("MaxTokens") {
            override := AiService.ActionMaxTokens(action["MaxTokens"])
            if (override != "")
                return override
        }
        return this._config.Get("AI", "MaxTokens")
    }

    _ActionTemperature(action) {
        if IsObject(action) and action.Has("Temperature")
            return AiService.ActionTemperature(action["Temperature"])
        return ""
    }

    ; Returns Result{Url, Headers, Body, Proxy, PlainHttpWarning}. messages is
    ; the full chat history (system, user, assistant, ...). Each user message
    ; is capped by MaxInputChars; system prompts and previous answers are not.
    Build(messages, action := "") {
        if not this.Enabled()
            return Result.FailWith("not_configured", Strings.T("AI 未启用（设置 → AI）"), "ai")

        if not IsObject(messages) or not (messages is Array) or messages.Length < 1
            return Result.FailWith("empty", Strings.T("没有可发送的内容"), "ai")

        maxChars := this._config.Get("AI", "MaxInputChars")
        userCount := 0
        for message in messages {
            if not IsObject(message) or not message.Has("role") or not message.Has("content")
                continue
            if (message["role"] != "user")
                continue
            userCount += 1
            bodyText := Trim(message["content"])
            if (bodyText = "")
                return Result.FailWith("empty", Strings.T("没有可发送的内容"), "ai")
            if (StrLen(bodyText) > maxChars)
                return Result.FailWith("too_long", Format(Strings.T("AI 输入上限为 {} 个字符"), maxChars), "ai")
        }
        if (userCount = 0)
            return Result.FailWith("empty", Strings.T("没有可发送的内容"), "ai")

        endpoint := AiService.ResolveEndpoint(this._config.Get("AI", "BaseUrl"))
        if not endpoint.Ok
            return endpoint
        url := endpoint.Value
        isLoopback := AiService.IsLoopback(url)

        apiKey := Trim(this._config.Get("AI", "ApiKey"))
        if (apiKey = "" and not isLoopback)
            return Result.FailWith("not_configured", Strings.T("AI 缺少 API Key（设置 → AI）"), "ai")

        model := this._ActionModel(action)

        headers := Map(
            "Content-Type", "application/json; charset=utf-8",
            "User-Agent", "Capslock2/" . AppVersion.Value
        )
        if (apiKey != "")
            headers["Authorization"] := "Bearer " . apiKey

        payload := Map(
            "model", model,
            "messages", messages,
            "max_tokens", this._ActionMaxTokens(action)
        )
        temperature := this._ActionTemperature(action)
        if (temperature != "")
            payload["temperature"] := temperature

        plainHttpWarning := false
        if (AiService.IsPlainHttp(url) and not isLoopback and not this._plainHttpWarned) {
            this._plainHttpWarned := true
            plainHttpWarning := true
        }

        return Result.Success({
            Url: url,
            Headers: headers,
            Body: Json.Stringify(payload),
            Proxy: this._config.Get("Basic", "Proxy"),
            PlainHttpWarning: plainHttpWarning
        })
    }

    ; Returns Result{Text, Truncated}.
    Parse(bodyText) {
        parsed := Json.Parse(bodyText)
        if not parsed.Ok
            return Result.FailWith("parse", Strings.T("无法解析 AI 响应"), "ai")
        data := parsed.Value
        if not IsObject(data)
            return Result.FailWith("parse", Strings.T("无法解析 AI 响应"), "ai")

        if data.Has("error") {
            return Result.FailWith("provider", Strings.T("服务端错误：") . AiService.ErrorMessage(data["error"]), "ai")
        }

        content := ""
        finish := ""
        reasoning := ""
        if data.Has("choices") and IsObject(data["choices"]) and data["choices"].Length >= 1 {
            choice := data["choices"][1]
            if IsObject(choice) {
                if choice.Has("finish_reason")
                    finish := choice["finish_reason"]
                if choice.Has("message") and IsObject(choice["message"]) {
                    message := choice["message"]
                    if message.Has("content")
                        content := message["content"]
                    if message.Has("reasoning_content")
                        reasoning := message["reasoning_content"]
                }
            }
        }

        content := Trim(content)
        if (content = "") {
            if (Trim(reasoning) != "")
                return Result.FailWith("empty", Strings.T("模型只返回了推理内容，可调大最大输出 tokens"), "ai")
            return Result.FailWith("empty", Strings.T("模型没有返回内容"), "ai")
        }

        stripped := AiService.StripFences(content)
        ; A provider can stop normally after producing more than the local cap
        ; (or ignore max_tokens). The answer is still cut here, so report it.
        truncated := (finish = "length") or (StrLen(stripped) > AiService.MaxOutputChars)
        cleaned := TextUtil.Truncate(stripped, AiService.MaxOutputChars)
        return Result.Success({Text: cleaned, Truncated: truncated})
    }

    static ErrorMessage(errorValue) {
        if IsObject(errorValue) and errorValue.Has("message")
            return TextUtil.Truncate(Trim(errorValue["message"]), 300)
        if not IsObject(errorValue)
            return TextUtil.Truncate(Trim(errorValue), 300)
        return Strings.T("未知错误")
    }

    ; Answers are plain text in a read-only Edit; fenced blocks arrive as
    ; literal ``` lines and would be noise there.
    static StripFences(bodyText) {
        fence := Chr(96) . Chr(96) . Chr(96)
        lines := []
        for line in StrSplit(bodyText, "`n", "`r") {
            if (SubStr(Trim(line, " `t"), 1, 3) = fence)
                continue
            lines.Push(line)
        }
        joined := ""
        for index, line in lines
            joined .= (index > 1 ? "`n" : "") . line
        return Trim(joined, "`r`n")
    }

    static IsPlainHttp(url) {
        return (StrLower(SubStr(url, 1, 7)) = "http://")
    }

    static IsLoopback(url) {
        ; Host is either a bracketed IPv6 literal or everything up to a port,
        ; path, query or fragment. A prefix test on "127." would accept
        ; 127.example.com as a local, key-less endpoint.
        if not RegExMatch(url, "i)^https?://(\[[^\]]+\]|[^/:?#]+)", &m)
            return false
        host := StrLower(m[1])
        host := RTrim(host, ".")
        if (host = "localhost" or host = "::1" or host = "[::1]")
            return true
        if not RegExMatch(host, "^127\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$", &octets)
            return false
        loop 3 {
            if (Integer(octets[A_Index]) > 255)
                return false
        }
        return true
    }

    ; Accepts "api.example.com/v1", "https://api.example.com/" and returns the
    ; full chat-completions URL. Scheme-less values default to HTTPS so a typo
    ; cannot silently downgrade the key to plain HTTP.
    static ResolveEndpoint(raw) {
        base := Trim(raw)
        if (base = "")
            return Result.FailWith("bad_config", Strings.T("BaseUrl 为空"), "ai")
        if not RegExMatch(base, "i)^\w+://")
            base := "https://" . base
        if not RegExMatch(base, "i)^https?://")
            return Result.FailWith("bad_config", Strings.T("BaseUrl 必须以 http:// 或 https:// 开头"), "ai")
        base := RTrim(base, "/")
        return Result.Success(base . "/chat/completions")
    }

    ; === Cache ===
    _CacheLimit() {
        try limit := Integer(this._config.Get("AI", "CacheSize"))
        catch
            limit := 20
        return limit < 0 ? 0 : limit
    }

    _CacheKey(action, bodyText) {
        ; The endpoint is part of the answer's identity: switching local/remote
        ; BaseUrl must not serve the previous server's cached answer.
        endpoint := AiService.ResolveEndpoint(this._config.Get("AI", "BaseUrl"))
        base := endpoint.Ok ? StrLower(endpoint.Value) : StrLower(Trim(this._config.Get("AI", "BaseUrl")))
        return AiService.Provider . "|" . base . "|" . this._ActionModel(action) . "|" . action["Id"] . "|" . action["Prompt"] . "|" . this._ActionMaxTokens(action) . "|" . this._ActionTemperature(action) . "|" . bodyText
    }

    Lookup(action, bodyText) {
        if (this._CacheLimit() = 0)
            return ""
        key := this._CacheKey(action, bodyText)
        if not this._cache.Has(key)
            return ""
        answer := this._cache[key]
        this._Touch(key)
        return answer
    }

    Remember(action, bodyText, answer) {
        if (this._CacheLimit() = 0 or answer = "")
            return
        key := this._CacheKey(action, bodyText)
        if this._cache.Has(key)
            this._cache.Delete(key)
        this._cache[key] := answer
        this._Touch(key)
        while (this._order.Length > this._CacheLimit()) {
            oldest := this._order.RemoveAt(1)
            if this._cache.Has(oldest)
                this._cache.Delete(oldest)
        }
    }

    _Touch(key) {
        for index, existing in this._order {
            if (existing = key) {
                this._order.RemoveAt(index)
                break
            }
        }
        this._order.Push(key)
    }

    Cached() => this._cache.Count

    ; === Settings tools ===
    ClearCache() {
        count := this._cache.Count
        this._cache := Map()
        this._order := []
        return count
    }

    ; A minimal chat completion used by "Test connection". It accepts values from
    ; the settings form, so no Save is needed before testing.
    BuildTest(baseUrl, apiKey, model, proxyMode := "") {
        endpoint := AiService.ResolveEndpoint(baseUrl)
        if not endpoint.Ok
            return endpoint
        url := endpoint.Value
        isLoopback := AiService.IsLoopback(url)

        apiKey := Trim(apiKey)
        if (apiKey = "" and not isLoopback)
            return Result.FailWith("not_configured", Strings.T("AI 缺少 API Key（设置 → AI）"), "ai")
        model := Trim(model)
        if (model = "")
            model := "deepseek-chat"

        headers := Map(
            "Content-Type", "application/json; charset=utf-8",
            "User-Agent", "Capslock2/" . AppVersion.Value
        )
        if (apiKey != "")
            headers["Authorization"] := "Bearer " . apiKey

        payload := Map(
            "model", model,
            "messages", [Map("role", "user", "content", "ping")],
            "max_tokens", 1
        )
        return Result.Success({
            Url: url,
            Headers: headers,
            Body: Json.Stringify(payload),
            Proxy: proxyMode,
            Model: model,
            PlainHttpWarning: (AiService.IsPlainHttp(url) and not isLoopback)
        })
    }

    StartTest(baseUrl, apiKey, model, proxyMode := "", timeoutMs := 15000) {
        built := this.BuildTest(baseUrl, apiKey, model, proxyMode)
        if not built.Ok
            return built
        if not IsObject(this._http)
            return Result.FailWith("not_configured", Strings.T("HTTP 不可用"), "ai")
        started := this._http.BeginPost(
            built.Value.Url, built.Value.Body, built.Value.Headers,
            timeoutMs, built.Value.Proxy
        )
        if not started.Ok
            return started
        return Result.Success({
            Request: started.Value,
            Model: built.Value.Model,
            PlainHttpWarning: built.Value.PlainHttpWarning
        })
    }

    ; A successful test only needs a valid completion envelope; content can be
    ; empty (for example a reasoning model that used all max_tokens on reasoning).
    static ParseTest(bodyText) {
        parsed := Json.Parse(bodyText)
        if not parsed.Ok or not IsObject(parsed.Value) or not (parsed.Value is Map)
            return Result.FailWith("parse", Strings.T("无法解析 AI 响应"), "ai")
        data := parsed.Value
        if data.Has("error")
            return Result.FailWith("provider", Strings.T("服务端错误：") . AiService.ErrorMessage(data["error"]), "ai")
        if not data.Has("choices") or not IsObject(data["choices"])
            return Result.FailWith("parse", Strings.T("无法解析 AI 响应"), "ai")
        if not (data["choices"] is Array) or data["choices"].Length < 1
            return Result.FailWith("parse", Strings.T("无法解析 AI 响应"), "ai")
        return Result.Success("")
    }
}
