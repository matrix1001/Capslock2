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

    Assert.True(IsObject(ConfigSchema.Field("AI", "BaseUrl")), "AI field lookup")
    Assert.Equal(ConfigSchema.Field("AI", "Model").Default, "deepseek-flash", "AI model default")
    Assert.Equal(ConfigSchema.Field("AI", "WebSearch").Default, 1, "AI web search defaults on")
    Assert.Equal(ConfigSchema.Field("AI", "Enabled").Default, 0, "AI is opt-in by default")
    Assert.Equal(ConfigSchema.Field("OCR", "Engine").Default, "local", "screenshot OCR is local by default")
    Assert.Equal(ConfigSchema.Field("OCR", "Language").Default, "auto", "OCR language follows UI by default")
    Assert.Equal(ConfigSchema.Coerce(ConfigSchema.Field("OCR", "Engine"), "cloud").Value, "cloud",
        "explicit cloud OCR value accepted")
    Assert.False(ConfigSchema.Coerce(ConfigSchema.Field("OCR", "Engine"), "bogus").Ok,
        "unknown OCR engine rejected")
    Assert.Equal(ConfigSchema.Coerce(ConfigSchema.Field("OCR", "Language"), "en-US").Value, "en-US",
        "explicit OCR language accepted")
    r := ConfigSchema.Coerce(ConfigSchema.Field("AI", "Timeout"), "0")
    Assert.False(r.Ok, "AI timeout below min rejected")
    Assert.Equal(r.Value, 5, "AI timeout clamps to min")
    r := ConfigSchema.Coerce(ConfigSchema.Field("AI", "CacheSize"), "999")
    Assert.False(r.Ok, "AI cache above max rejected")
    Assert.Equal(r.Value, 200, "AI cache clamps to max")
    Assert.True(IsObject(ConfigSchema.Field("AI", "PromptHistory")), "AI prompt history field exists")
    Assert.Equal(ConfigSchema.Field("AI", "PromptHistory").Default, "", "AI prompt history defaults to empty")
    Assert.Equal(ConfigSchema.Field("AI", "MaxTurns").Default, 5, "AI conversation turns default")
    r := ConfigSchema.Coerce(ConfigSchema.Field("AI", "MaxTurns"), "0")
    Assert.False(r.Ok, "AI turns below min rejected")
    Assert.Equal(r.Value, 1, "AI turns clamp to min")

    Assert.Equal(ConfigSchema.Field("Palette", "Renderer").Default, "auto",
        "launcher renderer defaults to accessibility-aware auto")
    r := ConfigSchema.Coerce(ConfigSchema.Field("Palette", "Renderer"), "auto")
    Assert.True(r.Ok and r.Value = "auto", "auto launcher renderer is a valid value")
    r := ConfigSchema.Coerce(ConfigSchema.Field("Palette", "Renderer"), "classic")
    Assert.True(r.Ok and r.Value = "classic", "classic launcher renderer is a valid rollback value")
    r := ConfigSchema.Coerce(ConfigSchema.Field("Palette", "Renderer"), "unknown")
    Assert.False(r.Ok, "unknown launcher renderer is rejected")
    Assert.Equal(r.Value, "auto", "invalid launcher renderer falls back to auto")

    Assert.Done()
}
