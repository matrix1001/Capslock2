; Owns the InputHook and key normalization; knows nothing about Caps state.
class HookHost {
    _ih := ""
    _capture := ""
    _onDown := ""
    _onUp := ""
    _generation := 0

    __New(onDown, onUp) {
        this._onDown := onDown
        this._onUp := onUp
    }

    IsHealthy() {
        try return IsObject(this._ih) and this._ih.InProgress
        catch
            return false
    }

    Start(suppressKeys := []) {
        this.Stop()
        ; Do not use the "V" option here: it sets VisibleText/VisibleNonText,
        ; and V overrides S unless +S is used. A plain S for {All} would leave
        ; text keys such as "s" visible.
        ih := InputHook()
        ih.KeyOpt("{All}", "N")
        ; While Caps is held, swallow every non-modifier key so unbound keys
        ; cannot leak into the foreground app. Caps, physical modifiers, mouse
        ; buttons and the wheel stay live for the hotkey layer.
        ih.KeyOpt("{All}", "+S")
        for key in ["CapsLock", "LAlt", "RAlt", "LWin", "RWin", "LShift", "RShift", "LCtrl", "RCtrl", "LButton", "RButton", "MButton", "XButton1", "XButton2", "WheelUp", "WheelDown"] {
            try ih.KeyOpt(key, "-S")
        }
        for name in suppressKeys {
            key := HookHost.ToIHKey(name)
            if (key != "")
                ih.KeyOpt(key, "+S")
        }
        ih.OnKeyDown := this._HandleDown.Bind(this)
        ih.OnKeyUp := this._HandleUp.Bind(this)
        ih.Start()
        this._ih := ih
    }

    Stop() {
        this._generation += 1
        ih := this._ih
        this._ih := ""
        if IsObject(ih)
            try ih.Stop()
    }

    StopAsync(tasks) {
        tasks.Once(this.StopIfCurrent.Bind(this, this._generation))
    }

    StopIfCurrent(generation) {
        if (generation != this._generation)
            return
        this.Stop()
    }

    CaptureNext(callback) {
        this.CancelCapture()
        ih := InputHook("V")
        ih.KeyOpt("{All}", "N")
        ih.OnKeyDown := (hook, vk, sc) => this._FinishCapture(vk, sc, callback)
        ih.Start()
        this._capture := ih
    }

    CancelCapture() {
        if (this._capture != "") {
            try this._capture.Stop()
            this._capture := ""
        }
    }

    _FinishCapture(vk, sc, callback) {
        info := HookHost.Normalize(vk, sc)
        this.CancelCapture()
        if (info.Name != "")
            callback.Call(info.Name)
    }

    IsCapsPhysicallyDown() => GetKeyState("CapsLock", "P")

    IsWinPhysicallyDown() {
        return GetKeyState("LWin", "P") or GetKeyState("RWin", "P")
    }

    _HandleDown(ih, vk, sc) {
        info := HookHost.Normalize(vk, sc)
        if (info.Name != "")
            this._onDown.Call(info)
    }

    _HandleUp(ih, vk, sc) {
        info := HookHost.Normalize(vk, sc)
        if (info.Name != "")
            this._onUp.Call(info)
    }

    static Normalize(vk, sc) {
        raw := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
        if (raw = "")
            return {Name: "", Kind: "unknown"}
        if (raw = "CapsLock")
            return {Name: "capslock", Kind: "caps"}

        lower := StrLower(raw)
        static mods := Map(
            "lwin", "lwin", "rwin", "rwin", "lalt", "lalt", "ralt", "ralt",
            "lshift", "lshift", "rshift", "rshift",
            "lctrl", "lctrl", "rctrl", "rctrl",
            "lcontrol", "lctrl", "rcontrol", "rctrl"
        )
        if mods.Has(lower)
            return {Name: mods[lower], Kind: "modifier"}

        return {Name: Keymap.NormalizeKey(raw), Kind: "key"}
    }

    static ToIHKey(name) {
        return Keymap.SendKeyName(name)
    }
}
