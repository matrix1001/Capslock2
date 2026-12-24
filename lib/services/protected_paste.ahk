; Shared guarded paste path for AI answers, snippets, and clipboard history.
; It never guesses when the recorded source is gone, belongs to another process,
; or has higher integrity than Capslock2. All callers get the same fallback
; semantics: do not send input on failure, restore the previous clipboard, and
; let the caller offer the text as a copy instead.
class ProtectedPasteService {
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
    Apply(sourceHwnd, sourcePid, text, context := "ai.apply") {
        if (sourceHwnd = 0 or sourcePid = 0 or not WinExist("ahk_id " . sourceHwnd))
            return Result.FailWith("source_missing", "source window no longer exists", context)
        try actualPid := WinGetPID("ahk_id " . sourceHwnd)
        catch as e
            return Result.FailWith("source_missing", e.Message, context)
        if (actualPid != sourcePid)
            return Result.FailWith("source_changed", "source window now belongs to another process", context)
        if WindowService.IsProcessElevated(actualPid) and not A_IsAdmin
            return Result.FailWith("privilege", "target window is elevated", context)

        oldClipboard := ""
        captured := false
        try {
            oldClipboard := ClipboardAll()
            captured := true
            ClipboardService.SuppressHistory(5000)
            A_Clipboard := "" . text
            if not ClipWait(0.4)
                return Result.FailWith("clipboard", "clipboard did not accept the text", context)
            try WinActivate("ahk_id " . sourceHwnd)
            if not WinWaitActive("ahk_id " . sourceHwnd, , 1.2)
                return Result.FailWith("focus", "could not activate the source window", context)
            Sleep(ProtectedPasteService.ClipboardLeadMs)
            SendInput("^v")
            Sleep(ProtectedPasteService.PasteSettleMs)
            return Result.Success(true)
        } catch as e {
            return Result.FailWith("paste_failed", e.Message, context)
        } finally {
            if captured
                ClipboardService.Restore(oldClipboard)
            ClipboardService.SuppressHistory(1000)
        }
    }

    ; Convenience wrapper for a source captured at the moment the action runs
    ; (for example a direct snippet shortcut). Launcher/palette callers should
    ; pass the window and PID they recorded when the palette opened instead.
    ApplyActive(text, context := "paste") {
        sourceHwnd := 0
        sourcePid := 0
        try sourceHwnd := this._window.ActiveHwnd()
        try sourcePid := this._window.PidOf(sourceHwnd)
        return this.Apply(sourceHwnd, sourcePid, text, context)
    }

}
