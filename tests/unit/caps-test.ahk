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
    OwnExe := "autohotkey64.exe"
    ActiveExe() {
        return this.Exe
    }
    IsOwnExe(exe) {
        return StrLower(exe) = StrLower(this.OwnExe)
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
    LastExe := ""
    LastAlt := false
    LastWin := false
    Suppress := []
    Missing := Map()
    __New(action, short) {
        this.Action := action
        this.Short := short
    }
    Resolve(exe, key, alt, win) {
        this.LastExe := exe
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

class CapsStateCounter {
    Count := 0
    Inc(*) {
        this.Count += 1
    }
}

MakeController(settingsValues := "", onStateChange := "") {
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
    caps := CapsController(hook, keySvc, window, tasks, sink, settings, time, onStateChange)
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

    ; Win modifier prefix (the blocked Win hotkeys forward these edges).
    env := MakeController()
    env.Caps.OnCapsDown()
    env.Caps.OnKeyDown({Name: "lwin", Kind: "modifier"})
    env.Caps.OnKeyDown({Name: "h", Kind: "key"})
    env.Tasks.Run()
    Assert.True(env.Keymap.LastWin, "win prefix active")
    Assert.Equal(env.Caps.CurrentLayer(), "win", "win layer name")
    env.Caps.OnKeyUp({Name: "lwin", Kind: "modifier"})
    Assert.Equal(env.Caps.CurrentLayer(), "base", "win release returns to base")
    env.Caps.OnCapsUp()
    env.Tasks.Run()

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

    ; A latched layer must also unlock when Caps is held for a long time and
    ; released without pressing another key. Requiring a short press made that
    ; look stuck as if Caps were still held.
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
    Assert.True(env.Caps.IsLatched(), "long hold unlock test starts latched")
    env.Caps.OnCapsDown()
    env.Clock.Advance(400)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.False(env.Caps.IsLatched(), "long Caps press with no other key unlocks a latched layer")
    Assert.False(env.Caps.IsCapturing, "long-press unlock releases capture")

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
    Assert.True(env.Caps.ShouldUseNativeCaps(), "fullscreen leaves CapsLock native")
    Assert.False(env.Caps.IsCapturing, "fullscreen is not capturing")

    ; Entering fullscreen after the layer was latched releases capture and
    ; restores native CapsLock instead of half-capturing behind a game.
    env := MakeController(Map("DisableOnFullScreen", 1, "DoubleTapLatch", 1, "DoubleTapMs", 300))
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    env.Clock.Advance(50)
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.True(env.Caps.IsLatched(), "fullscreen transition test starts latched")
    env.Window.Full := true
    Assert.False(env.Caps.IsCapturing, "latched layer stops capturing in fullscreen")
    env.Caps.SafetyCheck()
    Assert.False(env.Caps.IsLatched(), "fullscreen releases an existing latch")
    Assert.True(env.Caps.ShouldUseNativeCaps(), "released layer uses native CapsLock")

    ; Entering fullscreen while Caps is merely held must not later replay a
    ; short-press action on release.
    env := MakeController(Map("DisableOnFullScreen", 1))
    env.Caps.OnCapsDown()
    env.Window.Full := true
    env.Caps.OnKeyDown({Name: "h", Kind: "key"})
    env.Tasks.Run()
    Assert.Equal(env.Action.Calls, 0, "fullscreen transition consumes no bound action")
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.Equal(env.Short.Calls, 0, "fullscreen release does not replay short press")
    Assert.False(env.Caps.IsSuspended(), "fullscreen release does not suspend the tool")

    ; The layer context follows the foreground app while held or latched; our
    ; own overlays keep the last real application layer.
    env := MakeController()
    env.Caps.OnCapsDown()
    env.Window.Exe := "code.exe"
    env.Caps.OnKeyDown({Name: "h", Kind: "key"})
    env.Tasks.Run()
    Assert.Equal(env.Keymap.LastExe, "code.exe", "held layer follows the new foreground app")
    env.Window.Exe := "autohotkey64.exe"
    env.Caps.OnKeyDown({Name: "h", Kind: "key"})
    env.Tasks.Run()
    Assert.Equal(env.Keymap.LastExe, "code.exe", "own overlay does not switch the app layer")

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

    ; InputHook's Caps key-up is a fallback for a missed CapsLock Up hotkey.
    ; It must release a long-held layer instead of leaving it stuck.
    env := MakeController()
    env.Caps.OnCapsDown()
    env.Clock.Advance(400)
    env.Caps.OnKeyUp({Name: "capslock", Kind: "caps"})
    env.Tasks.Run()
    Assert.False(env.Caps.IsCapturing, "Caps key-up from InputHook releases the layer")
    Assert.Equal(env.Short.Calls, 0, "long hold releases without a short action")
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.Equal(env.Short.Calls, 0, "late CapsLock hotkey up is a no-op after the fallback")

    ; On a normal short tap the fallback must still run the action exactly once
    ; when the hotkey Up arrives afterwards.
    env := MakeController()
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnKeyUp({Name: "capslock", Kind: "caps"})
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.Equal(env.Short.Calls, 1, "key-up fallback handles a short tap once")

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

    ; When the HUD is enabled, the latent badge already shows unlock. Avoid a
    ; second "unlocked" toast; the lock toast stays because it teaches Esc.
    env := MakeController(Map("DoubleTapLatch", 1, "DoubleTapMs", 300, "ShowCapsHud", 1))
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    env.Clock.Advance(50)
    env.Caps.OnCapsDown()
    env.Clock.Advance(100)
    env.Caps.OnCapsUp()
    env.Tasks.Run()
    Assert.True(env.Caps.IsLatched(), "HUD feedback test starts latched")
    env.Caps.OnKeyDown({Name: "esc", Kind: "key"})
    Assert.False(env.Caps.IsLatched(), "Esc unlocks the HUD feedback test")
    sawUnlock := false
    for msgLine in env.Reporter.Infos {
        if InStr(msgLine, Strings.T("修饰层已解锁")) > 0
            sawUnlock := true
    }
    Assert.False(sawUnlock, "HUD-enabled latch suppresses the redundant unlock toast")

    ; Caps state transitions notify the UI callback; a modifier change only
    ; notifies once instead of on every ordinary dispatched key.
    counter := CapsStateCounter()
    env := MakeController("", counter.Inc.Bind(counter))
    env.Caps.OnCapsDown()
    Assert.True(counter.Count > 0, "Caps down notifies the UI")
    before := counter.Count
    env.Caps.OnKeyDown({Name: "lalt", Kind: "modifier"})
    Assert.True(counter.Count > before, "Alt layer change notifies the UI")
    before := counter.Count
    env.Caps.OnKeyUp({Name: "lalt", Kind: "modifier"})
    Assert.True(counter.Count > before, "Alt release notifies the UI")
    env.Caps.OnCapsUp()
    before := counter.Count
    env.Caps.OnCapsDown()
    Assert.True(counter.Count > before, "releasing Caps notifies the UI")
    env.Caps.OnCapsUp()
    env.Caps.Suspend()
    before := counter.Count
    env.Caps.Resume()
    Assert.True(counter.Count > before, "resume notifies the UI")

    Assert.Done()
}
