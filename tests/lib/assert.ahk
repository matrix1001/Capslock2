; Tiny assertion helper for tests/unit and tests/integration.
class Assert {
    static Failed := 0
    static LogPath := ""

    static _Path() {
        if (Assert.LogPath = "")
            Assert.LogPath := A_ScriptDir . "\" . A_ScriptName . ".result.txt"
        return Assert.LogPath
    }

    static Begin() {
        Assert.Failed := 0
        try FileDelete(Assert._Path())
        FileAppend("RUN " . A_ScriptName . "`n", Assert._Path(), "UTF-8")
    }

    static _Fail(msg) {
        Assert.Failed += 1
        FileAppend("FAIL " . msg . "`n", Assert._Path(), "UTF-8")
    }

    static True(condition, msg) {
        if not condition
            Assert._Fail(msg)
    }

    static False(condition, msg) {
        if condition
            Assert._Fail(msg)
    }

    static Equal(actual, expected, msg) {
        if (actual != expected)
            Assert._Fail(msg . ": expected [" . expected . "] got [" . actual . "]")
    }

    static Contains(haystack, needle, msg) {
        if not InStr(haystack, needle)
            Assert._Fail(msg . ": missing [" . needle . "] in [" . haystack . "]")
    }

    static Note(msg) {
        FileAppend("NOTE " . msg . "`n", Assert._Path(), "UTF-8")
    }

    static Done() {
        if (Assert.Failed = 0)
            FileAppend("DONE`n", Assert._Path(), "UTF-8")
        else
            FileAppend("FAILED " . Assert.Failed . "`n", Assert._Path(), "UTF-8")
        ExitApp(Assert.Failed = 0 ? 0 : 1)
    }
}
