#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\text.ahk
#Include ..\..\lib\core\json.ahk
#Include ..\..\lib\vendor\json.ahk
#Include ..\..\lib\services\translate.ahk
#Include ..\lib\assert.ahk

class FakeConfig {
    Values := Map()
    __New(values) {
        this.Values := values
    }
    Get(section, key) {
        if this.Values.Has(section . "." . key)
            return this.Values[section . "." . key]
        return ""
    }
}

class FakeHttp {
    Body := ""
    Failure := ""
    LastUrl := ""
    __New(body := "", failure := "") {
        this.Body := body
        this.Failure := failure
    }
    Get(url, headers := "", timeout := 0, proxy := "") {
        this.LastUrl := url
        if (this.Failure != "")
            return Result.FailWith(this.Failure, "fake failure", "http")
        return Result.Success(this.Body)
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    values := Map("Trans.SourceLanguage", "en", "Trans.TargetLanguage", "zh-CN", "Trans.MyMemoryKey", "", "Basic.Proxy", "")
    body := "{`"responseData`":{`"translatedText`":`"\u4F60\u597D`"},`"responseStatus`":200}"
    http := FakeHttp(body)
    service := TranslateService(FakeConfig(values), http)
    res := service.Translate("hello world")
    Assert.True(res.Ok, "translation succeeds")
    Assert.Equal(res.Value, Chr(0x4F60) . Chr(0x597D), "translated text")
    Assert.Contains(http.LastUrl, "langpair=en%7Czh-CN", "language pair in url")
    Assert.Contains(http.LastUrl, "q=hello%20world", "query encoded")

    http := FakeHttp("{`"responseData`":{`"translatedText`":`"x`"},`"responseStatus`":403}")
    service := TranslateService(FakeConfig(values), http)
    res := service.Translate("hello")
    Assert.False(res.Ok, "api status fails")
    Assert.Equal(res.Failure.Code, "api_limit", "api status code")

    http := FakeHttp("{`"responseData`":{`"translatedText`":`"MYMEMORY WARNING: quota`"},`"responseStatus`":200}")
    service := TranslateService(FakeConfig(values), http)
    res := service.Translate("hello")
    Assert.Equal(res.Failure.Code, "api_limit", "quota warning")

    http := FakeHttp("{`"responseData`":{`"translatedText`":`"`"},`"responseStatus`":200}")
    service := TranslateService(FakeConfig(values), http)
    res := service.Translate("hello")
    Assert.Equal(res.Failure.Code, "empty", "empty translation")

    http := FakeHttp("", "timeout")
    service := TranslateService(FakeConfig(values), http)
    res := service.Translate("hello")
    Assert.Equal(res.Failure.Code, "timeout", "http failure passthrough")

    http := FakeHttp("not json")
    service := TranslateService(FakeConfig(values), http)
    res := service.Translate("hello")
    Assert.Equal(res.Failure.Code, "parse", "invalid json")

    ; Request building is separate from the network so the adapter can start
    ; an async request without duplicating URL/config logic.
    service := TranslateService(FakeConfig(values), FakeHttp(body))
    built := service.Build("hello world")
    Assert.True(built.Ok, "build request")
    Assert.Contains(built.Value.Url, "langpair=en%7Czh-CN", "build language pair")
    Assert.Contains(built.Value.Url, "q=hello%20world", "build query encoded")

    long := ""
    loop 501
        long .= "a"
    built := service.Build(long)
    Assert.False(built.Ok, "too-long selection rejected")
    Assert.Equal(built.Failure.Code, "too_long", "too-long code")

    ; MyMemory's limit is 500 UTF-8 bytes, not 500 characters.
    longCjk := ""
    loop 167
        longCjk .= Chr(0x4F60)
    built := service.Build(longCjk)
    Assert.Equal(built.Failure.Code, "too_long", "CJK byte limit")

    built := service.Build("   ")
    Assert.Equal(built.Failure.Code, "empty", "blank selection rejected")

    ; Parse is the shared response path for sync and async requests.
    parsed := service.Parse(body)
    Assert.True(parsed.Ok, "parse response")
    Assert.Equal(parsed.Value, Chr(0x4F60) . Chr(0x597D), "parse text")

    ; Cache: memory-only LRU keyed by provider + language pair + trimmed text.
    cachedValues := Map(
        "Trans.SourceLanguage", "en", "Trans.TargetLanguage", "zh-CN",
        "Trans.MyMemoryKey", "", "Basic.Proxy", "", "Trans.CacheSize", 2
    )
    service := TranslateService(FakeConfig(cachedValues), FakeHttp(body))
    Assert.Equal(service.Lookup("hello"), "", "cache miss")
    service.Remember("hello", Chr(0x4F60) . Chr(0x597D))
    Assert.Equal(service.Lookup("  hello  "), Chr(0x4F60) . Chr(0x597D), "cache hit trims the source")
    service.Remember("a", "A")
    service.Remember("b", "B")
    Assert.Equal(service.Lookup("hello"), "", "LRU evicted the oldest entry")
    Assert.Equal(service.Lookup("b"), "B", "newest entry survives")
    service.Remember("hello", "x")
    cachedValues["Trans.TargetLanguage"] := "ja"
    Assert.Equal(service.Lookup("hello"), "", "language change misses the cache")
    cachedValues["Trans.TargetLanguage"] := "zh-CN"
    Assert.Equal(service.Cached(), 2, "cache keeps the configured number of entries")

    offValues := Map(
        "Trans.SourceLanguage", "en", "Trans.TargetLanguage", "zh-CN",
        "Trans.MyMemoryKey", "", "Basic.Proxy", "", "Trans.CacheSize", 0
    )
    service := TranslateService(FakeConfig(offValues), FakeHttp(body))
    service.Remember("hello", "x")
    Assert.Equal(service.Lookup("hello"), "", "cache size 0 disables caching")

    Assert.Done()
}
