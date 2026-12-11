#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\platform\system.ahk
#Include ..\..\lib\services\managed.ahk
#Include ..\lib\assert.ahk

class FakeConfig {
    Entries := []
    GetManagedEntries() => this.Entries
}

class FakeTasks {
    Pending := []
    Once(fn, delay := 0) {
        this.Pending.Push(fn)
    }
    Run() {
        pending := this.Pending
        this.Pending := []
        for fn in pending
            fn.Call()
    }
    Every(name, period, fn) {
    }
    Cancel(name) {
    }
}

class QuietReporter {
    Warn(msg, context := "") {
    }
}

class FakeProcess {
    Started := []
    Running := 0
    RunHidden(command) {
        this.Started.Push(command)
        this.Running := 1
    }
    Exists(name) => this.Running
    WaitForExit(name, timeoutSec) => true
    Kill(name) {
        this.Running := 0
    }
    KillTree(pid) {
    }
}

MakeProcessEntry(name, processName, startCommand) {
    return Map(
        "Name", name, "Kind", "process",
        "Process", processName, "Task", "", "Service", "",
        "StartCommand", startCommand, "StopCommand", "", "OpenUI", "",
        "State", "Unknown", "Detail", ""
    )
}

MakeServiceEntry(name, serviceName) {
    return Map(
        "Name", name, "Kind", "service",
        "Process", "", "Task", "", "Service", serviceName,
        "StartCommand", "", "StopCommand", "", "OpenUI", "",
        "State", "Unknown", "Detail", ""
    )
}

TestMain()
TestMain() {
    Assert.Begin()

    config := FakeConfig()
    config.Entries := [MakeServiceEntry("Probe", "Schedule")]
    manager := ManagedService(config, ProcessService(), QuietReporter(), FakeTasks())
    status := manager.GetStatus("Probe")
    Assert.True(status.State = "Running" or status.State = "Stopped", "Schedule service probed")
    Assert.True(status.Detail != "", "service detail present")

    config2 := FakeConfig()
    config2.Entries := [MakeServiceEntry("Missing", "__capslock2_no_such_service__")]
    manager2 := ManagedService(config2, ProcessService(), QuietReporter(), FakeTasks())
    missing := manager2.GetStatus("Missing")
    Assert.Equal(missing.State, "Error", "missing service is an error")
    Assert.True(InStr(missing.Detail, "未找到") or InStr(missing.Detail, "not found") or InStr(missing.Detail, "找不到"), "missing service detail")

    taskEntry := Map(
        "Name", "MissingTask", "Kind", "task",
        "Process", "", "Task", "__capslock2_no_such_task__", "Service", "",
        "StartCommand", "", "StopCommand", "", "OpenUI", "",
        "State", "Unknown", "Detail", ""
    )
    config3 := FakeConfig()
    config3.Entries := [taskEntry]
    manager3 := ManagedService(config3, ProcessService(), QuietReporter(), FakeTasks())
    taskMissing := manager3.GetStatus("MissingTask")
    Assert.Equal(taskMissing.State, "Error", "missing task is an error")
    Assert.True(InStr(taskMissing.Detail, "Not found") or InStr(taskMissing.Detail, "0x80070002") or InStr(taskMissing.Detail, "0x80070003") or InStr(taskMissing.Detail, "找不到"), "missing task detail: " . taskMissing.Detail)

    processEntry := Map(
        "Name", "MissingProcess", "Kind", "process",
        "Process", "__capslock2_no_such_process__", "Task", "", "Service", "",
        "StartCommand", "", "StopCommand", "", "OpenUI", "",
        "State", "Unknown", "Detail", ""
    )
    config4 := FakeConfig()
    config4.Entries := [processEntry]
    manager4 := ManagedService(config4, ProcessService(), QuietReporter(), FakeTasks())
    counts := manager4.Counts()
    Assert.Equal(counts["Total"], 1, "managed total count")
    Assert.Equal(counts["Running"], 0, "managed running count")
    Assert.Equal(counts["Startable"], 1, "managed startable count")
    Assert.Equal(counts["Stoppable"], 0, "managed stoppable count")

    ; A config reload while an action is in flight must keep the lock and write
    ; the result into the reloaded entry (regression: pending was cleared, so a
    ; second Start spawned the process twice and stole the new action's lock).
    config5 := FakeConfig()
    config5.Entries := [MakeProcessEntry("App", "app.exe", "start.exe")]
    tasks := FakeTasks()
    process := FakeProcess()
    manager5 := ManagedService(config5, process, QuietReporter(), tasks)
    Assert.True(manager5.Start("App").Ok, "process start queued")
    Assert.Equal(manager5.GetEntries()[1]["State"], "StartPending", "queued entry is pending")

    config5.Entries := [MakeProcessEntry("App", "app.exe", "start.exe")]
    manager5.Reload()
    Assert.Equal(manager5.GetEntries()[1]["State"], "StartPending", "reload keeps the action in flight")
    Assert.Equal(manager5.Start("App").Failure.Code, "busy", "reload keeps the pending lock")

    tasks.Run()
    Assert.Equal(process.Started.Length, 1, "no duplicate spawn after a reload")
    Assert.Equal(manager5.GetEntries()[1]["State"], "Running", "result written to the reloaded entry")
    Assert.Equal(manager5.Start("App").Value, "noop", "finished entry is no longer busy")

    ; sc.exe exit codes must reach the failure taxonomy instead of a generic
    ; "started, then stopped": 5 access denied, 1060 not found, 1072 disabled.
    Assert.True(ManagedService.ServiceExitResult(0, "", "svc").Ok, "sc exit 0 is success")
    denied := ManagedService.ServiceExitResult(5, "Access is denied.", "svc")
    Assert.Equal(denied.Failure.Code, "access_denied", "sc exit 5 maps to access_denied")
    Assert.True(InStr(denied.Failure.Message, "Access is denied") > 0, "sc output is included")
    Assert.Equal(ManagedService.ServiceExitResult(1060, "", "svc").Failure.Code, "not_found", "sc 1060 maps to not_found")
    Assert.Equal(ManagedService.ServiceExitResult(1072, "", "svc").Failure.Code, "disabled", "sc 1072 maps to disabled")

    Assert.Done()
}
