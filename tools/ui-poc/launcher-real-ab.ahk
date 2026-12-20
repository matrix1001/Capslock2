#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\..\tests\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk

; Measures the real LauncherUi (hidden/offscreen) with the same eight result
; rows used by launcher-row-prototype.ahk's A/B. It changes nothing in the
; live launcher: the converted result list is assigned only to the throwaway
; LauncherUi instance.

class RealAbWindow {
    Items := []
    Quicks := []
    ListVisible() => this.Items
    QuickWindows() => this.Quicks
    ActiveExe() => ""
    ActiveHwnd() => 0
    QWindowToggle(index) {
    }
    ToggleMaximizeWindow(hwnd) {
    }
    MoveWindowToMonitor(hwnd, monitorIndex) {
    }
    CloseWindow(hwnd) {
    }
}

class RealAbInput {
    ReleaseForInput() {
    }
    IsSuspended() => false
}

class RealAbHotkeys {
    TempBind(key, fn) {
    }
    TempUnbind(key) {
    }
}

class RealAbManaged {
    GetEntries() => []
}

class RealAbAi {
    Enabled() => false
    Actions() => []
}

class RealAbDummy {
}

BenchmarkRealLauncher()

BenchmarkRealLauncher() {
    theme := "dark"
    for arg in A_Args
        if (SubStr(arg, 1, 8) = "--theme=")
            theme := SubStr(arg, 9)
    if (theme != "light")
        theme := "dark"
    UiTheme.Apply(theme)
    try FileDelete(A_ScriptDir . "\launcher-real-ab.txt")
    dir := A_Temp . "\capslock2-real-ab-" . Random(100000, 999999)
    DirCreate(dir)
    store := ConfigStore({Path: dir . "\Settings.ini", Explicit: true}, NullReporter())
    store.Load()
    Loop 12 {
        i := A_Index
        store.Replace("LauncherCommand.Bench" . i, Map(
            "Label", "Benchmark 命令 " . i, "Alias", "bench" . i,
            "Program", "cmd.exe", "Arguments", "", "WorkingDir", "",
            "RunAsAdmin", "0", "Enabled", "1"))
    }
    registry := AdapterRegistry()
    RegisterBuiltinAdapters(registry, RealAbDummy())
    keymapSvc := KeymapService(registry, store, NullReporter())
    tasks := TaskHost((msg) => Log("task-error: " . msg))
    LauncherUi._apps := []
    LauncherUi._appsTick := A_TickCount
    converted := []
    for row in RealAbRows()
        converted.Push(Map("Id", row["Id"], "Kind", "command", "Title", row["Title"],
            "Subtitle", row["Subtitle"], "Badge", row["Badge"], "Hint", row["Hint"],
            "Pinned", row["Pinned"], "Stable", true, "ExePath", "",
            "IconPath", row["IconSource"]))
    DllCall("QueryPerformanceFrequency", "Int64*", &freq := 0)
    for renderer in ["classic", "canvas"] {
        store.Set("Palette", "Renderer", renderer)
        ui := LauncherUi(tasks, store, NullReporter(), registry, keymapSvc,
            RealAbWindow(), RealAbManaged(), RealAbAi(), Map(), RealAbInput(),
            RealAbHotkeys(), (*) => true)
        ui.Show(true)
        ; A hidden Gui has not painted; make the same offscreen window visible.
        ui._gui.Show("NoActivate x-10000 y-10000")
        Sleep(100)
        ui._results := converted
        ui._selected := 0
        ui._scroll := 0
        ui._mode := "search"
        ui._matchNotes := Map()
        ui._Render()
        Sleep(100)
        if ui._useCanvasRows {
            ui._canvasPaintCount := 0
            ui._canvasPaintTicks := 0
        }

        controls := WinGetControls("ahk_id " . ui._gui.Hwnd)
        t1 := Qpc()
        Loop 100
            DllCall("RedrawWindow", "Ptr", ui._gui.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0181)
        t2 := Qpc()
        ms := (t2 - t1) / 100 / freq * 1000
        Log("renderer=" . renderer)
        Log("results=" . ui._results.Length)
        Log("slots=" . ui._slots.Length)
        Log("child_controls=" . controls.Length)
        Log("width=" . ui._width . " height=" . ui._height)
        Log("full_repaint_ms=" . Format("{:.3}", ms))
        Log("canvas_paints=" . ui._canvasPaintCount)
        if ui._useCanvasRows
            Log("canvas_internal_ms=" . Format("{:.3}", ui._canvasPaintCount > 0
                ? ui._canvasPaintTicks / ui._canvasPaintCount / freq * 1000 : -1))
        if ui._useCanvasRows {
            ui._canvasPaintCount := 0
            ui._canvasPaintTicks := 0
        }
        t1 := Qpc()
        Loop 50 {
            ui._selected := Mod(A_Index, 2)
            ui._Render()
        }
        t2 := Qpc()
        Log("selection_flip_ms=" . Format("{:.3}", (t2 - t1) / 50 / freq * 1000))
        if ui._useCanvasRows {
            Log("selection_canvas_paints=" . ui._canvasPaintCount)
            Log("selection_canvas_internal_ms=" . Format("{:.3}", ui._canvasPaintCount > 0
                ? ui._canvasPaintTicks / ui._canvasPaintCount / freq * 1000 : -1))
            Log("last_clip=" . ui._canvasLastClipTop . ".." . ui._canvasLastClipBottom . " type=" . ui._canvasLastClipType)
            ui._canvasPaintCount := 0
            ui._canvasPaintTicks := 0
            t1 := Qpc()
            Loop 50
                DllCall("RedrawWindow", "Ptr", ui._canvasHwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0101)
            t2 := Qpc()
            Log("canvas_only_ms=" . Format("{:.3}", (t2 - t1) / 50 / freq * 1000))
            Log("canvas_only_paints=" . ui._canvasPaintCount)
            Log("canvas_only_internal_ms=" . Format("{:.3}", ui._canvasPaintCount > 0
                ? ui._canvasPaintTicks / ui._canvasPaintCount / freq * 1000 : -1))
        }
        shotName := "launcher-real-" . renderer . (theme = "light" ? "-light" : "") . ".png"
        RunWait('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' . A_ScriptDir
            . '\capture-window.ps1" ' . ui._gui.Hwnd . ' "' . A_ScriptDir . '\' . shotName . '"', , "Hide")
        ui._Close(false)
    }
    Log("paint_count_note=100 RedrawWindow calls per renderer")
    try DirDelete(dir, true)
    ExitApp(0)
}

RealAbRows() {
    notepadExe := A_WinDir . "\System32\notepad.exe"
    cmdExe := A_WinDir . "\System32\cmd.exe"
    shellDll := A_WinDir . "\System32\shell32.dll"
    winExe := A_WinDir . "\explorer.exe"
    return [
        Map("Id", "cmd:settings", "Title", "Capslock2 设置…", "Subtitle", "配置 · 界面主题与启动器", "Badge", "命令", "Hint", "Caps+Alt+1", "IconSource", "", "Pinned", false),
        Map("Id", "cmd:notes", "Title", "打开记事本", "Subtitle", "自定义命令 · notes", "Badge", "命令", "Hint", "Caps+Alt+2", "IconSource", "", "Pinned", false),
        Map("Id", "ai:translate", "Title", "翻译选中的文字", "Subtitle", "AI 动作 · Translate", "Badge", "AI", "Hint", "Caps+S", "IconSource", "", "Pinned", true),
        Map("Id", "app:vscode", "Title", "Visual Studio Code", "Subtitle", "应用程序 · Code.exe", "Badge", "应用", "Hint", "运行", "IconSource", notepadExe, "Pinned", false),
        Map("Id", "app:chrome", "Title", "Google Chrome", "Subtitle", "应用程序 · chrome.exe", "Badge", "应用", "Hint", "运行", "IconSource", winExe, "Pinned", false),
        Map("Id", "app:terminal", "Title", "Windows 终端", "Subtitle", "应用程序 · WindowsTerminal.exe", "Badge", "应用", "Hint", "运行", "IconSource", cmdExe, "Pinned", false),
        Map("Id", "app:explorer", "Title", "文件资源管理器", "Subtitle", "应用程序 · explorer.exe", "Badge", "应用", "Hint", "运行", "IconSource", winExe, "Pinned", false),
        Map("Id", "app:long", "Title", "A very long application title that should be clipped with an ellipsis cleanly", "Subtitle", "应用程序 · long-name.exe", "Badge", "应用", "Hint", "运行", "IconSource", shellDll, "Pinned", false)
    ]
}

Qpc() {
    DllCall("QueryPerformanceCounter", "Int64*", &ticks := 0)
    return ticks
}

Log(msg) {
    FileAppend(msg . "`n", A_ScriptDir . "\launcher-real-ab.txt", "UTF-8")
}
