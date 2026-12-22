class HttpClient {
    ; WinHttpRequestOption_SecureProtocols = 9 (WinHttpRequestOption enum);
    ; WINHTTP_FLAG_SECURE_PROTOCOL_TLS1_2 = 0x800.
    static Tls12Option := 9
    static Tls12Flag := 0x800

    Get(url, headers := "", timeoutMs := 5000, proxyMode := "") {
        started := HttpClient._Send("GET", url, "", headers, timeoutMs, proxyMode, false)
        if (not started.Ok and HttpClient.IsTlsError(started.Failure.Message))
            started := HttpClient._Send("GET", url, "", headers, timeoutMs, proxyMode, false, true)
        if not started.Ok
            return started
        outcome := HttpClient.ReadResponse(started.Value)
        return outcome.State = "done" ? Result.Success(outcome.Text) : Result.Fail(outcome.Failure)
    }

    ; Starts a non-blocking request. AHK has no threads, so the hook stays
    ; responsive only while the caller polls this request from a TaskHost timer.
    BeginGet(url, headers := "", timeoutMs := 5000, proxyMode := "") {
        return HttpClient._Begin("GET", url, "", headers, timeoutMs, proxyMode)
    }

    ; Synchronous POST. The body is always a string and is always sent as UTF-8
    ; bytes: WinHTTP would otherwise pick an encoding from the header and mangle
    ; non-ASCII prompts.
    Post(url, body, headers := "", timeoutMs := 15000, proxyMode := "") {
        started := HttpClient._Send("POST", url, body, headers, timeoutMs, proxyMode, false)
        if (not started.Ok and HttpClient.IsTlsError(started.Failure.Message))
            started := HttpClient._Send("POST", url, body, headers, timeoutMs, proxyMode, false, true)
        if not started.Ok
            return started
        outcome := HttpClient.ReadResponse(started.Value)
        return outcome.State = "done" ? Result.Success(outcome.Text) : Result.Fail(outcome.Failure)
    }

    BeginPost(url, body, headers := "", timeoutMs := 15000, proxyMode := "") {
        return HttpClient._Begin("POST", url, body, headers, timeoutMs, proxyMode)
    }

    ; Async POST with an already-built raw body Buffer. DeepSeek OCR takes a
    ; multipart/form-data upload, which must stay byte-for-byte intact.
    BeginPostBytes(url, body, headers := "", timeoutMs := 15000, proxyMode := "") {
        return HttpClient._Begin("POST", url, body, headers, timeoutMs, proxyMode)
    }

    ; Native WinHTTP async request used for AI streaming. The COM WinHttpRequest
    ; buffers small responses until about 8 KB, so it cannot show token-level
    ; progress; this path reads each callback chunk as it arrives.
    BeginPostStream(url, body, headers := "", timeoutMs := 15000, proxyMode := "") {
        parts := HttpClient.ParseHttpUrl(url)
        if not parts.Ok
            return parts
        try request := WinHttpStreamRequest(parts.Value, body, headers, timeoutMs, proxyMode)
        catch as e {
            code := 0
            try code := Integer(e.Extra)
            if (code)
                return Result.Fail(HttpClient.MapWinHttpError(code))
            return Result.Fail(Failure("network", e.Message, "http", true))
        }
        return Result.Success(request)
    }

    ; Start an async request, retrying once with TLS 1.2 if the handshake
    ; already failed synchronously. A handshake failure surfacing later from
    ; WaitForResponse is retried by HttpRequest with the same TLS 1.2 fallback.
    static _Begin(method, url, body, headers, timeoutMs, proxyMode) {
        usedTls12 := false
        started := HttpClient._Send(method, url, body, headers, timeoutMs, proxyMode, true)
        if (not started.Ok and HttpClient.IsTlsError(started.Failure.Message)) {
            usedTls12 := true
            started := HttpClient._Send(method, url, body, headers, timeoutMs, proxyMode, true, true)
        }
        if not started.Ok
            return started
        if usedTls12
            return Result.Success(HttpRequest(started.Value))
        retryTls12 := () => HttpClient._Send(method, url, body, headers, timeoutMs, proxyMode, true, true)
        return Result.Success(HttpRequest(started.Value, retryTls12))
    }

    ; Shared COM setup for GET and POST. Returns Result{WinHttpRequest}.
    ; tls12Only additionally pins the handshake to TLS 1.2 as a defensive
    ; retry when WinHTTP reports a secure-channel failure on some networks.
    static _Send(method, url, body, headers, timeoutMs, proxyMode, async, tls12Only := false) {
        proxy := HttpClient.ResolveProxy(proxyMode)
        try {
            request := ComObject("WinHttp.WinHttpRequest.5.1")
            request.Open(method, url, async)
            request.SetTimeouts(5000, timeoutMs, timeoutMs, timeoutMs * 3)
            if tls12Only
                try request.Option[HttpClient.Tls12Option] := HttpClient.Tls12Flag
                catch {
                }
            if proxy != ""
                request.SetProxy(2, proxy)
            if IsObject(headers)
                for name, value in headers
                    request.SetRequestHeader(name, value)
            if (method = "POST") {
                if IsObject(body) and body.HasProp("Size") and body.HasProp("Ptr")
                    request.Send(HttpClient.ByteArrayFromBuffer(body))
                else
                    request.Send(HttpClient.Utf8Bytes(body))
            } else {
                request.Send()
            }
        } catch as e {
            return Result.Fail(HttpClient.MapError(e))
        }
        return Result.Success(request)
    }

    ; Shared status/body decoding for sync and async requests. Returns
    ; {State: "done"|"error", Text, Status, Failure}.
    static ReadResponse(request) {
        try status := Integer(request.Status)
        catch as e
            return {State: "error", Text: "", Status: 0, Failure: HttpClient.MapError(e)}
        statusFailure := HttpClient.StatusFailure(status)
        if IsObject(statusFailure) {
            text := ""
            try text := HttpClient.BodyText(request)
            catch {
            }
            detail := HttpClient.ErrorDetail(text)
            extendedFailure := statusFailure
            if (detail != "")
                extendedFailure := Failure(statusFailure.Code,
                    statusFailure.Message . " — " . detail,
                    statusFailure.Context, statusFailure.Retryable)
            return {State: "error", Text: text, Status: status, Failure: extendedFailure}
        }
        try text := HttpClient.BodyText(request)
        catch as e
            return {State: "error", Text: "", Status: status, Failure: HttpClient.MapError(e)}
        return {State: "done", Text: text, Status: status, Failure: ""}
    }

    static StatusFailure(status) {
        if (status = 401 or status = 403)
            return Failure("auth", "HTTP " . status, "http")
        if (status = 429)
            return Failure("api_limit", "HTTP 429 (rate limit)", "http", true)
        if (status < 200 or status >= 300)
            return Failure("http_status", "HTTP " . status, "http",
                status = 408 or status = 425 or status >= 500)
        return ""
    }

    ; Extract a short provider message from a JSON error response. Plain-text
    ; error bodies are kept when short; HTML and huge bodies are ignored.
    static ErrorDetail(bodyText) {
        raw := Trim(bodyText)
        if (raw = "" or SubStr(raw, 1, 1) = "<")
            return ""
        parsed := Json.Parse(raw)
        if parsed.Ok and IsObject(parsed.Value) and (parsed.Value is Map) {
            data := parsed.Value
            errorValue := ""
            if data.Has("error")
                errorValue := data["error"]
            else if data.Has("message")
                errorValue := data["message"]
            else if data.Has("detail")
                errorValue := data["detail"]
            else
                return ""
            if IsObject(errorValue) {
                if (errorValue is Map) and errorValue.Has("message")
                    raw := errorValue["message"] . ""
                else
                    raw := Json.Stringify(errorValue)
            } else {
                raw := errorValue . ""
            }
            raw := Trim(raw)
        }
        if (raw = "" or StrLen(raw) > 600)
            return ""
        return StrLen(raw) > 300 ? SubStr(raw, 1, 300) : raw
    }

    static ParseHttpUrl(url) {
        if not RegExMatch(Trim(url), "i)^(https?)://(\[[^\]]+\]|[^/:?#]+)(?::(\d+))?([^#]*)(?:#.*)?$", &m)
            return Result.FailWith("bad_url", "Invalid HTTP URL", "http")
        scheme := StrLower(m[1])
        host := m[2]
        if (SubStr(host, 1, 1) = "[")
            host := SubStr(host, 2, StrLen(host) - 2)
        port := m[3] != "" ? Integer(m[3]) : (scheme = "https" ? 443 : 80)
        if (host = "" or port < 1 or port > 65535)
            return Result.FailWith("bad_url", "Invalid HTTP URL", "http")
        path := m[4]
        if (path = "")
            path := "/"
        else if (SubStr(path, 1, 1) != "/")
            path := "/" . path
        return Result.Success(Map(
            "Scheme", scheme, "Host", host, "Port", port, "Path", path,
            "Secure", scheme = "https"
        ))
    }

    static MapWinHttpError(code) {
        if (code = 12002)
            return Failure("timeout", Strings.T("AI 请求超时"), "http", true)
        if (code = 12017)
            return Failure("cancelled", "Request cancelled", "http")
        return Failure("network", Format(Strings.T("网络请求失败（WinHTTP {}）"), code), "http", true)
    }

    ; ResponseText decodes according to the charset in the Content-Type header,
    ; and falls back to the ANSI code page when there is none. OpenAI-compatible
    ; servers send "application/json" without a charset, so a Chinese reply came
    ; back as Latin-1 mojibake in testing. JSON is UTF-8 by spec: decode the raw
    ; bytes ourselves and only fall back to ResponseText when they are missing.
    static BodyText(request) {
        try {
            bytes := request.ResponseBody
            if IsObject(bytes) {
                length := bytes.MaxIndex() + 1
                if (length <= 0)
                    return ""
                rawBuffer := Buffer(length + 1, 0)
                loop length
                    NumPut("UChar", bytes[A_Index - 1], rawBuffer, A_Index - 1)
                return StrGet(rawBuffer, "UTF-8")
            }
        } catch {
        }
        return request.ResponseText
    }

    ; VT_UI1 SAFEARRAY for WinHTTP's Send(). Passing a string lets WinHTTP pick
    ; the encoding, which drops or mangles non-ASCII JSON bodies.
    static Utf8Bytes(text) {
        byteLength := StrPut(text, "UTF-8") - 1
        if (byteLength < 1)
            byteLength := 0
        rawBuffer := Buffer(Max(byteLength, 1), 0)
        StrPut(text, rawBuffer, "UTF-8")
        bytes := ComObjArray(0x11, byteLength)
        loop byteLength
            bytes[A_Index - 1] := NumGet(rawBuffer, A_Index - 1, "UChar")
        return bytes
    }

    ; VT_UI1 SAFEARRAY from a raw Buffer without per-byte COM calls.
    static ByteArrayFromBuffer(body) {
        bytes := ComObjArray(0x11, body.Size)
        sa := ComObjValue(bytes)
        data := 0
        if DllCall("oleaut32\SafeArrayAccessData", "Ptr", sa, "Ptr*", &data, "Int") != 0
            throw Error("SafeArrayAccessData failed")
        DllCall("kernel32\RtlMoveMemory", "Ptr", data, "Ptr", body.Ptr, "UPtr", body.Size)
        DllCall("oleaut32\SafeArrayUnaccessData", "Ptr", sa, "Int")
        return bytes
    }

    static ResolveProxy(mode) {
        if (mode = "force")
            return ProxyRegistry.Server()
        if (mode = "system" and ProxyRegistry.Enabled())
            return ProxyRegistry.Server()
        return ""
    }

    static MapError(err) {
        message := err.Message
        text := StrLower(message)
        if InStr(text, "timeout") or InStr(text, "0x80072ee2")
            return Failure("timeout", message, "http", true)
        if InStr(text, "0x80072ee7") or InStr(text, "0x800c0005")
            return Failure("network", message, "http", true)
        if InStr(text, "0x80072efd") or InStr(text, "0x80072f8f")
            return Failure("network", message, "http", true)
        return Failure("network", message, "http", true)
    }

    ; Secure-channel handshake failures (plus the older connection-failure
    ; codes that the same TLS workaround is known to clear). These are
    ; candidates for one TLS 1.2 retry; timeouts and DNS errors are not.
    static IsTlsError(message) {
        text := StrLower(message)
        if InStr(text, "secure channel")
            return true
        for code in ["80072f7d", "80072f8f", "80072f99", "80072efe", "80072efd", "8009030e"] {
            if InStr(text, code)
                return true
        }
        return false
    }
}

