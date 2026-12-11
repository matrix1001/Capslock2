#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\bootstrap.ahk

perfPath := A_ScriptDir . "\..\.audit\startup-perf.log"
perfDir := A_Temp . "\capslock2-perf-" . Random(100000, 999999)
DirCreate(perfDir)
configPath := perfDir . "\Settings.ini"
FileAppend("[Basic]`nAdmin=0`nStartUp=0`nSettingMonitor=0`nScriptMonitor=0`n`n[Notify]`nMsgLevel=3`n", configPath, "UTF-8-RAW")

started := A_TickCount
instance := App(true)
instance.Start(configPath)
cold := A_TickCount - started

times := []
loop 100 {
    started := A_TickCount
    instance.ReloadConfig()
    times.Push(A_TickCount - started)
}
total := 0
for elapsed in times
    total += elapsed
average := Round(total / times.Length, 1)

FileAppend("cold_ms=" . cold . "`nreload_ms_avg=" . average . "`nreload_ms_all=" . JoinValues(times, ",") . "`n", perfPath, "UTF-8")
try DirDelete(perfDir, true)
ExitApp()

JoinValues(values, separator) {
    joined := ""
    for item in values
        joined .= (joined = "" ? "" : separator) . item
    return joined
}
