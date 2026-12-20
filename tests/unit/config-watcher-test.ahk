#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\services\config_watcher.ahk
#Include ..\lib\assert.ahk

class FakeConfig {
    _path := ""
    _settings := 1
    _scripts := 1
    __New(path) {
        this._path := path
    }
    Path() => this._path
    Get(section, key) {
        if (key = "SettingMonitor")
            return this._settings
        if (key = "ScriptMonitor")
            return this._scripts
        return ""
    }
}

class Counter {
    Calls := 0
    Hit(*) {
        this.Calls += 1
    }
}

class FakeTasks {
    events := Map()
    Every(name, period, fn) {
        this.events[name] := fn
    }
    Cancel(name) {
        this.events.Delete(name)
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    dir := A_Temp . "\capslock2-watch-test-" . Random(100000, 999999)
    DirCreate(dir)
    cfgPath := dir . "\Settings.ini"
    FileAppend("[Basic]`n", cfgPath, "UTF-8")

    settingsCounter := Counter()
    scriptCounter := Counter()
    tasks := FakeTasks()
    watcher := ConfigWatcher(
        FakeConfig(cfgPath),
        tasks,
        () => settingsCounter.Hit(),
        () => scriptCounter.Hit(),
        [dir],
        ""
    )
    FileAppend("# old`n", dir . "\existing.ahk", "UTF-8")
    watcher.Start()
    Assert.Equal(tasks.events.Count, 2, "two watch tasks started")

    watcher.Poll()
    Assert.Equal(settingsCounter.Calls, 0, "baseline does not fire")
    Assert.Equal(scriptCounter.Calls, 0, "script baseline does not fire")

    ; Each timer owns one source; sharing Poll() would run both checks twice
    ; per tick.
    Sleep(1100)
    FileAppend("Admin=0`n", cfgPath, "UTF-8")
    tasks.events["config.watch"].Call()
    Assert.Equal(settingsCounter.Calls, 1, "config timer fires settings")
    Assert.Equal(scriptCounter.Calls, 0, "config timer does not scan scripts")

    tasks.events["config.watch"].Call()
    Assert.Equal(settingsCounter.Calls, 1, "config change does not repeat")

    FileAppend("Admin=1`n", cfgPath, "UTF-8")
    ; The app calls Touch after saving, so mirror that order. Calling Touch
    ; before the write only worked when both landed in the same FileGetTime
    ; second, which made this assertion flaky around second boundaries.
    watcher.Touch()
    tasks.events["config.watch"].Call()
    Assert.Equal(settingsCounter.Calls, 1, "Touch suppresses the save echo")

    Sleep(1100)
    FileAppend("# changed`n", dir . "\new.ahk", "UTF-8")
    tasks.events["script.watch"].Call()
    Assert.Equal(scriptCounter.Calls, 1, "script timer fires scripts")
    Assert.Equal(settingsCounter.Calls, 1, "script timer does not read config")

    watcher.Poll()
    Assert.Equal(scriptCounter.Calls, 1, "Poll still checks both without repeating")

    ; Scripts use the native 100ns write time plus size, so a same-size rewrite
    ; in the same second is still a change.
    WriteText(dir . "\new.ahk", "# CHANGED`n")
    tasks.events["script.watch"].Call()
    Assert.Equal(scriptCounter.Calls, 2, "rapid same-size script edit detected")

    ; A rapid same-size rewrite can keep FileGetTime's second and the size
    ; identical. The content fingerprint must still see the new bytes.
    WriteText(cfgPath, "[Basic]`nAdmin=1`nExtra=abc`n")
    watcher.Touch()
    tasks.events["config.watch"].Call()
    Assert.Equal(settingsCounter.Calls, 1, "touched baseline for rapid edit")
    WriteText(cfgPath, "[Basic]`nAdmin=1`nExtra=xyz`n")
    tasks.events["config.watch"].Call()
    Assert.Equal(settingsCounter.Calls, 2, "rapid same-size config edit detected")
    tasks.events["config.watch"].Call()
    Assert.Equal(settingsCounter.Calls, 2, "rapid edit does not fire again")

    watcher.Stop()
    Assert.Equal(tasks.events.Count, 0, "watch tasks cancelled")

    try FileDelete(cfgPath)
    try FileDelete(dir . "\new.ahk")
    try FileDelete(dir . "\existing.ahk")
    try DirDelete(dir)

    Assert.Done()
}

WriteText(path, text) {
    handle := FileOpen(path, "w", "UTF-8-RAW")
    handle.Write(text)
    handle.Close()
}
