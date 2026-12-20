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

    static PasteSnippet(entry, reporter := "") {
        return LauncherActions.PasteText(
            LauncherSnippets.Expand(LauncherSnippets.Decode(entry["Text"])), reporter)
    }

    static PasteText(text, reporter := "") {
        if (text = "")
            return false
        ClipboardService.SuppressHistory(2500)
        hasOld := false
        old := ""
        try {
            old := ClipboardAll()
            hasOld := true
        }
        try {
            A_Clipboard := text
            SendInput("^v")
            Sleep(120)
        } catch as e {
            if IsObject(reporter)
                reporter.Warn(Format(Strings.T("粘贴文本失败：{}"), e.Message), "launcher")
            return false
        } finally {
            if hasOld
                ClipboardService.Restore(old, 3)
            ClipboardService.SuppressHistory(800)
        }
        return true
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
