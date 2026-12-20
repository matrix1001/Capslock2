class ClipboardService {
    BlockedByPassword := false
    static _historySuppressedUntil := 0

    static SuppressHistory(ms := 800) {
        ClipboardService._historySuppressedUntil := A_TickCount + ms
    }

    static HistorySuppressed() {
        return A_TickCount < ClipboardService._historySuppressedUntil
    }

    GetText() {
        try return A_Clipboard
        catch
            return ""
    }

    GetSelectedText(waitSec := 0.5) {
        this.BlockedByPassword := false
        focus := this._FocusedEdit()
        ; Never copy a password field into a translation request, even through
        ; the clipboard fallback.
        if focus.IsPassword {
            this.BlockedByPassword := true
            return ""
        }
        ; Fast path for classic Win32 Edit controls: read the selection with
        ; WM_GETTEXT instead of touching the clipboard. Works across processes
        ; and leaves IME composition/clipboard alone.
        if focus.IsEdit {
            native := this._NativeEditSelection(focus.Hwnd)
            if (native != "")
                return native
        }

        ClipboardService.SuppressHistory(3000)
        old := ClipboardAll()
        try {
            A_Clipboard := ""
            SendInput("^{Insert}")
            if ClipWait(waitSec)
                return A_Clipboard

            ; Ctrl+Insert is not universal. Ctrl+C is the usual fallback, but
            ; in a console it means "interrupt", so never send it there.
            if not this._IsConsoleActive() {
                A_Clipboard := ""
                SendInput("^c")
                if ClipWait(0.8)
                    return A_Clipboard
            }
            return ""
        } finally {
            ; Restore even when SendInput/ClipWait throws; the old clipboard is
            ; the user's data, not ours to lose. Restoration gets its own guard:
            ; a locked clipboard must not turn a failed capture into a runtime
            ; error, and retrying briefly is all we can do about contention.
            ClipboardService.Restore(old)
            ClipboardService.SuppressHistory(1000)
        }
    }

    ; Best-effort clipboard restore. Returns false instead of throwing when the
    ; clipboard stays locked; the caller has already finished its work.
    static Restore(content, attempts := 3) {
        loop attempts {
            try {
                A_Clipboard := content
                return true
            } catch {
                Sleep(60)
            }
        }
        return false
    }

    ; Describes the foreground thread's focused control when it is a classic
    ; Edit. The two booleans keep the fallback decision in one place.
    _FocusedEdit() {
        if (A_PtrSize != 8)
            return {IsEdit: false, IsPassword: false, Hwnd: 0}
        info := Buffer(72, 0)
        NumPut("UInt", 72, info, 0)
        if not DllCall("GetGUIThreadInfo", "UInt", 0, "Ptr", info)
            return {IsEdit: false, IsPassword: false, Hwnd: 0}
        hwnd := NumGet(info, 16, "Ptr")
        if not hwnd
            return {IsEdit: false, IsPassword: false, Hwnd: 0}

        className := Buffer(512, 0)
        if not DllCall("GetClassNameW", "Ptr", hwnd, "Ptr", className, "Int", 256)
            return {IsEdit: false, IsPassword: false, Hwnd: 0}
        if (StrGet(className, "UTF-16") != "Edit")
            return {IsEdit: false, IsPassword: false, Hwnd: 0}

        style := DllCall("GetWindowLongPtrW", "Ptr", hwnd, "Int", -16, "Ptr")
        if (style = 0)
            style := DllCall("GetWindowLongW", "Ptr", hwnd, "Int", -16, "Int")
        ; A real Edit always has WS_CHILD/WS_*; if the style is unreadable, treat
        ; it as a password field rather than risk reading one.
        if (style = 0 or ClipboardService.IsPasswordStyle(style))
            return {IsEdit: true, IsPassword: true, Hwnd: hwnd}
        return {IsEdit: true, IsPassword: false, Hwnd: hwnd}
    }

    ; Returns "" when the focused Edit has no selection; callers then fall back
    ; to the clipboard. The caller already checked IsEdit/IsPassword.
    _NativeEditSelection(hwnd) {
        reply := 0
        if not DllCall("SendMessageTimeoutW", "Ptr", hwnd, "UInt", 0xB0, "Ptr", 0, "Ptr", 0, "UInt", 2, "UInt", 100, "Ptr*", &reply, "Ptr")
            return ""
        range := ClipboardService.PackedSelection(reply)
        if (range.End <= range.Start)
            return ""

        reply := 0
        if not DllCall("SendMessageTimeoutW", "Ptr", hwnd, "UInt", 0x000E, "Ptr", 0, "Ptr", 0, "UInt", 2, "UInt", 100, "Ptr*", &reply, "Ptr")
            return ""
        length := reply
        ; EM_GETSEL packs both offsets into 16 bits. In a document longer than
        ; 0xFFFF characters the offsets wrap and the slice would come from the
        ; wrong place (and be sent to the translation service), so do not
        ; guess: fall back to the clipboard path.
        if not ClipboardService.SelectionInRange(length)
            return ""

        textBuffer := Buffer((length + 1) * 2, 0)
        reply := 0
        if not DllCall("SendMessageTimeoutW", "Ptr", hwnd, "UInt", 0x000D, "Ptr", length + 1, "Ptr", textBuffer, "UInt", 2, "UInt", 100, "Ptr*", &reply, "Ptr")
            return ""
        return ClipboardService.ExtractSelection(StrGet(textBuffer, "UTF-16"), range.Start, range.End)
    }

    ; Classic Edit positions come back packed into 16 bits, so a document
    ; longer than 0xFFFF characters cannot be read reliably through EM_GETSEL.
    static SelectionInRange(length) {
        return length > 0 and length <= 0xFFFF
    }

    ; EM_GETSEL packs start/end into the low/high 16 bits of its result.
    static PackedSelection(packed) {
        return {Start: packed & 0xFFFF, End: (packed >> 16) & 0xFFFF}
    }

    static ExtractSelection(full, start, end) {
        if (start < 0 or end <= start or end > StrLen(full))
            return ""
        return SubStr(full, start + 1, end - start)
    }

    static IsPasswordStyle(style) {
        return (style & 0x20) != 0
    }

    _IsConsoleActive() {
        try cls := WinGetClass("A")
        catch
            return false
        return (cls = "ConsoleWindowClass"
            or cls = "CASCADIA_HOSTING_WINDOW_CLASS"
            or cls = "VirtualConsole"
            or cls = "mintty")
    }
}

