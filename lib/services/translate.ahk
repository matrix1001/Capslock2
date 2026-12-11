; Translation service: request building + response parsing only; the popup is
; UI's job. The async orchestration lives in the adapter so this class stays
; synchronous and easy to test.
class TranslateService {
    static MaxBytes := 500
    ; Reserved in the cache key so adding another provider later does not change
    ; the cache layout or serve one provider's answer for another's.
    static Provider := "mymemory"

    _config := ""
    _http := ""
    _cache := Map()
    ; Map enumeration order is not a recency order, so keep an explicit list:
    ; oldest first, most recent last.
    _order := []

    __New(config, http) {
        this._config := config
        this._http := http
    }

    Configure(config) {
        this._config := config
    }

    ; Normalized language pair shared by Build and the cache key, so a cached
    ; hit can never disagree with the request that would have been sent.
    _Languages() {
        src := this._config.Get("Trans", "SourceLanguage")
        dst := this._config.Get("Trans", "TargetLanguage")
        if (src = "auto")
            src := "en"
        if (dst = "zh")
            dst := "zh-CN"
        return {Source: src, Target: dst}
    }

    _CacheLimit() {
        try limit := Integer(this._config.Get("Trans", "CacheSize"))
        catch
            limit := 50
        return limit < 0 ? 0 : limit
    }

    _CacheKey(source) {
        pair := this._Languages()
        return TranslateService.Provider . "|" . pair.Source . "|" . pair.Target . "|" . Trim(source)
    }

    ; In-memory LRU; nothing is written to disk because the source is
    ; user-selected text. Callers only Remember() successful translations.
    Lookup(source) {
        limit := this._CacheLimit()
        if (limit = 0)
            return ""
        key := this._CacheKey(source)
        if not this._cache.Has(key)
            return ""
        text := this._cache[key]
        this._Touch(key)
        return text
    }

    Remember(source, translated) {
        limit := this._CacheLimit()
        if (limit = 0 or translated = "")
            return
        key := this._CacheKey(source)
        if this._cache.Has(key)
            this._cache.Delete(key)
        this._cache[key] := translated
        this._Touch(key)
        while (this._order.Length > limit) {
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

    ; Returns Result{Url, Headers, Proxy}. Splitting this out lets the adapter
    ; start an async request without doing config/URL work on every poll.
    Build(source) {
        text := Trim(source)
        if (text = "")
            return Result.FailWith("empty", Strings.T("没有可翻译的内容"), "translate")
        if ((StrPut(text, "UTF-8") - 1) > TranslateService.MaxBytes)
            return Result.FailWith("too_long", Strings.T("选中的文本太长（MyMemory 上限 ") . TranslateService.MaxBytes . Strings.T(" 个 UTF-8 字节）"), "translate")

        pair := this._Languages()
        src := pair.Source
        dst := pair.Target

        url := "https://api.mymemory.translated.net/get?q=" . TextUtil.UriEncode(text)
            . "&langpair=" . TextUtil.UriEncode(src) . "%7C" . TextUtil.UriEncode(dst)
        apiKey := this._config.Get("Trans", "MyMemoryKey")
        if (apiKey != "")
            url .= (InStr(apiKey, "@") ? "&de=" : "&key=") . TextUtil.UriEncode(apiKey)

        headers := Map("User-Agent", "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36")
        return Result.Success({Url: url, Headers: headers, Proxy: this._config.Get("Basic", "Proxy")})
    }

    Parse(body) {
        parsed := Json.Parse(body)
        if not parsed.Ok
            return Result.Fail(parsed.Failure)
        data := parsed.Value
        if not IsObject(data)
            return Result.FailWith("parse", Strings.T("无法解析翻译响应"), "translate")

        status := 200
        if data.Has("responseStatus")
            try status := Integer(data["responseStatus"])
        if (status != 200)
            return Result.FailWith("api_limit", Strings.T("翻译接口返回状态 ") . status, "translate")

        translated := ""
        if data.Has("responseData") and IsObject(data["responseData"]) and data["responseData"].Has("translatedText")
            translated := data["responseData"]["translatedText"]
        if (translated = "")
            return Result.FailWith("empty", Strings.T("翻译结果为空"), "translate")
        if InStr(translated, "MYMEMORY WARNING")
            return Result.FailWith("api_limit", Strings.T("MyMemory 配额已用完"), "translate")

        return Result.Success(translated)
    }

    Translate(source) {
        built := this.Build(source)
        if not built.Ok
            return built
        response := this._http.Get(built.Value.Url, built.Value.Headers, 15000, built.Value.Proxy)
        if not response.Ok
            return response
        return this.Parse(response.Value)
    }
}
