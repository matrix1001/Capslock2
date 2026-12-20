; Adapters are the only callable names available to keymap strings.
class BuiltinAdapters {
    static AiRetryDelayMs := 1000
    _app := ""
    _translateRequest := ""
    _translateSource := ""
    _translateDeadline := 0
    _aiRequest := ""
    _aiAction := ""
    _aiSource := ""
    _aiSourceHwnd := 0
    _aiAssistant := false
    _aiContextSummary := ""
    _aiMessages := []
    _aiRequestMessages := []
    _aiDeadline := 0
    _aiCacheable := false
    _aiConversationId := 0
    _aiNoticeShown := false
    _aiError := ""
    _aiAutoRetried := false

    __New(app) {
        this._app := app
    }

    SendKey(args) {
        Send(args[1])
    }

    Window(args) {
        path := this._app.config.GetRaw("Switch", args[1])
        if (path = "") {
            this._app.reporter.Warn(Strings.T("找不到窗口条目：") . args[1], "window")
            return
        }
        this._app.window.ActivateOrLaunch(path)
    }

    Palette(args) {
        this._app.ShowLauncher()
    }

    PalettePin(args) {
        raw := Trim("" . args[1])
        if not RegExMatch(raw, "^\d+$") {
            this._app.reporter.Warn(Format(Strings.T("PalettePin 的序号必须是正整数：{}"), args[1]), "launcher")
            return
        }
        activated := false
        try {
            if IsObject(this._app.launcher)
                activated := this._app.launcher.ActivatePinnedSlot(raw)
        } catch as e {
            this._app.reporter.Warn(Format(Strings.T("PalettePin 执行失败：{}"), e.Message), "launcher")
            return
        }
        if not activated
            this._app.reporter.Warn(Format(Strings.T("固定项 {} 不存在或当前不可用"), raw), "launcher")
    }

    Snippet(args) {
        id := args[1]
        entry := LauncherActions.FindSnippet(this._app.config, id)
        if not IsObject(entry) {
            this._app.reporter.Warn(Format(Strings.T("找不到片段：{}"), id), "launcher")
            return
        }
        if not entry["Enabled"] {
            this._app.reporter.Warn(Format(Strings.T("片段已禁用：{}"), id), "launcher")
            return
        }
        LauncherActions.PasteSnippet(entry, this._app.reporter)
    }

    LauncherCommand(args) {
        id := args[1]
        entry := LauncherActions.FindCustomCommand(this._app.config, id)
        if not IsObject(entry) {
            this._app.reporter.Warn(Format(Strings.T("找不到自定义命令：{}"), id), "launcher")
            return
        }
        if not entry["Enabled"] {
            this._app.reporter.Warn(Format(Strings.T("自定义命令已禁用：{}"), id), "launcher")
            return
        }
        LauncherActions.RunCustomEntry(entry, this._app.reporter)
    }

    QWindow(args) {
        outcome := this._app.window.QWindowToggle(args[1])
        switch outcome {
            case "not_bound":
                this._app.reporter.Info(Format(Strings.T("QWindow {}：尚未绑定（先用 QWindowBind；绑定只在本次运行有效）"), args[1]))
            case "closed":
                this._app.reporter.Info(Format(Strings.T("QWindow {}：窗口已关闭，绑定已清除"), args[1]))
        }
    }

    QWindowBind(args) {
        title := this._app.window.QWindowBind(args[1])
        if (title != "")
            this._app.reporter.Info(Format(Strings.T("QWindow {} <- {}（仅本次运行）"), args[1], title))
        else
            this._app.reporter.Info(Format(Strings.T("QWindow {}：绑定失败"), args[1]))
    }

    WindowKill(args) {
        this._app.window.KillActive()
    }

    WindowToggleOnTop(args) {
        isTop := this._app.window.ToggleAlwaysOnTop()
        this._app.reporter.Info(isTop ? Strings.T("窗口已置顶") : Strings.T("已取消置顶"))
    }

    SameWindowSwitch(args) {
        this._app.window.SameProcessSwitch()
    }

