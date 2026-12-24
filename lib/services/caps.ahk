class SystemClock {
    Now() => A_TickCount
}

; CapsLock state machine. All side effects go through injected collaborators,
; so the transitions can be unit tested without a real hook or real time.
class CapsController {
    _hook := ""
    _keymap := ""
    _window := ""
    _tasks := ""
    _reporter := ""
    _settings := ""
    _clock := ""
    _onStateChange := ""
    _onUnbound := ""

    _state := "Idle"
    _latched := false
    _suspended := false
    _capsDownTick := 0
    _keysConsumed := false
    _altHeld := false
    _winHeld := false
    _winPreHeld := false
    _lastTapTick := 0
    _layerExe := ""
    _shortThreshold := 250
    _hookRestarts := 0
    _capsToggles := 0
    _unboundNotified := Map()

    __New(hook, keymap, window, tasks, reporter, settings, clock := "", onStateChange := "",
        onUnbound := "") {
        this._hook := hook
        this._keymap := keymap
        this._window := window
        this._tasks := tasks
        this._reporter := reporter
        this._settings := settings
        this._clock := IsObject(clock) ? clock : SystemClock()
        this._onStateChange := onStateChange
        this._onUnbound := onUnbound
    }

    StartSafety() {
        this._tasks.Every("input.safety", 500, () => this.SafetyCheck())
    }

    StopSafety() {
        this._tasks.Cancel("input.safety")
    }

    ; A config reload can bind a key that was warned about earlier; allow the
    ; next unbound press to be reported again.
    ResetUnboundNotices() {
        this._unboundNotified := Map()
    }

    ; === Caps key ===
    OnCapsDown() {
        if this._suspended {
            ; While suspended, let Caps behave like the normal CapsLock key:
            ; do not resume the layer, but toggle CapsLock on release.
            this._capsDownTick := this._clock.Now()
            this._state := "SuspendedHeld"
            return
        }
        if this._IsFullScreenBlocked() {
            this._ReleaseForFullScreen()
            return
        }
        if (this._state = "Held")
            return

        this._capsDownTick := this._clock.Now()
        this._keysConsumed := false
        this._altHeld := false
        this._winHeld := false
        this._winPreHeld := this._hook.IsWinPhysicallyDown()
        this._state := "Held"
        this._layerExe := this._window.ActiveExe()
        if not this._latched
            this._hook.Start(this._keymap.SuppressedKeys(this._layerExe))
        this._NotifyState()
    }

    OnCapsUp() {
        if this._suspended {
            if (this._state = "SuspendedHeld") {
                this._state := "Idle"
                ; A Caps+Esc resume is handled by the *Esc hotkey, which calls
                ; Resume() and resets _state before this runs; don't toggle
                ; CapsLock in that case.
                this.ToggleCapsLock()
            }
            this._NotifyState()
            return
        }
        if (this._state = "Held" and this._IsFullScreenBlocked()) {
            this._ReleaseForFullScreen()
            return
        }
        if (this._state != "Held")
            return
        this._state := "Idle"
        shortPress := this._IsShortPress() and not this._keysConsumed
        this._NotifyState()

        if this._latched {
            ; In a latched layer, an untouched Caps press is an unlock gesture
            ; whether it is a quick tap or a long hold. Requiring a short press
            ; made a long hold look stuck: the layer stayed active after release.
            if shortPress or not this._keysConsumed
                this._Unlatch()
            return
        }

        if (shortPress and this._LatchEnabled() and this._IsDoubleTap()) {
            this._EnterLatch()
            ; The first tap already ran the short action. Replaying an
            ; arbitrary action here would fire it twice (two Escapes, two IME
            ; switches). ToggleCapsLock is the exception: its first toggle must
            ; be undone so latching does not change CapsLock state.
            action := this._keymap.ShortPress()
            if (IsObject(action) and this._IsCapsToggle(action))
                this._tasks.Once(() => this._RunAction(action))
            this._lastTapTick := this._clock.Now()
            return
        }

        this._hook.StopAsync(this._tasks)
        if shortPress {
            this._RunShortPress()
            this._lastTapTick := this._clock.Now()
        }
    }

    ; === Hook events ===
    OnKeyDown(info) {
        if this._IsFullScreenBlocked() {
            this._ReleaseForFullScreen()
            return
        }
        if (info.Kind = "modifier") {
            this._TrackModifier(info.Name, true)
            return
        }
        if (this._latched and info.Name = "esc") {
            ; Latch Esc is an unlock key, not the suspend shortcut. Caps+Esc
            ; toggles suspend only while the layer is not latched.
            this._Unlatch()
            return
        }
        if (this._state = "Held" and not this._hook.IsCapsPhysicallyDown()) {
            this._Recover()
            return
        }
        ; CapsLock itself is handled by the CapsLock hotkeys (OnCapsDown/Up).
        ; The InputHook also reports it as a key; treating that as an ordinary
        ; unbound key consumed the short press and showed a bogus notice.
        if (info.Kind = "caps")
            return
        if not this.IsCapturing
            return
        this._DispatchKey(info.Name)
    }

