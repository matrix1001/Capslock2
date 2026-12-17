class KeymapExpr {
    Name := ""
    Args := []
    Raw := ""

    __New(name, args, raw) {
        this.Name := name
        this.Args := args
        this.Raw := raw
    }
}

class Keymap {
    ; Parses "Name" or "Name(arg1, arg2)". Returns {Ok, Expr, Failure}.
    static Parse(raw) {
        text := Trim(raw, " `t`r`n")
        if (text = "")
            return {Ok: false, Expr: "", Failure: Failure("empty", Strings.T("绑定为空"), "", false)}

        openPos := InStr(text, "(")
        if (openPos = 0) {
            if not RegExMatch(text, "^[A-Za-z_]\w*$")
                return {Ok: false, Expr: "", Failure: Failure("syntax", Strings.T("无效的适配器名"), "pos 1")}
            return {Ok: true, Expr: KeymapExpr(text, [], raw), Failure: ""}
        }

        name := Trim(SubStr(text, 1, openPos - 1), " `t")
        if not RegExMatch(name, "^[A-Za-z_]\w*$")
            return {Ok: false, Expr: "", Failure: Failure("syntax", Strings.T("无效的适配器名"), "pos 1")}
        if (SubStr(text, -1) != ")")
            return {Ok: false, Expr: "", Failure: Failure("syntax", Strings.T("末尾缺少 ')'"), "pos " . StrLen(text))}

        inner := ""
        if (StrLen(text) > openPos + 1)
            inner := SubStr(text, openPos + 1, StrLen(text) - openPos - 1)
        split := Keymap._SplitArgs(inner)
        if not split.Ok
            return {Ok: false, Expr: "", Failure: split.Failure}
        return {Ok: true, Expr: KeymapExpr(name, split.Args, raw), Failure: ""}
    }

    static _SplitArgs(inner) {
        if (Trim(inner, " `t") = "")
            return {Ok: true, Args: [], Failure: ""}

        args := []
        buf := ""
        depth := 0
        quote := ""
        escaped := false
        q := Chr(34)
        sq := Chr(39)
        bt := Chr(96)

        loop Parse inner {
            ch := A_LoopField
            pos := A_Index

            if (quote != "") {
                if escaped {
                    buf .= ch
                    escaped := false
                    continue
                }
                if (ch = bt) {
                    buf .= ch
                    escaped := true
                    continue
                }
                if (ch = quote) {
                    quote := ""
                    buf .= ch
                    continue
                }
                buf .= ch
                continue
            }

            if (ch = q or ch = sq) {
                quote := ch
                buf .= ch
                continue
            }
            if (ch = "(" or ch = "[" or ch = "{") {
                depth += 1
                buf .= ch
                continue
            }
            if (ch = ")" or ch = "]" or ch = "}") {
                depth -= 1
                if (depth < 0)
                    return {Ok: false, Args: [], Failure: Failure("syntax", Strings.T("括号不匹配：'") . ch . "'", "pos " . pos)}
                buf .= ch
                continue
            }
            if (ch = "," and depth = 0) {
                args.Push(Keymap._CleanArg(buf))
                buf := ""
                continue
            }
            buf .= ch
        }

        if (quote != "")
            return {Ok: false, Args: [], Failure: Failure("syntax", Strings.T("字符串未闭合"), "pos " . StrLen(inner))}
        if (depth != 0)
            return {Ok: false, Args: [], Failure: Failure("syntax", Strings.T("括号未闭合"), "pos " . StrLen(inner))}

        args.Push(Keymap._CleanArg(buf))
        return {Ok: true, Args: args, Failure: ""}
    }

    static _CleanArg(arg) {
        arg := Trim(arg, " `t")
        if (StrLen(arg) >= 2) {
            first := SubStr(arg, 1, 1)
            last := SubStr(arg, -1)
            if ((first = Chr(34) and last = Chr(34)) or (first = Chr(39) and last = Chr(39)))
                arg := SubStr(arg, 2, StrLen(arg) - 2)
        }
        return arg
    }

    static Format(expr) {
        if (expr.Args.Length = 0)
            return expr.Name . "()"
        out := expr.Name . "("
        for index, arg in expr.Args {
            if (index > 1)
                out .= ", "
            if (arg = "" or InStr(arg, ","))
                out .= Chr(34) . arg . Chr(34)
            else
                out .= arg
        }
        return out . ")"
    }