; Non-blocking WinHttp request holder. Poll() is cheap and safe to call from a
; timer; it never waits for the network.
class HttpRequest {
    _request := ""
    _retry := ""
    _retried := false
    _aborted := false

    __New(request, retry := "") {
        this._request := request
        this._retry := retry
    }

    Abort() {
        this._aborted := true
        try this._request.Abort()
    }

    ; Returns {State: "pending"|"done"|"error", Text, Status, Failure}.
    Poll() {
        if this._aborted
            return {State: "error", Text: "", Status: 0, Failure: Failure("cancelled", "Request cancelled", "http")}
        ; WinHttpRequest does not expose ReadyState through AHK's COM wrapper,
        ; but WaitForResponse(0) is a non-blocking "is it done?" check.
        try ready := this._request.WaitForResponse(0)
        catch as e {
            ; E_PENDING means "not ready yet" in some WinHttp builds; it is
            ; not a network failure.
            if InStr(StrLower(e.Message), "0x8000000a")
                return {State: "pending", Text: "", Status: 0, Failure: ""}
            if HttpClient.IsTlsError(e.Message) {
                fallback := this._TryTlsFallback()
                if IsObject(fallback)
                    return fallback
            }
            return {State: "error", Text: "", Status: 0, Failure: HttpClient.MapError(e)}
        }
        if not ready
            return {State: "pending", Text: "", Status: 0, Failure: ""}
        outcome := HttpClient.ReadResponse(this._request)
        if (outcome.State = "error" and HttpClient.IsTlsError(outcome.Failure.Message)) {
            fallback := this._TryTlsFallback()
            if IsObject(fallback)
                return fallback
        }
        return outcome
    }