    TranslateSelected(args) {
        this._CancelTranslate()
        this._EndAiConversation()
        this._CloseAiPopup()
        this._app.popup.Dismiss()
        text := this._app.clipboard.GetSelectedText()
        if (Trim(text) = "") {
            if this._app.clipboard.BlockedByPassword
                this._app.reporter.Info(Strings.T("密码框不支持取词"))
            else
                this._app.reporter.Info(Strings.T("没有选中文本"))
            return
        }

        text := TextUtil.PunctTrim(text)
        ; A repeated selection should be instant and should not spend MyMemory
        ; quota; the cache is memory-only and keyed by language pair + text.
        cached := this._app.translate.Lookup(text)
        if (cached != "") {
            this._app.popup.Show(cached)
            this._BindTranslatePopup()
            return
        }

        built := this._app.translate.Build(text)
        if not built.Ok {
            this._app.ReportFailure(built.Failure, "translate")
            return
        }

        started := this._app.http.BeginGet(built.Value.Url, built.Value.Headers, 8000, built.Value.Proxy)
        if not started.Ok {
            this._app.ReportFailure(started.Failure, "translate")
            return
        }

        this._translateRequest := started.Value
        this._translateSource := text
        this._translateDeadline := A_TickCount + 12000
        this._app.popup.ShowBusy()
        this._BindTranslatePopup()
        this._app.tasks.Every("translate.poll", 80, () => this._PollTranslate())
    }

    _CancelTranslate() {
        this._app.tasks.Cancel("translate.poll")
        if IsObject(this._translateRequest) {
            this._translateRequest.Abort()
            this._translateRequest := ""
        }
    }

    _BindTranslatePopup() {
        this._app.popup.SetOnCancel(this._CancelTranslateAndClose.Bind(this))
        this._app.popup.SetOnDismiss(this._CancelTranslate.Bind(this))
    }

    _CancelTranslateAndClose() {
        this._CancelTranslate()
        this._app.popup.Dismiss()
    }

    _PollTranslate() {
        if not IsObject(this._translateRequest) {
            this._app.tasks.Cancel("translate.poll")
            return
        }

        outcome := this._translateRequest.Poll()
        if (outcome.State = "pending") {
            if (A_TickCount < this._translateDeadline)
                return
            this._CancelTranslate()
            this._app.popup.Dismiss()
            this._app.ReportFailure(Failure("timeout", Strings.T("翻译超时"), "translate"), "translate")
            return
        }

        this._translateRequest := ""
        this._app.tasks.Cancel("translate.poll")

        if (outcome.State = "error") {
            this._app.popup.Dismiss()
            this._app.ReportFailure(outcome.Failure, "translate")
            return
        }

        parsed := this._app.translate.Parse(outcome.Text)
        if not parsed.Ok {
            this._app.popup.Dismiss()
            this._app.ReportFailure(parsed.Failure, "translate")
            return
        }
        this._app.translate.Remember(this._translateSource, parsed.Value)
        this._app.popup.Update(parsed.Value, Strings.T("翻译"))
    }

    ; === AI ===
    AiAssistant(args) {
        if not this._RequireAi()
            return
        promptText := ""
        sendNow := false
        if IsObject(args) and args.Length > 0
            promptText := Trim("" . args[1])
        if IsObject(args) and args.Length > 1 and StrLower("" . args[2]) = "send"
            sendNow := true
        this._EndAiConversation()
        this._CloseAiPopup()
        this._CancelTranslate()
        this._app.popup.Dismiss()
        this._BeginAiAssistant(promptText, sendNow)
    }

    AiMenu(args) {
        if not this._RequireAi()
            return
        actions := this._app.ai.Actions()
        if (actions.Length = 0) {
            this._AiWarn(Strings.T("AI 没有可用动作（设置 → AI）"))
            return
        }
        this._EndAiConversation()
        this._CloseAiPopup()
        this._CancelTranslate()
        this._app.popup.Dismiss()
        this._app.ShowAiMenu(this._RunAiAction.Bind(this))
    }

    AiAction(args) {
        if not this._RequireAi()
            return
        action := this._app.ai.FindAction(args[1])
        if not IsObject(action) {
            this._AiWarn(Format(Strings.T("AI 动作不存在或没有提示词：{}"), args[1]))
            return
        }
        this._RunAiAction(action["Id"])
    }

    AiCustomPrompt(args) {
        if not this._RequireAi()
            return
        this._RunCustomAiPrompt()
    }

    _RequireAi() {
        if this._app.ai.Enabled()
            return true
        if not this._aiNoticeShown {
            this._aiNoticeShown := true
            this._app.reporter.Warn(Strings.T("AI 未启用（设置 → AI）"), "ai")
        }
        return false
    }

