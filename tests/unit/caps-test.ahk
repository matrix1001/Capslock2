#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\keymap.ahk
#Include ..\..\lib\platform\hook.ahk
#Include ..\..\lib\services\caps.ahk
#Include ..\..\lib\services\input.ahk
#Include ..\lib\assert.ahk

class FakeHook {
    Started := 0
    Stopped := 0
    CapsDown := true
    WinDown := false
    Healthy := true
    Start(keys) {
        this.Started += 1
        this.Healthy := true
    }
    Stop() {
        this.Stopped += 1
        this.Healthy := false
    }
    StopAsync(tasks) {
        this.Stopped += 1
        this.Healthy := false
    }
    IsCapsPhysicallyDown() {
        return this.CapsDown
    }
    IsWinPhysicallyDown() {
        return this.WinDown
    }
    IsHealthy() {
        return this.Healthy
    }
}

class FakeClock {
    T := 0
    Now() {
        return this.T
    }
    Advance(ms) {
        this.T += ms
    }
}

class FakeTasks {
    Pending := []
    Timers := Map()
    Once(fn, delay := 0) {
        this.Pending.Push(fn)
    }
    Run() {
        list := this.Pending
        this.Pending := []
        for fn in list
            fn.Call()
    }
    Every(name, period, fn) {
        this.Timers[name] := fn
    }
    Cancel(name) {
        if this.Timers.Has(name)
            this.Timers.Delete(name)
    }
}

class FakeWindow {
    Exe := "notepad.exe"
    Full := false
    Desktop := false
    ActiveExe() {
        return this.Exe
    }
    IsFullScreenActive() {
        return this.Full
    }
    IsDesktopActive() {
        return this.Desktop
    }
}

class FakeSettings {
    Values := Map()
    Get(section, key) {
        return this.Values.Has(key) ? this.Values[key] : 0
    }
}

class FakeReporter {
    Infos := []
    Errors := []
    Debug(msg) {
    }
    Info(msg) {
        this.Infos.Push(msg)
    }
    Warn(msg, context := "") {
    }
    Error(msg, context := "") {
        this.Errors.Push(msg)
    }
}

class SpyAction {
    Calls := 0
    Key := "h"
    Raw := "Send({Left})"
    Call() {
        this.Calls += 1
    }
}

class SuspendSpy {
    Caps := ""
    Key := "esc"
    Raw := "ToggleSuspend"
    Call() {
        this.Caps.Suspend()
    }
}

class SpyKeymap {
    Action := ""
    Short := ""
    LastKey := ""
    LastAlt := false
    LastWin := false
    Suppress := []
    Missing := Map()
    __New(action, short) {
        this.Action := action
        this.Short := short
    }
    Resolve(exe, key, alt, win) {
        this.LastKey := key
        this.LastAlt := alt
        this.LastWin := win
        if this.Missing.Has(key)
            return ""
        return this.Action
    }
    ShortPress() {
        return this.Short
    }
    SuppressedKeys(exe) {
        return this.Suppress
    }
}

MakeController(settingsValues := "") {
    hook := FakeHook()
    time := FakeClock()
    tasks := FakeTasks()
    window := FakeWindow()
    sink := FakeReporter()
    settings := FakeSettings()
    if IsObject(settingsValues) {
        for key, value in settingsValues
            settings.Values[key] := value
    }
    action := SpyAction()
    short := SpyAction()
    keySvc := SpyKeymap(action, short)
    caps := CapsController(hook, keySvc, window, tasks, sink, settings, time)
    return {Caps: caps, Hook: hook, Clock: time, Tasks: tasks, Window: window, Reporter: sink, Settings: settings, Action: action, Short: short, Keymap: keySvc}
}

