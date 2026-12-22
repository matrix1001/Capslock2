#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\vendor\json.ahk
#Include ..\..\lib\core\json.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

    Assert.Equal(Json.Stringify("abc"), '"abc"', "plain string is quoted")
    Assert.Equal(Json.Stringify("123"), '"123"', "numeric-looking string stays a string")
    Assert.Equal(Json.Stringify(42), "42", "integer is raw")
    Assert.Equal(Json.Stringify(1.5), "1.5", "float is raw")
    Assert.Equal(Json.Stringify("中文"), '"中文"', "cjk is kept as-is")
    Assert.Equal(Json.Stringify([]), "[]", "empty array")
    Assert.Equal(Json.Stringify(Map()), "{}", "empty map")
    Assert.Equal(Json.Stringify(JsonBoolean(true)), "true", "marked true is a JSON boolean")
    Assert.Equal(Json.Stringify(JsonBoolean(false)), "false", "marked false is a JSON boolean")

    request := Map(
        "model", "deepseek-chat",
        "messages", [
            Map("role", "system", "content", "请把以下内容翻译成中文`n只输出译文"),
            Map("role", "user", "content", "hello `"world`"")
        ],
        "max_tokens", 800,
        "stream", false
    )
    encoded := Json.Stringify(request)
    Assert.Contains(encoded, '"model":"deepseek-chat"', "map key/value encoding")
    Assert.Contains(encoded, '"max_tokens":800', "integer value encoding")
    Assert.Contains(encoded, Chr(92) . Chr(34) . "world", "inner quotes escaped")

    parsed := Json.Parse(encoded)
    Assert.True(parsed.Ok, "stringify output parses: " . encoded)
    if parsed.Ok {
        Assert.Equal(parsed.Value["model"], "deepseek-chat", "round trip model")
        Assert.Equal(parsed.Value["messages"][1]["role"], "system", "round trip nested role")
        Assert.Equal(parsed.Value["messages"][1]["content"], "请把以下内容翻译成中文`n只输出译文", "round trip newline content")
        Assert.Equal(parsed.Value["messages"][2]["content"], "hello `"world`"", "round trip quoted content")
    }

    ; Control characters and backslashes must survive as escapes, not as raw bytes.
    tricky := "tab:`t nl:`n cr:`r quote:`" backslash:" . Chr(92) . " bell:" . Chr(7)
    quoted := Json.Quote(tricky)
    Assert.True(Not InStr(quoted, Chr(9)), "tab is escaped")
    Assert.True(Not InStr(quoted, Chr(10)), "newline is escaped")
    Assert.Contains(quoted, Chr(92) . "u0007", "control char becomes unicode escape")
    reparsed := Json.Parse(quoted)
    Assert.True(reparsed.Ok, "quoted tricky text parses")
    if reparsed.Ok
        Assert.Equal(reparsed.Value, tricky, "tricky text round trip")

    Assert.Done()
}
