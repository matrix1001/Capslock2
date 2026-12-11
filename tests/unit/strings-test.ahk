#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\ui\strings.ahk
#Include ..\..\lib\ui\strings_settings.ahk
#Include ..\..\lib\ui\strings_panels.ahk
#Include ..\..\lib\ui\strings_app.ahk
#Include ..\..\lib\ui\strings_services.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

    Assert.Equal(Strings.Init("zh"), "zh", "explicit zh")
    Assert.Equal(Strings.T("设置..."), "设置...", "zh returns the source text")
    Assert.Equal(Strings.T("后台托管（{}/{}）"), "后台托管（{}/{}）", "zh keeps placeholders")

    Assert.Equal(Strings.Init("en"), "en", "explicit en")
    Assert.Equal(Strings.T("设置..."), "Settings...", "en tray label")
    Assert.Equal(Strings.T("（锁定）"), " (latched)", "en latch suffix")
    Assert.Equal(Strings.MsgLevelNames()[1], "Debug (all)", "en level names")
    Assert.Equal(Strings.Layer("base"), "Basic", "en layer name")
    Assert.Equal(Strings.Hook("idle"), "Idle", "en hook name")
    Assert.Equal(Strings.T("不存在的文案"), "不存在的文案", "unknown text falls back to itself")

    ; auto follows the OS language; either language is valid on this machine.
    auto := Strings.Init("auto")
    Assert.True(auto = "zh" or auto = "en", "auto resolves to a supported language")
    Assert.Equal(Strings.Init("bogus"), auto, "unknown language falls back to auto")

    ; Every literal passed to T() in lib/ needs an English mapping; otherwise
    ; the English UI silently shows Chinese (or a raw key).
    Strings.Init("en")
    missing := []
    root := A_ScriptDir . "\..\..\lib"
    Loop Files, root . "\*.ahk", "FR" {
        text := FileRead(A_LoopFileFullPath, "UTF-8")
        pos := 1
        while (found := RegExMatch(text, 'Strings\.T\("([^"]+)"\)', &m, pos)) {
            if not Strings.Has(m[1])
                missing.Push(m[1])
            pos := found + StrLen(m[0])
        }
    }
    Assert.Equal(missing.Length, 0, "every T() literal has an en entry: " . Join(missing))

    ; The coverage check above only sees literals already wrapped in T(). A new
    ; control label pasted straight from Chinese source code would be invisible
    ; to it and would leak Chinese into the English UI, so scan lib/ for CJK
    ; string literals that are not the argument of T().
    unwrapped := []
    Loop Files, root . "\*.ahk", "FR" {
        SplitPath(A_LoopFileFullPath, , , , &nameNoExt)
        if (SubStr(nameNoExt, 1, 7) = "strings")
            continue
        lineNo := 0
        for line in StrSplit(FileRead(A_LoopFileFullPath, "UTF-8"), "`n") {
            lineNo += 1
            pos := 1
            while (found := RegExMatch(line, '"([^"]*\p{Han}[^"]*)"', &m, pos)) {
                before := SubStr(line, Max(1, found - 6), Min(6, found - 1))
                if not RegExMatch(before, "T\(\s*$")
                    unwrapped.Push(nameNoExt . ":" . lineNo . " " . m[1])
                pos := found + StrLen(m[0])
            }
        }
    }
    Assert.Equal(unwrapped.Length, 0, "every CJK literal is wrapped in T(): " . Join(unwrapped))

    empty := []
    for key, value in Strings.English() {
        if (Trim(value) = "")
            empty.Push(key)
    }
    Assert.Equal(empty.Length, 0, "no empty en values: " . Join(empty))

    ; A source key used in two contexts must not get two different meanings.
    conflicts := []
    seen := Map()
    groups := [
        ["core", Strings._CoreEnglish()],
        ["settings", SettingsEnglish()],
        ["panels", PanelsEnglish()],
        ["app", AppEnglish()],
        ["services", ServicesEnglish()]
    ]
    for group in groups {
        for key, value in group[2] {
            if seen.Has(key) and seen[key] != value
                conflicts.Push(key . " => " . seen[key] . " / " . value)
            seen[key] := value
        }
    }
    Assert.Equal(conflicts.Length, 0, "no conflicting translations: " . Join(conflicts))

    Strings.Init("zh")
    Assert.Done()
}

Join(items) {
    out := ""
    for item in items
        out .= (out = "" ? "" : " | ") . item
    return out
}
