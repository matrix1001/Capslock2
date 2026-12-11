#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\core\migrate.ahk
#Include ..\..\lib\core\paths.ahk
#Include ..\..\lib\services\config_store.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

    paths := ConfigPaths.Resolve(["--config", "sub\Settings.ini"], "C:\base", "C:\local")
    Assert.Equal(paths.Path, "C:\base\sub\Settings.ini", "relative --config resolves against cwd")
    paths := ConfigPaths.Resolve(["--config=D:\cfg\Settings.ini"], "C:\base", "C:\local")
    Assert.Equal(paths.Path, "D:\cfg\Settings.ini", "absolute --config=")
    Assert.Equal(ConfigPaths.Resolve([], "C:\base", "C:\local").Path, "C:\local\Capslock2\Settings.ini", "default config path")

    root := A_Temp . "\capslock2-edge-" . Random(100000, 999999)
    DirCreate(root)

    missing := root . "\missing.ini"
    store := ConfigStore({Path: missing, Explicit: true}, NullReporter())
    loaded := store.Load()
    Assert.True(loaded.Created, "missing config created")
    Assert.True(FileExist(missing), "missing config file exists")
    Assert.Equal(store.GetRaw("Meta", "Version"), 2, "missing config gets schema version")

    broken := root . "\broken.ini"
    FileAppend("this is not an ini`n[Basic`nStartUp=1`n", broken, "UTF-8-RAW")
    store := ConfigStore({Path: broken, Explicit: true}, NullReporter())
    loaded := store.Load()
    Assert.True(loaded.Ok, "corrupt config loads")
    saved := store.Save()
    Assert.True(saved.Ok, "corrupt config can be rewritten")

    unicodeDir := root . "\配置 测试"
    DirCreate(unicodeDir)
    unicodePath := unicodeDir . "\Settings.ini"
    store := ConfigStore({Path: unicodePath, Explicit: true}, NullReporter())
    Assert.True(store.Load().Ok, "unicode path loads")
    store.Set("Basic", "StartUp", 0)
    Assert.True(store.Save().Ok, "unicode path saves")
    Assert.Equal(store.Get("Basic", "StartUp"), 0, "unicode path value")

    readonly := root . "\readonly.ini"
    store := ConfigStore({Path: readonly, Explicit: true}, NullReporter())
    store.Load()
    FileSetAttrib("+R", readonly)
    store.Set("Basic", "StartUp", 0)
    readonlySave := store.Save()
    FileSetAttrib("-R", readonly)
    Assert.False(readonlySave.Ok, "read-only config reports save failure")
    Assert.True(readonlySave.Failure.Code != "", "read-only failure has a code")

    try DirDelete(root, true)

    Assert.Done()
}
