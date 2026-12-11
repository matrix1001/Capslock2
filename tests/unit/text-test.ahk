#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\text.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

    cjk := Chr(0x4F60) . Chr(0x597D)
    Assert.Equal(TextUtil.UriEncode(cjk . " world&x=1"), "%E4%BD%A0%E5%A5%BD%20world%26x%3D1", "uri encode CJK and reserved chars")
    Assert.Equal(TextUtil.UriEncode(""), "", "uri encode empty")
    Assert.Equal(TextUtil.PunctTrim("hello!"), "hello", "punct trim")
    Assert.Equal(TextUtil.Truncate("abcdef", 5), "ab...", "truncate")
    Assert.Equal(TextUtil.Truncate("abc", 5), "abc", "truncate short")

    Assert.Done()
}