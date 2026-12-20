; Text snippet helpers: unescape INI values, split comma-separated aliases and
; expand the small placeholder vocabulary. Pure text; insertion is in the UI.
class LauncherSnippets {
    static Encode(text) {
        encoded := StrReplace("" . text, "\", "\\")
        encoded := StrReplace(encoded, "`r`n", "\n")
        encoded := StrReplace(encoded, "`r", "\r")
        encoded := StrReplace(encoded, "`n", "\n")
        encoded := StrReplace(encoded, "`t", "\t")
        return encoded
    }

    static Decode(raw) {
        text := "" . raw
        out := ""
        i := 1
        len := StrLen(text)
        while (i <= len) {
            ch := SubStr(text, i, 1)
            if (ch = "\" and i < len) {
                next := SubStr(text, i + 1, 1)
                if (next = "n")
                    out .= "`n"
                else if (next = "r")
                    out .= "`r"
                else if (next = "t")
                    out .= "`t"
                else if (next = "\")
                    out .= "\"
                else
                    out .= "\" . next
                i += 2
            } else {
                out .= ch
                i += 1
            }
        }
        return out
    }

    static AliasTerms(aliasRaw) {
        terms := []
        normalized := "" . aliasRaw
        for sep in [",", ";", Chr(0xFF0C), Chr(0xFF1B)]
            normalized := StrReplace(normalized, sep, " ")
        for part in StrSplit(normalized, " ", "`t") {
            part := Trim(part)
            if (part != "")
                terms.Push(part)
        }
        return terms
    }

    static Preview(text) {
        return TextUtil.Truncate(RegExReplace("" . text, "\s+", " "), 72)
    }

    static Expand(text) {
        source := "" . text
        if (source = "")
            return ""
        out := ""
        pos := 1
        while (pos <= StrLen(source)) {
            if not RegExMatch(source, "\{\{([A-Za-z]+)(?::([^{}]*))?\}\}", &m, pos) {
                out .= SubStr(source, pos)
                break
            }
            if (m.Pos > pos)
                out .= SubStr(source, pos, m.Pos - pos)
            token := StrLower(m[1])
            fmt := m[2]
            if (token = "date")
                out .= FormatTime(, fmt = "" ? "yyyy-MM-dd" : fmt)
            else if (token = "time")
                out .= FormatTime(, fmt = "" ? "HH:mm" : fmt)
            else if (token = "datetime")
                out .= FormatTime(, fmt = "" ? "yyyy-MM-dd HH:mm" : fmt)
            else if (token = "clipboard" and m[2] = "")
                out .= LauncherSnippets._ClipboardText()
            else
                out .= m[0]
            pos := m.Pos + m.Len
        }
        return out
    }

    static _ClipboardText() {
        try return A_Clipboard
        catch
            return ""
    }
}
