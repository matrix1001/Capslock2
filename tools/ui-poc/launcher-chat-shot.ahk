#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\..\tests\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk

; Visual probe for the single-window launcher -> AI chat transition.
; It injects the real AiChatPopup into the real LauncherUi, answers through a
; local view-only registry entry (no network), captures the settled window,
; and verifies Esc closes the launcher directly from chat.

class ShotWindow {
    ListVisible() => []
    QuickWindows() => []
    ActiveExe() => ""
    ActiveHwnd() => 0
    ToggleMaximizeWindow(hwnd) {
    }
    MoveWindowToMonitor(hwnd, monitorIndex) {
    }
    CloseWindow(hwnd) {
    }
    QWindowToggle(index) {
    }
}

class ShotInput {
    ReleaseForInput() {
    }
    IsSuspended() => false
}

class ShotHotkeys {
    TempBind(key, fn) {
    }
    TempUnbind(key) {
    }
}

class ShotManaged {
    GetEntries() => []
}

class ShotAi {
    Enabled() => true
    Actions() => []
}

class ShotDummy {
}

class ShotAiRegistry {
    Chat := ""
    Query := ""
    __New(chat) {
        this.Chat := chat
    }
    Get(name) {
        return this
    }
    Call(args) {
        this.Query := args.Length ? "" . args[1] : ""
        answer := "AutoHotkey 是一款面向 Windows 的免费开源自动化脚本语言。它可以监听键盘和鼠标、控制窗口，并把重复操作写成简短脚本。`n`n"
            . "常见用途：`n`n"
            . "1. **快捷键与热字串**：把自定义按键或缩写展开成常用文本和操作。`n`n"
            . "2. **窗口与桌面自动化**：启动程序、切换窗口、移动鼠标、发送按键并填写表单。`n`n"
            . "3. **键位重映射**：用 CapsLock 等按键组合出更适合自己的操作层。`n`n"
            . "4. **小型工具**：读取系统信息、调用 Windows API，或把脚本编译成独立程序。`n`n"
            . "AutoHotkey 使用自己的 AHK v2 语法。和通用编程语言相比，它更擅长把 Windows 里的重复劳动直接封装成一个热键。"
        view := Map("Session", 77, "Label", "小助手", "Round", 1, "MaxTurns", 5,
            "Status", "ready", "CanFollowUp", true, "Assistant", true,
            "Blocks", [
                Map("Kind", "ask", "Round", 1, "Text", this.Query),
                Map("Kind", "ai", "Round", 1, "Text", answer)
            ])
        this.Chat.SetOnDismiss((*) => 0)
        this.Chat.SetOnRegenerate((*) => 0)
        this.Chat.SetOnCancel((*) => 0)
        this.Chat.SetOnFollowUp((text) => 0)
        this.Chat.SetOnInputRequest((*) => 0)
        this.Chat.Show(view)
        this.Chat.FocusComposer()
    }
}

RunShot()

RunShot() {
    dir := A_Temp . "\capslock2-chat-shot-" . Random(100000, 999999)
    DirCreate(dir)
    store := ConfigStore({Path: dir . "\Settings.ini", Explicit: true}, NullReporter())
    store.Load()
    registry := AdapterRegistry()
    RegisterBuiltinAdapters(registry, ShotDummy())
    keymapSvc := KeymapService(registry, store, NullReporter())
    tasks := TaskHost((msg) => FileAppend("task-error: " . msg . "`n", A_ScriptDir . "\launcher-chat-shot.log", "UTF-8"))
    LauncherUi._apps := []
    LauncherUi._appsTick := A_TickCount
    chat := AiChatPopup(tasks, ShotHotkeys())
    ui := LauncherUi(tasks, store, NullReporter(), registry, keymapSvc,
        ShotWindow(), ShotManaged(), ShotAi(), Map(), ShotInput(), ShotHotkeys(),
        (*) => true, "", "", chat)
    ui.Show(true)
    ui._hiddenMode := false
    ui._gui.Show(Format("NoActivate x{} y{}", ui._placedX, ui._placedY))
    Sleep(100)
    FileAppend("initial_top=" . ui._placedY . " input_top=" . (ui._placedY + ui._topPad) . "`n",
        A_ScriptDir . "\launcher-chat-shot.log", "UTF-8")
    ui._registry := ShotAiRegistry(chat)
    ui._edit.Value := "autohotkey 是什么"
    ui._RefreshResults()
    Sleep(150)
    RunWait('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' . A_ScriptDir
        . '\capture-window.ps1" ' . ui._gui.Hwnd . ' "' . A_ScriptDir
        . '\launcher-real-search.png" -Screen', , "Hide")
    ui._ActivateSelected()
    Sleep(700)
    ui._gui.GetPos(&x, &y, &w, &h)
    FileAppend("mode=" . ui._mode . " width=" . w . " height=" . h . " top=" . y . " bottom=" . (y + h)
        . " input_top_after=" . (y + chat._composerY) . "`n",
        A_ScriptDir . "\launcher-chat-shot.log", "UTF-8")
    RunWait('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' . A_ScriptDir
        . '\capture-window.ps1" ' . ui._gui.Hwnd . ' "' . A_ScriptDir
        . '\launcher-real-chat.png" -Screen', , "Hide")
    ui._OnEscape()
    Sleep(100)
    FileAppend("after_esc_closed=" . (not IsObject(ui._gui)) . "`n",
        A_ScriptDir . "\launcher-chat-shot.log", "UTF-8")
    if IsObject(ui._gui)
        ui._Close(false)
    try DirDelete(dir, true)
    ExitApp(0)
}
