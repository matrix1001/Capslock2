class HttpClient {
    Get(url, headers := "", timeoutMs := 5000, proxyMode := "") {
        proxy := HttpClient.ResolveProxy(proxyMode)
        try {
            request := ComObject("WinHttp.WinHttpRequest.5.1")
            request.Open("GET", url, false)
            request.SetTimeouts(5000, timeoutMs, timeoutMs, timeoutMs * 3)
            if proxy != ""
                request.SetProxy(2, proxy)
            if IsObject(headers)
                for name, value in headers
                    request.SetRequestHeader(name, value)
            request.Send()
        } catch as e {
            return Result.Fail(HttpClient.MapError(e))
        }

        outcome := HttpClient.ReadResponse(request)
        return outcome.State = "done" ? Result.Success(outcome.Text) : Result.Fail(outcome.Failure)
    }

    ; Starts a non-blocking request. AHK has no threads, so the hook stays
    ; responsive only while the caller polls this request from a TaskHost timer.
    BeginGet(url, headers := "", timeoutMs := 5000, proxyMode := "") {
        proxy := HttpClient.ResolveProxy(proxyMode)
        try {
            request := ComObject("WinHttp.WinHttpRequest.5.1")
            request.Open("GET", url, true)
            request.SetTimeouts(5000, timeoutMs, timeoutMs, timeoutMs)
            if proxy != ""
                request.SetProxy(2, proxy)
            if IsObject(headers)
                for name, value in headers
                    request.SetRequestHeader(name, value)
            request.Send()
        } catch as e {
            return Result.Fail(HttpClient.MapError(e))
        }
        return Result.Success(HttpRequest(request))
    }

    ; Shared status/body decoding for sync and async requests. Returns
    ; {State: "done"|"error", Text, Failure}.
    static ReadResponse(request) {
        try status := request.Status
        catch as e
            return {State: "error", Text: "", Failure: HttpClient.MapError(e)}
        if (status = 429)
            return {State: "error", Text: "", Failure: Failure("api_limit", "HTTP 429 (rate limit)", "http")}
        if (status < 200 or status >= 300)
            return {State: "error", Text: "", Failure: Failure("http_status", "HTTP " . status, "http")}
        try text := request.ResponseText
        catch as e
            return {State: "error", Text: "", Failure: HttpClient.MapError(e)}
        return {State: "done", Text: text, Failure: ""}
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
            return Failure("timeout", message, "http")
        if InStr(text, "0x80072ee7") or InStr(text, "0x800c0005")
            return Failure("network", message, "http")
        if InStr(text, "0x80072efd") or InStr(text, "0x80072f8f")
            return Failure("network", message, "http")
        return Failure("network", message, "http")
    }
}

; Non-blocking WinHttp request holder. Poll() is cheap and safe to call from a
; timer; it never waits for the network.
class HttpRequest {
    _request := ""
    _aborted := false

    __New(request) {
        this._request := request
    }

    Abort() {
        this._aborted := true
        try this._request.Abort()
    }

    ; Returns {State: "pending"|"done"|"error", Text, Failure}.
    Poll() {
        if this._aborted
            return {State: "error", Text: "", Failure: Failure("cancelled", "Request cancelled", "http")}
        ; WinHttpRequest does not expose ReadyState through AHK's COM wrapper,
        ; but WaitForResponse(0) is a non-blocking "is it done?" check.
        try ready := this._request.WaitForResponse(0)
        catch as e {
            ; E_PENDING means "not ready yet" in some WinHttp builds; it is
            ; not a network failure.
            if InStr(StrLower(e.Message), "0x8000000a")
                return {State: "pending", Text: "", Failure: ""}
            return {State: "error", Text: "", Failure: HttpClient.MapError(e)}
        }
        if not ready
            return {State: "pending", Text: "", Failure: ""}
        return HttpClient.ReadResponse(this._request)
    }
}
