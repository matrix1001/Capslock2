#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\text.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\core\keymap.ahk
#Include ..\..\lib\core\layers.ahk
#Include ..\..\lib\core\registry.ahk
#Include ..\..\lib\platform\system.ahk
#Include ..\..\lib\services\config_store.ahk
#Include ..\..\lib\services\keymap.ahk
#Include ..\..\lib\services\launcher_snippets.ahk
#Include ..\..\lib\services\launcher_actions.ahk
#Include ..\..\lib\ui\ui_theme.ahk
#Include ..\..\lib\ui\ui_placement.ahk
#Include ..\..\lib\ui\ui_text.ahk
#Include ..\..\lib\ui\ui_motion.ahk
#Include ..\..\lib\ui\result_popup.ahk
#Include ..\..\lib\ui\action_menu.ahk
#Include ..\..\lib\app\adapters.ahk
#Include ..\lib\assert.ahk

class DummyApp {
}

TestMain()
TestMain() {
    Assert.Begin()

    dir := A_Temp . "\capslock2-fixture-test-" . Random(100000, 999999)
    DirCreate(dir)
    path := dir . "\Settings.ini"
    FileCopy(A_ScriptDir . "\..\fixtures\keymaps-full.ini", path)

    config := ConfigStore({Path: path, Explicit: true}, NullReporter())
    config.Load()
    registry := AdapterRegistry()
    RegisterBuiltinAdapters(registry, DummyApp())
    service := KeymapService(registry, config, NullReporter())

    Assert.Equal(service.Warnings().Length, 0, "full fixture has no warnings")
    Assert.Equal(registry.Names().Length, 26, "all built-in adapters registered")
    Assert.True(IsObject(registry.Get("Palette")), "launcher adapter registered")
    Assert.True(IsObject(registry.Get("PalettePin")), "pinned-slot shortcut adapter registered")
    Assert.True(IsObject(registry.Get("Snippet")), "snippet shortcut adapter registered")
    Assert.True(IsObject(registry.Get("LauncherCommand")), "custom-command shortcut adapter registered")
    Assert.True(IsObject(registry.Get("Screenshot")), "screenshot shortcut adapter registered")
    snippetBinding := Keymap.Parse("Snippet(Mail)")
    Assert.True(snippetBinding.Ok and registry.Validate(snippetBinding.Expr).Ok,
        "snippet shortcut keymap validates")
    commandBinding := Keymap.Parse("LauncherCommand(OpenDocs)")
    Assert.True(commandBinding.Ok and registry.Validate(commandBinding.Expr).Ok,
        "custom-command shortcut keymap validates")
    pinBinding := Keymap.Parse("PalettePin(1)")
    Assert.True(pinBinding.Ok and registry.Validate(pinBinding.Expr).Ok,
        "pinned-slot shortcut keymap validates")
    Assert.True(IsObject(registry.Get("AiCustomPrompt")), "custom-prompt adapter registered")
    Assert.True(IsObject(registry.Get("AiMenu")), "AI menu adapter registered")
    Assert.True(IsObject(registry.Get("AiAssistant")), "AI assistant adapter registered")
    Assert.True(IsObject(registry.Get("AiAction")), "AI action adapter registered")
    Assert.True(service.Resolve("notepad.exe", "a", false, false) != "", "base binding resolves")
    Assert.True(service.Resolve("notepad.exe", "a", false, false).Raw = "Send({Right})", "app layer overrides")
    Assert.True(service.Resolve("notepad.exe", "alt_a", false, false) != "", "alt prefix resolves")
    Assert.True(service.ShortPress() != "", "short press validates")

    try FileDelete(path)
    try DirDelete(dir)

    Assert.Done()
}
