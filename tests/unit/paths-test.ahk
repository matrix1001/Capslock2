#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\paths.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

r := ConfigPaths.Resolve(["--config", "rel\a.ini"], "C:\work", "C:\Users\x\AppData\Local")
Assert.True(r.Explicit, "explicit flag")
Assert.Equal(r.Path, "C:\work\rel\a.ini", "relative config")

r := ConfigPaths.Resolve(["--config=C:\abs\a.ini"], "C:\work", "C:\Users\x\AppData\Local")
Assert.True(r.Explicit, "equals form explicit")
Assert.Equal(r.Path, "C:\abs\a.ini", "equals form path")

r := ConfigPaths.Resolve([], "C:\work", "C:\Users\x\AppData\Local")
Assert.False(r.Explicit, "default not explicit")
Assert.Equal(r.Path, "C:\Users\x\AppData\Local\Capslock2\Settings.ini", "default path")

    Assert.Done()
}