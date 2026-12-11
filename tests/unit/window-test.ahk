#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\platform\window.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

    simple := WindowService.SplitSwitchEntry("notepad.exe")
    Assert.Equal(simple.Launch, "notepad.exe", "simple launch")
    Assert.Equal(simple.Title, "ahk_exe notepad.exe", "simple title")

    full := WindowService.SplitSwitchEntry("C:\Program Files\App\app.exe ahk_exe app.exe ahk_class AppWindow")
    Assert.Equal(full.Launch, "C:\Program Files\App\app.exe", "full path launch")
    Assert.Equal(full.Title, "ahk_exe app.exe ahk_class AppWindow", "full path title")

    tricky := WindowService.SplitSwitchEntry("C:\tools\ahk_scripts\app.exe")
    Assert.Equal(tricky.Launch, "C:\tools\ahk_scripts\app.exe", "ahk_ in directory is not a criterion")
    Assert.Equal(tricky.Title, "ahk_exe app.exe", "ahk_ in directory fallback title")

    onlyMatch := WindowService.SplitSwitchEntry("ahk_exe notepad.exe")
    Assert.Equal(onlyMatch.Launch, "notepad.exe", "launch derived from exe")
    Assert.Equal(onlyMatch.Title, "ahk_exe notepad.exe", "criteria only title")

    list := [101, 102, 103]
    Assert.Equal(WindowService.NextIndex(list, 101), 2, "next after first")
    Assert.Equal(WindowService.NextIndex(list, 102), 3, "next after middle")
    Assert.Equal(WindowService.NextIndex(list, 103), 1, "wrap after last")
    Assert.Equal(WindowService.NextIndex(list, 999), 1, "unknown current starts at first")
    Assert.Equal(WindowService.NextIndex([], 0), 0, "empty list")

    Assert.Done()
}
