#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\services\managed.ahk
#Include ..\lib\assert.ahk

class FakeConfig {
    Entries := []
    GetManagedEntries() => this.Entries
}

class FakeProcess {
    Running := false
    Starts := 0
    Kills := 0
    Exists(name) {
        return this.Running ? 1234 : 0
    }
    RunHidden(command) {
        this.Starts += 1
        this.Running := true
    }
    Kill(name) {
        this.Kills += 1
        this.Running := false
    }
    WaitForExit(name, timeout) {
        return true
    }
    RunElevated(command) {
        return 4321
    }
    KillTree(pid) {
    }
}

class FakeTasks {
    Pending := []
    Once(fn, delay := 0) {
        this.Pending.Push(fn)
    }
    Run() {
        list := this.Pending
        this.Pending := []
        for fn in list
            fn.Call()
    }
}

class Counter {
    Value := 0
    Hit(*) {
        this.Value += 1
    }
}

class QuietReporter {
    Warnings := []
    Debug(msg) {
    }
    Info(msg) {
    }
    Warn(msg, context := "") {
        this.Warnings.Push(msg)
    }
    Error(msg, context := "") {
    }
}

MakeEntry(name, kind) {
    return Map(
        "Name", name, "Kind", kind,
        "Process", "probe.exe", "Task", "", "Service", "",
        "StartCommand", "probe.exe", "StopCommand", "", "OpenUI", "",
        "State", "Unknown", "Detail", ""
    )
}

TestMain()
TestMain() {
    Assert.Begin()

    config := FakeConfig()
    config.Entries := [MakeEntry("Probe", "process")]
    process := FakeProcess()
    tasks := FakeTasks()
    sink := QuietReporter()
    hits := Counter()
    service := ManagedService(config, process, sink, tasks)
    service.SetOnChanged(ObjBindMethod(hits, "Hit"))

    Assert.Equal(service.GetStatus("Probe").State, "Stopped", "initial state")
    Assert.Equal(service.Snapshot().Length, 1, "snapshot size")

    res := service.Start("Probe")
    Assert.True(res.Ok, "start queued")
    Assert.Equal(service.GetStatus("Probe").State, "StartPending", "pending state")
    res := service.Start("Probe")
    Assert.Equal(res.Failure.Code, "busy", "second action rejected")

    tasks.Run()
    Assert.Equal(service.GetStatus("Probe").State, "Running", "started state")
    Assert.Equal(process.Starts, 1, "start command called")

    res := service.Stop("Probe")
    Assert.True(res.Ok, "stop queued")
    tasks.Run()
    Assert.Equal(service.GetStatus("Probe").State, "Stopped", "stopped state")
    Assert.Equal(process.Kills, 1, "kill called")
    Assert.True(hits.Value >= 4, "state changes reported")

    bad := MakeEntry("Bad", "nonsense")
    config.Entries := [bad]
    service.Reload()
    Assert.Equal(service.GetStatus("Bad").State, "Error", "invalid kind")

    Assert.Equal(service._MapWin32(5).Code, "access_denied", "win32 access denied")
    Assert.Equal(service._MapWin32(1060).Code, "not_found", "win32 not found")
    Assert.Equal(service._MapWin32(1072).Code, "disabled", "win32 disabled")
    Assert.Equal(service._MapError(Error("0x80070005 denied")).Code, "access_denied", "com access denied")

    Assert.Done()
}