    OnKeyUp(info) {
        ; The CapsLock hotkey is the primary path. InputHook can also see the
        ; key-up (CapsLock is deliberately left unsuppressed), so use it as a
        ; fallback when the hotkey path misses the release and would otherwise
        ; leave the layer stuck as if Caps were still held.
        if (info.Kind = "caps") {
            if (this._state = "Held" and not this._suspended)
                this.OnCapsUp()
            return
        }
        if (info.Kind = "modifier")
            this._TrackModifier(info.Name, false)
    }

    OnWheel(direction) {
        if this._suspended or not this.IsCapturing
            return
        this._DispatchKey(direction)
    }

    ; === State queries ===
    IsCapturing {
        get {
            if this._IsFullScreenBlocked()
                return false
            if this._latched
                return true
            if (this._state != "Held")
                return false
            return this._hook.IsCapsPhysicallyDown()
        }
    }

    BlockWinKeys {
        get {
            return this.IsCapturing and not this._winPreHeld
        }
    }

    IsSuspended() => this._suspended
    IsLatched() => this._latched
    HookRestarts() => this._hookRestarts

    ; The hotkey layer must suppress the native CapsLock toggle only while the
    ; modifier layer can actually capture. Suspension and fullscreen policy keep
    ; CapsLock native; otherwise a fullscreen user would get neither the layer
    ; nor the normal CapsLock behavior.
    ShouldUseNativeCaps() {
        return this._suspended or this._IsFullScreenBlocked()
    }

    HookStatus() {
        if this._suspended
            return "suspended"
        if (this._state = "Held" or this._latched)
            return this._hook.IsHealthy() ? "running" : "stopped"
        return "idle"
    }

    CaptureNext(callback) => this._hook.CaptureNext(callback)
    CancelCapture() => this._hook.CancelCapture()

    CurrentLayer() {
        if (not this._latched and this._state != "Held")
            return "-"
        return this._altHeld ? "alt" : this._winHeld ? "win" : "base"
    }

    ; === Suspend / recovery ===
    Suspend() {
        if this._latched
            this._Unlatch()
        this._suspended := true
        this._state := "Idle"
        this.StopSafety()
        this._hook.Stop()
        this._NotifyState()
    }

    Resume() {
        this._suspended := false
        this._state := "Idle"
        this.StartSafety()
        this._NotifyState()
    }

    ToggleCapsLock() {
        this._capsToggles += 1
        SetCapsLockState(GetKeyState("CapsLock", "T") = 1 ? "AlwaysOff" : "AlwaysOn")
    }

    CapsToggles() => this._capsToggles

    SafetyCheck() {
        if this._IsFullScreenBlocked() {
            this._ReleaseForFullScreen()
            return
        }
        if (this._state = "Held" and not this._hook.IsCapsPhysicallyDown()) {
            this._Recover()
            return
        }
        ; Windows can stop the low-level hook while the state machine still
        ; believes it is capturing. Restart it before the user notices.
        if ((this._state = "Held" or this._latched) and not this._hook.IsHealthy()) {
            try {
                this._hook.Start(this._keymap.SuppressedKeys(this._layerExe))
                this._hookRestarts += 1
                this._reporter.Warn(Format(Strings.T("输入钩子已重启（{}）"), this._hookRestarts), "input")
            } catch as e {
                this._reporter.Warn(Strings.T("重启输入钩子失败：") . e.Message, "input")
            }
        }
    }

    _Recover() {
        this._state := "Idle"
        this._keysConsumed := false
        this._hook.StopAsync(this._tasks)
        this._NotifyState()
    }

    _IsFullScreenBlocked() {
        return this._settings.Get("Basic", "DisableOnFullScreen") = 1
            and this._window.IsFullScreenActive()
            and not this._window.IsDesktopActive()
    }

    ; Fullscreen can appear after Caps was pressed or while the layer is latched.
    ; Release the capture instead of leaving the layer half-active without the
    ; native CapsLock fallback. The next Caps press behaves natively.
    _ReleaseForFullScreen() {
        if not (this._latched or this._state = "Held")
            return
        this._latched := false
        this._state := "Idle"
        this._keysConsumed := true
        this._lastTapTick := 0
        this._hook.StopAsync(this._tasks)
        this._reporter.Info(Strings.T("全屏中已退出修饰层"))
        this._NotifyState()
    }

