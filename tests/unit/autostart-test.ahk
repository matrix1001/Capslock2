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

    svc.Ensure(cfg2, true)
    Assert.True(svc.Matches(svc.LinkPath(), cfg2), "shortcut rewritten for new config")

    ; A non-explicit launch must not retarget an existing shortcut.
    svc.Ensure(cfg1, true, false)
    Assert.True(svc.Matches(svc.LinkPath(), cfg2), "shortcut preserved without rewrite permission")
    svc.Ensure(cfg1, true, true)
    Assert.True(svc.Matches(svc.LinkPath(), cfg1), "explicit rewrite allowed")

    svc.Ensure(cfg2, false)
    Assert.False(FileExist(svc.LinkPath()), "shortcut removed when disabled")

    try FileDelete(cfg1)
    try FileDelete(cfg2)
    try DirDelete(dir)

    Assert.Done()
}