class ProcessService {
    ; WScript.Shell hides the spawned window and returns no PID.
    RunHidden(command) {
        shell := ComObject("WScript.Shell")
        shell.Run(command, 0)
    }

    Spawn(command, options := "Hide") {
        Run(command, , options, &pid)
        return pid
    }

    RunElevated(command) {
        Run("*RunAs " . command, , "Hide", &pid)
        return pid
    }

    WaitForExit(pidOrName, timeoutSec) {
        if not ProcessExist(pidOrName)
            return true
        ; In AHK v2 ProcessWait waits for existence; ProcessWaitClose waits for
        ; termination and returns 0 once all matching processes are gone.
        return ProcessWaitClose(pidOrName, timeoutSec) = 0
    }

    Exists(pidOrName) => ProcessExist(pidOrName)

    Kill(pidOrName) {
        ProcessClose(pidOrName)
    }

    ; taskkill is itself a process. Wait (bounded) for it to finish and verify
    ; the target is gone, so callers never delete temp files while children are
    ; still running. Returns false when termination could not be confirmed.
    KillTree(pid, timeoutSec := 5) {
        if not ProcessExist(pid)
            return true
        killer := 0
        try Run("taskkill /F /T /PID " . pid, , "Hide", &killer)
        catch
            return false
        if not killer
            return false
        if ProcessWaitClose(killer, timeoutSec) != 0
            try ProcessClose(killer)
        ; taskkill may exit a moment before the target handle is signaled.
        deadline := A_TickCount + 500
        while ProcessExist(pid) and A_TickCount < deadline
            Sleep(20)
        return !ProcessExist(pid)
    }

    ; Starts a command, waits with a bound, and kills the tree on timeout.
    RunBounded(command, timeoutSec, options := "Hide") {
        try pid := this.Spawn(command, options)
        catch as e
            return Result.FailWith("failed", e.Message, command)
        if !pid
            return Result.FailWith("failed", Strings.T("进程未启动"), command)
        if ProcessWaitClose(pid, timeoutSec) != 0 {
            killed := this.KillTree(pid)
            fail := Failure("timeout", Strings.T("命令超时"), command)
            ; PythonService and other callers use this to decide whether temp
            ; files can be removed safely after a timeout.
            fail.Terminated := killed
            return Result.Fail(fail)
        }
        return Result.Success(pid)
    }
}

class ProxyRegistry {
    static Key := "HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Internet Settings"

    static Enabled() {
        return RegRead(ProxyRegistry.Key, "ProxyEnable", 0)
    }

    static Server() {
        return RegRead(ProxyRegistry.Key, "ProxyServer", "localhost:1234")
    }

    static Set(enable, server := "") {
        if (server != "" and ProxyRegistry.Server() != server)
            RegWrite(server, "REG_SZ", ProxyRegistry.Key, "ProxyServer")
        if (ProxyRegistry.Enabled() != enable)
            RegWrite(enable, "REG_DWORD", ProxyRegistry.Key, "ProxyEnable")
        ProxyRegistry.Refresh()
    }

    static Toggle() {
        ProxyRegistry.Set(ProxyRegistry.Enabled() = 1 ? 0 : 1)
    }

    static Refresh() {
        DllCall("Wininet\InternetSetOptionW", "int", 0, "int", 37, "int", 0, "int", 0)
        DllCall("Wininet\InternetSetOptionW", "int", 0, "int", 39, "int", 0, "int", 0)
    }
}
