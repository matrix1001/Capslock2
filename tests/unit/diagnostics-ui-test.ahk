#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\ui\ui_theme.ahk
#Include ..\..\lib\ui\ui_placement.ahk
#Include ..\..\lib\ui\ui_text.ahk
#Include ..\..\lib\ui\ui_motion.ahk
#Include ..\..\lib\ui\ui_skin.ahk
#Include ..\..\lib\ui\ui_dark.ahk
#Include ..\..\lib\ui\notify.ahk
#Include ..\..\lib\ui\diagnostics.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

    logPath := A_Temp . "\capslock2-diagnostics-test-" . Random(100000, 999999) . ".log"
    logUi := Notifier(logPath, true)
    logUi.Log("WARN", "careful", "test")

    snapshot := Map(
        "AppVersion", "3.1.0", "AhkVersion", "2.0.33", "Bits", 64,
        "Script", "C:\app\capslock2.ahk", "WorkingDir", "C:\app",
        "Config", "C:\cfg\Settings.ini", "Pinned", true,
        "ConfigReadOnly", false, "ConfigReadFailed", false,
        "ConfigWarnings", 2, "UserAdapters", "loaded",
        "Uptime", 42, "LastReload", "09:51:00", "SafeMode", false,
        "Autostart", "installed (this config)",
        "MsgLevel", 1, "Proxy", "localhost:1234 (enabled)",
        "Suspended", false, "Latched", true, "Capturing", true,
        "Hook", "running", "HookRestarts", 0, "Admin", false,
        "Layer", "base", "CapsLock", "off (physical up)",
        "Foreground", "notepad.exe", "KeymapDisabled", 1, "KeymapAdvisories", 2,
        "Managed", [Map("Name", "SSHD", "State", "Running", "Detail", "PID 1")],
        "Warnings", logUi.RecentWarnings(),
        "Errors", [],
        "LogPath", "C:\cfg\error.log"
    )
    ui := DiagnosticsUi(() => snapshot, NullReporter(), () => 0)
    text := ui._Format()
    Assert.Contains(text, "Capslock2 诊断", "header")
    Assert.Contains(text, "配置        C:\cfg\Settings.ini", "config line")
    Assert.Contains(text, "配置告警    2", "config warnings line")
    Assert.Contains(text, "运行时长    42 秒", "uptime line")
    Assert.Contains(text, "开机启动    已安装（当前配置）", "autostart line")
    Assert.Contains(text, "前台        notepad.exe", "foreground line")
    Assert.Contains(text, "键位        1 个禁用，2 个不可抑制", "keymap line")
    Assert.Contains(text, "修饰层锁定  是", "latch line")
    Assert.Contains(text, "SSHD  [运行中]  PID 1", "managed line")
    Assert.Contains(text, "careful", "warning line")
    Assert.Contains(text, "（本次运行无）", "empty errors")
    Assert.Contains(text, "最近一次 AI 失败（本次运行）", "AI failure section heading")
    Assert.Contains(text, "（本次运行无）", "no AI failure yet")
    aiFailureSnapshot := snapshot.Clone()
    aiFailureSnapshot["LastAiFailure"] := Map(
        "Time", "10:20:30", "Action", "AI 小助手", "Model", "deepseek-flash",
        "Stream", true, "Web", true, "Round", 2, "Stage", "timeout",
        "Message", "AI 请求超时", "AutoRetried", true, "StreamFallback", false)
    aiFailureUi := DiagnosticsUi(() => aiFailureSnapshot, NullReporter(), () => 0)
    failureText := aiFailureUi._Format()
    Assert.Contains(failureText, "deepseek-flash", "AI failure names the model")
    Assert.Contains(failureText, "第 2 轮", "AI failure shows the round")
    Assert.Contains(failureText, "请求超时", "AI failure shows the timeout stage")
    Assert.Contains(failureText, "已自动重试", "AI failure shows auto-retry")
    Assert.Contains(failureText, "AI 请求超时", "AI failure keeps the error digest")
    try FileDelete(logPath)

    ; A probe that throws must not prevent the panel from being formatted.
    broken := DiagnosticsUi(BrokenSnapshot, NullReporter(), () => 0)
    brokenText := broken._Format()
    Assert.Contains(brokenText, "快照失败", "snapshot failure is reported")
    Assert.Contains(brokenText, "probe exploded", "snapshot failure keeps the message")

    Assert.Done()
}

BrokenSnapshot() {
    throw ValueError("probe exploded")
}
