#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\migrate.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

data := Map("Keymap", Map("h", "Send({Left})", "win_alt_h", "Send({Up})"))
r := ConfigMigrator.Migrate(data)
Assert.True(r.Changed, "v1 migration changed data")
Assert.False(r.Refuse, "v1 accepted")
Assert.Equal(r.From, 1, "detected v1")
Assert.False(data["Keymap"].Has("win_alt_h"), "legacy 4th-plane key removed")
Assert.True(data["Keymap"].Has("h"), "normal key kept")
Assert.Equal(data["Meta"]["Version"], 2, "version stamped")
Assert.True(r.Warnings.Length > 0, "migration warning recorded")

r := ConfigMigrator.Migrate(data)
Assert.False(r.Changed, "second migration is a no-op")

newer := Map("Meta", Map("Version", 3))
r := ConfigMigrator.Migrate(newer)
Assert.True(r.Refuse, "newer config refused")

; Old GUI saved the ShortPress DDL index instead of the adapter string.
legacyShort := Map("Meta", Map("Version", 2), "Basic", Map("ShortPress", "2"))
r := ConfigMigrator.Migrate(legacyShort)
Assert.True(r.Changed, "legacy ShortPress repair marked changed")
Assert.Equal(legacyShort["Basic"]["ShortPress"], "Send(^{Space})", "legacy ShortPress repaired")

alreadyValid := Map("Meta", Map("Version", 2), "Basic", Map("ShortPress", "ToggleCapsLock"))
r := ConfigMigrator.Migrate(alreadyValid)
Assert.False(r.Changed, "valid ShortPress is a no-op")

Assert.Done()
}