    ; One retry with the handshake pinned to TLS 1.2. Returns a pending/error
    ; outcome object when a retry was attempted, or "" when none applies.
    _TryTlsFallback() {
        if this._retried or not IsObject(this._retry)
            return ""
        this._retried := true
        started := this._retry.Call()
        if started.Ok {
            this._request := started.Value
            return {State: "pending", Text: "", Status: 0, Failure: ""}
        }
        return {State: "error", Text: "", Status: 0, Failure: started.Failure}
    }
}

; Streaming POST over native WinHTTP. The status callback only records tiny
; state flags and byte counts; all AHK-side data handling and buffer copying
; happens on the script thread when Poll() is called by TaskHost.
class WinHttpStreamRequest {
    static CallbackMask := 0x00400000 | 0x00020000 | 0x00040000 | 0x00080000 | 0x00200000
    static _eventCode := 0
    static _eventMessage := 0
    static _eventHwnd := 0
    static _eventSendMessage := 0
    static _byId := Map()
    static _nextId := 0
    static _retiredContexts := []

    _session := 0
    _connect := 0
    _request := 0
    _eventContext := ""
    _eventId := 0
    _bodyBuffer := ""
    _readBuffer := ""
    _sendDone := false
    _receiveRequested := false
    _headersReady := false
    _headersChecked := false
    _dataReady := false
    _available := 0
    _readOutstanding := false
    _readDone := false
    _readLen := 0
    _errorCode := 0
    _status := 0
    _chunks := []
    _finishedState := ""
    _terminalFailure := ""
    _lastError := 0
    _httpFailure := ""

