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
    _mainKeys := Map()
    _mainFns := Map()
    _contextId := "default"

    __New(input, reporter, onToggleSuspend := "", onPanic := "") {
        this._input := input
        this._reporter := reporter
        this._onToggleSuspend := onToggleSuspend
        this._onPanic := onPanic
    }

    TempBind(key, fn) {
        id := HotkeyBinder.KeyId(key)
        ; A temporary binding must never shadow a permanent/panic hotkey:
        ; TempUnbind would otherwise disable the shared key variant.
        if this._HasDefaultPersistent(id) {
            this._reporter.Error(Strings.T("临时热键 ") . key . Strings.T(" 注册失败：")
                . Strings.T("检测到可能的冲突：") . key)
            return
        }
        try {
            ; "On" matters: TempUnbind disables the hotkey, and registering a
            ; new callback later does not re-enable it by itself. Without this,
            ; the second menu/picker use would have dead temporary hotkeys.
            Hotkey(key, fn, "On")
            this._temp[id] := {Key: key, Fn: fn}
        } catch as e {
            this._reporter.Error(Strings.T("临时热键 ") . key . Strings.T(" 注册失败：") . e.Message)
        }
    }

    TempUnbind(key) {
        id := HotkeyBinder.KeyId(key)
        if not this._temp.Has(id)
            return
        info := this._temp[id]
        this._temp.Delete(id)
        ; If the panic hotkey took over this key while the temporary binding was
        ; active, the panic handler now owns it; leave it enabled.
        if this._HasDefaultPersistent(id)
            return
        try Hotkey(info.Key, "Off")
    }

    BindAll() {
        this._contextId := "default"
        this._Bind("*CapsLock", this._OnCapsDown.Bind(this))
        this._Bind("*CapsLock Up", this._OnCapsUp.Bind(this))

        HotIf((*) => this._input.IsCapturing)
        this._contextId := "capturing"
        this._Bind("WheelUp", this._OnWheelUp.Bind(this))
        this._Bind("WheelDown", this._OnWheelDown.Bind(this))
        HotIf()
        this._contextId := "default"

        ; While suspended, Caps+Esc is the explicit resume gesture. This hotkey
        ; only exists when Caps is physically held, so plain Esc is untouched.
        HotIf((*) => this._input.IsSuspended() and GetKeyState("CapsLock", "P"))
        this._contextId := "suspended"
        this._Bind("*Esc", this._OnResumeHotkey.Bind(this))
        HotIf()
        this._contextId := "default"

        HotIf((*) => this._input.BlockWinKeys)
        this._contextId := "blockwin"
        ; A suppressing hook hotkey takes priority over InputHook, so the
        ; InputHook never sees Win and cannot set _winHeld by itself. Forward
        ; both edges here, still returning 0 so the Start menu stays blocked.
        this._Bind("*LWin", this._OnBlockedWinDown.Bind(this, "lwin"))
        this._Bind("*LWin Up", this._OnBlockedWinUp.Bind(this, "lwin"))
        this._Bind("*RWin", this._OnBlockedWinDown.Bind(this, "rwin"))
        this._Bind("*RWin Up", this._OnBlockedWinUp.Bind(this, "rwin"))
        HotIf()
        this._contextId := "default"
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
            oldKey := this._panicKey
            this._panicKey := ""
            this._ReleaseKey(oldKey)
            return
        }
        try Hotkey(key, this._OnPanicHotkey.Bind(this), "On")
        catch as e {
            this._reporter.Error(Strings.T("热键 ") . key . Strings.T(" 注册失败：") . e.Message)
            return
        }
        oldKey := this._panicKey
        sameId := oldKey != "" and HotkeyBinder.KeyId(oldKey) = HotkeyBinder.KeyId(key)
        if (sameId)
            this._ReplaceLastKey(oldKey, key)
        else
            this._keys.Push(key)
        this._panicKey := key
        if (oldKey != "" and not sameId)
            this._ReleaseKey(oldKey)
    }

    ; Only disable the key when no other owner still needs it, and restore a
    ; permanent/temporary handler if the panic hotkey had shadowed it.
    _ReleaseKey(key) {
        if (key = "")
            return
        id := HotkeyBinder.KeyId(key)
        ; Remove the last matching entry: the panic registration is appended
        ; after any permanent binding of the same physical key, and ReleaseKey
        ; must not drop the permanent binding's entry from _keys.
        loop this._keys.Length {
            index := this._keys.Length - A_Index + 1
            if (HotkeyBinder.KeyId(this._keys[index]) = id) {
                this._keys.RemoveAt(index)
                break
            }
        }
        if (this._OwnedByMain(id, "default")) {
            info := this._mainFns[id]["default"]
            try Hotkey(info.Key, info.Fn, "On")
        } else if this._temp.Has(id) {
            info := this._temp[id]
            try Hotkey(info.Key, info.Fn, "On")
        }
        if this._HasDefaultOwner(id)
            return
        try Hotkey(key, "Off")
    }

    _OnPanicHotkey(*) {
        this._onPanic.Call()
    }

    UnbindAll() {
        for key in this._keys {
            try Hotkey(key, "Off")
        }
        for id, info in this._temp
            try Hotkey(info.Key, "Off")
        this._keys := []
        this._temp := Map()
        this._mainKeys := Map()
        this._mainFns := Map()
        this._panicKey := ""
        this._contextId := "default"
        HotIf()
    }

    _Bind(key, fn) {
        try {
            Hotkey(key, fn, "On")
            id := HotkeyBinder.KeyId(key)
            if not this._mainKeys.Has(id)
                this._mainKeys[id] := Map()
            this._mainKeys[id][this._contextId] := true
            if not this._mainFns.Has(id)
                this._mainFns[id] := Map()
            this._mainFns[id][this._contextId] := {Key: key, Fn: fn}
            this._keys.Push(key)
        } catch as e {
            this._reporter.Error(Strings.T("热键 ") . key . Strings.T(" 注册失败：") . e.Message)
        }
    }

    _ReplaceLastKey(oldKey, newKey) {
        id := HotkeyBinder.KeyId(oldKey)
        loop this._keys.Length {
            index := this._keys.Length - A_Index + 1
            if (HotkeyBinder.KeyId(this._keys[index]) = id) {
                this._keys[index] := newKey
                return
            }
        }
        this._keys.Push(newKey)
    }

    _OwnedByMain(id, contextId := "") {
        if not this._mainKeys.Has(id)
            return false
        if (contextId = "")
            return true
        return this._mainKeys[id].Has(contextId)
    }

    ; Default-context owners are the ones a TempBind/TempUnbind (default
    ; context) can collide with. Context-specific bindings such as the
    ; capturing WheelUp/Down or suspended *Esc use separate HotIf variants.
    _HasDefaultPersistent(id) {
        if this._OwnedByMain(id, "default")
            return true
        return this._panicKey != "" and HotkeyBinder.KeyId(this._panicKey) = id
    }

    _HasDefaultOwner(id) {
        return this._HasDefaultPersistent(id) or this._temp.Has(id)
    }

    ; Case/spelling-normalized hotkey identity for ownership checks. "$", "*"
    ; and "~" are options on the same physical key, so ignore them here too.
    static KeyId(key) {
        id := StrLower(RegExReplace(Trim(key), "\s+", ""))
        while (id != "" and (SubStr(id, 1, 1) = "$" or SubStr(id, 1, 1) = "*" or SubStr(id, 1, 1) = "~"))
            id := SubStr(id, 2)
        if (id = "escape")
            return "esc"
        if (id = "return")
            return "enter"
        return id
    }

    _OnCapsDown(*) {
        ; The vk07 trick suppresses the native CapsLock toggle while the layer
        ; can capture. Use SendEvent rather than the default SendInput: SendInput
        ; temporarily removes AutoHotkey's keyboard hook, so while Caps is held
        ; (and auto-repeating) native key events can slip through, toggle
        ; CapsLock, or miss the key-up entirely and leave the layer stuck.
        ; Suspended and fullscreen-disabled both mean "normal CapsLock", so
        ; don't swallow it in those cases.
        if not this._input.ShouldUseNativeCaps()
            SendEvent("{Blind}{vk07}")
        this._input.OnCapsDown()
    }

    _OnCapsUp(*) {
        this._input.OnCapsUp()
    }

    _OnBlockedWinDown(name, *) {
        this._input.OnKeyDown({Name: name, Kind: "modifier"})
        return 0
    }

    _OnBlockedWinUp(name, *) {
        this._input.OnKeyUp({Name: name, Kind: "modifier"})
        return 0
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