    ; The menu keeps focus where it was, so the selection can still be read
    ; after the user has clicked an action.
    _RunAiAction(id) {
        if (id = ActionMenu.PromptId) {
            this._RunCustomAiPrompt()
            return
        }
        action := this._app.ai.FindAction(id)
        if not IsObject(action) {
            this._AiWarn(Format(Strings.T("AI 动作不存在或没有提示词：{}"), id))
            return
        }
        this._EndAiConversation()
        this._CloseAiPopup()
        this._CancelTranslate()
        this._app.popup.Dismiss()

        sourceHwnd := this._ActiveHwnd()
        text := this._CaptureAiText()
        if (text = "")
            return
        this._BeginAiConversation(action, text, sourceHwnd)
    }

    _CaptureAiText() {
        text := this._app.clipboard.GetSelectedText()
        if (Trim(text) = "") {
            if this._app.clipboard.BlockedByPassword
                this._app.reporter.Info(Strings.T("密码框不支持取词"))
            else
                this._app.reporter.Info(Strings.T("没有选中文本"))
            return ""
        }
        return TextUtil.PunctTrim(text)
    }

    _AiMaxInputChars() {
        try limit := Integer(this._app.config.Get("AI", "MaxInputChars"))
        catch
            limit := 4000
        return limit > 0 ? limit : 4000
    }

    _AiPromptContext(promptText, sourceHwnd) {
        limit := this._AiMaxInputChars()
        contextValues := Map()
        if InStr(promptText, "{{app}}", false) {
            appName := ""
            try appName := Trim(this._app.window.ExeOf(sourceHwnd))
            contextValues["app"] := TextUtil.Truncate(appName, limit)
        }
        if InStr(promptText, "{{window}}", false) {
            title := ""
            try title := this._app.window.TitleOf(sourceHwnd)
            contextValues["window"] := TextUtil.Truncate(title, limit)
        }
        if InStr(promptText, "{{clipboard}}", false) {
            clip := ""
            try clip := this._app.clipboard.GetText()
            contextValues["clipboard"] := TextUtil.Truncate(clip, limit)
        }
        return contextValues
    }

    _AiPromptWithContext(promptText, contextValues) {
        if (contextValues.Count = 0)
            return promptText
        ; Replace in one pass so context values (e.g. clipboard text) cannot
        ; inject tokens that get expanded again.
        pattern := "i)\{\{(app|window|clipboard)\}\}"
        resolved := ""
        scanPos := 1
        while (found := RegExMatch(promptText, pattern, &hit, scanPos)) {
            resolved .= SubStr(promptText, scanPos, found - scanPos)
            tokenKey := StrLower(hit[1])
            resolved .= contextValues.Has(tokenKey) ? contextValues[tokenKey] : hit[0]
            scanPos := found + StrLen(hit[0])
        }
        resolved .= SubStr(promptText, scanPos)
        return resolved
    }

    _AiContextPreview(value, limit := 80) {
        text := Trim(RegExReplace(value, "\s+", " "))
        return TextUtil.Truncate(text, limit)
    }

    _AiContextShown(value) {
        return Trim(value) = "" ? Strings.T("（空）") : value
    }

    _AiContextSummaryText(context) {
        parts := []
        if context.Has("app")
            parts.Push(Format(Strings.T("应用：{}"), this._AiContextShown(this._AiContextPreview(context["app"], 80))))
        if context.Has("window")
            parts.Push(Format(Strings.T("窗口：{}"), this._AiContextShown(this._AiContextPreview(context["window"], 80))))
        if context.Has("clipboard") {
            clip := context["clipboard"]
            preview := Trim(clip) = "" ? Strings.T("（空）") : this._AiContextPreview(clip, 80)
            parts.Push(Format(Strings.T("剪贴板（{} 字）："), StrLen(clip)) . preview)
        }
        out := ""
        for part in parts
            out .= (out = "" ? "" : "`n") . part
        return out
    }

    _AiContextConfirmMessage(actionLabel, context) {
        lines := []
        lines.Push(Format(Strings.T("AI 动作「{}」会把以下上下文和选中文本一起发送给 AI 服务："), actionLabel))
        lines.Push("")
        if context.Has("app")
            lines.Push(Format(Strings.T("应用：{}"), this._AiContextShown(context["app"])))
        if context.Has("window")
            lines.Push(Format(Strings.T("窗口：{}"), this._AiContextShown(context["window"])))
        if context.Has("clipboard") {
            clip := context["clipboard"]
            lines.Push(Format(Strings.T("剪贴板（{} 字）："), StrLen(clip)))
            lines.Push(this._AiContextShown(clip))
        }
        lines.Push("")
        lines.Push(Strings.T("确认发送吗？"))
        out := ""
        for line in lines
            out .= (out = "" ? "" : "`n") . line
        return out
    }