    static NormalizeKey(key) {
        key := StrLower(key)
        static aliases := Map(
            "``", "backquote", "-", "minus", "=", "equal",
            "[", "lbracket", "]", "rbracket", "\", "backslash",
            ";", "semicolon", "'", "quote", ",", "comma",
            ".", "dot", "/", "slash", " ", "space",
            "`t", "tab", "`n", "enter", "escape", "esc"
        )
        return aliases.Has(key) ? aliases[key] : key
    }

    ; Wheel bindings are served by HotkeyBinder's WheelUp/WheelDown hotkeys, not
    ; by InputHook suppression; they must not be reported as unsuppressible.
    static IsWheelKey(name) {
        name := StrLower(name)
        return (name = "wheelup" or name = "wheeldown")
    }

    ; Maps a normalized key name (see NormalizeKey) to the Send/InputHook key
    ; name, or "" when the key cannot be suppressed by the input hook. Kept in
    ; core so the keymap validator and HookHost share one table.
    static SendKeyName(name) {
        static lookup := Map(
            "backquote", "{``}", "minus", "{-}", "equal", "{=}",
            "lbracket", "{[}", "rbracket", "{]}", "backslash", "{\}",
            "semicolon", "{;}", "quote", "{'}", "comma", "{,}",
            "dot", "{.}", "slash", "{/}",
            "space", "{Space}", "tab", "{Tab}", "enter", "{Enter}",
            "backspace", "{Backspace}",
            "up", "{Up}", "down", "{Down}", "left", "{Left}", "right", "{Right}",
            "pgup", "{PgUp}", "pgdn", "{PgDn}", "home", "{Home}", "end", "{End}",
            "insert", "{Insert}", "delete", "{Delete}", "esc", "{Esc}",
            "printscreen", "{PrintScreen}", "pause", "{Pause}", "appskey", "{AppsKey}",
            "scrolllock", "{ScrollLock}",
            "numpad0", "{Numpad0}", "numpad1", "{Numpad1}", "numpad2", "{Numpad2}",
            "numpad3", "{Numpad3}", "numpad4", "{Numpad4}", "numpad5", "{Numpad5}",
            "numpad6", "{Numpad6}", "numpad7", "{Numpad7}", "numpad8", "{Numpad8}",
            "numpad9", "{Numpad9}",
            "numpaddot", "{NumpadDot}", "numpaddiv", "{NumpadDiv}", "numpadmult", "{NumpadMult}",
            "numpadadd", "{NumpadAdd}", "numpadsub", "{NumpadSub}", "numpadenter", "{NumpadEnter}",
            "numpadins", "{NumpadIns}", "numpaddel", "{NumpadDel}", "numpadend", "{NumpadEnd}",
            "numpaddown", "{NumpadDown}", "numpadpgdn", "{NumpadPgDn}", "numpadleft", "{NumpadLeft}",
            "numpadclear", "{NumpadClear}", "numpadright", "{NumpadRight}", "numpadhome", "{NumpadHome}",
            "numpadup", "{NumpadUp}", "numpadpgup", "{NumpadPgUp}",
            "volume_mute", "{Volume_Mute}", "volume_up", "{Volume_Up}", "volume_down", "{Volume_Down}",
            "media_next", "{Media_Next}", "media_prev", "{Media_Prev}",
            "media_play_pause", "{Media_Play_Pause}", "media_stop", "{Media_Stop}",
            "browser_back", "{Browser_Back}", "browser_forward", "{Browser_Forward}",
            "browser_refresh", "{Browser_Refresh}", "browser_stop", "{Browser_Stop}",
            "browser_search", "{Browser_Search}", "browser_favorites", "{Browser_Favorites}",
            "browser_home", "{Browser_Home}",
            "launch_mail", "{Launch_Mail}", "launch_media", "{Launch_Media}",
            "launch_app1", "{Launch_App1}", "launch_app2", "{Launch_App2}"
        )
        name := StrLower(name)
        if lookup.Has(name)
            return lookup[name]
        if RegExMatch(name, "i)^[a-z0-9]$")
            return "{" . name . "}"
        if RegExMatch(name, "i)^f([1-9]|1[0-9]|2[0-4])$")
            return "{" . Format("{:T}", name) . "}"
        return ""
    }
}
