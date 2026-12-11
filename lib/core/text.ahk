; Pure text helpers: URL encoding, punctuation trimming, truncation.
class TextUtil {
    static UriEncode(str) {
        static hex := "0123456789ABCDEF"
        out := ""
        len := StrPut(str, "UTF-8") - 1
        if (len <= 0)
            return ""
        buf := Buffer(len, 0)
        StrPut(str, buf, "UTF-8")
        loop len {
            b := NumGet(buf, A_Index - 1, "UChar")
            if ((b >= 0x30 and b <= 0x39) or (b >= 0x41 and b <= 0x5A)
                or (b >= 0x61 and b <= 0x7A)
                or b = 0x2D or b = 0x5F or b = 0x2E or b = 0x7E)
                out .= Chr(b)
            else
                out .= "%" . SubStr(hex, (b >> 4) + 1, 1) . SubStr(hex, (b & 15) + 1, 1)
        }
        return out
    }

    static PunctTrim(word) {
        return Trim(word, "!`"#$%&'()*+,-./:;<=>?@[\]^_``{|}~ ！？。，‘`"'：；、")
    }

    static Truncate(text, maxChars) {
        if (maxChars < 1 or StrLen(text) <= maxChars)
            return text
        if (maxChars <= 3)
            return SubStr(text, 1, maxChars)
        return SubStr(text, 1, maxChars - 3) . "..."
    }
}
