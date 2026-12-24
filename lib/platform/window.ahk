; Window operations. No UI, no config: callers pass [Switch] values in.
class WindowService {
    _quick := Map()
    _cycle := Map()

    ActivateOrLaunch(path) {
        entry := WindowService.SplitSwitchEntry(path)
        hwnd := WinExist(entry.Title)
        if not hwnd {
            if (entry.Launch != "")
                Run(entry.Launch)
        } else if not WinActive("ahk_id " . hwnd) {
            WinActivate("ahk_id " . hwnd)
        } else {
            WinMinimize()
        }
    }

    static SplitSwitchEntry(path) {
        path := Trim(path)
        launch := ""
        title := ""
        if RegExMatch(path, "i)^ahk_(exe|class)\s") {
            title := path
        } else if RegExMatch(path, "i)\s+(?=ahk_(exe|class)\s)", &match) {
            title := SubStr(path, match.Pos + match.Len)
            launch := Trim(SubStr(path, 1, match.Pos - 1))
        } else {
            launch := path
            SplitPath(path, &fileName)
            title := "ahk_exe " . fileName
        }
        if (launch = "" and RegExMatch(title, "i)ahk_exe\s+([^\s]+)", &match))
            launch := match[1]
        return {Launch: launch, Title: title}
    }

    QWindowToggle(idx) {
        hwnd := this._quick.Get(idx, 0)
        if (hwnd = 0)
            return "not_bound"
        if not WinExist(hwnd) {
            this._quick[idx] := 0
            return "closed"
        }
        if WinActive(hwnd) {
            WinMinimize()
            return "minimized"
        }
        WinActivate(hwnd)
        return "activated"
    }

    QWindowBind(idx) {
        hwnd := WinGetID("A")
        exe := WinGetProcessName("A")
        cls := WinGetClass("A")
        if (exe = "Explorer.EXE" and cls = "WorkerW")
            return ""
        this._quick[idx] := hwnd
        return WinGetTitle(hwnd)
    }

    QuickWindows() {
        indexes := []
        for idx, _ in this._quick
            indexes.Push(idx)
        loop indexes.Length - 1 {
            i := A_Index + 1
            value := indexes[i]
            j := i - 1
            while j >= 1 and indexes[j] > value {
                indexes[j + 1] := indexes[j]
                j -= 1
            }
            indexes[j + 1] := value
        }
        out := []
        for idx in indexes {
            hwnd := this._quick[idx]
            if not hwnd
                continue
            if not WinExist("ahk_id " . hwnd) {
                this._quick[idx] := 0
                continue
            }
            out.Push(Map("Index", idx, "Hwnd", hwnd, "Title", this.TitleOf(hwnd), "Exe", this.ExeOf(hwnd)))
        }
        return out
    }

