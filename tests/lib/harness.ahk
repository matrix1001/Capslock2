#Requires AutoHotkey v2.0.33+
#Warn All, StdOut

; Every module calls Strings.T() for user-visible text, so the tables must be
; present in every test no matter which subset of lib/ it includes.
#Include ..\..\lib\ui\strings.ahk
#Include ..\..\lib\ui\strings_settings.ahk
#Include ..\..\lib\ui\strings_panels.ahk
#Include ..\..\lib\ui\strings_app.ahk
#Include ..\..\lib\ui\strings_services.ahk

; Test harness: any uncaught error becomes a log line and a non-zero exit,
; never a modal dialog that steals focus from the user.
OnError(TestHarnessError)

; App.Start() normally installs App._OnError, which would swallow an uncaught
; test error. App tests use the hermetic seam (which never replaces this
; handler) and call this again after every Start so the fail-fast handler is
; definitely the active one.
InstallHarnessErrorHandler() {
    OnError(TestHarnessError)
}

TestHarnessError(err, mode) {
    path := A_ScriptDir . "\" . A_ScriptName . ".result.txt"
    FileAppend("ERROR " . err.Message . " @ " . err.File . ":" . err.Line . " extra=" . err.Extra . "`n" . err.Stack . "`n", path, "UTF-8")
    ExitApp(2)
    return true
}