    __New(parts, body, headers, timeoutMs, proxyMode) {
        try {
            this._Open(parts, body, headers, timeoutMs, proxyMode)
        } catch as e {
            this._ReleaseHandles()
            throw e
        }
    }

    _Open(parts, body, headers, timeoutMs, proxyMode) {
        WinHttpStreamRequest._EnsureEventBridge()
        agent := "Capslock2"
        headerText := ""
        if IsObject(headers) {
            for name, headerValue in headers {
                if (StrLower(name) = "user-agent")
                    agent := headerValue
                else
                    headerText .= name . ": " . headerValue . "`r`n"
            }
        }
        proxy := HttpClient.ResolveProxy(proxyMode)
        if proxy != ""
            this._session := DllCall("winhttp\WinHttpOpen", "WStr", agent, "UInt", 3,
                "WStr", proxy, "Ptr", 0, "UInt", 0x10000000, "Ptr")
        else
            this._session := DllCall("winhttp\WinHttpOpen", "WStr", agent, "UInt", 0,
                "Ptr", 0, "Ptr", 0, "UInt", 0x10000000, "Ptr")
        if not this._session
            throw Error("WinHTTP open failed", -1, A_LastError)
        if DllCall("winhttp\WinHttpSetStatusCallback", "Ptr", this._session,
            "Ptr", WinHttpStreamRequest._eventCode.Ptr, "UInt", WinHttpStreamRequest.CallbackMask, "Ptr", 0, "Ptr") = -1
            throw Error("WinHTTP status callback failed", -1, A_LastError)
        this._connect := DllCall("winhttp\WinHttpConnect", "Ptr", this._session,
            "WStr", parts["Host"], "UShort", parts["Port"], "UInt", 0, "Ptr")
        if not this._connect
            throw Error("WinHTTP connect failed", -1, A_LastError)
        flags := parts["Secure"] ? 0x800000 : 0
        this._request := DllCall("winhttp\WinHttpOpenRequest", "Ptr", this._connect,
            "WStr", "POST", "WStr", parts["Path"], "Ptr", 0, "Ptr", 0, "Ptr", 0,
            "UInt", flags, "Ptr")
        if not this._request
            throw Error("WinHTTP request open failed", -1, A_LastError)
        DllCall("winhttp\WinHttpSetTimeouts", "Ptr", this._request,
            "Int", 5000, "Int", timeoutMs, "Int", timeoutMs, "Int", timeoutMs * 3)
        bodyLength := StrPut(body, "UTF-8") - 1
        this._bodyBuffer := Buffer(Max(bodyLength, 1), 0)
        if bodyLength > 0
            StrPut(body, this._bodyBuffer, "UTF-8")
        WinHttpStreamRequest._nextId += 1
        this._eventId := WinHttpStreamRequest._nextId
        this._eventContext := Buffer(4 * A_PtrSize, 0)
        NumPut("UPtr", this._eventId, this._eventContext, 0)
        NumPut("Ptr", WinHttpStreamRequest._eventHwnd, this._eventContext, A_PtrSize)
        NumPut("Ptr", WinHttpStreamRequest._eventSendMessage, this._eventContext, 2 * A_PtrSize)
        NumPut("UInt", WinHttpStreamRequest._eventMessage, this._eventContext, 3 * A_PtrSize)
        WinHttpStreamRequest._byId[this._eventId] := this
        sent := DllCall("winhttp\WinHttpSendRequest", "Ptr", this._request,
            "WStr", headerText, "Int", -1, "Ptr", this._bodyBuffer.Ptr,
            "UInt", bodyLength, "UInt", bodyLength, "Ptr", this._eventContext.Ptr, "Int")
        sendError := A_LastError
        if not sent and sendError != 997
            throw Error("WinHTTP send failed", -1, sendError)
    }

