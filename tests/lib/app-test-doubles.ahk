; Test doubles for the App composition-root tests. They keep the tests off the
; real tray notifications, hotkey table and error log while still recording
; everything the real collaborators would have reported.

class CaptureReporter {
    Messages := []
    Infos := []
    Warnings := []
    Errors := []

    Configure(config) {
    }
    SetTasks(tasks) {
    }
    Debug(msg, context := "") {
    }
    Info(msg, context := "") {
        this.Infos.Push(msg)
        this.Messages.Push(msg)
    }
    Warn(msg, context := "") {
        this.Warnings.Push(msg)
        this.Messages.Push(msg)
    }
    Error(msg, context := "") {
        this.Errors.Push(msg)
        this.Messages.Push("ERROR " . msg)
    }
    Log(level, msg, context := "") {
        if (level = "ERROR")
            this.Errors.Push(msg)
        else
            this.Warnings.Push(msg)
    }
    OpenLog() {
    }
    RecentErrors() => this.Errors
    RecentWarnings() => this.Warnings
    LogPath() => "(capture: no log file)"
}

; Records what HotkeyBinder would register without touching the OS hotkey
; table. BindPanic mirrors the real binder: a valid key replaces the old one,
; an invalid key keeps the working one and reports the failure, and an empty
; value releases the panic key.
class RecordingHotkeyBinder {
    _input := ""
    _reporter := ""
    _onToggleSuspend := ""
    _onPanic := ""
    _keys := []
    _temp := Map()
    _panicKey := ""

    __New(reporter) {
        this._reporter := reporter
    }

    TempBind(key, fn) {
        this._temp[key] := true
    }

    TempUnbind(key) {
        if this._temp.Has(key)
            this._temp.Delete(key)
    }

    BindAll() {
        for key in ["*CapsLock", "*CapsLock Up", "WheelUp", "WheelDown", "*Esc", "*LWin", "*RWin"]
            this._Bind(key)
    }

    BindPanic(key) {
        key := Trim(key)
        if (key = this._panicKey)
            return
        if (key = "") {
            this._ReleaseKey(this._panicKey)
            this._panicKey := ""
            return
        }
        if not RecordingHotkeyBinder.IsValidKey(key) {
            this._reporter.Error(Strings.T("热键 ") . key . Strings.T(" 注册失败：") . "invalid hotkey")
            return
        }
        this._keys.Push(key)
        oldKey := this._panicKey
        this._panicKey := key
        this._ReleaseKey(oldKey)
    }

    _ReleaseKey(key) {
        if (key = "")
            return
        for index, bound in this._keys {
            if (bound = key) {
                this._keys.RemoveAt(index)
                return
            }
        }
    }

    UnbindAll() {
        this._keys := []
        this._panicKey := ""
    }

    _Bind(key) {
        this._keys.Push(key)
    }

    static IsValidKey(key) {
        if RegExMatch(key, "^[#!^+<>*~$]*F(?:[1-9]|1[0-9]|2[0-4])$")
            return true
        rest := RegExReplace(key, "^[#!^+<>*~$]*", "")
        if RegExMatch(rest, "^[A-Za-z0-9]$")
            return true
        for name in ["Esc", "Escape", "Tab", "Space", "Enter", "Return", "Backspace", "BS"
            , "Delete", "Del", "Insert", "Ins", "Home", "End", "PgUp", "PgDn"
            , "Up", "Down", "Left", "Right", "AppsKey", "CapsLock", "NumLock", "ScrollLock"
            , "PrintScreen", "Pause", "Break", "CtrlBreak", "Numpad0", "Numpad1", "Numpad2"
            , "Numpad3", "Numpad4", "Numpad5", "Numpad6", "Numpad7", "Numpad8", "Numpad9"
            , "NumpadDot", "NumpadDiv", "NumpadMult", "NumpadAdd", "NumpadSub", "NumpadEnter"] {
            if (rest = name)
                return true
        }
        return false
    }
}
