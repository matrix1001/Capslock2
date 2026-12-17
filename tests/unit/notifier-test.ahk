#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\ui\ui_theme.ahk
#Include ..\..\lib\ui\ui_placement.ahk
#Include ..\..\lib\ui\ui_text.ahk
#Include ..\..\lib\ui\ui_motion.ahk
#Include ..\..\lib\ui\notify.ahk
#Include ..\lib\assert.ahk

class FakeConfig {
    Level := 1
    Get(section, key) => this.Level
}

class FakeTasks {
    Pending := []
    After(name, delay, fn) {
        this.Pending.Push(fn)
    }
    Every(name, period, fn) {
    }
    Cancel(name) {
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    logPath := A_Temp . "\capslock2-notify-test-" . Random(100000, 999999) . ".log"
    ui := Notifier(logPath, true)
    tasks := FakeTasks()
    ui.SetTasks(tasks)
    config := FakeConfig()
    ui.Configure(config)

    ui.Info("hello")
    Assert.True(ui.ToastCount() > 0, "info toast")

    ui.Warn("careful", "test")
    ui.Warn("careful", "test")
    Assert.Equal(ui.RecentWarnings().Length, 2, "warnings recorded")
    text := FileRead(logPath, "UTF-8")
    Assert.Contains(text, "[WARN] test: careful", "warning logged")

    ui.Error("boom", "unit")
    Assert.Contains(FileRead(logPath, "UTF-8"), "[ERROR] unit: boom", "error logged")
    Assert.Equal(ui.RecentErrors().Length, 1, "error recorded")

    config.Level := 3
    ui.Configure(config)
    before := ui.ToastCount()
    ui.Warn("silent", "test")
    Assert.Equal(ui.ToastCount(), before, "disable level suppresses toast")

    try FileDelete(logPath)

    Assert.Done()
}
