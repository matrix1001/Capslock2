; Config path resolution is a pure function so it can be unit tested.
class ConfigPaths {
    static Resolve(args, initialWorkDir, localAppData) {
        loop args.Length {
            arg := args[A_Index]
            if (arg = "--config" and A_Index < args.Length)
                return {Path: ConfigPaths.Abs(args[A_Index + 1], initialWorkDir), Explicit: true}
            if RegExMatch(arg, "i)^--config=(.+)$", &m)
                return {Path: ConfigPaths.Abs(m[1], initialWorkDir), Explicit: true}
        }
        return {Path: localAppData . "\Capslock2\Settings.ini", Explicit: false}
    }

    static Abs(path, base) {
        if (SubStr(path, 1, 1) = "\" or RegExMatch(path, "^\w:"))
            return path
        return base . "\" . path
    }
}

; A script launch needs the AutoHotkey interpreter in front of the script path;
; an Ahk2Exe-compiled EXE must be launched directly. Keep those decisions pure so
; they can be tested without compiling the app.
class RuntimeLaunch {
    static Command(compiled, ahkPath, scriptPath, extraArgs := "") {
        if compiled
            return '"' . scriptPath . '"' . extraArgs
        target := (ahkPath = "") ? scriptPath : ahkPath
        return '"' . target . '" "' . scriptPath . '"' . extraArgs
    }

    static WatchDirs(compiled, scriptDir) {
        if compiled
            return []
        return [scriptDir . "\lib"]
    }

    static WatchRoot(compiled, scriptPath) {
        return compiled ? "" : scriptPath
    }
}
