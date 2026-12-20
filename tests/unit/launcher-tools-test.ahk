#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

TestLauncherTools()
TestLauncherTools() {
    Assert.Begin()
    Strings.Init("zh")

    ; Chinese financial uppercase amounts.
    Assert.Equal(LauncherTools.RmbUppercase("0"), "零元整", "zero amount")
    Assert.Equal(LauncherTools.RmbUppercase("0.05"), "伍分", "five cents omits a zero yuan")
    Assert.Equal(LauncherTools.RmbUppercase("1234.56"), "壹仟贰佰叁拾肆元伍角陆分", "yuan jiao fen")
    Assert.Equal(LauncherTools.RmbUppercase("1001"), "壹仟零壹元整", "internal zero")
    Assert.Equal(LauncherTools.RmbUppercase("10"), "壹拾元整", "leading ten")
    Assert.Equal(LauncherTools.RmbUppercase("100000001"), "壹亿零壹元整", "hundred million gap")
    Assert.Equal(LauncherTools.RmbUppercase("10010000"), "壹仟零壹万元整", "ten-thousand group zero")
    Assert.Equal(LauncherTools.RmbUppercase("100010001"), "壹亿零壹万零壹元整", "multiple group gaps")
    Assert.Equal(LauncherTools.RmbUppercase("1,234.56元"), "壹仟贰佰叁拾肆元伍角陆分", "commas and yuan marker")
    Assert.Equal(LauncherTools.RmbUppercase("12.345"), "壹拾贰元叁角伍分", "three decimals round up")
    Assert.Equal(LauncherTools.RmbUppercase("1.239"), "壹元贰角肆分", "round to cents")
    Assert.Equal(LauncherTools.RmbUppercase("12.344"), "壹拾贰元叁角肆分", "round down to cents")
    Assert.Equal(LauncherTools.RmbUppercase("0.994"), "玖角玖分", "round below one yuan")
    Assert.Equal(LauncherTools.RmbUppercase("0.995"), "壹元整", "round across one yuan")
    Assert.Equal(LauncherTools.RmbUppercase("0.005"), "壹分", "half cent rounds up")
    Assert.Equal(LauncherTools.RmbUppercase("abc"), "", "non-numbers do not convert")
    Assert.Equal(LauncherTools.RmbUppercase("-1"), "", "negative amounts are rejected")
    Assert.True(LauncherTools.RmbResult("1.239")["Rounded"], "rounded amount is flagged")
    Assert.False(LauncherTools.RmbResult("1.2300")["Rounded"], "trailing zeros are not a rounding change")

    ; Quick items: uppercase, arithmetic and unit conversion.
    items := LauncherTools.QuickItems("1234.56")
    Assert.Equal(items.Length, 1, "numeric input yields an uppercase result")
    Assert.Equal(items[1]["Kind"], "tool", "uppercase result is a tool item")
    Assert.Equal(items[1]["Badge"], "大写", "uppercase badge")
    Assert.Equal(items[1]["Title"], "壹仟贰佰叁拾肆元伍角陆分", "uppercase visible title")
    Assert.Equal(items[1]["CopyText"], items[1]["Title"], "Enter copies the uppercase amount")
    Assert.Equal(items[1]["ExtraCopyActions"][1]["CopyText"],
        "人民币壹仟贰佰叁拾肆元伍角陆分", "alternative copies with the RMB prefix")
    explicit := LauncherTools.QuickItems("大写 12.3")
    Assert.Equal(explicit.Length, 1, "explicit uppercase prefix")
    Assert.Equal(explicit[1]["Title"], "壹拾贰元叁角", "explicit uppercase output")
    Assert.Equal(LauncherTools.QuickItems("RMB 12.3")[1]["Title"], "壹拾贰元叁角", "ASCII uppercase prefix")

    calc := LauncherTools.QuickItems("2+3*4")
    Assert.Equal(calc.Length, 1, "arithmetic yields a calculator result")
    Assert.Equal(calc[1]["Badge"], "计算", "calculator badge")
    Assert.Equal(calc[1]["Title"], "2+3*4 = 14", "operator precedence")
    Assert.Equal(calc[1]["CopyText"], "14", "Enter copies only the value")
    Assert.Equal(LauncherTools.QuickItems("(2+3)*4")[1]["CopyText"], "20", "parentheses")
    Assert.Equal(LauncherTools.QuickItems("0.1+0.2")[1]["CopyText"], "0.3", "decimal noise is hidden")
    Assert.Equal(LauncherTools.QuickItems("sqrt(2)")[1]["CopyText"], "1.41421356237", "sqrt function")
    Assert.Equal(LauncherTools.QuickItems("2^3^2")[1]["CopyText"], "512", "power is right associative")
    Assert.Equal(LauncherTools.QuickItems("-2^2")[1]["CopyText"], "-4", "unary minus and power")
    Assert.Equal(LauncherTools.QuickItems("50%*200")[1]["CopyText"], "100", "percent postfix")
    Assert.Equal(LauncherTools.QuickItems("round(3.14159,2)")[1]["CopyText"], "3.14", "round function")
    Assert.Equal(LauncherTools.QuickItems("1,000/4")[1]["CopyText"], "250", "comma separators")
    Assert.Equal(LauncherTools.QuickItems("坏算式").Length, 0, "invalid expression is ignored")
    Assert.Equal(LauncherTools.QuickItems("1/0").Length, 0, "division by zero is rejected")
    Assert.Equal(LauncherTools.QuickItems("code").Length, 0, "ordinary words do not calculate")

    unit := LauncherTools.QuickItems("10 km to mi")
    Assert.True(IsObject(unit[1]), "unit conversion yields a result")
    Assert.Equal(unit[1]["Badge"], "换算", "conversion badge")
    Assert.Equal(unit[1]["CopyText"], "6.213711922 mi", "distance conversion")
    Assert.Equal(LauncherTools.QuickItems("30 c to f")[1]["CopyText"], "86 °F", "temperature conversion")
    Assert.Equal(LauncherTools.QuickItems("5 gb to mb")[1]["CopyText"], "5120 MB", "data uses 1024")
    Assert.Equal(LauncherTools.QuickItems("1 in to cm")[1]["CopyText"], "2.54 cm", "inch alias")
    Assert.Equal(LauncherTools.QuickItems("2 小时 to 分钟")[1]["CopyText"], "120 min", "Chinese unit aliases")
    Assert.Equal(LauncherTools.QuickItems("10公里转英里")[1]["CopyText"], "6.213711922 mi", "Chinese conversion separator")
    Assert.Equal(LauncherTools.QuickItems("1000 m to km")[1]["CopyText"], "1 km", "same-dimension conversion")
    Assert.Equal(LauncherTools.QuickItems("10 km to kg").Length, 0, "dimension mismatch is rejected")

    ; Web search: explicit prefix only, encoded URLs and configurable templates.
    tmpDir := A_Temp . "\capslock2-launcher-tools-test-" . Random(100000, 999999)
    DirCreate(tmpDir)
    cfg := ConfigStore({Path: tmpDir . "\Settings.ini", Explicit: true}, NullReporter())
    cfg.Load()
    Assert.Equal(cfg.Get("WebSearch", "g"), "https://www.google.com/search?q={}", "default Google template")
    google := LauncherTools.WebSearchItem("g caps lock", cfg)
    Assert.True(IsObject(google), "Google prefix creates a result")
    Assert.Equal(google["Kind"], "direct", "web result uses direct open path")
    Assert.Equal(google["DirectKind"], "websearch", "web result kind")
    Assert.Equal(google["OpenTarget"], "https://www.google.com/search?q=caps%20lock", "search term is URL encoded")
    Assert.Contains(google["Title"], "Google", "provider label appears in title")
    Assert.Equal(LauncherTools.WebSearchItem("g", cfg), "", "prefix without a term is ignored")
    Assert.Equal(LauncherTools.WebSearchItem("zz caps", cfg), "", "unknown prefix is not a web search")
    Assert.Equal(LauncherTools.WebSearchItem("caps lock", cfg), "", "plain text is not a web search")
    Assert.Equal(LauncherTools.WebSearchItem("B baidu test", cfg)["OpenTarget"],
        "https://www.bing.com/search?q=baidu%20test", "case-insensitive prefix")
    Assert.Equal(LauncherTools.WebSearchItem("bd 测试", cfg)["OpenTarget"],
        "https://www.baidu.com/s?wd=%E6%B5%8B%E8%AF%95", "Chinese search term is encoded")
    cfg.Set("WebSearch", "g", "https://example.com/search?q={}")
    Assert.Equal(LauncherTools.WebSearchItem("g custom", cfg)["OpenTarget"],
        "https://example.com/search?q=custom", "web search templates are configurable")
    cfg.Set("WebSearch", "g", "not-a-url-{}")
    Assert.Equal(LauncherTools.WebSearchItem("g custom", cfg), "", "invalid templates are ignored")

    try FileDelete(tmpDir . "\Settings.ini")
    try DirDelete(tmpDir)
    Assert.Done()
}
