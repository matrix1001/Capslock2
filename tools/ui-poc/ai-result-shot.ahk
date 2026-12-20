#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\..\tests\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk

; Visual probe for the standalone AiChatPopup result window. Uses a local
; view-only stub (no network) and writes ai-result-composer.png.

class AiResultShotHotkeys {
    TempBind(key, fn) {
    }
    TempUnbind(key) {
    }
}

RunAiResultShot()

RunAiResultShot() {
    tasks := TaskHost((msg) => FileAppend("task-error: " . msg . "`n",
        A_Temp . "\capslock2-ai-result-shot.log", "UTF-8"))
    chat := AiChatPopup(tasks, AiResultShotHotkeys())
    chat.SetOnDismiss((*) => 0)
    chat.SetOnRegenerate((*) => 0)
    chat.SetOnCancel((*) => 0)
    chat.SetOnFollowUp((text) => 0)
    chat.SetOnInputRequest((*) => 0)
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
            Map("Kind", "ask", "Round", 1, "Text", "autohotkey 是什么"),
            Map("Kind", "ai", "Round", 1, "Text", answer)
        ])
    chat.Show(view)
    try chat.FocusComposer()
    Sleep(700)
    RunWait('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' . A_ScriptDir
        . '\capture-window.ps1" ' . chat._gui.Hwnd . ' "' . A_ScriptDir
        . '\ai-result-composer.png" -Screen', , "Hide")
    chat.Dismiss()
    ExitApp(0)
}
