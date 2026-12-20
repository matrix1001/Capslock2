; Local launcher tools: Chinese uppercase amounts, a safe arithmetic parser,
; unit conversion and explicit-prefix web searches. No scripting eval, no
; network calls and no currency-rate lookup happen here.
class LauncherTools {
    static _unitCache := ""

    static QuickItems(query) {
        items := []
        text := Trim(query)
        if (text = "")
            return items

        explicitAmount := false
        amountText := text
        amountPrefix := LauncherTools._Unicode("5927,5199")
        if RegExMatch(text, "i)^(?:rmb|" . amountPrefix . ")\s*(.+)$", &prefixMatch) {
            explicitAmount := true
            amountText := Trim(prefixMatch[1])
        }

        if explicitAmount {
            rmb := LauncherTools.RmbResult(amountText)
            if IsObject(rmb)
                items.Push(LauncherTools._RmbItem(rmb, amountText))
            return items
        }

        rmb := LauncherTools.RmbResult(text)
        if IsObject(rmb)
            items.Push(LauncherTools._RmbItem(rmb, text))

        unitItem := LauncherTools.ConvertUnits(text)
        if IsObject(unitItem) {
            items.Push(unitItem)
            return items
        }

        calcText := LauncherTools._NormalizeExpressionText(text)
        if LauncherTools.LooksLikeExpression(calcText) {
            calc := LauncherTools.TryEvaluate(calcText)
            if calc["Ok"]
                items.Push(LauncherTools._CalcItem(text, calc))
        }
        return items
    }

    static WebSearchItem(query, config) {
        text := Trim(query)
        if not RegExMatch(text, "i)^([A-Za-z][A-Za-z0-9]*)\s+(.+)$", &m)
            return ""
        prefix := StrLower(m[1])
        term := Trim(m[2])
        if (term = "")
            return ""
        for provider in LauncherTools._WebProviders(config) {
            if (provider["Prefix"] != prefix)
                continue
            encoded := TextUtil.UriEncode(term)
            url := StrReplace(provider["Url"], "{}", encoded)
            return Map(
                "Id", "tool:web:" . prefix . ":" . StrLower(term),
                "Kind", "direct", "Badge", Strings.T("搜索"),
                "Title", Format(Strings.T("在 {} 搜索：{}"), provider["Label"], term),
                "Subtitle", Strings.T("在默认浏览器中打开搜索"),
                "Keywords", [], "Stable", false, "Pinned", false, "PinRank", 0,
                "RecentRank", 0, "Hint", "", "DirectKind", "websearch",
                "OpenTarget", url
            )
        }
        return ""
    }

    static _WebProviders(config) {
        definitions := [
            Map("Prefix", "g", "Label", "Google"),
            Map("Prefix", "b", "Label", "Bing"),
            Map("Prefix", "bd", "Label", Strings.T("百度")),
            Map("Prefix", "gh", "Label", "GitHub")
        ]
        out := []
        for def in definitions {
            url := ""
            try url := Trim("" . config.Get("WebSearch", def["Prefix"]))
            if (url = "" or not RegExMatch(url, "i)^https?://") or not InStr(url, "{}"))
                continue
            out.Push(Map("Prefix", def["Prefix"], "Label", def["Label"], "Url", url))
        }
        return out
    }

    static _NormalizeExpressionText(text) {
        out := Trim(text)
        out := StrReplace(out, Chr(0x00D7), "*")
        out := StrReplace(out, Chr(0x00F7), "/")
        out := StrReplace(out, Chr(0x2212), "-")
        return out
    }

    static LooksLikeExpression(text) {
        if (text = "" or StrLen(text) > 200)
            return false
        if RegExMatch(text, "^\+?(?:(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d*)?|\.\d+)$")
            return false
        if not RegExMatch(text, "[0-9]") and not RegExMatch(text, "[()]")
            return false
        return true
    }

    static TryEvaluate(expression) {
        text := Trim(expression)
        if (text = "" or StrLen(text) > 200)
            return Map("Ok", false)
        try {
            parser := LauncherToolsCalcParser(text)
            value := parser.Parse()
            if not LauncherTools._FiniteNumber(value)
                return Map("Ok", false)
            formatted := LauncherTools._FormatNumber(value, 12)
            if (formatted = "")
                return Map("Ok", false)
            return Map("Ok", true, "Value", value, "Text", formatted)
        } catch {
            return Map("Ok", false)
        }
    }

