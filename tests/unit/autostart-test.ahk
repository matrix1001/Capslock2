#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\platform\autostart.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

    dir := A_Temp . "\capslock2-autostart-test-" . Random(100000, 999999)
    DirCreate(dir)
    cfg1 := dir . "\one.ini"
    cfg2 := dir . "\two.ini"
    FileAppend("[Basic]`n", cfg1, "UTF-8")
    FileAppend("[Basic]`n", cfg2, "UTF-8")

    svc := AutostartService(dir, A_AhkPath, A_ScriptFullPath)
    res := svc.Ensure(cfg1, true)
    Assert.True(res.Ok, "shortcut created")
    Assert.True(FileExist(svc.LinkPath()), "shortcut file exists")
    Assert.True(svc.Matches(svc.LinkPath(), cfg1), "shortcut matches config")
    Assert.False(svc.Matches(svc.LinkPath(), cfg2), "shortcut differs from other config")
    Assert.True(svc.Matches(svc.LinkPath(), StrUpper(cfg1)), "config path match is case-insensitive on Windows")

    ; Substring containment is not argument equality: a directory/prefix or a
    ; lookalike script name must not be mistaken for this shortcut's config.
    cfgShort := SubStr(cfg1, 1, StrLen(cfg1) - 4)
    FileAppend("[Basic]`n", cfgShort, "UTF-8")
    Assert.False(svc.Matches(svc.LinkPath(), cfgShort), "config path prefix is not a match")
    Assert.False(svc.TargetsConfig(svc.LinkPath(), cfgShort), "config path prefix is not targeted")
    Assert.False(svc.TargetsConfig(svc.LinkPath(), dir), "config directory is not targeted")
    Assert.False(svc.TargetsConfig(svc.LinkPath(), ""), "empty config path is not targeted")
    prefixScript := SubStr(A_ScriptFullPath, 1, StrLen(A_ScriptFullPath) - 4)
    prefixSvc := AutostartService(dir, A_AhkPath, prefixScript)
    Assert.False(prefixSvc.Matches(svc.LinkPath(), cfg1), "script path prefix is not a match")
    Assert.True(svc.TargetsConfig(svc.LinkPath(), cfg1), "exact config argument is targeted")
    Assert.Equal(AutostartService.ConfigArgument('"C:\s\capslock2.ahk" --config "C:\a b\one.ini" --other x'),
        'C:\a b\one.ini', "quoted --config argument parsed")
    Assert.Equal(AutostartService.ConfigArgument('--config="C:\a b\one.ini"'), 'C:\a b\one.ini', "--config= argument parsed")
    Assert.Equal(AutostartService.ConfigArgument("--configuration C:\wrong.ini"), "", "only exact --config switch accepted")

    svc.Ensure(cfg2, true)
    Assert.True(svc.Matches(svc.LinkPath(), cfg2), "shortcut rewritten for new config")

    ; A non-explicit launch must not retarget an existing shortcut.
    svc.Ensure(cfg1, true, false)
    Assert.True(svc.Matches(svc.LinkPath(), cfg2), "shortcut preserved without rewrite permission")
    svc.Ensure(cfg1, true, true)
    Assert.True(svc.Matches(svc.LinkPath(), cfg1), "explicit rewrite allowed")

    svc.Ensure(cfg2, false)
    Assert.False(FileExist(svc.LinkPath()), "shortcut removed when disabled")

    ; Compiled edition: target is the EXE and there is no script argument.
    compiledExe := dir . "\Capslock2.exe"
    compiled := AutostartService(dir, compiledExe, "")
    res := compiled.Ensure(cfg1, true)
    Assert.True(res.Ok, "compiled shortcut created")
    FileGetShortcut(compiled.LinkPath(), &target, , &linkArgs)
    Assert.Equal(target, compiledExe, "compiled shortcut targets the exe")
    Assert.True(InStr(linkArgs, cfg1) > 0, "compiled shortcut keeps config")
    Assert.False(InStr(linkArgs, A_ScriptFullPath), "compiled shortcut omits script argument")
    Assert.True(compiled.Matches(compiled.LinkPath(), cfg1), "compiled shortcut matches")
    Assert.False(compiled.Matches(compiled.LinkPath(), cfg2), "compiled shortcut differs from other config")

    ; A script-edition shortcut for the same config is still the same config
    ; when switching editions, so the startup helper may rewrite its target.
    source := AutostartService(dir, A_AhkPath, A_ScriptFullPath)
    res := source.Ensure(cfg1, true)
    Assert.True(res.Ok, "source shortcut created for migration check")
    Assert.False(compiled.Matches(compiled.LinkPath(), cfg1), "script target does not match compiled target")
    Assert.True(compiled.TargetsConfig(compiled.LinkPath(), cfg1), "script shortcut carries same config")
    Assert.False(compiled.TargetsConfig(compiled.LinkPath(), cfg2), "different config is not mistaken for same")
    compiled.Ensure(cfg1, true, true)
    Assert.True(compiled.Matches(compiled.LinkPath(), cfg1), "same-config route migrates shortcut target")
    compiled.Ensure(cfg1, false)
    Assert.False(FileExist(compiled.LinkPath()), "compiled shortcut removed when disabled")

    try FileDelete(cfg1)
    try FileDelete(cfg2)
    try FileDelete(cfgShort)
    try DirDelete(dir)

    Assert.Done()
}
