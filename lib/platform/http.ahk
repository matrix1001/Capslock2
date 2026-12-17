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
            if (method = "POST")
                request.Send(HttpClient.Utf8Bytes(body))
            else
                request.Send()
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
        if (status = 401 or status = 403)
            return {State: "error", Text: "", Status: status, Failure: Failure("auth", "HTTP " . status, "http")}
        if (status = 429)
            return {State: "error", Text: "", Status: status, Failure: Failure("api_limit", "HTTP 429 (rate limit)", "http", true)}
        if (status < 200 or status >= 300)
            return {State: "error", Text: "", Status: status, Failure: Failure("http_status", "HTTP " . status, "http",
                status = 408 or status = 425 or status >= 500)}
        try text := HttpClient.BodyText(request)
        catch as e
            return {State: "error", Text: "", Status: status, Failure: HttpClient.MapError(e)}
        return {State: "done", Text: text, Status: status, Failure: ""}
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