    ; === Latch ===
    _LatchEnabled() => this._settings.Get("Basic", "DoubleTapLatch") = 1

    ; The first tap already ran the short action; replaying an arbitrary action
    ; here would fire it twice (two Escapes, two IME switches). ToggleCapsLock
    ; is the exception: its first toggle must be undone so latching does not
    ; change CapsLock state. Compare the validated adapter instead of the raw
    ; INI text, so case and spacing cannot change the behaviour.
    _IsCapsToggle(action) {
        if not action.HasProp("Adapter")
            return false
        adapter := action.Adapter
        return IsObject(adapter) and StrLower(adapter.Name) = "togglecapslock"
    }

    _IsShortPress() {
        return (this._clock.Now() - this._capsDownTick) < this._shortThreshold
    }

    _IsDoubleTap() {
        if (this._lastTapTick = 0)
            return false
        window := this._settings.Get("Basic", "DoubleTapMs")
        return (this._clock.Now() - this._lastTapTick) <= window
    }

    _EnterLatch() {
        this._latched := true
        this._keysConsumed := true
        this._lastTapTick := 0
        this._reporter.Info(Strings.T("修饰层已锁定 — 按 Esc 或再次按 Caps 解锁"))
        this._NotifyState()
    }

    _Unlatch() {
        this._latched := false
        this._state := "Idle"
        this._lastTapTick := 0
        this._hook.StopAsync(this._tasks)
        if not this._settings.Get("Basic", "ShowCapsHud")
            this._reporter.Info(Strings.T("修饰层已解锁"))
        this._NotifyState()
    }

    ; A focused dialog (the custom-prompt window) needs ordinary typing. A
    ; held or latched layer's InputHook suppresses every key, so end the layer
    ; instead of leaving the dialog unable to receive input.
    ReleaseForInput() {
        if this._suspended
            return
        if this._latched
            this._Unlatch()
        if (this._state = "Held") {
            this._state := "Idle"
            this._keysConsumed := true
        }
        this._hook.Stop()
        this._NotifyState()
    }

    ; === Dispatch ===
    _TrackModifier(name, down) {
        changed := false
        if (name = "lalt" or name = "ralt") {
            changed := this._altHeld != down
            this._altHeld := down
        } else if (name = "lwin" or name = "rwin") {
            changed := this._winHeld != down
            this._winHeld := down
        }
        if (changed and (this._latched or this._state = "Held"))
            this._NotifyState()
    }

    _DispatchKey(keyName) {
        ; Any non-modifier key is a real key press: it should suppress the
        ; short-press action even when it has no binding or is passed through.
        this._keysConsumed := true
        this._RefreshLayerExe()
        action := this._keymap.Resolve(this._layerExe, keyName, this._altHeld, this._winHeld)
        if not IsObject(action) {
            ; Once Caps is down, a key with no current-layer action is never
            ; passed through; it is swallowed and reported instead.
            this._NotifyUnbound(keyName)
            return
        }
        this._tasks.Once(() => this._RunAction(action))
    }

    _NotifyUnbound(keyName) {
        if IsObject(this._onUnbound) {
            try this._onUnbound.Call(keyName)
            catch {
            }
        }
        if this._unboundNotified.Has(keyName)
            return
        this._unboundNotified[keyName] := true
        display := StrUpper(SubStr(keyName, 1, 1)) . SubStr(keyName, 2)
        this._reporter.Info(Strings.T("按键 ") . display . Strings.T(" 没有绑定"))
    }

    _NotifyState() {
        if not IsObject(this._onStateChange)
            return
        try this._onStateChange.Call()
        catch {
        }
    }

    _RefreshLayerExe() {
        exe := ""
        try exe := this._window.ActiveExe()
        catch
            return
        if (exe = "" or this._window.IsOwnExe(exe))
            return
        previous := this._layerExe
        this._layerExe := exe
        if (exe != previous and (this._latched or this._state = "Held"))
            this._NotifyState()
    }

    _RunShortPress() {
        action := this._keymap.ShortPress()
        if IsObject(action)
            this._tasks.Once(() => this._RunAction(action))
    }

    _RunAction(action) {
        try action.Call()
        catch as e {
            context := "caps " . e.File . ":" . e.Line
            try context .= " | " . e.Stack
            this._reporter.Error(Strings.T("按键 ") . action.Key . " -> " . action.Raw
                . Strings.T(" 执行失败：") . e.Message, context)
        }
    }
}