    ; The prompt row's input dialog takes focus, so the selection must be read
    ; first, while the menu still leaves focus in the source app.
    _RunCustomAiPrompt() {
        ; The prompt dialog needs ordinary typing; a held or latched Caps layer
        ; suppresses every key, so end the layer before the dialog takes focus.
        this._app.input.ReleaseForInput()
        this._EndAiConversation()
        this._CloseAiPopup()
        this._CancelTranslate()
        this._app.popup.Dismiss()

        sourceHwnd := this._ActiveHwnd()
        text := this._CaptureAiText()
        if (text = "")
            return

        source := text
        this._app.promptDialog.Show((promptText) => this._BeginAiConversation(
            Map("Id", "custom", "Label", Strings.T("自定义"), "Prompt", promptText), source, sourceHwnd))
    }

    _BeginAiConversation(action, text, sourceHwnd := 0) {
        this._EndAiConversation()
        this._CloseAiPopup()
        this._aiConversationId += 1
        this._aiSourceHwnd := sourceHwnd ? sourceHwnd : this._ActiveHwnd()
        ; Resolve context only where the action prompt asks for it; the
        ; clipboard, window title and app name are never sent implicitly.
        resolved := Map()
        for key, value in action
            resolved[key] := value
        contextValues := this._AiPromptContext(action["Prompt"], this._aiSourceHwnd)
        resolved["Prompt"] := this._AiPromptWithContext(action["Prompt"], contextValues)
        this._aiAction := resolved
        this._aiSource := text
        this._aiAssistant := false
        this._aiContextSummary := this._AiContextSummaryText(contextValues)
        this._aiError := ""
        this._SetAiHandlers()
        initial := this._app.ai.NewMessages(resolved, text)
        this._aiMessages := [initial[1]]
        this._aiRequestMessages := []
        this._aiCacheable := true

        cached := this._app.ai.Lookup(resolved, text)
        if (cached != "") {
            this._aiMessages.Push(initial[2], this._AiMessage("assistant", cached))
            this._aiCacheable := false
            this._ShowAiView("ready")
            return
        }

        ; Sending clipboard text is the one context input that deserves a
        ; pre-send check. The prompt itself already contains the same value.
        if (contextValues.Has("clipboard") and Trim(contextValues["clipboard"]) != "") {
            this._app.input.ReleaseForInput()
            if not this._app.ConfirmAiContext(
                this._AiContextConfirmMessage(resolved["Label"], contextValues),
                Strings.T("确认发送上下文"), this._aiSourceHwnd) {
                this._EndAiConversation()
                return
            }
        }

        this._aiRequestMessages := initial
        this._SendAiRequest()
    }

    _BeginAiAssistant(promptText := "", sendImmediately := false) {
        promptText := Trim("" . promptText)
        this._aiConversationId += 1
        this._aiAssistant := true
        this._aiSource := ""
        this._aiSourceHwnd := this._ActiveHwnd()
        this._aiContextSummary := ""
        this._aiAction := Map(
            "Id", "__assistant__",
            "Label", Strings.T("小助手"),
            "Prompt", Strings.T("你是一个通用 AI 助手。请直接、准确、简洁地回答用户的问题，使用用户使用的语言；如果不确定，请说明。"),
            "Model", "", "MaxTokens", "", "Temperature", "", "Favorite", false
        )
        this._aiError := ""
        this._SetAiHandlers()
        this._aiMessages := [this._AiMessage("system", this._aiAction["Prompt"])]
        this._aiRequestMessages := []
        this._aiCacheable := false
        this._app.input.ReleaseForInput()
        if (promptText != "" and sendImmediately) {
            request := this._aiMessages.Clone()
            request.Push(this._AiMessage("user", promptText))
            this._aiRequestMessages := request
            this._SendAiRequest()
        } else {
            this._ShowAiView("ready")
        }
        if IsObject(this._app.aiPopup) {
            if (promptText != "" and not sendImmediately)
                try this._app.aiPopup.PrefillComposer(promptText)
            try this._app.aiPopup.FocusComposer()
        }
    }

