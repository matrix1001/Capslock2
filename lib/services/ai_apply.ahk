; Writes a finished AI answer back to the window that owned the selection.
; This is deliberately an explicit, one-shot action: it never runs after an
; answer arrives on its own and it refuses to guess when the source is gone,
; belongs to another process, or has higher integrity than Capslock2.
class AiApplyService {
    static ClipboardLeadMs := 40
    static PasteSettleMs := 120

    _window := ""
    __New(window) {
        this._window := window
    }

    ; Returns Result.Success(true) after Ctrl+V was sent to the recorded source,
    ; or a Failure whose Code explains why no input was sent. The previous
    ; clipboard is restored in both cases; internal clipboard changes stay out
    ; of the clipboard history.
    Apply(sourceHwnd, sourcePid, text) {
        if (sourceHwnd = 0 or sourcePid = 0 or not WinExist("ahk_id " . sourceHwnd))
            return Result.FailWith("source_missing", "source window no longer exists", "ai.apply")
        try actualPid := WinGetPID("ahk_id " . sourceHwnd)
        catch as e
            return Result.FailWith("source_missing", e.Message, "ai.apply")
        if (actualPid != sourcePid)
            return Result.FailWith("source_changed", "source window now belongs to another process", "ai.apply")
        if WindowService.IsProcessElevated(actualPid) and not A_IsAdmin
            return Result.FailWith("privilege", "target window is elevated", "ai.apply")

        oldClipboard := ""
        captured := false
        try {
            oldClipboard := ClipboardAll()
            captured := true
            ClipboardService.SuppressHistory(5000)
            A_Clipboard := "" . text
            if not ClipWait(0.4)
                return Result.FailWith("clipboard", "clipboard did not accept the answer", "ai.apply")
            try WinActivate("ahk_id " . sourceHwnd)
            if not WinWaitActive("ahk_id " . sourceHwnd, , 1.2)
                return Result.FailWith("focus", "could not activate the source window", "ai.apply")
            Sleep(AiApplyService.ClipboardLeadMs)
            SendInput("^v")
            Sleep(AiApplyService.PasteSettleMs)
            return Result.Success(true)
        } catch as e {
            return Result.FailWith("paste_failed", e.Message, "ai.apply")
        } finally {
            if captured
                ClipboardService.Restore(oldClipboard)
            ClipboardService.SuppressHistory(1000)
        }
    }
}
