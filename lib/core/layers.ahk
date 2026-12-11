; Modifier prefix and per-executable layer naming.
class LayerResolver {
    static Prefix(altHeld, winHeld) {
        if altHeld
            return "alt_"
        if winHeld
            return "win_"
        return ""
    }

    static ForExe(exe) {
        if (exe = "")
            return ""
        name := StrLower(exe)
        if RegExMatch(name, "i)\.exe$")
            name := SubStr(name, 1, StrLen(name) - 4)
        return name
    }

    static BaseKey(key) {
        return RegExReplace(key, "^(alt_|win_)+", "")
    }
}