    ; Sends the request described by _aiRequestMessages. The confirmed history in
    ; _aiMessages is only advanced after a successful answer, so a failed or
    ; canceled round can be retried or dropped without losing earlier turns.
    _SendAiRequest(isAutoRetry := false) {
        if (this._aiRequestMessages.Length = 0)
            return
        if not isAutoRetry {
            this._app.tasks.Cancel("ai.retry")
            this._aiAutoRetried := false
        }
        built := this._app.ai.Build(this._aiRequestMessages, this._aiAction)
        if not built.Ok {
            this._FailAiRequest(built.Failure.Message)
            return
        }
        if built.Value.PlainHttpWarning and not isAutoRetry
            this._app.reporter.Warn(Strings.T("BaseUrl 使用明文 HTTP，API Key 会以明文发送"), "ai")

        timeout := this._app.config.Get("AI", "Timeout")
        started := this._app.http.BeginPost(built.Value.Url, built.Value.Body, built.Value.Headers, timeout * 1000, built.Value.Proxy)
        if not started.Ok {
            if this._MaybeAutoRetryAi(started.Failure) {
                this._ShowAiView("busy")
                return
            }
            this._FailAiRequest(started.Failure.Message)
            return
        }

        this._aiRequest := started.Value
        this._aiDeadline := A_TickCount + (timeout + 10) * 1000
        this._aiError := ""
        this._ShowAiView("busy")
        this._app.tasks.Every("ai.poll", 80, this._PollAi.Bind(this))
    }

    ; Retry once for failures that the transport marked as transient. The retry
    ; stays in the busy view, keeps the same resolved prompt/context, and can be
    ; stopped or cancelled like any in-flight request.
    _MaybeAutoRetryAi(failureInfo) {
        if (this._aiAutoRetried or not IsObject(failureInfo) or not failureInfo.Retryable)
            return false
        this._aiAutoRetried := true
        this._AbortAiRequest()
        this._app.tasks.After("ai.retry", BuiltinAdapters.AiRetryDelayMs,
            this._AutoRetryAi.Bind(this, this._aiConversationId))
        return true
    }

    _AutoRetryAi(conversationId) {
        if (conversationId != this._aiConversationId or this._aiRequestMessages.Length = 0)
            return
        this._SendAiRequest(true)
    }

    _ContinueAiConversation(conversationId, promptText) {
        if (conversationId != this._aiConversationId)
            return
        promptText := Trim(promptText)
        if (promptText = "")
            return
        if (this._aiError != "" and this._aiRequestMessages.Length > 0) {
            ; A new message after a failure discards that failed round. The
            ; confirmed history, if any, is kept; an initial failure is replaced
            ; by the new text as the first user message.
            this._AbortAiRequest()
            this._aiRequestMessages := []
            this._aiError := ""
            if (this._HasConfirmedAnswer()) {
                if (this._AiUserCount(this._aiMessages) >= this._AiMaxTurns())
                    return
                request := this._aiMessages.Clone()
                request.Push(this._AiMessage("user", promptText))
            } else {
                if (this._aiMessages.Length < 1)
                    return
                request := [this._aiMessages[1]]
                request.Push(this._AiMessage("user", promptText))
                if not this._aiAssistant
                    this._aiSource := promptText
            }
            this._aiRequestMessages := request
            this._aiCacheable := false
            this._SendAiRequest()
            return
        }
        if (this._aiAssistant and this._aiMessages.Length = 1 and this._aiRequestMessages.Length = 0) {
            request := this._aiMessages.Clone()
            request.Push(this._AiMessage("user", promptText))
            this._aiRequestMessages := request
            this._aiCacheable := false
            this._SendAiRequest()
            return
        }
        if not this._CanFollowUp()
            return
        request := this._aiMessages.Clone()
        request.Push(this._AiMessage("user", promptText))
        this._aiRequestMessages := request
        this._aiCacheable := false
        this._SendAiRequest()
    }

    ; Regenerate re-sends the current round without its answer, bypassing the
    ; cache. In an error state the failed request is retried unchanged instead.
    _RegenerateAi() {
        if (this._aiRequestMessages.Length > 0) {
            this._aiError := ""
            this._SendAiRequest()
            return
        }
        if not this._HasConfirmedAnswer()
            return
        request := this._aiMessages.Clone()
        request.Pop()
        this._aiRequestMessages := request
        this._aiCacheable := false
        this._aiError := ""
        this._SendAiRequest()
    }

    _CancelAiPending() {
        this._AbortAiRequest()
        this._aiRequestMessages := []
        this._aiError := ""
        if (this._HasConfirmedAnswer()) {
            this._ShowAiView("ready")
            return
        }
        this._EndAiConversation()
        this._CloseAiPopup()
    }

