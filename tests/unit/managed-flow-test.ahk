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
        list := this.Pending
        this.Pending := []
        for fn in list
            fn.Call()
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

MakeEntry(processName, command) {
    return Map(
        "Name", "Probe", "Kind", "process",
        "Process", processName, "Task", "", "Service", "",
        "StartCommand", command, "StopCommand", "", "OpenUI", "",
        "State", "Unknown", "Detail", ""
    )
}

TestMain()
TestMain() {
    Assert.Begin()

    dir := A_Temp . "\capslock2-managed-flow-" . Random(100000, 999999)
    DirCreate(dir)
    exeName := "capslock2_probe_" . Random(100000, 999999) . ".exe"
    exePath := dir . "\" . exeName
    FileCopy("C:\Windows\System32\ping.exe", exePath)

    config := FakeConfig()
    config.Entries := [MakeEntry(exeName, '"' . exePath . '" 127.0.0.1 -n 30')]
    tasks := FakeTasks()
    sink := QuietReporter()
    manager := ManagedService(config, ProcessService(), sink, tasks)

    Assert.Equal(manager.GetStatus("Probe").State, "Stopped", "initial stopped")

    started := manager.Start("Probe")
    Assert.True(started.Ok, "start queued")
    Assert.True(WaitForStatus(tasks, manager, "Running"), "start reached running")
    Assert.Equal(manager.GetStatus("Probe").State, "Running", "started running")
    Assert.True(ProcessExist(exeName), "dummy process is running")

    stopped := manager.Stop("Probe")
    Assert.True(stopped.Ok, "stop queued")
    Assert.True(WaitForStatus(tasks, manager, "Stopped"), "stop reached stopped")
    Assert.Equal(manager.GetStatus("Probe").State, "Stopped", "stopped")
    Assert.False(ProcessExist(exeName), "dummy process is gone")

    try ProcessClose(exeName)
    try FileDelete(exePath)
    try DirDelete(dir)

    Assert.Done()
}

; The managed wait is timer-driven now: pump scheduled follow-up polls until the
; real dummy process has reached the expected state (bounded).
WaitForStatus(tasks, manager, expected, timeoutMs := 3000) {
    deadline := A_TickCount + timeoutMs
    loop {
        tasks.Run()
        if (manager.GetStatus("Probe").State = expected)
            return true
        if (A_TickCount >= deadline)
            return false
        Sleep(25)
    }
}
