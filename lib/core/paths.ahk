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