    _AbortAiRequest() {
        this._app.tasks.Cancel("ai.poll")
        this._app.tasks.Cancel("ai.retry")
        if IsObject(this._aiRequest) {
            try this._aiRequest.Abort()
            this._aiRequest := ""
        }
        this._aiDeadline := 0
    }

    _PollAi() {
        if not IsObject(this._aiRequest) {
            this._app.tasks.Cancel("ai.poll")
            return
        }
        outcome := this._aiRequest.Poll()
        if (outcome.State = "pending") {
            if (A_TickCount < this._aiDeadline)
                return
            if this._MaybeAutoRetryAi(Failure("timeout", Strings.T("AI 请求超时"), "ai", true))
                return
            this._FailAiRequest(Strings.T("AI 请求超时"))
            return
        }

        this._aiRequest := ""
        this._aiDeadline := 0
        this._app.tasks.Cancel("ai.poll")

        if (outcome.State = "error") {
            if this._MaybeAutoRetryAi(outcome.Failure)
                return
            this._FailAiRequest(outcome.Failure.Message)
            return
        }

        parsed := this._app.ai.Parse(outcome.Text)
        if not parsed.Ok {
            this._FailAiRequest(parsed.Failure.Message)
            return
        }
        answer := parsed.Value.Text
        if parsed.Value.Truncated
            answer .= "`n`n" . Strings.T("（已达输出上限，回答可能被截断）")

        messages := this._aiRequestMessages.Clone()
        messages.Push(this._AiMessage("assistant", answer))
        this._aiMessages := messages
        this._aiRequestMessages := []
        if (this._aiCacheable and IsObject(this._aiAction) and this._aiSource != "")
            this._app.ai.Remember(this._aiAction, this._aiSource, answer)
        this._aiCacheable := false
        this._aiError := ""
        this._ShowAiView("ready")
    }

    _EndAiConversation() {
        this._app.tasks.Cancel("ai.poll")
        this._app.tasks.Cancel("ai.retry")
        if IsObject(this._aiRequest) {
            try this._aiRequest.Abort()
            this._aiRequest := ""
        }
        this._aiDeadline := 0
        this._aiConversationId += 1
        this._aiAction := ""
        this._aiSource := ""
        this._aiSourceHwnd := 0
        this._aiAssistant := false
        this._aiContextSummary := ""
        this._aiMessages := []
        this._aiRequestMessages := []
        this._aiCacheable := false
        this._aiError := ""
        this._aiAutoRetried := false
        if IsObject(this._app.aiPopup) {
            this._app.aiPopup.SetOnDismiss("")
            this._app.aiPopup.SetOnCancel("")
            this._app.aiPopup.SetOnFollowUp("")
            this._app.aiPopup.SetOnRegenerate("")
            this._app.aiPopup.SetOnInputRequest("")
        }
    }

    _SetAiHandlers() {
        this._app.aiPopup.SetOnDismiss(this._EndAiConversation.Bind(this))
        this._app.aiPopup.SetOnCancel(this._CancelAiPending.Bind(this))
        this._app.aiPopup.SetOnFollowUp(this._ContinueAiConversation.Bind(this, this._aiConversationId))
        this._app.aiPopup.SetOnRegenerate(this._RegenerateAi.Bind(this))
        this._app.aiPopup.SetRestoreHwnd(this._aiSourceHwnd)
        this._app.aiPopup.SetOnInputRequest(this._ReleaseAiInput.Bind(this))
    }

    _ReleaseAiInput() {
        this._app.input.ReleaseForInput()
    }

    _CloseAiPopup() {
        if IsObject(this._app.aiPopup)
            this._app.aiPopup.Dismiss()
    }

