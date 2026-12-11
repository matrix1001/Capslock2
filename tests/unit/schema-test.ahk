#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

Assert.Equal(ConfigSchema.Version, 2, "schema version")
Assert.True(IsObject(ConfigSchema.Field("Basic", "DoubleTapMs")), "field lookup")
Assert.False(IsObject(ConfigSchema.Field("Basic", "Nope")), "unknown field is empty")

r := ConfigSchema.Coerce(ConfigSchema.Field("Basic", "Admin"), "true")
Assert.True(r.Ok, "bool true accepted")
Assert.Equal(r.Value, 1, "bool true value")

r := ConfigSchema.Coerce(ConfigSchema.Field("Basic", "Admin"), "maybe")
Assert.False(r.Ok, "bool garbage rejected")
Assert.Equal(r.Value, 0, "bool garbage falls back")

r := ConfigSchema.Coerce(ConfigSchema.Field("Basic", "DoubleTapMs"), "500")
Assert.True(r.Ok, "int accepted")
Assert.Equal(r.Value, 500, "int value")

r := ConfigSchema.Coerce(ConfigSchema.Field("Basic", "DoubleTapMs"), "5000")
Assert.False(r.Ok, "int above max clamped")
Assert.Equal(r.Value, 1000, "int max")

r := ConfigSchema.Coerce(ConfigSchema.Field("Basic", "Proxy"), "force")
Assert.True(r.Ok, "enum accepted")
Assert.Equal(r.Value, "force", "enum value")

r := ConfigSchema.Coerce(ConfigSchema.Field("Basic", "Proxy"), "bogus")
Assert.False(r.Ok, "enum rejected")
Assert.Equal(r.Value, "", "enum default")

r := ConfigSchema.Coerce(ConfigSchema.Field("Basic", "Language"), "en")
Assert.True(r.Ok, "language en accepted")
Assert.Equal(r.Value, "en", "language value")
r := ConfigSchema.Coerce(ConfigSchema.Field("Basic", "Language"), "auto")
Assert.True(r.Ok, "language auto accepted")
r := ConfigSchema.Coerce(ConfigSchema.Field("Basic", "Language"), "de")
Assert.False(r.Ok, "unknown language rejected")
Assert.Equal(r.Value, "auto", "language falls back to auto")

    Assert.Done()
}