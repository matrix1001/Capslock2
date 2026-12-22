; Small timer-driven motion helpers. Transient surfaces fade in briefly, and
; size/position changes are tweened instead of snapping. Hover states never
; animate. Timers still go through TaskHost (the only SetTimer caller), while
; elapsed time uses QueryPerformanceCounter for stable tween progress.
class UiMotion {
    ; Tests can force motion on/off without changing the system setting (-1 = use system).
    static AnimationOverride := -1

    ; Honour the Windows "show animations" setting (SPI_GETCLIENTAREAANIMATION).
    static animationsEnabled() {
        if (UiMotion.AnimationOverride != -1)
            return UiMotion.AnimationOverride != 0
        enabled := 1
        try {
            if not DllCall("SystemParametersInfoW", "UInt", 0x1042, "UInt", 0, "Int*", &enabled, "UInt", 0)
                return true
        } catch {
            return true
        }
        return enabled != 0
    }

    static EaseOut(t) => 1 - (1 - t) ** 3
    static EaseInOut(t) => t < 0.5 ? 4 * t ** 3 : 1 - ((-2 * t + 2) ** 3) / 2

    static _NowMs() {
        static freq := 0
        if (freq = 0) {
            DllCall("kernel32\QueryPerformanceFrequency", "Int64*", &frequency := 0)
            if (frequency <= 0)
                return A_TickCount
            freq := frequency
        }
        DllCall("kernel32\QueryPerformanceCounter", "Int64*", &ticks := 0)
        return ticks * 1000.0 / freq
    }

    ; Ramp a just-shown window from nearly invisible to opaque. The alpha is
    ; set to 1 synchronously so the window never flashes at full opacity.
    static FadeIn(hwnd, tasks, name, durationMs := 0) {
        if not IsObject(tasks) or not hwnd
            return
        if (durationMs <= 0)
            durationMs := UiTheme.FadeInMs
        if not UiMotion.animationsEnabled()
            return
        try WinSetTransparent(1, "ahk_id " . hwnd)
        catch
            return
        start := UiMotion._NowMs()
        tasks.Every(name, UiTheme.MotionStepMs, () => UiMotion._FadeStep(hwnd, tasks, name, start, durationMs))
    }

    static _FadeStep(hwnd, tasks, name, start, durationMs) {
        if not WinExist("ahk_id " . hwnd) {
            tasks.Cancel(name)
            return
        }
        t := Min(1, (UiMotion._NowMs() - start) / durationMs)
        try WinSetTransparent(1 + Round(254 * UiMotion.EaseOut(t)), "ahk_id " . hwnd)
        catch {
            tasks.Cancel(name)
            return
        }
        if (t >= 1)
            tasks.Cancel(name)
    }

    ; Synchronous opacity ramp for a local view transition (the launcher's
    ; search -> chat cross-fade). Sleep pumps messages so the compositor sees
    ; every alpha step without resizing or repainting any window geometry.
    static FadeWindow(hwnd, fromAlpha, toAlpha, durationMs, pinHwnd := 0) {
        if not hwnd or durationMs <= 0 or not UiMotion.animationsEnabled()
            return false
        fromAlpha := Max(1, Min(255, Round(fromAlpha)))
        toAlpha := Max(0, Min(255, Round(toAlpha)))
        try WinSetTransparent(fromAlpha, "ahk_id " . hwnd)
        catch
            return false
        if pinHwnd
            UiMotion.PinAbove(pinHwnd)
        start := UiMotion._NowMs()
        loop {
            t := Min(1, (UiMotion._NowMs() - start) / durationMs)
            alpha := Round(fromAlpha + (toAlpha - fromAlpha) * UiMotion.EaseInOut(t))
            try WinSetTransparent(alpha, "ahk_id " . hwnd)
            catch
                return false
            if pinHwnd
                UiMotion.PinAbove(pinHwnd)
            if t >= 1
                break
            Sleep(UiTheme.MotionStepMs)
        }
        return true
    }

    static PinAbove(hwnd) {
        if hwnd
            try DllCall("user32\SetWindowPos", "Ptr", hwnd, "Ptr", -1,
                "Int", 0, "Int", 0, "Int", 0, "Int", 0,
                "UInt", 0x0001 | 0x0002 | 0x0010 | 0x0040)
    }

    ; Calls stepFn(progress 0..1) on a timer and doneFn once at the end. With
    ; animations disabled (or durationMs <= 0) it jumps straight to 1.
    static Tween(tasks, name, durationMs, stepFn, doneFn := "") {
        if not IsObject(tasks)
            return
        if (durationMs <= 0 or not UiMotion.animationsEnabled()) {
            stepFn.Call(1)
            if IsObject(doneFn)
                doneFn.Call()
            return
        }
        start := UiMotion._NowMs()
        tasks.Every(name, UiTheme.MotionStepMs, () => UiMotion._TweenStep(tasks, name, start, durationMs, stepFn, doneFn))
    }

    static _TweenStep(tasks, name, start, durationMs, stepFn, doneFn) {
        t := Min(1, (UiMotion._NowMs() - start) / durationMs)
        try {
            stepFn.Call(UiMotion.EaseOut(t))
        } catch {
            tasks.Cancel(name)
            return
        }
        if (t >= 1) {
            tasks.Cancel(name)
            if IsObject(doneFn)
                try doneFn.Call()
        }
    }
}