    ; Builds a view from either the confirmed history or the pending request,
    ; then lets the popup render the conversation plus any pending/error block.
    _ShowAiView(status) {
        messages := (status = "ready") ? this._aiMessages : this._aiRequestMessages
        blocks := this._AiBlocksFromMessages(messages)
        users := this._AiUserCount(messages)
        if (this._aiContextSummary != "" and blocks.Length > 0)
            blocks.InsertAt(2, Map("Kind", "context", "Text", this._aiContextSummary))
        if (status = "busy") {
            blocks.Push(Map("Kind", "ai", "Round", users, "Text", "", "Pending", true))
        } else if (status = "error") {
            blocks.Push(Map("Kind", "error", "Text", this._aiError))
        }
        maxTurns := this._AiMaxTurns()
        displayMax := Max(maxTurns, users)
        label := IsObject(this._aiAction) ? this._aiAction["Label"] : ""
        emptyAssistant := this._aiAssistant and (status = "ready") and (users = 0) and (this._aiRequestMessages.Length = 0)
        canFollow := (status = "ready") and this._CanFollowUp()
        if (status = "error")
            canFollow := this._CanRecoverFailed()
        if emptyAssistant
            canFollow := true
        view := Map(
            "Session", this._aiConversationId,
            "Label", label,
            "Round", emptyAssistant ? 0 : Max(1, users),
            "MaxTurns", displayMax,
            "Status", status,
            "CanFollowUp", canFollow,
            "Assistant", this._aiAssistant,
            "Blocks", blocks
        )
        this._app.aiPopup.Show(view)
    }

    _AiBlocksFromMessages(messages) {
        blocks := []
        userIndex := 0
        for message in messages {
            if not IsObject(message) or not message.Has("role") or not message.Has("content")
                continue
            role := message["role"]
            if (role = "user") {
                userIndex += 1
                if this._aiAssistant
                    kind := "ask"
                else
                    kind := (userIndex = 1) ? "source" : "followup"
                blocks.Push(Map("Kind", kind, "Round", userIndex, "Text", message["content"]))
            } else if (role = "assistant") {
                blocks.Push(Map("Kind", "ai", "Round", userIndex, "Text", message["content"]))
            }
        }
        return blocks
    }

    _CanFollowUp() {
        if not this._HasConfirmedAnswer()
            return false
        if (this._aiRequestMessages.Length > 0)
            return false
        return this._AiUserCount(this._aiMessages) < this._AiMaxTurns()
    }

    _CanRecoverFailed() {
        if (this._aiError = "" or this._aiRequestMessages.Length = 0)
            return false
        if not this._HasConfirmedAnswer()
            return true
        return this._AiUserCount(this._aiMessages) < this._AiMaxTurns()
    }

    _HasConfirmedAnswer() {
        return (this._aiMessages.Length > 0
            and this._aiMessages[this._aiMessages.Length]["role"] = "assistant")
    }

    ; Pre-conversation problems are short and belong in a warning toast, not in
    ; a chat window.
    _AiWarn(message) {
        this._EndAiConversation()
        this._CloseAiPopup()
        this._app.reporter.Warn(message, "ai")
    }

    ; Keeps the whole conversation visible after a failed round. The pending
    ; request stays in _aiRequestMessages so Retry can resend it unchanged.
    _FailAiRequest(message) {
        this._AbortAiRequest()
        this._aiError := message
        this._app.reporter.Log("WARN", message, "ai")
        this._ShowAiView("error")
    }

    _AiMessage(role, content) {
        return Map("role", role, "content", content)
    }

    _AiUserCount(messages) {
        count := 0
        for message in messages {
            if IsObject(message) and message.Has("role") and message["role"] = "user"
                count += 1
        }
        return count
    }

    _AiMaxTurns() {
        try turns := Integer(this._app.config.Get("AI", "MaxTurns"))
        catch
            turns := 5
        return Max(1, turns)
    }

    _ActiveHwnd() {
        try return this._app.window.ActiveHwnd()
        catch
            return 0
    }

    ToggleCapsLock(args) {
        this._app.input.ToggleCapsLock()
    }

    ToggleProxy(args) {
        ProxyRegistry.Toggle()
        this._app.reporter.Info(ProxyRegistry.Enabled() ? Strings.T("系统代理已启用") : Strings.T("系统代理已禁用"))
    }

    ToggleSuspend(args) {
        this._app.ToggleSuspend()
    }

    ReloadScript(args) {
        this._app.ReloadScript()
    }

    TestPython(args) {
        code := "import sys`nprint(f'Python {sys.version}')`nprint('Hello from Capslock2!')"
        outcome := this._app.python.Run(code)
        if not outcome.Ok {
            this._app.ReportFailure(outcome.Failure, "python")
            return
        }
        this._app.reporter.Info(outcome.Value != "" ? outcome.Value : Strings.T("没有输出（检查 Python 路径）"))
    }

    ToggleManaged(args) {
        outcome := this._app.managed.Toggle(args[1])
        if not outcome.Ok
            this._app.ReportFailure(outcome.Failure, "managed")
    }

    ManagedPanel(args) {
        this._app.ShowManagedPanel()
    }