    static _EnsureEventBridge() {
        if IsObject(WinHttpStreamRequest._eventCode)
            return
        hwnd := A_ScriptHwnd
        if not hwnd
            throw Error("WinHTTP event bridge has no script window")
        pSendMessage := DllCall("GetProcAddress", "Ptr",
            DllCall("GetModuleHandleW", "WStr", "user32", "Ptr"), "AStr", "SendMessageW", "Ptr")
        if not pSendMessage
            throw Error("WinHTTP event bridge has no SendMessageW")
        messageId := DllCall("RegisterWindowMessageW", "WStr", "Capslock2.WinHttpStreamEvent", "UInt")
        if not messageId
            throw Error("WinHTTP event bridge message registration failed")
        eventCode := WinHttpStreamRequest._BuildEventCode()
        OnMessage(messageId, WinHttpStreamMessage, 1)
        WinHttpStreamRequest._eventCode := eventCode
        WinHttpStreamRequest._eventMessage := messageId
        WinHttpStreamRequest._eventHwnd := hwnd
        WinHttpStreamRequest._eventSendMessage := pSendMessage
    }

    ; Based on the x64 WinHttpSetStatusCallback -> SendMessageW bridge used by
    ; WebSocket.ahk. The original machine code forwards only READ_COMPLETE; the
    ; immediate patches below forward every selected status and pass its number
    ; as lParam. No AutoHotkey object is accessed on a WinHTTP worker thread.
    static _BuildEventCode() {
        encoded := "SIPsSEyL0kGB+AAACAB0CUGB+AAAAAR1MEiLAotSGEyJTCQwRTPJQYH4AAAIAEiJTCQoSYtKCEyNRCQgQQ+UwUiJRCQgQf9SEEiDxEjD"
        size := 0
        if not DllCall("crypt32\CryptStringToBinary", "Str", encoded, "UInt", 0, "UInt", 1,
            "Ptr", 0, "UInt*", &size, "Ptr", 0, "Ptr", 0)
            throw Error("WinHTTP event bridge decode failed")
        eventCode := Buffer(size, 0)
        if not DllCall("crypt32\CryptStringToBinary", "Str", encoded, "UInt", 0, "UInt", 1,
            "Ptr", eventCode.Ptr, "UInt*", &size, "Ptr", 0, "Ptr", 0)
            throw Error("WinHTTP event bridge decode failed")
        if (size != 78 or NumGet(eventCode, 7, "UChar") != 0x41
            or NumGet(eventCode, 36, "UChar") != 0x45 or NumGet(eventCode, 60, "UChar") != 0x41)
            throw Error("WinHTTP event bridge code mismatch")
        ; Preserve the fifth callback argument (information length) as
        ; param[3] of the SendMessageW payload.
        for byte in [0x48, 0x8B, 0x44, 0x24, 0x70, 0x48, 0x89, 0x44, 0x24, 0x38]
            NumPut("UChar", byte, eventCode, 6 + A_Index)
        loop 8
            NumPut("UChar", 0x90, eventCode, 16 + A_Index)
        NumPut("UChar", 0x45, eventCode, 36)
        NumPut("UChar", 0x89, eventCode, 37)
        NumPut("UChar", 0xC1, eventCode, 38)
        loop 7
            NumPut("UChar", 0x90, eventCode, 38 + A_Index)
        loop 4
            NumPut("UChar", 0x90, eventCode, 59 + A_Index)
        oldProtect := 0
        if not DllCall("kernel32\VirtualProtect", "Ptr", eventCode.Ptr, "UPtr", size,
            "UInt", 0x40, "UInt*", &oldProtect)
            throw Error("WinHTTP event bridge protect failed")
        return eventCode
    }

