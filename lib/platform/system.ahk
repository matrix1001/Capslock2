class ClipboardService {
    BlockedByPassword := false
    static _historySuppressedUntil := 0

    static SuppressHistory(ms := 800) {
        ClipboardService._historySuppressedUntil := A_TickCount + ms
    }

    static HistorySuppressed() {
        return A_TickCount < ClipboardService._historySuppressedUntil
    }

    ; Windows clipboard history/cloud-sync opt-outs. Password managers and
    ; other sensitive apps can mark a copy so monitors must not record it:
    ; ExcludeClipboardContentFromMonitorProcessing (presence) or
    ; CanIncludeInClipboardHistory = 0. Unreadable opt-out data is treated as
    ; excluded (losing a history row is safer than persisting a secret).
    static IsHistoryExcluded() {
        excludeFormat := DllCall("user32\RegisterClipboardFormatW", "WStr",
            "ExcludeClipboardContentFromMonitorProcessing", "UInt")
        if (excludeFormat and DllCall("user32\IsClipboardFormatAvailable", "UInt", excludeFormat))
            return true
        includeFormat := DllCall("user32\RegisterClipboardFormatW", "WStr",
            "CanIncludeInClipboardHistory", "UInt")
        if (not includeFormat or not DllCall("user32\IsClipboardFormatAvailable", "UInt", includeFormat))
            return false
        opened := false
        loop 5 {
            if DllCall("user32\OpenClipboard", "Ptr", 0) {
                opened := true
                break
            }
            Sleep(10)
        }
        if not opened
            return true
        granted := false
        value := 1
        try {
            handle := DllCall("user32\GetClipboardData", "UInt", includeFormat, "Ptr")
            if handle {
                ptr := DllCall("kernel32\GlobalLock", "Ptr", handle, "Ptr")
                if ptr {
                    value := NumGet(ptr, 0, "UInt")
                    DllCall("kernel32\GlobalUnlock", "Ptr", handle)
                    granted := true
                }
            }
        } finally {
            DllCall("user32\CloseClipboard")
        }
        return not granted or value = 0
    }

    GetText() {
        try return A_Clipboard
        catch
            return ""
    }

    SetText(text) {
        try {
            A_Clipboard := "" . text
            return true
        } catch {
            return false
        }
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

    ; taskkill is itself a process. Record the tree first, wait (bounded) for
    ; taskkill to finish, then verify the target and its descendants are gone.
    ; Some restricted environments deny taskkill access to our own children;
    ; in that case terminate the recorded tree directly and confirm it exited,
    ; so callers never delete temp files while children are still running.
    KillTree(pid, timeoutSec := 5) {
        if not ProcessExist(pid)
            return true
        descendants := this._DescendantProcessIds(pid)
        killer := 0
        try Run("taskkill /F /T /PID " . pid, , "Hide", &killer)
        catch
            killer := 0
        if killer and ProcessWaitClose(killer, timeoutSec) != 0
            try ProcessClose(killer)
        ; taskkill may exit a moment before the target handles are signaled.
        if this._WaitForProcessTree(pid, descendants, 500)
            return true
        ; taskkill can fail with access denied even for a child process.
        ; Terminate descendants deepest-first, then the root, and verify all.
        for childPid in descendants
            if ProcessExist(childPid)
                try ProcessClose(childPid)
        if ProcessExist(pid)
            try ProcessClose(pid)
        return this._WaitForProcessTree(pid, descendants, 1000)
    }

    ; Returns descendants deepest-first (children before their parent). The
    ; Toolhelp snapshot is limited to this user's processes and needs no WMI,
    ; PowerShell or taskkill output parsing.
    _DescendantProcessIds(rootPid) {
        children := Map()
        snapshot := DllCall("CreateToolhelp32Snapshot", "UInt", 0x2, "UInt", 0, "Ptr")
        if (snapshot = 0 or snapshot = -1)
            return []
        try {
            entry := Buffer(A_PtrSize = 8 ? 568 : 556, 0)
            NumPut("UInt", entry.Size, entry, 0)
            ok := DllCall("Process32FirstW", "Ptr", snapshot, "Ptr", entry, "Int")
            while ok {
                childPid := NumGet(entry, 8, "UInt")
                parentPid := NumGet(entry, A_PtrSize = 8 ? 32 : 24, "UInt")
                if not children.Has(parentPid)
                    children[parentPid] := []
                children[parentPid].Push(childPid)
                ok := DllCall("Process32NextW", "Ptr", snapshot, "Ptr", entry, "Int")
            }
        } finally {
            DllCall("CloseHandle", "Ptr", snapshot)
        }
        descendants := []
        this._CollectDescendantProcessIds(rootPid, children, descendants)
        return descendants
    }

    _CollectDescendantProcessIds(parentPid, children, descendants) {
        if not children.Has(parentPid)
            return
        for childPid in children[parentPid] {
            this._CollectDescendantProcessIds(childPid, children, descendants)
            descendants.Push(childPid)
        }
    }

    _WaitForProcessTree(rootPid, descendants, timeoutMs) {
        deadline := A_TickCount + timeoutMs
        loop {
            alive := ProcessExist(rootPid) != 0
            if not alive {
                for childPid in descendants {
                    if ProcessExist(childPid) {
                        alive := true
                        break
                    }
                }
            }
            if not alive
                return true
            if A_TickCount >= deadline
                return false
            Sleep(20)
        }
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