    ; Alt-tab-like visible top-level windows in Z order. Tool windows, untitled
    ; helpers and DWM-cloaked UWP frames are not useful navigation targets.
    ListVisible() {
        out := []
        for hwnd in WinGetList() {
            if not hwnd or not DllCall("IsWindowVisible", "Ptr", hwnd)
                continue
            if (WinGetExStyle(hwnd) & 0x80)
                continue
            title := this.TitleOf(hwnd)
            if (Trim(title) = "")
                continue
            cloaked := 0
            try {
                if (DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 14, "Int*", &cloaked, "UInt", 4) = 0 and cloaked)
                    continue
            } catch {
            }
            exePath := ""
            try exePath := WinGetProcessPath(hwnd)
            out.Push(Map(
                "Hwnd", hwnd,
                "Title", title,
                "Exe", this.ExeOf(hwnd),
                "ExePath", exePath,
                "Class", WinGetClass(hwnd)
            ))
        }
        return out
    }

    KillActive() {
        WinKill(WinGetID("A"))
    }

    ToggleAlwaysOnTop() {
        WinSetAlwaysOnTop(-1, "A")
        exStyle := WinGetExStyle("A")
        return (exStyle & 0x8) ? true : false
    }

    ToggleMaximizeWindow(hwnd) {
        if not hwnd or not WinExist("ahk_id " . hwnd)
            return false
        try {
            if WinGetMinMax(hwnd) = 1
                WinRestore("ahk_id " . hwnd)
            else
                WinMaximize("ahk_id " . hwnd)
            return true
        } catch {
            return false
        }
    }

    MoveWindowToMonitor(hwnd, monitorIndex) {
        if not hwnd or not WinExist("ahk_id " . hwnd)
            return false
        if (monitorIndex < 1 or monitorIndex > MonitorGetCount())
            return false
        try {
            wasMaximized := WinGetMinMax(hwnd) = 1
            if WinGetMinMax(hwnd) != 0
                WinRestore("ahk_id " . hwnd)
            WinGetPos(&winX, &winY, &winW, &winH, "ahk_id " . hwnd)
            MonitorGetWorkArea(monitorIndex, &left, &top, &right, &bottom)
            rect := WindowService.FitWindowRect(winW, winH, left, top, right, bottom)
            WinMove(rect["X"], rect["Y"], rect["W"], rect["H"], "ahk_id " . hwnd)
            if wasMaximized
                WinMaximize("ahk_id " . hwnd)
            return true
        } catch {
            return false
        }
    }

    CloseWindow(hwnd) {
        if not hwnd or not WinExist("ahk_id " . hwnd)
            return false
        try {
            WinClose("ahk_id " . hwnd)
            return true
        } catch {
            return false
        }
    }

    static FitWindowRect(winW, winH, left, top, right, bottom) {
        targetW := Min(winW, right - left)
        targetH := Min(winH, bottom - top)
        return Map(
            "X", left + (right - left - targetW) // 2,
            "Y", top + (bottom - top - targetH) // 2,
            "W", targetW,
            "H", targetH
        )
    }

    SameProcessSwitch() {
        cls := WinGetClass("A")
        exe := WinGetProcessPath("A")
        title := "ahk_class " . cls . " ahk_exe " . exe
        current := WinGetID("A")
        hwnds := WinGetList(title)

        eligible := []
        seen := Map()
        for hwnd in hwnds {
            if not DllCall("IsWindowVisible", "Ptr", hwnd)
                continue
            if WinGetMinMax(hwnd) = -1
                continue
            eligibilityKey := "" . hwnd
            if seen.Has(eligibilityKey)
                continue
            seen[eligibilityKey] := true
            eligible.Push(hwnd)
        }
        if (eligible.Length < 2)
            return

        ; Keep a stable order per app/class. WinGetList follows Z-order, which
        ; changes after every activation; using it directly only toggles two
        ; windows and never reaches the third+.
        appKey := StrLower(exe) . "|" . StrLower(cls)
        previous := this._cycle.Has(appKey) ? this._cycle[appKey] : []
        stable := []
        known := Map()
        for hwnd in previous {
            if seen.Has("" . hwnd) and not known.Has("" . hwnd) {
                known["" . hwnd] := true
                stable.Push(hwnd)
            }
        }
        for hwnd in eligible {
            if not known.Has("" . hwnd) {
                known["" . hwnd] := true
                stable.Push(hwnd)
            }
        }
        this._cycle[appKey] := stable

        nextIndex := WindowService.NextIndex(stable, current)
        if (nextIndex > 0)
            WinActivate("ahk_id " . stable[nextIndex])
    }

    ; Returns the 1-based next index in a stable window list, wrapping around.
    static NextIndex(stable, current) {
        if (stable.Length = 0)
            return 0
        index := 0
        for i, hwnd in stable {
            if (hwnd = current) {
                index := i
                break
            }
        }
        if (index = 0)
            return 1
        return (index = stable.Length) ? 1 : index + 1
    }

    ActiveExe() {
        try return WinGetProcessName("A")
        catch
            return ""
    }

    ; True when the foreground exe is this Capslock2 process (its own palette,
    ; result popup, settings window, ...). Caps-layer lookups keep the last
    ; real application layer while one of our overlays is in front.
    IsOwnExe(exe) {
        if (exe = "")
            return false
        static own := ""
        if (own = "") {
            try own := ProcessGetName(ProcessExist())
            catch
                own := ""
        }
        return own != "" and StrLower(exe) = StrLower(own)
    }

    ExeOf(hwnd) {
        if not hwnd
            return ""
        try return WinGetProcessName("ahk_id " . hwnd)
        catch
            return ""
    }

    TitleOf(hwnd) {
        if not hwnd
            return ""
        try return WinGetTitle("ahk_id " . hwnd)
        catch
            return ""
    }

    ActiveHwnd() {
        try return WinGetID("A")
        catch
            return 0
    }

    PidOf(hwnd) {
        if not hwnd
            return 0
        try return WinGetPID("ahk_id " . hwnd)
        catch
            return 0
    }

    ; UIPI: a non-elevated hook cannot see an elevated foreground window. The
    ; diagnostics panel uses this to explain "Caps works everywhere except X".
    ActiveElevated() {
        try {
            pid := WinGetPID("A")
            return WindowService.IsProcessElevated(pid)
        } catch {
            ; UIPI, a vanished foreground window or a missing Win32 export must
            ; degrade to "not elevated", never break the caller (Diagnostics).
            return false
        }
    }

    static IsProcessElevated(pid) {
        hProcess := DllCall("OpenProcess", "UInt", 0x1000, "Int", 0, "UInt", pid, "Ptr")
        if not hProcess
            return false
        token := 0
        try {
            if not DllCall("OpenProcessToken", "Ptr", hProcess, "UInt", 0x8, "Ptr*", &token)
                return false
            elevated := 0
            size := 0
            ; Advapi32 must be named explicitly: DllCall's implicit search only
            ; covers User32/Kernel32/ComCtl32/Gdi32, and GetTokenInformation is
            ; not exported by Kernel32 on every Windows build.
            if not DllCall("advapi32\GetTokenInformation", "Ptr", token, "Int", 20, "UInt*", &elevated, "UInt", 4, "UInt*", &size)
                return false
            return elevated = 1
        } finally {
            if token
                DllCall("CloseHandle", "Ptr", token)
            DllCall("CloseHandle", "Ptr", hProcess)
        }
    }

    IsFullScreenActive() => WindowService.IsFullScreen("A")
    IsDesktopActive() => WindowService.IsDesktop("A")

    ; Fullscreen means the window covers the monitor it sits on.
    static IsFullScreen(winTitle) {
        winID := WinExist(winTitle)
        if not winID
            return false
        style := WinGetStyle(winID)
        if (style & 0x20800000)
            return false
        WinGetPos(&winX, &winY, &winW, &winH, winID)
        centerX := winX + winW // 2
        centerY := winY + winH // 2
        loop MonitorGetCount() {
            MonitorGet(A_Index, &monLeft, &monTop, &monRight, &monBottom)
            if (centerX >= monLeft and centerX < monRight and centerY >= monTop and centerY < monBottom)
                return (winW >= monRight - monLeft and winH >= monBottom - monTop)
        }
        return (winW >= A_ScreenWidth and winH >= A_ScreenHeight)
    }

    static IsDesktop(winTitle) {
        cls := WinGetClass(winTitle)
        name := WinGetProcessName(winTitle)
        return (cls = "WorkerW" or cls = "Progman") and (name = "Explorer.EXE" or name = "explorer.exe")
    }
}
