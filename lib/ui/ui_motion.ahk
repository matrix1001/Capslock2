; Small timer-driven motion helpers. Transient surfaces fade in briefly, and
; size/position changes are tweened instead of snapping. Hover states never
; animate. Timers still go through TaskHost (the only SetTimer caller), while
; elapsed time uses QueryPerformanceCounter for stable tween progress.
class UiMotion {
    ; Honour the Windows "show animations" setting (SPI_GETCLIENTAREAANIMATION).
    static animationsEnabled() {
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