    static _FiniteNumber(value) {
        if not IsNumber(value)
            return false
        text := Format("{:g}", value)
        return not RegExMatch(text, "i)(?:^|[^a-z])(?:inf|nan)")
    }

    static _FormatNumber(value, precision := 12) {
        if (Abs(value) < 1e-15)
            value := 0
        text := Format("{:." . precision . "g}", value)
        if RegExMatch(text, "i)(?:^|[^a-z])(?:inf|nan)")
            return ""
        return text
    }

    static RmbResult(amountText) {
        rounded := false
        cents := LauncherTools._ParseCents(amountText, &rounded)
        if (cents < 0)
            return ""
        digits := LauncherTools._Unicode("96F6,58F9,8D30,53C1,8086,4F0D,9646,67D2,634C,7396")
        zeroChar := SubStr(digits, 1, 1)
        yuanChar := Chr(0x5143)
        zhengChar := Chr(0x6574)
        if (cents = 0)
            return Map("Text", zeroChar . yuanChar . zhengChar, "Rounded", rounded)
        intValue := Integer(cents // 100)
        jiao := Mod(Integer(cents // 10), 10)
        fen := Mod(cents, 10)
        out := ""
        if (intValue > 0)
            out .= LauncherTools._IntToUpper(intValue) . yuanChar
        if (jiao > 0)
            out .= SubStr(digits, jiao + 1, 1) . Chr(0x89D2)
        if (fen > 0) {
            if (jiao = 0 and intValue > 0)
                out .= zeroChar
            out .= SubStr(digits, fen + 1, 1) . Chr(0x5206)
        }
        if (jiao = 0 and fen = 0)
            out .= zhengChar
        return Map("Text", out, "Rounded", rounded)
    }

    static RmbUppercase(amountText) {
        rmbResult := LauncherTools.RmbResult(amountText)
        return IsObject(rmbResult) ? rmbResult["Text"] : ""
    }

    static _ParseCents(amountText, &rounded) {
        rounded := false
        s := LauncherTools._NormalizeAmount(amountText)
        if (s = "" or StrLen(s) > 32 or not RegExMatch(s, "^(?:\d+(?:\.\d*)?|\.\d+)$"))
            return -1
        dot := InStr(s, ".")
        if dot {
            intPart := SubStr(s, 1, dot - 1)
            fracPart := SubStr(s, dot + 1)
        } else {
            intPart := s
            fracPart := ""
        }
        intPart := RegExReplace(intPart, "^0+(?=\d)", "")
        if (intPart = "")
            intPart := "0"
        if (StrLen(intPart) > 12)
            return -1
        fracPart := RegExReplace(fracPart, "0+$", "")
        rounded := StrLen(fracPart) > 2
        cents := Integer(intPart) * 100 + Integer(SubStr(fracPart . "00", 1, 2))
        if (StrLen(fracPart) > 2 and Integer(SubStr(fracPart, 3, 1)) >= 5)
            cents += 1
        if (Integer(cents // 100) > 999999999999)
            return -1
        return cents
    }

    static _NormalizeAmount(amountText) {
        s := Trim("" . amountText)
        s := RegExReplace(s, "\s+", "")
        s := StrReplace(s, ",", "")
        s := StrReplace(s, Chr(0xFF0C), "")
        if (SubStr(s, 1, 1) = Chr(0xA5) or SubStr(s, 1, 1) = Chr(0xFFE5))
            s := SubStr(s, 2)
        if (SubStr(s, 1, 1) = "+")
            s := SubStr(s, 2)
        len := StrLen(s)
        if (len > 0 and (SubStr(s, len, 1) = Chr(0x5143) or SubStr(s, len, 1) = Chr(0x5706)))
            s := SubStr(s, 1, len - 1)
        return s
    }

    static _IntToUpper(intValue) {
        digits := LauncherTools._Unicode("96F6,58F9,8D30,53C1,8086,4F0D,9646,67D2,634C,7396")
        smallUnits := ["", Chr(0x62FE), Chr(0x4F70), Chr(0x4EDF)]
        bigUnits := ["", Chr(0x4E07), Chr(0x4EBF)]
        text := "" . intValue
        groups := []
        pos := StrLen(text)
        while (pos > 0) {
            start := Max(1, pos - 3)
            groups.Push(Integer(SubStr(text, start, pos - start + 1)))
            pos := start - 1
        }
        out := ""
        zeroPending := false
        loop groups.Length {
            i := groups.Length - A_Index + 1
            groupValue := groups[i]
            if (groupValue = 0) {
                if (out != "")
                    zeroPending := true
                continue
            }
            if (out != "" and (zeroPending or groupValue < 1000))
                out .= SubStr(digits, 1, 1)
            zeroPending := false
            groupText := "" . groupValue
            groupLen := StrLen(groupText)
            groupOut := ""
            groupZero := false
            loop groupLen {
                j := A_Index
                digit := Integer(SubStr(groupText, j, 1))
                digitPos := groupLen - j
                if (digit = 0) {
                    groupZero := true
                    continue
                }
                if (groupZero and groupOut != "")
                    groupOut .= SubStr(digits, 1, 1)
                groupZero := false
                groupOut .= SubStr(digits, digit + 1, 1) . smallUnits[Mod(digitPos, 4) + 1]
            }
            out .= groupOut . bigUnits[i]
        }
        return out
    }

    static _RmbItem(rmb, amountText) {
        subtitle := Strings.T("人民币金额大写")
        if rmb["Rounded"]
            subtitle .= " · " . Strings.T("已四舍五入到分")
        item := Map(
            "Id", "tool:rmb:" . StrLower(Trim(amountText)),
            "Kind", "tool", "Badge", Strings.T("大写"), "Title", rmb["Text"],
            "Subtitle", subtitle, "Keywords", [], "Stable", false,
            "Pinned", false, "PinRank", 0, "RecentRank", 0, "Hint", "",
            "CopyText", rmb["Text"]
        )
        item["ExtraCopyActions"] := [Map(
            "Title", Strings.T("复制带人民币前缀"),
            "Badge", Chr(0xA5),
            "CopyText", LauncherTools._Unicode("4EBA,6C11,5E01") . rmb["Text"]
        )]
        return item
    }

    static _CalcItem(originalText, calc) {
        displayText := Trim(originalText)
        item := Map(
            "Id", "tool:calc:" . StrLower(LauncherTools._NormalizeExpressionText(displayText)),
            "Kind", "tool", "Badge", Strings.T("计算"),
            "Title", displayText . " = " . calc["Text"],
            "Subtitle", Strings.T("计算器 · Enter 复制结果"),
            "Keywords", [], "Stable", false, "Pinned", false, "PinRank", 0,
            "RecentRank", 0, "Hint", "", "CopyText", calc["Text"]
        )
        extras := []
        rmb := LauncherTools.RmbResult(calc["Text"])
        if IsObject(rmb)
            extras.Push(Map("Title", Strings.T("复制为人民币大写"), "Badge", Strings.T("大写"),
                "CopyText", rmb["Text"]))
        item["ExtraCopyActions"] := extras
        return item
    }

    static ConvertUnits(query) {
        text := Trim(query)
        cjkHuanSuan := LauncherTools._Unicode("6362,7B97")
        cjkZhuan := LauncherTools._Unicode("8F6C")
        cjkDao := LauncherTools._Unicode("5230")
        cjkCheng := LauncherTools._Unicode("6210")
        cjkWei := LauncherTools._Unicode("4E3A")
        ops := "->|=>|→|" . cjkHuanSuan . cjkCheng . "|" . cjkHuanSuan . cjkWei . "|" . cjkHuanSuan
            . "|" . cjkZhuan . cjkCheng . "|" . cjkZhuan . cjkWei . "|" . cjkZhuan . "|" . cjkDao
            . "|into|to|in"
        pattern := "i)^\s*([+-]?(?:\d+(?:\.\d*)?|\.\d+))\s*([^\s]+?)\s*(?:" . ops . ")\s*([^\s]+)\s*$"
        if not RegExMatch(text, pattern, &m)
            return ""
        units := LauncherTools._UnitTable()
        fromKey := StrLower(Trim(m[2]))
        toKey := StrLower(Trim(m[3]))
        if (not units.Has(fromKey) or not units.Has(toKey))
            return ""
        from := units[fromKey]
        to := units[toKey]
        if (from["Dim"] != to["Dim"])
            return ""
        value := Float(m[1])
        if (from["Dim"] = "Temperature")
            value := LauncherTools._ConvertTemperature(value, from["Symbol"], to["Symbol"])
        else
            value := value * from["Factor"] / to["Factor"]
        if not LauncherTools._FiniteNumber(value)
            return ""
        resultText := LauncherTools._FormatNumber(value, 10) . " " . to["Symbol"]
        return Map(
            "Id", "tool:unit:" . StrLower(text),
            "Kind", "tool", "Badge", Strings.T("换算"),
            "Title", m[1] . " " . from["Symbol"] . " = " . resultText,
            "Subtitle", Strings.T("单位换算") . " · " . LauncherTools._DimensionLabel(from["Dim"]),
            "Keywords", [], "Stable", false, "Pinned", false, "PinRank", 0,
            "RecentRank", 0, "Hint", "", "CopyText", resultText
        )
    }

    static _ConvertTemperature(value, from, to) {
        if (from = to)
            return value
        celsius := value
        if (from = "°F")
            celsius := (value - 32) * 5 / 9
        else if (from = "K")
            celsius := value - 273.15
        if (to = "°F")
            return celsius * 9 / 5 + 32
        if (to = "K")
            return celsius + 273.15
        return celsius
    }

    static _DimensionLabel(dim) {
        switch dim {
            case "Length": return Strings.T("长度")
            case "Mass": return Strings.T("重量")
            case "Temperature": return Strings.T("温度")
            case "Data": return Strings.T("数据量（按 1024）")
            case "Time": return Strings.T("时间")
        }
        return ""
    }

    static _UnitTable() {
        if IsObject(LauncherTools._unitCache)
            return LauncherTools._unitCache
        units := Map()
        mmCN := LauncherTools._Unicode("6BEB,7C73")
        cmCN := LauncherTools._Unicode("5398,7C73")
        mCN := LauncherTools._Unicode("7C73")
        kmCN := LauncherTools._Unicode("516C,91CC")
        qmCN := LauncherTools._Unicode("5343,7C73")
        inchCN := LauncherTools._Unicode("82F1,5BF8")
        footCN := LauncherTools._Unicode("82F1,5C3A")
        mileCN := LauncherTools._Unicode("82F1,91CC")
        yardCN := LauncherTools._Unicode("7801")

        LauncherTools._AddUnit(units, "Length", 0.001, "mm",
            ["mm", "millimeter", "millimeters", "millimetre", "millimetres", mmCN])
        LauncherTools._AddUnit(units, "Length", 0.01, "cm",
            ["cm", "centimeter", "centimeters", "centimetre", "centimetres", cmCN])
        LauncherTools._AddUnit(units, "Length", 1, "m",
            ["m", "meter", "meters", "metre", "metres", mCN])
        LauncherTools._AddUnit(units, "Length", 1000, "km",
            ["km", "kilometer", "kilometers", "kilometre", "kilometres", kmCN, qmCN])
        LauncherTools._AddUnit(units, "Length", 0.0254, "in", ["in", "inch", "inches", inchCN])
        LauncherTools._AddUnit(units, "Length", 0.3048, "ft", ["ft", "foot", "feet", footCN])
        LauncherTools._AddUnit(units, "Length", 0.9144, "yd", ["yd", "yard", "yards", yardCN])
        LauncherTools._AddUnit(units, "Length", 1609.344, "mi", ["mi", "mile", "miles", mileCN])

        mgCN := LauncherTools._Unicode("6BEB,514B")
        gCN := LauncherTools._Unicode("514B")
        kgCN := LauncherTools._Unicode("5343,514B")
        kg2CN := LauncherTools._Unicode("516C,65A4")
        tCN := LauncherTools._Unicode("5428")
        jinCN := LauncherTools._Unicode("65A4")
        liangCN := LauncherTools._Unicode("4E24")
        poundCN := LauncherTools._Unicode("78C5")
        ounceCN := LauncherTools._Unicode("76CE,53F8")

        LauncherTools._AddUnit(units, "Mass", 0.000001, "mg",
            ["mg", "milligram", "milligrams", mgCN])
        LauncherTools._AddUnit(units, "Mass", 0.001, "g", ["g", "gram", "grams", gCN])
        LauncherTools._AddUnit(units, "Mass", 1, "kg",
            ["kg", "kilogram", "kilograms", kgCN, kg2CN])
        LauncherTools._AddUnit(units, "Mass", 1000, "t",
            ["t", "ton", "tons", "tonne", "tonnes", tCN])
        LauncherTools._AddUnit(units, "Mass", 0.45359237, "lb",
            ["lb", "lbs", "pound", "pounds", poundCN])
        LauncherTools._AddUnit(units, "Mass", 0.028349523125, "oz",
            ["oz", "ounce", "ounces", ounceCN])
        LauncherTools._AddUnit(units, "Mass", 0.5, jinCN, [jinCN])
        LauncherTools._AddUnit(units, "Mass", 0.05, liangCN, [liangCN])

        celCN := LauncherTools._Unicode("6444,6C0F,5EA6")
        fahCN := LauncherTools._Unicode("534E,6C0F,5EA6")
        kelCN := LauncherTools._Unicode("5F00,5C14,6587")
        LauncherTools._AddUnit(units, "Temperature", 1, "°C",
            ["c", "°c", "℃", "celsius", celCN])
        LauncherTools._AddUnit(units, "Temperature", 1, "°F",
            ["f", "°f", "℉", "fahrenheit", fahCN])
        LauncherTools._AddUnit(units, "Temperature", 1, "K",
            ["k", "kelvin", kelCN])

        byteCN := LauncherTools._Unicode("5B57,8282")
        kbCN := LauncherTools._Unicode("5343,5B57,8282")
        mbCN := LauncherTools._Unicode("5146,5B57,8282")
        gbCN := LauncherTools._Unicode("5409,5B57,8282")
        tbCN := LauncherTools._Unicode("592A,5B57,8282")
        LauncherTools._AddUnit(units, "Data", 1, "B",
            ["b", "byte", "bytes", byteCN])
        LauncherTools._AddUnit(units, "Data", 1024, "KB",
            ["kb", "kib", "kilobyte", "kilobytes", kbCN])
        LauncherTools._AddUnit(units, "Data", 1048576, "MB",
            ["mb", "mib", "megabyte", "megabytes", mbCN])
        LauncherTools._AddUnit(units, "Data", 1073741824, "GB",
            ["gb", "gib", "gigabyte", "gigabytes", gbCN])
        LauncherTools._AddUnit(units, "Data", 1099511627776, "TB",
            ["tb", "tib", "terabyte", "terabytes", tbCN])

        msCN := LauncherTools._Unicode("6BEB,79D2")
        sCN := LauncherTools._Unicode("79D2")
        minCN := LauncherTools._Unicode("5206,949F")
        hourCN := LauncherTools._Unicode("5C0F,65F6")
        dayCN := LauncherTools._Unicode("5929")
        riCN := LauncherTools._Unicode("65E5")
        weekCN := LauncherTools._Unicode("5468")
        xingqiCN := LauncherTools._Unicode("661F,671F")
        LauncherTools._AddUnit(units, "Time", 0.001, "ms",
            ["ms", "millisecond", "milliseconds", msCN])
        LauncherTools._AddUnit(units, "Time", 1, "s",
            ["s", "sec", "secs", "second", "seconds", sCN])
        LauncherTools._AddUnit(units, "Time", 60, "min",
            ["min", "mins", "minute", "minutes", minCN])
        LauncherTools._AddUnit(units, "Time", 3600, "h",
            ["h", "hr", "hrs", "hour", "hours", hourCN])
        LauncherTools._AddUnit(units, "Time", 86400, "d",
            ["d", "day", "days", dayCN, riCN])
        LauncherTools._AddUnit(units, "Time", 604800, "wk",
            ["wk", "wks", "week", "weeks", weekCN, xingqiCN])

        LauncherTools._unitCache := units
        return units
    }

    static _AddUnit(units, dim, factor, symbol, aliases) {
        info := Map("Dim", dim, "Factor", factor, "Symbol", symbol)
        for alias in aliases {
            key := StrLower(Trim(alias))
            if (key != "")
                units[key] := info
        }
    }

    static _Unicode(hexCsv) {
        out := ""
        for part in StrSplit(hexCsv, ",") {
            part := Trim(part)
            if (part != "")
                out .= Chr(Integer("0x" . part))
        }
        return out
    }
}

class LauncherToolsCalcParser {
    _text := ""
    _len := 0
    _pos := 1

    __New(text) {
        this._text := text
        this._len := StrLen(text)
    }

    Parse() {
        value := this._Expression()
        this._SkipSpaces()
        if (this._pos <= this._len)
            throw Error("unexpected token")
        return value
    }

    _SkipSpaces() {
        while (this._pos <= this._len and InStr(" `t", SubStr(this._text, this._pos, 1), true))
            this._pos += 1
    }

    _Peek() {
        this._SkipSpaces()
        if (this._pos > this._len)
            return ""
        return SubStr(this._text, this._pos, 1)
    }

    _Expression() {
        value := this._Term()
        loop {
            op := this._Peek()
            if (op != "+" and op != "-")
                break
            this._pos += 1
            rhs := this._Term()
            if (op = "+")
                value += rhs
            else
                value -= rhs
        }
        return value
    }

    _Term() {
        value := this._Unary()
        loop {
            op := this._Peek()
            if (op != "*" and op != "/")
                break
            this._pos += 1
            rhs := this._Unary()
            if (op = "*")
                value *= rhs
            else {
                if (rhs = 0)
                    throw Error("division by zero")
                value /= rhs
            }
        }
        return value
    }

    _Unary() {
        op := this._Peek()
        if (op = "+") {
            this._pos += 1
            return this._Unary()
        }
        if (op = "-") {
            this._pos += 1
            return -this._Unary()
        }
        return this._Power()
    }

    _Power() {
        base := this._Postfix()
        if (this._Peek() = "^") {
            this._pos += 1
            exponent := this._Unary()
            if (Abs(exponent) > 1000 and Abs(base) > 1)
                throw Error("exponent too large")
            return base ** exponent
        }
        return base
    }

    _Postfix() {
        value := this._Primary()
        loop {
            if (this._Peek() != "%")
                break
            this._pos += 1
            value /= 100
        }
        return value
    }

    _Primary() {
        ch := this._Peek()
        if (ch = "(") {
            this._pos += 1
            value := this._Expression()
            if (this._Peek() != ")")
                throw Error("missing closing parenthesis")
            this._pos += 1
            return value
        }
        if (ch != "" and RegExMatch(ch, "[0-9.]"))
            return this._Number()
        if (ch != "" and RegExMatch(ch, "[A-Za-z_]"))
            return this._Identifier()
        throw Error("expected value")
    }

    _Number() {
        rest := SubStr(this._text, this._pos)
        if not RegExMatch(rest, "^(?:(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?", &m)
            throw Error("bad number")
        this._pos += StrLen(m[0])
        return Float(StrReplace(m[0], ",", ""))
    }

    _Identifier() {
        rest := SubStr(this._text, this._pos)
        if not RegExMatch(rest, "^[A-Za-z_][A-Za-z0-9_]*", &m)
            throw Error("bad identifier")
        this._pos += StrLen(m[0])
        name := StrLower(m[0])
        if (this._Peek() = "(") {
            this._pos += 1
            args := []
            if (this._Peek() = ")") {
                this._pos += 1
            } else {
                loop {
                    args.Push(this._Expression())
                    if (this._Peek() = ",") {
                        this._pos += 1
                        continue
                    }
                    if (this._Peek() = ")") {
                        this._pos += 1
                        break
                    }
                    throw Error("bad argument list")
                }
            }
            return this._CallFunction(name, args)
        }
        if (name = "pi")
            return 3.141592653589793
        if (name = "e")
            return 2.718281828459045
        if (name = "tau")
            return 6.283185307179586
        throw Error("unknown identifier")
    }

    _CallFunction(name, args) {
        switch name {
            case "sqrt":
                this._RequireArgs(args, 1)
                if (args[1] < 0)
                    throw Error("negative square root")
                return Sqrt(args[1])
            case "abs":
                this._RequireArgs(args, 1)
                return Abs(args[1])
            case "round":
                if (args.Length = 1)
                    return Round(args[1])
                if (args.Length = 2) {
                    digits := Integer(args[2])
                    if (digits < 0 or digits > 15)
                        throw Error("bad precision")
                    return Round(args[1], digits)
                }
                throw Error("bad argument count")
            case "floor":
                this._RequireArgs(args, 1)
                return Floor(args[1])
            case "ceil":
                this._RequireArgs(args, 1)
                return Ceil(args[1])
            case "sin":
                this._RequireArgs(args, 1)
                return Sin(args[1])
            case "cos":
                this._RequireArgs(args, 1)
                return Cos(args[1])
            case "tan":
                this._RequireArgs(args, 1)
                return Tan(args[1])
            case "log":
                this._RequireArgs(args, 1)
                if (args[1] <= 0)
                    throw Error("bad logarithm")
                return Log(args[1])
            case "ln":
                this._RequireArgs(args, 1)
                if (args[1] <= 0)
                    throw Error("bad logarithm")
                return Ln(args[1])
            case "exp":
                this._RequireArgs(args, 1)
                return Exp(args[1])
            case "pow":
                this._RequireArgs(args, 2)
                return args[1] ** args[2]
            case "min", "max":
                if (args.Length < 1)
                    throw Error("bad argument count")
                value := args[1]
                for i, arg in args {
                    if (i = 1)
                        continue
                    value := (name = "min") ? Min(value, arg) : Max(value, arg)
                }
                return value
        }
        throw Error("unknown function")
    }

    _RequireArgs(args, count) {
        if (args.Length != count)
            throw Error("bad argument count")
    }
}
