#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\ui\strings.ahk
#Include ..\..\lib\ui\strings_settings.ahk
#Include ..\..\lib\ui\strings_panels.ahk
#Include ..\..\lib\ui\strings_app.ahk
#Include ..\..\lib\ui\strings_services.ahk
#Include ..\..\lib\ui\managed_panel.ahk
#Include ..\..\lib\ui\tray.ahk
#Include ..\lib\assert.ahk

; tray.ahk references ProxyRegistry in handlers this smoke test never calls.
; A stub keeps the include free of the platform layer (and of its warnings).
class ProxyRegistry {
    static Enabled() => false
    static Server() => ""
}

class SmokeManaged {
    Entries := []
    CountsValue := Map("Running", 0, "Total", 0, "Error", 0, "Startable", 0, "Stoppable", 0)
    __New(entries := []) {
        this.Entries := entries
    }
    GetEntries() => this.Entries
    Counts() => this.CountsValue
}

class SmokeTasks {
    Timers := Map()
    Every(name, period, fn) {
        this.Timers[name] := fn
    }
    Cancel(name) {
        this.Timers.Delete(name)
    }
    Has(name) => this.Timers.Has(name)
}

class SmokeReporter {
    Warnings := []
    Warn(msg, context := "") {
        this.Warnings.Push(msg)
    }
    Info(msg, context := "") {
    }
    Error(msg, context := "") {
    }
}

class SmokeInput {
    Suspended := false
    IsSuspended() => this.Suspended
    CurrentLayer() => "base"
    HookStatus() => "idle"
    IsLatched() => false
}

class SmokeConfig {
    Path() => "C:\cfg\Settings.ini"
    Get(section, key) => 0
}

TestMain()
TestMain() {
    Assert.Begin()

    ; Managed panel: builds hidden, fills one row per entry, owns one timer,
    ; and cancels it on close.
    entries := [Map("Name", "SSHD", "State", "Running", "Detail", "PID 1")]
    tasks := SmokeTasks()
    panel := ManagedPanelUi(SmokeManaged(entries), tasks, SmokeReporter(), Map())
    panel.Show(true)
    Assert.True(tasks.Has("managed.panel"), "panel registers one timer")
    Assert.Equal(panel._list.GetCount(), 1, "panel fills one row")
    panel.Close()
    Assert.False(tasks.Has("managed.panel"), "panel cancels its timer")
    panel.Refresh()
    Assert.True(true, "refresh after close is a no-op")

    ; Tray labels and command dispatch (menu objects are not touched).
    hits := []
    commands := Map(
        "settings", (*) => hits.Push("settings"),
        "diagnostics", (*) => hits.Push("diagnostics"),
        "toggleSuspend", (*) => hits.Push("toggleSuspend"),
        "managedStartAll", (*) => hits.Push("managedStartAll"),
        "managedToggle", (name) => hits.Push("toggle:" . name),
        "setMsgLevel", (level) => hits.Push("level:" . level)
    )
    managed := SmokeManaged(entries)
    managed.CountsValue["Running"] := 1
    managed.CountsValue["Total"] := 2
    tray := TrayUi(commands, SmokeConfig(), managed, SmokeInput(), SmokeReporter())

    Assert.Equal(tray._ManagedLabel(entries[1]), Chr(0x25CF) . " SSHD", "running marker")
    Assert.Equal(tray._ManagedLabel(Map("Name", "x", "State", "Stopped")), Chr(0x25CB) . " x", "stopped marker")
    Assert.Equal(tray._ManagedMenuText(), "后台托管（1/2）", "managed counts")
    Assert.Equal(tray._SuspendText(), "暂停 Capslock2", "suspend label")

    ; Menu items carry their command, so dispatch never depends on label text.
    tray._Run("settings")
    tray._Run("diagnostics")
    tray._Run("toggleSuspend")
    tray._Run("managedStartAll")
    tray._OnManagedEntry("SSHD")
    tray._OnLevel(1)
    Assert.Equal(hits.Length, 6, "six menu commands dispatched")
    Assert.Equal(hits[1], "settings", "settings command")
    Assert.Equal(hits[2], "diagnostics", "diagnostics command")
    Assert.Equal(hits[3], "toggleSuspend", "suspend command")
    Assert.Equal(hits[4], "managedStartAll", "start-all command")
    Assert.Equal(hits[5], "toggle:SSHD", "managed entry command")
    Assert.Equal(hits[6], "level:1", "msg level is zero-based")

    longPath := "C:\Users\someone\AppData\Roaming\SomeFolder\SomeNestedFolder\Settings.ini"
    short := TrayUi.ShortPath(longPath, 40)
    Assert.Equal(StrLen(short), 40, "short path respects the limit")
    Assert.True(InStr(short, "...") > 0, "short path gets an ellipsis")

    ; Tray labels follow the active language; a Rebuild is enough to switch.
    Strings.Init("en")
    tray := TrayUi(commands, SmokeConfig(), managed, SmokeInput(), SmokeReporter())
    Assert.Equal(tray._SuspendText(), "Suspend Capslock2", "english suspend label")
    Assert.Equal(tray._ManagedMenuText(), "Managed (1/2)", "english managed label")
    Assert.Equal(Strings.Layer("win"), "Win", "english layer name")
    Strings.Init("zh")

    Assert.Done()
}
