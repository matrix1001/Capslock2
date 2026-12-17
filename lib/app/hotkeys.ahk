; Registers every hotkey the app needs. This is the only place allowed to call
; Hotkey()/HotIf().
class HotkeyBinder {
    _input := ""
    _reporter := ""
    _onToggleSuspend := ""
    _onPanic := ""
    _keys := []
    _temp := Map()
    _panicKey := ""

    __New(input, reporter, onToggleSuspend := "", onPanic := "") {
        this._input := input
        this._reporter := reporter
        this._onToggleSuspend := onToggleSuspend
        this._onPanic := onPanic
    }

    TempBind(key, fn) {
        try {
            ; "On" matters: TempUnbind disables the hotkey, and registering a
            ; new callback later does not re-enable it by itself. Without this,
            ; the second menu/picker use would have dead temporary hotkeys.
            Hotkey(key, fn, "On")
            this._temp[key] := true
        } catch as e {
            this._reporter.Error(Strings.T("临时热键 ") . key . Strings.T(" 注册失败：") . e.Message)
        }
    }

    TempUnbind(key) {
        if this._temp.Has(key) {
            try Hotkey(key, "Off")
            this._temp.Delete(key)
        }
    }

    BindAll() {
        this._Bind("*CapsLock", this._OnCapsDown.Bind(this))
        this._Bind("*CapsLock Up", this._OnCapsUp.Bind(this))

        HotIf((*) => this._input.IsCapturing)
        this._Bind("WheelUp", this._OnWheelUp.Bind(this))
        this._Bind("WheelDown", this._OnWheelDown.Bind(this))
        HotIf()

        ; While suspended, Caps+Esc is the explicit resume gesture. This hotkey
        ; only exists when Caps is physically held, so plain Esc is untouched.
        HotIf((*) => this._input.IsSuspended() and GetKeyState("CapsLock", "P"))
        this._Bind("*Esc", this._OnResumeHotkey.Bind(this))
        HotIf()

        HotIf((*) => this._input.BlockWinKeys)
        this._Bind("*LWin", (*) => 0)
        this._Bind("*RWin", (*) => 0)
        HotIf()
    }

    ; Registered even in --safe-mode: if the Caps hook is what broke, this is
    ; the one chord that still gets the user out. Called again by ReloadConfig,
    ; so a changed PanicHotkey (or an empty value, meaning disabled) takes
    ; effect without a full script reload. The new key is registered before the
    ; old one is released: a typo must not leave the user without an exit.
    BindPanic(key) {
        if not IsObject(this._onPanic)
            return
        key := Trim(key)
        if (key = this._panicKey)
            return
        if (key = "") {
            this._ReleaseKey(this._panicKey)
            this._panicKey := ""
            return
        }
        try Hotkey(key, this._OnPanicHotkey.Bind(this), "On")
        catch as e {
            this._reporter.Error(Strings.T("热键 ") . key . Strings.T(" 注册失败：") . e.Message)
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
        try Hotkey(key, "Off")
        for index, bound in this._keys {
            if (bound = key) {
                this._keys.RemoveAt(index)
                return
            }
        }
    }

    _OnPanicHotkey(*) {
        this._onPanic.Call()
    }

    UnbindAll() {
        for key in this._keys {
            try Hotkey(key, "Off")
        }
        this._keys := []
        this._panicKey := ""
        HotIf()
    }

    _Bind(key, fn) {
        try {
            Hotkey(key, fn, "On")
            this._keys.Push(key)
        } catch as e {
            this._reporter.Error(Strings.T("热键 ") . key . Strings.T(" 注册失败：") . e.Message)
        }
    }

    _OnCapsDown(*) {
        ; The vk07 trick suppresses the native CapsLock toggle while the layer
        ; is active. Suspended means "normal CapsLock", so don't send it then.
        if not this._input.IsSuspended()
            Send("{Blind}{vk07}")
        this._input.OnCapsDown()
    }

    _OnCapsUp(*) {
        this._input.OnCapsUp()
    }

    _OnResumeHotkey(*) {
        if IsObject(this._onToggleSuspend)
            this._onToggleSuspend.Call()
        else {
            this._input.Resume()
            this._reporter.Info(Strings.T("Capslock2 已恢复"))
        }
    }

    _OnWheelUp(*) {
        this._input.OnWheel("wheelup")
    }

    _OnWheelDown(*) {
        this._input.OnWheel("wheeldown")
    }
}