TestMain()
TestMain() {
    Assert.Begin()

    ; InputService must expose the adapter-facing methods.
    env := MakeController()
    inputFacade := InputService(env.Caps)
    Assert.True(inputFacade.HasMethod("ToggleCapsLock"), "input exposes ToggleCapsLock")

    ; The safety timer belongs to the controller and pauses with suspension.
    env.Caps.StartSafety()
    Assert.True(env.Tasks.Timers.Has("input.safety"), "safety timer starts")
    env.Caps.Suspend()
    Assert.False(env.Tasks.Timers.Has("input.safety"), "safety timer stops when suspended")
    env.Caps.Resume()
    Assert.True(env.Tasks.Timers.Has("input.safety"), "safety timer restarts on resume")

    ; Short press runs the configured action once.
    env := MakeController(Map("DoubleTapLatch", 1, "DoubleTapMs", 300))
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.Equal(env.Short.Calls, 1, "short press action")
    Assert.Equal(env.Hook.Started, 1, "hook started on down")
    Assert.Equal(env.Hook.Stopped, 1, "hook stopped on up")

    ; Long press does not run the short action.
    env := MakeController(Map("DoubleTapLatch", 1, "DoubleTapMs", 300))
    env.Caps.OnCapsDown()
    env.Clock.Advance(400)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.Equal(env.Short.Calls, 0, "long press no short action")

    ; Key dispatch.
    env := MakeController()
    env.Caps.OnCapsDown()
    env.Caps.OnKeyDown({Name: "h", Kind: "key"})
    env.Tasks.Run()
    Assert.Equal(env.Action.Calls, 1, "key dispatch")
    Assert.Equal(env.Keymap.LastKey, "h", "key passed through")

    ; Alt modifier prefix.
    env := MakeController()
    env.Caps.OnCapsDown()
    env.Caps.OnKeyDown({Name: "lalt", Kind: "modifier"})
    env.Caps.OnKeyDown({Name: "h", Kind: "key"})
    env.Tasks.Run()
    Assert.True(env.Keymap.LastAlt, "alt prefix active")
    Assert.Equal(env.Caps.CurrentLayer(), "alt", "alt layer name")

    ; Double tap enters the latch, Esc leaves it. The first tap already ran
    ; the short action; a custom action must not be replayed.
    env := MakeController(Map("DoubleTapLatch", 1, "DoubleTapMs", 300))
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    env.Clock.Advance(50)
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.True(env.Caps.IsLatched(), "double tap latches")
    Assert.Equal(env.Short.Calls, 1, "double tap does not replay custom short press")
    env.Caps.OnKeyDown({Name: "esc", Kind: "key"})
    Assert.False(env.Caps.IsLatched(), "esc unlatches")

    ; While latched, Esc is an unlock key, not ToggleSuspend.
    env := MakeController(Map("DoubleTapLatch", 1, "DoubleTapMs", 300))
    spy := SuspendSpy()
    spy.Caps := env.Caps
    env.Keymap.Action := spy
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    env.Clock.Advance(50)
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.True(env.Caps.IsLatched(), "latch for esc test")
    env.Caps.OnKeyDown({Name: "esc", Kind: "key"})
    Assert.False(env.Caps.IsLatched(), "latched esc unlocks")
    Assert.False(env.Caps.IsSuspended(), "latched esc does not suspend")

    ; ToggleCapsLock is replayed so latching leaves CapsLock state unchanged.
    ; The decision follows the registered adapter, not the raw INI text.
    env := MakeController(Map("DoubleTapLatch", 1, "DoubleTapMs", 300))
    env.Short.Raw := "togglecapslock"
    env.Short.Adapter := {Name: "togglecapslock"}
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    env.Clock.Advance(50)
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.True(env.Caps.IsLatched(), "double tap with ToggleCapsLock latches")
    Assert.Equal(env.Short.Calls, 2, "ToggleCapsLock replayed for net zero")

    ; A dispatched key suppresses the short-press action.
    env := MakeController(Map("DoubleTapLatch", 1, "DoubleTapMs", 300))
    env.Caps.OnCapsDown()
    env.Caps.OnKeyDown({Name: "h", Kind: "key"})
    env.Tasks.Run()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.Equal(env.Short.Calls, 0, "key consumed suppresses short press")

    ; Stuck Caps recovers via the safety check.
    env := MakeController()
    env.Caps.OnCapsDown()
    env.Hook.CapsDown := false
    Assert.False(env.Caps.IsCapturing, "physical release not capturing")
    env.Caps.SafetyCheck()
    Assert.Equal(env.Hook.Stopped, 1, "safety check stopped hook")

    ; Fullscreen suppresses capture.
    env := MakeController(Map("DisableOnFullScreen", 1))
    env.Window.Full := true
    env.Caps.OnCapsDown()
    Assert.Equal(env.Hook.Started, 0, "fullscreen does not start hook")

    ; Win pre-held disables the Win-key blocker.
    env := MakeController()
    env.Hook.WinDown := true
    env.Caps.OnCapsDown()
    Assert.False(env.Caps.BlockWinKeys, "pre-held Win not blocked")

    ; Suspend and resume.
    env := MakeController()
    env.Caps.OnCapsDown()
    env.Caps.Suspend()
    Assert.True(env.Caps.IsSuspended(), "suspended")
    Assert.False(env.Caps.IsCapturing, "suspended not capturing")
    env.Caps.Resume()
    Assert.False(env.Caps.IsSuspended(), "resumed")

    ; A plain Caps press while suspended must not resume the layer, but it
    ; should behave like the normal CapsLock key (toggle on release).
    env := MakeController()
    env.Caps.Suspend()
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.True(env.Caps.IsSuspended(), "plain Caps does not resume")
    Assert.Equal(env.Short.Calls, 0, "plain Caps does not run ShortPress while suspended")
    Assert.Equal(env.Caps.CapsToggles(), 1, "plain Caps toggles CapsLock")

    ; The real Caps+Esc action path suspends; plain Caps still only toggles
    ; CapsLock, while an explicit resume restores the layer.
    env := MakeController()
    suspendAction := SuspendSpy()
    suspendAction.Caps := env.Caps
    env.Keymap.Action := suspendAction
    env.Caps.OnCapsDown()
    env.Caps.OnKeyDown({Name: "esc", Kind: "key"})
    env.Tasks.Run()
    Assert.True(env.Caps.IsSuspended(), "Caps+Esc action suspends")
    env.Caps.OnCapsUp()
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.True(env.Caps.IsSuspended(), "plain Caps after Caps+Esc does not resume")
    Assert.Equal(env.Caps.CapsToggles(), 1, "plain Caps still toggles CapsLock")
    env.Caps.Resume()
    Assert.False(env.Caps.IsSuspended(), "explicit resume works")

    ; CapsLock also arrives through InputHook as a Kind=caps event. It belongs
    ; to the CapsLock hotkeys and must not be dispatched as an unbound key.
    env := MakeController(Map("DoubleTapLatch", 1, "DoubleTapMs", 300))
    env.Caps.OnCapsDown()
    env.Caps.OnKeyDown({Name: "capslock", Kind: "caps"})
    Assert.Equal(env.Tasks.Pending.Length, 0, "caps hook event queues no key action")
    Assert.Equal(env.Reporter.Infos.Length, 0, "caps hook event reports no unbound key")
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.Equal(env.Action.Calls, 0, "caps hook event dispatches no action")
    Assert.Equal(env.Short.Calls, 1, "caps hook event does not consume the short press")

    ; Normalize must classify physical Caps/Control keys even though GetKeyName
    ; reports "LControl"/"RControl" on some layouts.
    info := HookHost.Normalize(GetKeyVK("CapsLock"), GetKeySC("CapsLock"))
    Assert.Equal(info.Name, "capslock", "caps lock keeps its normalized name")
    Assert.Equal(info.Kind, "caps", "caps lock is a caps event")
    info := HookHost.Normalize(GetKeyVK("LControl"), GetKeySC("LControl"))
    Assert.Equal(info.Name, "lctrl", "left control normalizes to lctrl")
    Assert.Equal(info.Kind, "modifier", "left control stays a modifier")
    info := HookHost.Normalize(GetKeyVK("RControl"), GetKeySC("RControl"))
    Assert.Equal(info.Name, "rctrl", "right control normalizes to rctrl")
    Assert.Equal(info.Kind, "modifier", "right control stays a modifier")

    ; Any key without a current-layer action is swallowed, even if it is bound
    ; in another layer: nothing may be queued or executed for it.
    env := MakeController()
    env.Keymap.Missing["r"] := true
    env.Caps.OnCapsDown()
    env.Caps.OnKeyDown({Name: "r", Kind: "key"})
    Assert.Equal(env.Tasks.Pending.Length, 0, "cross-layer key queues no action")
    env.Tasks.Run()
    Assert.Equal(env.Action.Calls, 0, "cross-layer key runs no action")
    Assert.Contains(env.Reporter.Infos[1], "R 没有绑定", "cross-layer key reported")
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.Equal(env.Short.Calls, 0, "cross-layer key consumes short press")

    env := MakeController()
    env.Keymap.Missing["s"] := true
    env.Caps.OnCapsDown()
    env.Caps.OnKeyDown({Name: "s", Kind: "key"})
    env.Caps.OnKeyDown({Name: "s", Kind: "key"})
    Assert.Equal(env.Tasks.Pending.Length, 0, "unbound key queues no action")
    env.Tasks.Run()
    Assert.Equal(env.Action.Calls, 0, "unbound key runs no action")
    Assert.Equal(env.Reporter.Infos.Length, 1, "unbound key reported once")
    Assert.Contains(env.Reporter.Infos[1], "S 没有绑定", "unbound message")
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.Equal(env.Short.Calls, 0, "unbound key consumes short press")

    ; A dead hook is restarted by the safety timer while Caps is held.
    env := MakeController()
    env.Caps.OnCapsDown()
    env.Hook.Healthy := false
    env.Caps.SafetyCheck()
    Assert.Equal(env.Hook.Started, 2, "dead hook restarted")
    Assert.Equal(env.Caps.HookRestarts(), 1, "restart counted")

    Assert.Done()
}
