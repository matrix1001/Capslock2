#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\keymap.ahk
#Include ..\..\lib\core\layers.ahk
#Include ..\..\lib\core\registry.ahk
#Include ..\..\lib\services\keymap.ahk
#Include ..\lib\assert.ahk

class FakeConfig {
    _sections := ""
    _basic := ""
    __New(sections, basic := "") {
        this._sections := sections
        this._basic := basic
    }
    GetKeymapSections() => this._sections
    Get(section, key) => (section = "Basic" and key = "ShortPress") ? this._basic : ""
}

TestMain()
TestMain() {
    Assert.Begin()

    registry := AdapterRegistry()
    registry.Register("Send", (args) => args[1], 1, 1, "Send keys", "Built-in")
    registry.Register("ToggleCapsLock", (args) => 1, 0, 0, "Toggle CapsLock", "System")

    base := Map(
        "h", "Send({Left})",
        "alt_h", "Send({Up})",
        "esc", "ToggleCapsLock"
    )
    firefox := Map("h", "Send({Right})")
    sections := Map("Keymap", base, "Keymap_firefox", firefox)
    service := KeymapService(registry, FakeConfig(sections, "ToggleCapsLock"), NullReporter())
    Assert.True(service.Count() = 3, "base bindings parsed")
    Assert.Equal(service.Warnings().Length, 0, "no warnings for valid map")

    bind := service.Resolve("firefox.exe", "h", false, false)
    Assert.True(IsObject(bind), "app layer resolves")
    Assert.Equal(bind.Raw, "Send({Right})", "app layer overrides base")

    bind := service.Resolve("firefox.exe", "esc", false, false)
    Assert.True(IsObject(bind), "base key still available in app layer")

    bind := service.Resolve("notepad.exe", "h", true, false)
    Assert.Equal(bind.Raw, "Send({Up})", "alt prefix resolves")

    bind := service.Resolve("notepad.exe", "h", false, true)
    Assert.False(IsObject(bind), "missing win_ bind does not fall back")

    keys := service.SuppressedKeys("firefox.exe")
    Assert.Equal(keys.Length, 2, "suppressed keys deduplicated")
    Assert.True(service.ShortPress() != "", "short press bind built")

    bad := Map("h", "Nope()", "j", "Sendd(x)")
    service := KeymapService(registry, FakeConfig(Map("Keymap", bad)), NullReporter())
    Assert.Equal(service.Warnings().Length, 2, "invalid bindings warned")
    Assert.False(IsObject(service.Resolve("notepad.exe", "h", false, false)), "unknown bind disabled")

    ; Unsuppressible keys stay bound (the action still runs) but are reported
    ; separately from disabled bindings.
    mixed := Map("bogus", "Send(x)", "numpad0", "Send(1)")
    service := KeymapService(registry, FakeConfig(Map("Keymap", mixed)), NullReporter())
    Assert.Equal(service.Warnings().Length, 0, "unsuppressible is not a disabled binding")
    Assert.Equal(service.Advisories().Length, 1, "unsuppressible key advisory")
    Assert.True(IsObject(service.Resolve("notepad.exe", "bogus", false, false)), "unsuppressible binding stays active")
    Assert.True(IsObject(service.Resolve("notepad.exe", "numpad0", false, false)), "numpad binding active")

    ; Wheel bindings are handled by HotkeyBinder, not InputHook suppression.
    wheel := Map("wheelup", "Send({Blind}{Volume_Up})", "wheeldown", "Send({Blind}{Volume_Down})")
    service := KeymapService(registry, FakeConfig(Map("Keymap", wheel)), NullReporter())
    Assert.Equal(service.Advisories().Length, 0, "wheel bindings are not unsuppressible")

    ; Users may spell keys the way AHK does ("Escape", "-", "="); the hook
    ; reports normalized names, so both spellings must resolve to one binding.
    aliases := Map("Escape", "ToggleCapsLock", "-", "Send(x)", "alt_=", "Send(y)")
    service := KeymapService(registry, FakeConfig(Map("Keymap", aliases)), NullReporter())
    Assert.Equal(service.Count(), 3, "alias keys parsed")
    Assert.True(IsObject(service.Resolve("notepad.exe", "esc", false, false)), "Escape resolves as esc")
    Assert.True(IsObject(service.Resolve("notepad.exe", "minus", false, false)), "- resolves as minus")
    Assert.True(IsObject(service.Resolve("notepad.exe", "equal", true, false)), "alt_ keeps the alias")
    Assert.Equal(service.Advisories().Length, 0, "resolvable aliases are not advisory")
    keys := service.SuppressedKeys("notepad.exe")
    Assert.Equal(keys.Length, 3, "aliases suppress the normalized key")

    ; A typo in an app layer must not silently fall back to a different base
    ; action (for example an unintended WindowKill for a misspelled binding).
    fatalBase := Map("g", "Send(x)", "h", "Send({Left})")
    brokenOverride := Map("g", "MissingAction()")
    blocked := KeymapService(registry,
        FakeConfig(Map("Keymap", fatalBase, "Keymap_code", brokenOverride)), NullReporter())
    Assert.Equal(blocked.Warnings().Length, 1, "invalid app override still warns")
    Assert.False(IsObject(blocked.Resolve("code.exe", "g", false, false)),
        "invalid app override does not inherit the base action")
    Assert.True(IsObject(blocked.Resolve("code.exe", "h", false, false)),
        "valid keys in an app layer still inherit their base actions")
    inherited := blocked.Resolve("notepad.exe", "g", false, false)
    Assert.True(IsObject(inherited) and inherited.Raw = "Send(x)",
        "other apps keep the base binding")

    Assert.Done()
}