    static _OnEvent(wParam, lParam, msg, hwnd) {
        if (wParam = 0)
            return 0
        try {
            id := NumGet(wParam, 0, "UPtr")
            if WinHttpStreamRequest._byId.Has(id) {
                info := NumGet(wParam, 2 * A_PtrSize, "Ptr")
                infoLength := NumGet(wParam, 3 * A_PtrSize, "UInt")
                WinHttpStreamRequest._byId[id]._HandleStatus(Integer(lParam), info, infoLength)
            }
        }
        return 0
    }

    _HandleStatus(status, info, infoLength) {
        if (status = 0x00400000) {
            this._sendDone := true
        } else if (status = 0x00020000) {
            this._headersReady := true
        } else if (status = 0x00040000) {
            this._available := info ? NumGet(info, "UInt") : 0
            this._dataReady := true
        } else if (status = 0x00080000) {
            this._readLen := infoLength
            this._readDone := true
        } else if (status = 0x00200000) {
            code := info ? NumGet(info, A_PtrSize, "UInt") : 0
            this._errorCode := code ? code : 1
        }
    }

    Poll() {
        if (this._finishedState != "")
            return this._TerminalOutcome()
        if (this._errorCode)
            return this._FinishWith("error", HttpClient.MapWinHttpError(this._errorCode))
        if (this._sendDone and not this._receiveRequested) {
            this._receiveRequested := true
            received := DllCall("winhttp\WinHttpReceiveResponse", "Ptr", this._request, "Ptr", 0, "Int")
            receiveError := A_LastError
            if not received and receiveError != 997
                return this._FinishWith("error", HttpClient.MapWinHttpError(receiveError))
        }
        if (this._headersReady and not this._headersChecked) {
            this._headersChecked := true
            statusBuffer := Buffer(4, 0)
            statusLength := 4
            queried := DllCall("winhttp\WinHttpQueryHeaders", "Ptr", this._request,
                "UInt", 0x20000000 | 19, "Ptr", 0, "Ptr", statusBuffer.Ptr,
                "UInt*", &statusLength, "Ptr", 0, "Int")
            if not queried
                return this._FinishWith("error", HttpClient.MapWinHttpError(A_LastError))
            this._status := NumGet(statusBuffer, "UInt")
            statusFailure := HttpClient.StatusFailure(this._status)
            if IsObject(statusFailure)
                this._httpFailure := statusFailure
            if not this._QueryAvailable()
                return this._FinishWith("error", HttpClient.MapWinHttpError(this._lastError))
        }
        if (this._errorCode)
            return this._FinishWith("error", HttpClient.MapWinHttpError(this._errorCode))
        if (this._dataReady and not this._readOutstanding) {
            this._dataReady := false
            if (this._available <= 0)
                return this._FinishWith("done")
            this._readOutstanding := true
            this._readDone := false
            this._readBuffer := Buffer(this._available + 1, 0)
            read := DllCall("winhttp\WinHttpReadData", "Ptr", this._request,
                "Ptr", this._readBuffer.Ptr, "UInt", this._available, "Ptr", 0, "Int")
            readError := A_LastError
            if not read and readError != 997
                return this._FinishWith("error", HttpClient.MapWinHttpError(readError))
        }
        if (this._errorCode)
            return this._FinishWith("error", HttpClient.MapWinHttpError(this._errorCode))
        if (this._readOutstanding and this._readDone) {
            this._readOutstanding := false
            this._readDone := false
            bytes := this._readLen
            if (bytes > 0) {
                copy := Buffer(bytes + 1, 0)
                DllCall("kernel32\RtlMoveMemory", "Ptr", copy.Ptr, "Ptr", this._readBuffer.Ptr, "UPtr", bytes)
                this._chunks.Push({Data: copy, Length: bytes})
            }
            this._readBuffer := ""
            if (bytes <= 0)
                return this._FinishWith("done")
            if not this._QueryAvailable()
                return this._FinishWith("error", HttpClient.MapWinHttpError(this._lastError))
        }
        if (this._errorCode)
            return this._FinishWith("error", HttpClient.MapWinHttpError(this._errorCode))
        return {State: "pending", Chunks: this._TakeChunks(), Status: this._status, Failure: ""}
    }