    ManagedStatus(args) {
        status := this._app.managed.GetStatus(args[1])
        this._app.reporter.Info(Format(Strings.T("{}：{}（{}）"), args[1], status.State, status.Detail))
    }

    ShowDiagnostics(args) {
        this._app.ShowDiagnostics()
    }
}

RegisterBuiltinAdapters(registry, app) {
    adapters := BuiltinAdapters(app)
    registry.Register("Window", adapters.Window.Bind(adapters), 1, 1, Strings.T("激活或启动 [Switch] 条目"), "Window")
    registry.Register("Palette", adapters.Palette.Bind(adapters), 0, 0, Strings.T("打开 Caps 启动器"), "System")
    registry.Register("PalettePin", adapters.PalettePin.Bind(adapters), 1, 1,
        Strings.T("执行第 N 个当前固定项"), "Launcher")
    registry.Register("Snippet", adapters.Snippet.Bind(adapters), 1, 1,
        Strings.T("直接粘贴文本片段（[Snippet.<ID>]）"), "Launcher")
    registry.Register("LauncherCommand", adapters.LauncherCommand.Bind(adapters), 1, 1,
        Strings.T("直接运行自定义命令（[LauncherCommand.<ID>]）"), "Launcher")
    registry.Register("QWindow", adapters.QWindow.Bind(adapters), 1, 1, Strings.T("切换到快速窗口 N"), "Window")
    registry.Register("QWindowBind", adapters.QWindowBind.Bind(adapters), 1, 1, Strings.T("把当前窗口绑定到 N"), "Window")
    registry.Register("WindowKill", adapters.WindowKill.Bind(adapters), 0, 0, Strings.T("关闭当前窗口"), "Window")
    registry.Register("WindowToggleOnTop", adapters.WindowToggleOnTop.Bind(adapters), 0, 0, Strings.T("切换窗口置顶"), "Window")
    registry.Register("SameWindowSwitch", adapters.SameWindowSwitch.Bind(adapters), 0, 0, Strings.T("在同应用窗口间循环"), "Window")

    registry.Register("TranslateSelected", adapters.TranslateSelected.Bind(adapters), 0, 0, Strings.T("翻译选中的文本"), "Translation")
    registry.Register("AiMenu", adapters.AiMenu.Bind(adapters), 0, 0, Strings.T("打开 AI 动作菜单"), "AI")
    registry.Register("AiAssistant", adapters.AiAssistant.Bind(adapters), 0, 2, Strings.T("打开 AI 小助手"), "AI")
    registry.Register("AiAction", adapters.AiAction.Bind(adapters), 1, 1, Strings.T("直接执行一个 AI 动作"), "AI")
    registry.Register("AiCustomPrompt", adapters.AiCustomPrompt.Bind(adapters), 0, 0, Strings.T("输入自定义提示词并执行 AI"), "AI")

    registry.Register("ToggleCapsLock", adapters.ToggleCapsLock.Bind(adapters), 0, 0, Strings.T("切换 CapsLock 状态"), "System")
    registry.Register("ToggleProxy", adapters.ToggleProxy.Bind(adapters), 0, 0, Strings.T("开关系统代理"), "System")
    registry.Register("ToggleSuspend", adapters.ToggleSuspend.Bind(adapters), 0, 0, Strings.T("暂停或恢复 Capslock2"), "System")
    registry.Register("ReloadScript", adapters.ReloadScript.Bind(adapters), 0, 0, Strings.T("重载脚本和配置"), "System")
    registry.Register("TestPython", adapters.TestPython.Bind(adapters), 0, 0, Strings.T("运行 Python 冒烟测试"), "System")

    registry.Register("ToggleManaged", adapters.ToggleManaged.Bind(adapters), 1, 1, Strings.T("启动或停止 [Managed] 条目"), "Managed")
    registry.Register("ManagedPanel", adapters.ManagedPanel.Bind(adapters), 0, 0, Strings.T("打开后台托管面板"), "Managed")
    registry.Register("ManagedStatus", adapters.ManagedStatus.Bind(adapters), 1, 1, Strings.T("显示后台托管条目状态"), "Managed")

    registry.Register("ShowDiagnostics", adapters.ShowDiagnostics.Bind(adapters), 0, 0, Strings.T("打开诊断面板"), "Diagnostics")

    registry.Register("Send", adapters.SendKey.Bind(adapters), 1, 1, Strings.T("发送按键"), "Built-in")
}
