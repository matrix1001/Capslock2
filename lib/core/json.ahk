; Thin facade so callers do not depend on the vendored Jxon names.
class Json {
    static Parse(text) {
        try {
            value := Jxon_Load(&text)
            return {Ok: true, Value: value, Failure: ""}
        } catch as e {
            return {Ok: false, Value: "", Failure: Failure("parse", e.Message, "json")}
        }
    }

    ; Serializes Maps, Arrays and scalars. Non-ASCII characters are kept as-is:
    ; callers send the result as UTF-8 bytes, which is what JSON expects.
    static Stringify(value) {
        if (value is JsonBoolean)
            return value.Value ? "true" : "false"
        if IsObject(value) {
            if (value is Array) {
                out := "["
                for item in value
                    out .= (A_Index > 1 ? "," : "") . Json.Stringify(item)
                return out . "]"
            }
            if (value is Map) {
                out := "{"
                for key, item in value
                    out .= (A_Index > 1 ? "," : "") . Json.Quote(String(key)) . ":" . Json.Stringify(item)
                return out . "}"
            }
        }
        kind := Type(value)
        if (kind = "Integer" or kind = "Float")
            return String(value)
        return Json.Quote(String(value))
    }

    ; JSON string literal, including quotes. Control characters become escapes;
    ; everything else (including CJK) is emitted unchanged.
    static Quote(text) {
        out := Chr(34)
        loop StrLen(text) {
            ch := SubStr(text, A_Index, 1)
            code := Ord(ch)
            switch code {
                case 0x22:
                    out .= Chr(92) . Chr(34)
                case 0x5C:
                    out .= Chr(92) . Chr(92)
                case 0x08:
                    out .= Chr(92) . "b"
                case 0x0C:
                    out .= Chr(92) . "f"
                case 0x0A:
                    out .= Chr(92) . "n"
                case 0x0D:
                    out .= Chr(92) . "r"
                case 0x09:
                    out .= Chr(92) . "t"
                default:
                    out .= (code < 0x20) ? Format("\u{:04X}", code) : ch
            }
        }
        return out . Chr(34)
    }
}

; AHK has no distinct Boolean type (true is just the integer 1), so JSON
; writers need an explicit marker for fields where the protocol requires a
; JSON boolean rather than a number.
class JsonBoolean {
    Value := false
    __New(value := true) {
        this.Value := value ? true : false
    }
}