    _QueryAvailable() {
        available := DllCall("winhttp\WinHttpQueryDataAvailable", "Ptr", this._request, "Ptr", 0, "Int")
        this._lastError := A_LastError
        return available or this._lastError = 997
    }

    _TakeChunks() {
        chunks := this._chunks
        this._chunks := []
        return chunks
    }

    _FinishWith(state, failureInfo := "") {
        if (this._finishedState != "")
            return this._TerminalOutcome()
        if (state = "done" and IsObject(this._httpFailure)) {
            bodyText := ""
            for chunk in this._chunks
                bodyText .= StrGet(chunk.Data.Ptr, chunk.Length, "UTF-8")
            detail := HttpClient.ErrorDetail(bodyText)
            stateFailure := this._httpFailure
            if (detail != "")
                stateFailure := Failure(stateFailure.Code,
                    stateFailure.Message . " — " . detail,
                    stateFailure.Context, stateFailure.Retryable)
            state := "error"
            failureInfo := stateFailure
        }
        this._finishedState := state
        this._terminalFailure := failureInfo
        chunks := this._TakeChunks()
        this._ReleaseHandles()
        return {State: state, Chunks: chunks, Status: this._status, Failure: failureInfo}
    }

    _TerminalOutcome() {
        if (this._finishedState = "done")
            return {State: "done", Chunks: this._TakeChunks(), Status: this._status, Failure: ""}
        if (this._finishedState = "error")
            return {State: "error", Chunks: this._TakeChunks(), Status: this._status, Failure: this._terminalFailure}
        return {State: "error", Chunks: this._TakeChunks(), Status: this._status,
            Failure: Failure("cancelled", "Request cancelled", "http")}
    }

    _ReleaseHandles() {
        for handle in [this._request, this._connect, this._session] {
            if handle
                try DllCall("winhttp\WinHttpCloseHandle", "Ptr", handle)
        }
        this._request := 0
        this._connect := 0
        this._session := 0
        if (this._eventId) {
            WinHttpStreamRequest._byId.Delete(this._eventId)
            if IsObject(this._eventContext)
                WinHttpStreamRequest._retiredContexts.Push(this._eventContext)
            this._eventContext := ""
            this._eventId := 0
        }
        this._bodyBuffer := ""
        this._readBuffer := ""
    }

    Abort() {
        if (this._finishedState != "")
            return
        this._finishedState := "cancelled"
        this._ReleaseHandles()
    }

    __Delete() {
        this._ReleaseHandles()
    }
}

WinHttpStreamMessage(wParam, lParam, msg, hwnd) {
    return WinHttpStreamRequest._OnEvent(wParam, lParam, msg, hwnd)
}
