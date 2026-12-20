#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\text.ahk
#Include ..\..\lib\services\python.ahk
#Include ..\lib\assert.ahk

class FakeConfig {
    Values := Map()
    __New(values) {
        this.Values := values
    }
    Get(section, key) {
        return this.Values.Has(key) ? this.Values[key] : ""
    }
}

class FakeProcess {
    Mode := "ok"
    Body := ""
    ExitCode := 0
    LastCommand := ""
    RunBounded(command, timeout, options := "Hide") {
        this.LastCommand := command
        if (this.Mode = "timeout")
            return Result.FailWith("timeout", "Command timed out", command)
        if (this.Mode = "timeout_unconfirmed" or this.Mode = "timeout_killed") {
            timedOut := Result.FailWith("timeout", "Command timed out", command)
            timedOut.Failure.Terminated := (this.Mode = "timeout_killed")
            return timedOut
        }
        if RegExMatch(command, '"([^"]+\.bat)"', &m) {
            bat := FileRead(m[1], "UTF-8")
            if RegExMatch(bat, '> "([^"]+)"', &n)
                FileAppend(this.Body, n[1], "UTF-8")
            if RegExMatch(bat, '%ERRORLEVEL% > "([^"]+)"', &c)
                FileAppend(String(this.ExitCode), c[1], "UTF-8")
        }
        return Result.Success(1)
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    service := PythonService(FakeConfig(Map("Python", "")), FakeProcess())
    res := service.Run("print(1)")
    Assert.Equal(res.Failure.Code, "not_configured", "python not configured")

    values := Map("Python", "C:\Python\python.exe", "PythonTimeout", 5)
    proc := FakeProcess()
    proc.Body := "hello`n"
    service := PythonService(FakeConfig(values), proc)
    res := service.Run("print('hello')")
    Assert.True(res.Ok, "python run succeeds")
    Assert.Equal(res.Value, "hello", "python output trimmed")

    proc := FakeProcess()
    proc.Mode := "timeout"
    service := PythonService(FakeConfig(values), proc)
    res := service.Run("while True: pass")
    Assert.Equal(res.Failure.Code, "timeout", "python timeout passthrough")

    proc := FakeProcess()
    proc.Body := "0123456789"
    service := PythonService(FakeConfig(values), proc)
    res := service.Run("print(1)", 6)
    Assert.Equal(res.Value, "012...", "python output truncated")

    ; Runaway output: the service reads only maxOutput+1 characters, so the
    ; result stays capped without loading the whole temp file.
    big := "x"
    while (StrLen(big) < 200000)
        big .= big
    proc := FakeProcess()
    proc.Body := SubStr(big, 1, 200000)
    service := PythonService(FakeConfig(values), proc)
    res := service.Run("print('x' * 200000)")
    Assert.True(res.Ok, "large output still succeeds")
    Assert.Equal(StrLen(res.Value), 65536, "large output capped at maxOutput")
    Assert.Equal(SubStr(res.Value, -3), "...", "large output keeps the truncation marker")

    proc := FakeProcess()
    proc.ExitCode := 3
    proc.Body := "Traceback: boom"
    service := PythonService(FakeConfig(values), proc)
    res := service.Run("raise RuntimeError('boom')")
    Assert.False(res.Ok, "python non-zero exit fails")
    Assert.Equal(res.Failure.Code, "failed", "python failure code")
    Assert.Contains(res.Failure.Message, "退出码 3", "python exit code in message")

    ; Temp files may only be removed after the process tree is confirmed dead.
    proc := FakeProcess()
    proc.Mode := "timeout_unconfirmed"
    service := PythonService(FakeConfig(values), proc)
    res := service.Run("while True: pass")
    Assert.Equal(res.Failure.Code, "timeout", "unconfirmed timeout still reports timeout")
    Assert.True(RegExMatch(proc.LastCommand, '"([^"]+\.bat)"', &batMatch), "timeout command names temp bat")
    batPath := batMatch[1]
    pyPath := RegExReplace(batPath, "\.bat$", ".py")
    Assert.True(FileExist(batPath), "temp bat kept while termination is unconfirmed")
    Assert.True(FileExist(pyPath), "temp py kept while termination is unconfirmed")
    try FileDelete(batPath)
    try FileDelete(pyPath)

    proc := FakeProcess()
    proc.Mode := "timeout_killed"
    service := PythonService(FakeConfig(values), proc)
    res := service.Run("while True: pass")
    Assert.Equal(res.Failure.Code, "timeout", "confirmed-kill timeout reports timeout")
    Assert.True(RegExMatch(proc.LastCommand, '"([^"]+\.bat)"', &batMatch), "killed timeout command names temp bat")
    batPath := batMatch[1]
    pyPath := RegExReplace(batPath, "\.bat$", ".py")
    Assert.False(FileExist(batPath), "temp bat removed after confirmed termination")
    Assert.False(FileExist(pyPath), "temp py removed after confirmed termination")

    Assert.Done()
}
