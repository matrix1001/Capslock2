#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\app\hotkeys.ahk
#Include ..\lib\assert.ahk

class HotkeyTestInput {
    IsCapturing => false
    IsSuspended() => false
    ShouldUseNativeCaps() => false
    BlockWinKeys => false
    OnCapsDown() {
    }
    OnCapsUp() {
    }
    KeyEvents := []
    OnKeyDown(info) {
        this.KeyEvents.Push("down:" . info.Name)
    }
    OnKeyUp(info) {
        this.KeyEvents.Push("up:" . info.Name)
    }
    OnWheel(direction) {
    }
}

class HotkeyTestReporter {
    Errors := []
    Messages := []
    Error(msg, context := "") {
        this.Errors.Push(msg)
    }
    Warn(msg, context := "") {
        this.Messages.Push(msg)
    }
    Info(msg, context := "") {
        this.Messages.Push(msg)
    }
}

Noop() {
}

TestMain()
TestMain() {
    Assert.Begin()

    input := HotkeyTestInput()
    reporter := HotkeyTestReporter()
    binder := HotkeyBinder(input, reporter, "", () => 0)
    binder.BindAll()
    Assert.Equal(reporter.Errors.Length, 0, "BindAll registers without errors")
    Assert.True(binder._mainKeys.Has("lwin") and binder._mainKeys["lwin"].Has("blockwin"),
        "blocked LWin down is registered in the blockwin context")
    Assert.True(binder._mainKeys.Has("lwinup") and binder._mainKeys["lwinup"].Has("blockwin"),
        "blocked LWin up is registered in the blockwin context")
    Assert.Equal(binder._OnBlockedWinDown("lwin"), 0, "blocked Win down still suppresses the Start menu")
    Assert.Equal(binder._OnBlockedWinUp("lwin"), 0, "blocked Win up still suppresses the release")
    Assert.Equal(input.KeyEvents.Length, 2, "blocked Win edges reach InputService")
    Assert.Equal(input.KeyEvents[1], "down:lwin", "blocked Win down updates the modifier layer")
    Assert.Equal(input.KeyEvents[2], "up:lwin", "blocked Win up clears the modifier layer")

    ; Temporary keys live in the default HotIf context. The capturing-context
    ; WheelUp/Down and suspended *Esc bindings are separate variants and must
    ; remain temp-bindable, or launchers/popups would lose wheel/Esc handling.
    binder.TempBind("WheelUp", (*) => 0)
    Assert.True(binder._temp.Has("wheelup"), "WheelUp temp binding is recorded")
    Assert.Equal(reporter.Errors.Length, 0, "WheelUp temp binding does not collide with the capturing variant")
    binder.TempUnbind("wheelup")
    Assert.False(binder._temp.Has("wheelup"), "WheelUp temp binding is released case-insensitively")
    Assert.True(binder._mainKeys.Has("wheelup") and binder._mainKeys["wheelup"].Has("capturing"),
        "capturing WheelUp hotkey remains owned after TempUnbind")

    ; A temp binding may not shadow the panic key, and TempUnbind on a key it
    ; does not own must not disable the panic hotkey.
    binder.BindPanic("^!+F24")
    Assert.Equal(binder._panicKey, "^!+F24", "panic key registered")
    binder.TempBind("^!+F24", (*) => 0)
    Assert.Equal(reporter.Errors.Length, 1, "temp binding colliding with the panic key is reported")
    Assert.False(binder._temp.Has("^!+f24"), "colliding temp binding is not recorded")
    binder.TempUnbind("^!+F24")
    Assert.Equal(binder._panicKey, "^!+F24", "panic key survives refused temp bind and unbind")
    Assert.True(HasExact(binder._keys, "^!+F24"), "panic key remains in the bound key list")

    ; If the panic key takes over an active temporary key and later moves away,
    ; ownership returns to the temporary binding instead of being switched off.
    binder.TempBind("$Esc", (*) => 0)
    Assert.True(binder._temp.Has("esc"), "esc temp binding recorded")
    binder.BindPanic("$Esc")
    Assert.Equal(binder._panicKey, "$Esc", "panic can temporarily take over an active temp key")
    binder.BindPanic("^!+F23")
    Assert.Equal(binder._panicKey, "^!+F23", "panic moved to a new key")
    Assert.True(binder._temp.Has("esc"), "temp key ownership remains after panic moves away")
    Assert.False(HasExact(binder._keys, "$Esc"), "old panic key removed from the persistent list")
    Assert.True(HasExact(binder._keys, "^!+F23"), "new panic key added to the persistent list")
    binder.TempUnbind("$ESC")
    Assert.False(binder._temp.Has("esc"), "restored temp binding can be released case-insensitively")
    Assert.Equal(binder._panicKey, "^!+F23", "releasing temp binding does not touch the new panic key")

    ; Panic on a permanent default-context key hands the handler back to that
    ; key when the panic binding is disabled; it must not turn the key off.
    binder.BindPanic("*CapsLock")
    Assert.Equal(binder._panicKey, "*CapsLock", "panic can use a permanent key")
    binder.BindPanic("")
    Assert.Equal(binder._panicKey, "", "empty panic key disables panic")
    Assert.True(binder._mainKeys.Has("capslock") and binder._mainKeys["capslock"].Has("default"),
        "permanent CapsLock ownership remains after panic is disabled")
    Assert.True(HasExact(binder._keys, "*CapsLock"), "CapsLock stays registered after panic is disabled")

    binder.UnbindAll()
    Assert.Equal(binder._keys.Length, 0, "UnbindAll clears persistent keys")
    Assert.Equal(binder._temp.Count, 0, "UnbindAll clears temporary keys")
    Assert.Equal(binder._panicKey, "", "UnbindAll clears panic state")

    Assert.Done()
}

HasExact(items, value) {
    for item in items {
        if (item = value)
            return true
    }
    return false
}
