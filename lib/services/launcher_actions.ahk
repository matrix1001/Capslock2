; Shared direct actions for launcher-owned content. The launcher UI, shortcut
; adapters and settings validation all refer to the same snippet/command IDs.
class LauncherActions {
    static FindSnippet(config, id) {
        wanted := StrLower(Trim("" . id))
        if (wanted = "")
            return ""
        for entry in config.GetSnippets() {
            if (StrLower(entry["Id"]) = wanted)
                return entry
        }
        return ""
    }

    static FindCustomCommand(config, id) {
        wanted := StrLower(Trim("" . id))
        if (wanted = "")
            return ""
        for entry in config.GetCustomCommands() {
            if (StrLower(entry["Id"]) = wanted)
                return entry
        }
        return ""
    }

    static PasteSnippet(entry, reporter := "", pasteService := "") {
        return LauncherActions.PasteActive(
            LauncherSnippets.Expand(LauncherSnippets.Decode(entry["Text"])), reporter, pasteService)
    }

    ; Direct snippet shortcuts capture the source at action time.
    static PasteActive(text, reporter := "", pasteService := "") {
        if (text = "")
            return false
        if not IsObject(pasteService)
            return LauncherActions._PasteFailed(text, reporter, Strings.T("无法确认目标窗口。"))
        return LauncherActions._FinishPaste(pasteService.ApplyActive(text, "launcher.paste"), text, reporter)
    }

    ; Launcher-driven paste uses the window and PID recorded before the palette
    ; opened. Missing identity data fails closed instead of pasting into whatever
    ; happens to be in front after the palette closes.
    static PasteText(text, reporter := "", pasteService := "", sourceHwnd := 0, sourcePid := 0) {
        if (text = "")
            return false
        if (not IsObject(pasteService) or not sourceHwnd or not sourcePid)
            return LauncherActions._PasteFailed(text, reporter, Strings.T("无法确认目标窗口。"))
        return LauncherActions._FinishPaste(
            pasteService.Apply(sourceHwnd, sourcePid, text, "launcher.paste"), text, reporter)
    }

    static _FinishPaste(outcome, text, reporter) {
        if outcome.Ok
            return true
        copied := LauncherActions._FallbackCopy(text)
        notice := Strings.T("未粘贴到来源窗口：") . LauncherActions.FailureText(outcome.Failure)
        notice .= copied ? Strings.T("内容已复制到剪贴板。") : Strings.T("内容也未能写入剪贴板。")
        if IsObject(reporter)
            reporter.Warn(notice, "launcher")
        return false
    }

    static _PasteFailed(text, reporter, reason) {
        copied := LauncherActions._FallbackCopy(text)
        notice := Strings.T("未粘贴到来源窗口：") . reason
        notice .= copied ? Strings.T("内容已复制到剪贴板。") : Strings.T("内容也未能写入剪贴板。")
        if IsObject(reporter)
            reporter.Warn(notice, "launcher")
        return false
    }

    static _FallbackCopy(text) {
        ClipboardService.SuppressHistory(800)
        try {
            A_Clipboard := "" . text
            return true
        } catch {
            return false
        }
    }

    static FailureText(failureInfo) {
        switch failureInfo.Code {
            case "source_missing":
                return Strings.T("原窗口已关闭。")
            case "source_changed":
                return Strings.T("原窗口已发生变化。")
            case "privilege":
                return Strings.T("原窗口权限高于 Capslock2，无法写入。")
            case "focus":
                return Strings.T("无法激活原窗口。")
            case "clipboard":
                return Strings.T("无法写入剪贴板。")
            case "paste_failed":
                return Strings.T("写回时发生错误：") . failureInfo.Message
            default:
                return Strings.T("无法写回原窗口。")
        }
    }

    static RunCustomRow(rowItem, reporter := "") {
        return LauncherActions.RunCommand(rowItem["CustomProgram"],
            LauncherActions.ExpandArguments(rowItem["CustomArguments"]),
            rowItem["CustomWorkingDir"], rowItem["CustomRunAsAdmin"], reporter)
    }

    static RunCustomEntry(entry, reporter := "") {
        return LauncherActions.RunCommand(entry["Program"],
            LauncherActions.ExpandArguments(entry["Arguments"]),
            entry["WorkingDir"], entry["RunAsAdmin"], reporter)
    }

    static ExpandArguments(arguments) {
        return LauncherSnippets.Expand("" . arguments)
    }

    static RunCommand(program, arguments, workingDir, runAsAdmin, reporter := "") {
        target := LauncherActions.BuildTarget(program, arguments, runAsAdmin)
        try {
            Run(target, workingDir)
            return true
        } catch as e {
            if IsObject(reporter)
                reporter.Warn(Format(Strings.T("自定义命令运行失败：{}"), e.Message), "launcher")
            return false
        }
    }

    static BuildTarget(program, arguments, runAsAdmin) {
        target := '"' . program . '"'
        if (arguments != "")
            target .= " " . arguments
        if runAsAdmin
            target := "*RunAs " . target
        return target
    }
}
