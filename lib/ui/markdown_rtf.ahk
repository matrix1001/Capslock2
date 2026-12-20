; Lightweight Markdown -> RTF for finalized AI answer blocks.
;
; The result window already renders a RichEdit transcript from an RTF stream, so
; this module only turns the common Markdown subset produced by models into RTF
; fragments and a twips height estimate. It never fetches images or renders raw
; HTML. Width measurement is injected as a function(text, style) so the parser
; stays testable without GDI.
class MarkdownRtf {
    ; Color indexes match the AiChatPopup RTF color table.
    static ColorText := 1
    static ColorMuted := 3
    static ColorLink := 4
    static ColorCode := 5
    static ColorCodeBg := 7

    static BodyFs := 20
    static BodyLine := 315
    static BodyAfter := 180
    static ListAfter := 80
    static QuoteAfter := 180
    static HeadingFs := [30, 26, 22]
    static HeadingLine := [460, 400, 350]
    static HeadingAfter := 160
    static CodeFs := 18
    static CodeLine := 270
    static CodeTop := 120
    static CodeAfter := 160
    static RuleLine := 220
    static RuleAfter := 160
    static TableMaxCols := 5
    static TableMinColPx96 := 52
    static TablePadPx96 := 6
    static TableRowPad := 100
    static TableAfterLine := 40
    static TableAfter := 180
    static TableHeaderBg := 8
    static TableBorder := 9

    ; Returns {Rtf, Height, Blocks}. Height is in twips, like the RTF line and
    ; paragraph spacing values. dpi converts measured pixel indents to twips.
    static Render(markdown, maxWidthPx, measure, dpi := 96) {
        blocks := MarkdownRtf.ParseBlocks(markdown)
        out := ""
        height := 0
        width := Max(1, maxWidthPx)
        for block in blocks {
            kind := block["Kind"]
            if (kind = "table") {
                tablePlan := MarkdownRtf._TablePlan(block, width, measure, dpi)
                if IsObject(tablePlan) {
                    out .= tablePlan["Rtf"]
                    height += tablePlan["Height"]
                } else {
                    lines := MarkdownRtf._WrapCode(block["Raw"], width, measure)
                    out .= MarkdownRtf._CodeRtf(lines)
                    height += MarkdownRtf.CodeTop + lines.Length * MarkdownRtf.CodeLine + MarkdownRtf.CodeAfter
                }
            } else if (kind = "code") {
                lines := MarkdownRtf._WrapCode(block["Text"], width, measure)
                out .= MarkdownRtf._CodeRtf(lines)
                height += MarkdownRtf.CodeTop + lines.Length * MarkdownRtf.CodeLine + MarkdownRtf.CodeAfter
            } else if (kind = "rule") {
                glyph := "─"
                glyphW := Max(1, measure.Call(glyph, "body"))
                count := Max(3, Floor(width / glyphW))
                line := ""
                loop count
                    line .= glyph
                out .= "\pard\ql\sa" . MarkdownRtf.RuleAfter . "\sl-" . MarkdownRtf.RuleLine
                    . "\fs18\cf" . MarkdownRtf.ColorMuted . " " . MarkdownRtf.EscapeRtf(line) . "\par "
                height += MarkdownRtf.RuleLine + MarkdownRtf.RuleAfter
            } else if (kind = "heading") {
                level := block["Level"]
                runs := MarkdownRtf._Inline(block["Text"])
                lines := MarkdownRtf._WrapRuns(runs, width, measure, "heading", level)
                out .= "\pard\ql\sa" . MarkdownRtf.HeadingAfter . "\sl-" . MarkdownRtf.HeadingLine[level]
                    . "\fs" . MarkdownRtf.HeadingFs[level] . "\cf" . MarkdownRtf.ColorText . "\b "
                out .= MarkdownRtf._LinesRtf(lines, "heading", level) . "\par "
                height += lines.Length * MarkdownRtf.HeadingLine[level] + MarkdownRtf.HeadingAfter
            } else if (kind = "para") {
                runs := MarkdownRtf._Inline(block["Text"])
                lines := MarkdownRtf._WrapRuns(runs, width, measure, "para", 0)
                out .= "\pard\ql\sa" . MarkdownRtf.BodyAfter . "\sl-" . MarkdownRtf.BodyLine
                    . "\fs" . MarkdownRtf.BodyFs . "\cf" . MarkdownRtf.ColorText . " "
                out .= MarkdownRtf._LinesRtf(lines, "para", 0) . "\par "
                height += lines.Length * MarkdownRtf.BodyLine + MarkdownRtf.BodyAfter
            } else if (kind = "quote") {
                runs := MarkdownRtf._Inline(block["Text"])
                lines := MarkdownRtf._WrapRuns(runs, width, measure, "quote", 0)
                indentPx := Max(12, measure.Call("  ", "body")) + 4
                indentTw := Round(indentPx * 1440 / dpi)
                out .= "\pard\ql\li" . indentTw . "\ri80\sa" . MarkdownRtf.QuoteAfter
                    . "\sl-" . MarkdownRtf.BodyLine . "\fs" . MarkdownRtf.BodyFs
                    . "\cf" . MarkdownRtf.ColorMuted . "\i "
                out .= MarkdownRtf._LinesRtf(lines, "quote", 0) . "\par "
                height += lines.Length * MarkdownRtf.BodyLine + MarkdownRtf.QuoteAfter
            } else if (kind = "list") {
                runs := MarkdownRtf._Inline(block["Text"])
                marker := block["Marker"]
                depth := block["Depth"]
                markerW := Max(1, measure.Call(marker, "body"))
                spaceW := Max(1, measure.Call(" ", "body"))
                leadPx := depth * spaceW * 2
                lineW := Max(40, width - leadPx - markerW)
                lines := MarkdownRtf._WrapRuns(runs, lineW, measure, "list", 0)
                indentTw := Round((leadPx + markerW) * 1440 / dpi)
                hangTw := Round(markerW * 1440 / dpi)
                out .= "\pard\ql\li" . indentTw . "\fi-" . hangTw . "\sa" . MarkdownRtf.ListAfter
                    . "\sl-" . MarkdownRtf.BodyLine . "\fs" . MarkdownRtf.BodyFs
                    . "\cf" . MarkdownRtf.ColorText . " "
                markerTok := Map("Text", marker, "Bold", false, "Italic", false, "Strike", false, "Code", false, "Link", false)
                first := []
                first.Push(markerTok)
                if (lines.Length > 0) {
                    for token in lines[1]
                        first.Push(token)
                }
                out .= MarkdownRtf._LineRtf(first, "list", 0)
                loop lines.Length - 1
                    out .= "\line " . MarkdownRtf._LineRtf(lines[A_Index + 1], "list", 0)
                out .= "\par "
                height += lines.Length * MarkdownRtf.BodyLine + MarkdownRtf.ListAfter
            }
        }
        return Map("Rtf", out, "Height", height, "Blocks", blocks)
    }

    ; Split the source into the small block subset the transcript supports.
    static ParseBlocks(markdown) {
        clean := StrReplace(StrReplace(markdown, "`r`n", "`n"), "`r", "`n")
        lines := MarkdownRtf._SplitLines(clean)
        blocks := []
        i := 1
        count := lines.Length
        while (i <= count) {
            line := lines[i]
            if (MarkdownRtf._IsBlank(line)) {
                i += 1
                continue
            }
            fence := MarkdownRtf._FenceOpen(line)
            if IsObject(fence) {
                info := fence["Info"]
                fenceChar := fence["Char"]
                fenceLen := fence["Len"]
                i += 1
                codeLines := []
                while (i <= count) {
                    if MarkdownRtf._FenceClose(lines[i], fenceChar, fenceLen) {
                        i += 1
                        break
                    }
                    codeLines.Push(lines[i])
                    i += 1
                }
                blocks.Push(Map("Kind", "code", "Text", MarkdownRtf._JoinLines(codeLines), "Info", info))
                continue
            }
            if (i < count and MarkdownRtf._IsTableStart(line, lines[i + 1])) {
                headerCells := MarkdownRtf._SplitTableRow(line)
                dividerCells := MarkdownRtf._SplitTableRow(lines[i + 1])
                aligns := []
                loop headerCells.Length
                    aligns.Push(MarkdownRtf._TableAlign(dividerCells[A_Index]))
                tableLines := [line, lines[i + 1]]
                i += 2
                rows := []
                while (i <= count and not MarkdownRtf._IsBlank(lines[i]) and InStr(lines[i], "|")) {
                    tableLines.Push(lines[i])
                    rawCells := MarkdownRtf._SplitTableRow(lines[i])
                    row := []
                    loop headerCells.Length
                        row.Push(A_Index <= rawCells.Length ? rawCells[A_Index] : "")
                    rows.Push(row)
                    i += 1
                }
                blocks.Push(Map("Kind", "table", "Header", headerCells, "Align", aligns,
                    "Rows", rows, "Raw", MarkdownRtf._JoinLines(tableLines)))
                continue
            }
            heading := MarkdownRtf._Heading(line)
            if IsObject(heading) {
                blocks.Push(heading)
                i += 1
                continue
            }
            if MarkdownRtf._IsRule(line) {
                blocks.Push(Map("Kind", "rule"))
                i += 1
                continue
            }
            if IsObject(MarkdownRtf._Quote(line)) {
                quoteLines := []
                while (i <= count) {
                    part := MarkdownRtf._Quote(lines[i])
                    if not IsObject(part)
                        break
                    quoteLines.Push(part["Text"])
                    i += 1
                }
                blocks.Push(Map("Kind", "quote", "Text", MarkdownRtf._JoinLines(quoteLines)))
                continue
            }
            item := MarkdownRtf._ListItem(line)
            if IsObject(item) {
                blocks.Push(item)
                i += 1
                continue
            }
            paraLines := [RTrim(line, " `t")]
            i += 1
            while (i <= count and not MarkdownRtf._IsBlank(lines[i]) and not MarkdownRtf._StartsBlock(lines, i)) {
                paraLines.Push(RTrim(lines[i], " `t"))
                i += 1
            }
            blocks.Push(Map("Kind", "para", "Text", MarkdownRtf._JoinLines(paraLines)))
        }
        return blocks
    }

    static _StartsBlock(lines, index) {
        line := lines[index]
        if IsObject(MarkdownRtf._FenceOpen(line))
            return true
        if (index < lines.Length and MarkdownRtf._IsTableStart(line, lines[index + 1]))
            return true
        if IsObject(MarkdownRtf._Heading(line))
            return true
        if MarkdownRtf._IsRule(line)
            return true
        if IsObject(MarkdownRtf._Quote(line))
            return true
        if IsObject(MarkdownRtf._ListItem(line))
            return true
        return false
    }

    static _FenceOpen(line) {
        trimmed := LTrim(line, " `t")
        if (StrLen(trimmed) < 3)
            return ""
        ch := SubStr(trimmed, 1, 1)
        if (ch != "``" and ch != "~")
            return ""
        fenceLen := 0
        while (SubStr(trimmed, fenceLen + 1, 1) = ch)
            fenceLen += 1
        if (fenceLen < 3)
            return ""
        return Map("Char", ch, "Len", fenceLen, "Info", Trim(SubStr(trimmed, fenceLen + 1), " `t"))
    }

    static _FenceClose(line, ch, runLen) {
        trimmed := LTrim(line, " `t")
        closeLen := 0
        while (SubStr(trimmed, closeLen + 1, 1) = ch)
            closeLen += 1
        if (closeLen < runLen)
            return false
        return Trim(SubStr(trimmed, closeLen + 1), " `t") = ""
    }

    static _Heading(line) {
        trimmed := LTrim(line, " `t")
        n := 0
        while (SubStr(trimmed, n + 1, 1) = "#")
            n += 1
        if (n < 1 or n > 6)
            return ""
        next := SubStr(trimmed, n + 1, 1)
        if (next != " " and next != "`t")
            return ""
        text := Trim(SubStr(trimmed, n + 1), " `t")
        if (text = "")
            return ""
        text := RegExReplace(text, "[ \t]+#+[ \t]*$", "")
        return Map("Kind", "heading", "Level", Min(3, n), "Text", text)
    }

    static _IsRule(line) {
        trimmed := Trim(line, " `t")
        if (StrLen(trimmed) < 3)
            return false
        char := ""
        count := 0
        loop StrLen(trimmed) {
            ch := SubStr(trimmed, A_Index, 1)
            if (ch = " " or ch = "`t")
                continue
            if (char = "")
                char := ch
            if (ch != char)
                return false
            count += 1
        }
        return (count >= 3 and (char = "-" or char = "*" or char = "_"))
    }

    static _Quote(line) {
        if not RegExMatch(line, "^[ \t]*>[ \t]?(.*)$", &match)
            return ""
        return Map("Text", match[1])
    }

    static _ListItem(line) {
        if not RegExMatch(line, "^([ `t]*)([-+*]|[0-9]+[.)])[ `t]+(.*)$", &match)
            return ""
        indent := 0
        loop StrLen(match[1]) {
            ch := SubStr(match[1], A_Index, 1)
            indent += (ch = "`t") ? 4 : 1
        }
        marker := match[2]
        ordered := RegExMatch(marker, "^[0-9]") > 0
        if not ordered
            marker := "•"
        return Map("Kind", "list", "Depth", Min(3, indent // 2), "Ordered", ordered,
            "Marker", marker . " ", "Text", match[3])
    }

    static _IsTableStart(line, nextLine) {
        if not InStr(line, "|")
            return false
        headerCells := MarkdownRtf._SplitTableRow(line)
        dividerCells := MarkdownRtf._SplitTableRow(nextLine)
        if (headerCells.Length = 0 or headerCells.Length != dividerCells.Length)
            return false
        for cell in dividerCells {
            if not RegExMatch(Trim(cell, " `t"), "^:?-+:?$")
                return false
        }
        return true
    }

    static _TableAlign(cell) {
        s := Trim(cell, " `t")
        left := SubStr(s, 1, 1) = ":"
        right := StrLen(s) > 0 and SubStr(s, StrLen(s), 1) = ":"
        if (left and right)
            return "qc"
        if right
            return "qr"
        return "ql"
    }

    static _SplitTableRow(line) {
        s := Trim(line, " `t")
        cells := []
        cell := ""
        codeTicks := 0
        pos := 1
        n := StrLen(s)
        while (pos <= n) {
            ch := SubStr(s, pos, 1)
            if (ch = "\" and pos < n) {
                nxt := SubStr(s, pos + 1, 1)
                if (nxt = "|" or nxt = "\") {
                    cell .= ch . nxt
                    pos += 2
                    continue
                }
            }
            if (ch = Chr(96)) {
                ticks := 1
                while (SubStr(s, pos + ticks, 1) = ch)
                    ticks += 1
                if (codeTicks = 0)
                    codeTicks := ticks
                else if (codeTicks = ticks)
                    codeTicks := 0
                cell .= SubStr(s, pos, ticks)
                pos += ticks
                continue
            }
            if (ch = "|" and codeTicks = 0) {
                cells.Push(Trim(cell, " `t"))
                cell := ""
                pos += 1
                continue
            }
            cell .= ch
            pos += 1
        }
        cells.Push(Trim(cell, " `t"))
        if (cells.Length > 0 and SubStr(s, 1, 1) = "|" and cells[1] = "")
            cells.RemoveAt(1)
        if (cells.Length > 0 and SubStr(s, StrLen(s), 1) = "|" and cells[cells.Length] = "")
            cells.Pop()
        return cells
    }

    static _IsBlank(line) {
        return Trim(line, " `t") = ""
    }

    static _JoinLines(lines) {
        out := ""
        for index, line in lines
            out .= (index > 1 ? "`n" : "") . line
        return out
    }

    static _SplitLines(text) {
        parts := []
        pos := 1
        while (idx := InStr(text, "`n", , pos)) {
            parts.Push(SubStr(text, pos, idx - pos))
            pos := idx + 1
        }
        parts.Push(SubStr(text, pos))
        return parts
    }

    ; Inline runs: Text + flags. Recursive for nested bold/italic/strike and
    ; links. Code spans win over emphasis, as in Markdown. Unmatched markers
    ; become ordinary text instead of being dropped.
    static _Inline(text, bold := false, italic := false, strike := false, code := false, link := false) {
        runs := []
        plain := ""
        pos := 1
        n := StrLen(text)
        while (pos <= n) {
            ch := SubStr(text, pos, 1)
            if (ch = "\" and pos < n) {
                nxt := SubStr(text, pos + 1, 1)
                if RegExMatch(nxt, "[^\w\s]") {
                    plain .= nxt
                    pos += 2
                    continue
                }
            }
            if (ch = Chr(96)) {
                runLen := MarkdownRtf._RunLength(text, pos, ch)
                marker := ""
                loop runLen
                    marker .= ch
                close := InStr(text, marker, , pos + runLen)
                if close {
                    content := SubStr(text, pos + runLen, close - pos - runLen)
                    if (StrLen(content) > 0) {
                        MarkdownRtf._PushRun(runs, plain, bold, italic, strike, code, link)
                        plain := ""
                        content := StrReplace(content, "`n", " ")
                        MarkdownRtf._PushRun(runs, content, bold, italic, strike, true, link)
                        pos := close + runLen
                        continue
                    }
                }
                plain .= marker
                pos += runLen
                continue
            }
            if (SubStr(text, pos, 2) = "**") {
                close := MarkdownRtf._FindDouble(text, pos + 2, "**")
                if close and pos + 2 <= n and not MarkdownRtf._IsSpace(SubStr(text, pos + 2, 1)) {
                    MarkdownRtf._PushRun(runs, plain, bold, italic, strike, code, link)
                    plain := ""
                    inner := SubStr(text, pos + 2, close - pos - 2)
                    MarkdownRtf._AppendRuns(runs, MarkdownRtf._Inline(inner, true, italic, strike, code, link))
                    pos := close + 2
                    continue
                }
            }
            if (SubStr(text, pos, 2) = "~~") {
                close := MarkdownRtf._FindDouble(text, pos + 2, "~~")
                if close and pos + 2 <= n and not MarkdownRtf._IsSpace(SubStr(text, pos + 2, 1)) {
                    MarkdownRtf._PushRun(runs, plain, bold, italic, strike, code, link)
                    plain := ""
                    inner := SubStr(text, pos + 2, close - pos - 2)
                    MarkdownRtf._AppendRuns(runs, MarkdownRtf._Inline(inner, bold, italic, true, code, link))
                    pos := close + 2
                    continue
                }
            }
            if (ch = "*" and SubStr(text, pos, 2) != "**" and pos < n
                and not MarkdownRtf._IsSpace(SubStr(text, pos + 1, 1))) {
                close := MarkdownRtf._FindSingleStar(text, pos + 1)
                if close {
                    MarkdownRtf._PushRun(runs, plain, bold, italic, strike, code, link)
                    plain := ""
                    inner := SubStr(text, pos + 1, close - pos - 1)
                    MarkdownRtf._AppendRuns(runs, MarkdownRtf._Inline(inner, bold, true, strike, code, link))
                    pos := close + 1
                    continue
                }
            }
            if (ch = "[" or (ch = "!" and pos < n and SubStr(text, pos + 1, 1) = "[")) {
                image := (ch = "!")
                labelStart := pos + (image ? 2 : 1)
                closeLabel := InStr(text, "]", , labelStart)
                if (closeLabel and closeLabel < n and SubStr(text, closeLabel + 1, 1) = "(") {
                    closeUrl := MarkdownRtf._LinkClose(text, closeLabel + 1)
                    if closeUrl {
                        label := SubStr(text, labelStart, closeLabel - labelStart)
                        url := MarkdownRtf._LinkUrl(SubStr(text, closeLabel + 2, closeUrl - closeLabel - 2))
                        if (url != "" and label != "") {
                            MarkdownRtf._PushRun(runs, plain, bold, italic, strike, code, link)
                            plain := ""
                            MarkdownRtf._AppendRuns(runs, MarkdownRtf._Inline(label, bold, italic, strike, code, true))
                            if (label != url)
                                MarkdownRtf._PushRun(runs, " (" . url . ")", bold, italic, strike, code, false)
                            pos := closeUrl + 1
                            continue
                        }
                    }
                }
            }
            plain .= ch
            pos += 1
        }
        MarkdownRtf._PushRun(runs, plain, bold, italic, strike, code, link)
        return runs
    }

    static _LinkUrl(raw) {
        s := Trim(raw, " `t")
        if (SubStr(s, 1, 1) = "<") {
            close := InStr(s, ">")
            if close > 1
                s := SubStr(s, 2, close - 2)
        } else if RegExMatch(s, "^\S+", &match) {
            s := match[0]
        }
        if (s = "" or RegExMatch(s, "\s"))
            return ""
        if not RegExMatch(s, "i)^https?://.+")
            return ""
        return s
    }

    static _LinkClose(text, openPos) {
        depth := 0
        pos := openPos
        while (pos <= StrLen(text)) {
            ch := SubStr(text, pos, 1)
            if (ch = "(")
                depth += 1
            else if (ch = ")") {
                depth -= 1
                if (depth = 0)
                    return pos
            }
            pos += 1
        }
        return 0
    }

    static _FindDouble(text, from, marker) {
        pos := from
        while (pos <= StrLen(text)) {
            idx := InStr(text, marker, , pos)
            if not idx
                return 0
            if (idx > 1 and SubStr(text, idx - 1, 1) = "\") {
                pos := idx + 1
                continue
            }
            if (idx <= from) {
                pos := idx + StrLen(marker)
                continue
            }
            if MarkdownRtf._IsSpace(SubStr(text, idx - 1, 1)) {
                pos := idx + StrLen(marker)
                continue
            }
            return idx
        }
        return 0
    }

    static _FindSingleStar(text, from) {
        pos := from
        while (pos <= StrLen(text)) {
            idx := InStr(text, "*", , pos)
            if not idx
                return 0
            if (idx > from and (SubStr(text, idx - 1, 1) = "*" or SubStr(text, idx - 1, 1) = "\"))
            {
                pos := idx + 1
                continue
            }
            if (SubStr(text, idx, 2) = "**") {
                pos := idx + 1
                continue
            }
            if MarkdownRtf._IsSpace(SubStr(text, idx - 1, 1)) {
                pos := idx + 1
                continue
            }
            return idx
        }
        return 0
    }

    static _RunLength(text, pos, ch) {
        len := 0
        while (SubStr(text, pos + len, 1) = ch)
            len += 1
        return len
    }

    static _IsSpace(ch) {
        return (ch = " " or ch = "`t" or ch = "`n")
    }

    static _PushRun(runs, text, bold, italic, strike, code, link) {
        if (text = "")
            return
        if (runs.Length > 0) {
            last := runs[runs.Length]
            if (last["Bold"] = bold and last["Italic"] = italic and last["Strike"] = strike
                and last["Code"] = code and last["Link"] = link) {
                last["Text"] .= text
                return
            }
        }
        runs.Push(Map("Text", text, "Bold", bold, "Italic", italic,
            "Strike", strike, "Code", code, "Link", link))
    }

    static _AppendRuns(dst, src) {
        for item in src {
            if (item["Text"] = "")
                continue
            MarkdownRtf._PushRun(dst, item["Text"], item["Bold"], item["Italic"],
                item["Strike"], item["Code"], item["Link"])
        }
    }

    static _Tokenize(runs) {
        tokens := []
        for item in runs {
            src := item["Text"]
            word := ""
            loop StrLen(src) {
                ch := SubStr(src, A_Index, 1)
                if (ch = "`n") {
                    if (word != "") {
                        MarkdownRtf._AddToken(tokens, item, word)
                        word := ""
                    }
                    MarkdownRtf._AddToken(tokens, item, "`n")
                } else if (ch = " " or ch = "`t") {
                    if (word != "") {
                        MarkdownRtf._AddToken(tokens, item, word)
                        word := ""
                    }
                    MarkdownRtf._AddToken(tokens, item, " ")
                } else if MarkdownRtf.IsBreakChar(ch) {
                    if (word != "") {
                        MarkdownRtf._AddToken(tokens, item, word)
                        word := ""
                    }
                    MarkdownRtf._AddToken(tokens, item, ch)
                } else {
                    word .= ch
                }
            }
            if (word != "")
                MarkdownRtf._AddToken(tokens, item, word)
        }
        return tokens
    }

    static _AddToken(tokens, item, text) {
        tokens.Push(Map("Text", text, "Bold", item["Bold"], "Italic", item["Italic"],
            "Strike", item["Strike"], "Code", item["Code"], "Link", item["Link"]))
    }

    static _TokenFrom(token, text) {
        return Map("Text", text, "Bold", token["Bold"], "Italic", token["Italic"],
            "Strike", token["Strike"], "Code", token["Code"], "Link", token["Link"])
    }

    static _PushToken(line, token) {
        if (line.Length > 0) {
            last := line[line.Length]
            if (last["Bold"] = token["Bold"] and last["Italic"] = token["Italic"]
                and last["Strike"] = token["Strike"] and last["Code"] = token["Code"]
                and last["Link"] = token["Link"]) {
                last["Text"] .= token["Text"]
                return
            }
        }
        line.Push(token)
    }

    static _TrimLine(line) {
        while (line.Length > 0) {
            last := line[line.Length]
            trimmed := RTrim(last["Text"], " `t")
            if (trimmed = "") {
                line.Pop()
                continue
            }
            last["Text"] := trimmed
            break
        }
        return line
    }

    static _WrapRuns(runs, maxWidthPx, measure, kind, level) {
        tokens := MarkdownRtf._Tokenize(runs)
        lines := []
        line := []
        lineW := 0
        width := Max(1, maxWidthPx)
        for token in tokens {
            text := token["Text"]
            if (text = "`n") {
                lines.Push(MarkdownRtf._TrimLine(line))
                line := []
                lineW := 0
                continue
            }
            key := MarkdownRtf._MeasureKey(kind, level, token)
            if (text = " ") {
                if (line.Length = 0)
                    continue
                tokenW := measure.Call(text, key)
                if (lineW + tokenW <= width) {
                    MarkdownRtf._PushToken(line, token)
                    lineW += tokenW
                } else {
                    lines.Push(MarkdownRtf._TrimLine(line))
                    line := []
                    lineW := 0
                }
                continue
            }
            tokenW := measure.Call(text, key)
            if (line.Length > 0 and lineW + tokenW > width) {
                movedToken := ""
                movedW := 0
                if MarkdownRtf.IsClosingPunct(SubStr(text, 1, 1)) {
                    last := line[line.Length]
                    lastText := last["Text"]
                    lastChar := SubStr(lastText, StrLen(lastText), 1)
                    if (lastChar != " " and lastChar != "`t"
                        and (line.Length > 1 or StrLen(lastText) > 1)) {
                        lastKey := MarkdownRtf._MeasureKey(kind, level, last)
                        movedW := measure.Call(lastChar, lastKey)
                        movedToken := MarkdownRtf._TokenFrom(last, lastChar)
                        if (StrLen(lastText) > 1)
                            last["Text"] := SubStr(lastText, 1, StrLen(lastText) - 1)
                        else
                            line.Pop()
                    }
                }
                lines.Push(MarkdownRtf._TrimLine(line))
                line := []
                lineW := 0
                if IsObject(movedToken) {
                    line.Push(movedToken)
                    lineW := movedW
                }
            }
            if (tokenW <= width) {
                MarkdownRtf._PushToken(line, token)
                lineW += tokenW
            } else {
                loop StrLen(text) {
                    ch := SubStr(text, A_Index, 1)
                    chW := measure.Call(ch, key)
                    if (line.Length > 0 and lineW + chW > width) {
                        lines.Push(MarkdownRtf._TrimLine(line))
                        line := []
                        lineW := 0
                    }
                    MarkdownRtf._PushToken(line, MarkdownRtf._TokenFrom(token, ch))
                    lineW += chW
                }
            }
        }
        if (line.Length > 0 or lines.Length = 0)
            lines.Push(MarkdownRtf._TrimLine(line))
        return lines
    }

    static _TablePlan(block, widthPx, measure, dpi) {
        header := block["Header"]
        cols := header.Length
        if (cols < 1 or cols > MarkdownRtf.TableMaxCols)
            return ""
        minColPx := Max(36, Round(MarkdownRtf.TableMinColPx96 * dpi / 96))
        padPx := Max(3, Round(MarkdownRtf.TablePadPx96 * dpi / 96))
        if (widthPx < cols * minColPx)
            return ""

        headerRuns := []
        desired := []
        loop cols
            desired.Push(minColPx)
        for cellText in header {
            runList := MarkdownRtf._Inline(cellText)
            for item in runList
                item["Bold"] := true
            headerRuns.Push(runList)
            need := MarkdownRtf._RunsWidth(runList, measure) + padPx * 2
            desired[A_Index] := Max(desired[A_Index], Min(widthPx, need))
        }
        rowRuns := []
        for row in block["Rows"] {
            current := []
            loop cols {
                cellText := (A_Index <= row.Length) ? row[A_Index] : ""
                runList := MarkdownRtf._Inline(cellText)
                current.Push(runList)
                need := MarkdownRtf._RunsWidth(runList, measure) + padPx * 2
                desired[A_Index] := Max(desired[A_Index], Min(widthPx, need))
            }
            rowRuns.Push(current)
        }

        excess := []
        excessSum := 0
        loop cols {
            val := Max(0, desired[A_Index] - minColPx)
            excess.Push(val)
            excessSum += val
        }
        widths := []
        loop cols
            widths.Push(minColPx)
        remaining := widthPx - cols * minColPx
        if (excessSum > 0) {
            loop cols
                widths[A_Index] += Floor(remaining * excess[A_Index] / excessSum)
        } else {
            each := Floor(remaining / cols)
            loop cols
                widths[A_Index] += each
        }
        sumWidths := 0
        for itemWidth in widths
            sumWidths += itemWidth
        widths[cols] += widthPx - sumWidths

        padTw := Round(padPx * 1440 / dpi)
        tableOut := ""
        totalHeight := 0
        headerRow := MarkdownRtf._TableRowRtf(headerRuns, widths, block["Align"],
            measure, dpi, padPx, padTw, true)
        tableOut .= headerRow["Rtf"]
        totalHeight += headerRow["Height"]
        for current in rowRuns {
            rowOut := MarkdownRtf._TableRowRtf(current, widths, block["Align"],
                measure, dpi, padPx, padTw, false)
            tableOut .= rowOut["Rtf"]
            totalHeight += rowOut["Height"]
        }
        tableOut .= "\pard\ql\sa" . MarkdownRtf.TableAfter . "\sl-" . MarkdownRtf.TableAfterLine
            . "\fs4\cf" . MarkdownRtf.ColorText . " \par "
        totalHeight += MarkdownRtf.TableAfterLine + MarkdownRtf.TableAfter
        return Map("Rtf", tableOut, "Height", totalHeight)
    }

    static _TableRowRtf(cells, widths, aligns, measure, dpi, padPx, padTw, headerRow) {
        cols := widths.Length
        wrapped := []
        maxLines := 1
        loop cols {
            innerW := Max(8, widths[A_Index] - padPx * 2)
            lines := MarkdownRtf._WrapRuns(cells[A_Index], innerW, measure, "table", 0)
            if (lines.Length > maxLines)
                maxLines := lines.Length
            wrapped.Push(lines)
        }
        rowHeight := maxLines * MarkdownRtf.BodyLine + MarkdownRtf.TableRowPad
        rowOut := "\trowd\trgaph0\trleft0\trrh" . rowHeight
        cumulative := 0
        loop cols {
            cumulative += widths[A_Index]
            rowOut .= "\clbrdrl\brdrs\brdrw10\brdrcf" . MarkdownRtf.TableBorder
                . "\clbrdrt\brdrs\brdrw10\brdrcf" . MarkdownRtf.TableBorder
                . "\clbrdrr\brdrs\brdrw10\brdrcf" . MarkdownRtf.TableBorder
                . "\clbrdrb\brdrs\brdrw10\brdrcf" . MarkdownRtf.TableBorder
            if headerRow
                rowOut .= "\clcbpat" . MarkdownRtf.TableHeaderBg
            rowOut .= "\cellx" . Round(cumulative * 1440 / dpi)
        }
        loop cols {
            align := (A_Index <= aligns.Length) ? aligns[A_Index] : "ql"
            rowOut .= "\pard\intbl\" . align . "\li" . padTw . "\ri" . padTw
                . "\sb0\sa0\sl-" . MarkdownRtf.BodyLine . "\fs" . MarkdownRtf.BodyFs
                . "\cf" . MarkdownRtf.ColorText . " "
            rowOut .= MarkdownRtf._LinesRtf(wrapped[A_Index], "table", 0) . "\cell "
        }
        rowOut .= "\row "
        return Map("Rtf", rowOut, "Height", rowHeight)
    }

    static _RunsWidth(runs, measure) {
        total := 0
        for token in MarkdownRtf._Tokenize(runs) {
            if (token["Text"] = "`n")
                continue
            total += measure.Call(token["Text"], MarkdownRtf._MeasureKey("table", 0, token))
        }
        return total
    }

    static _MeasureKey(kind, level, token) {
        if token["Code"]
            return "code"
        if (kind = "heading")
            return "h" . level
        italic := token["Italic"] or kind = "quote"
        if (token["Bold"] and italic)
            return "bolditalic"
        if token["Bold"]
            return "bold"
        if italic
            return "italic"
        return "body"
    }

    static IsClosingPunct(ch) {
        static closers := "。、，．：；？！）］｝」』】〉》〕”’…"
        return InStr(closers, ch, true) > 0
    }

    static _LinesRtf(lines, kind, level) {
        out := ""
        for index, line in lines {
            if (index > 1)
                out .= "\line "
            out .= MarkdownRtf._LineRtf(line, kind, level)
        }
        return out
    }

    static _LineRtf(line, kind, level) {
        out := ""
        for token in line
            out .= "{" . MarkdownRtf._TokenPrefix(kind, level, token) . " " . MarkdownRtf.EscapeRtf(token["Text"]) . "}"
        return out
    }

    static _TokenPrefix(kind, level, token) {
        if (token["Code"]) {
            out := "\f1\fs" . MarkdownRtf.CodeFs . "\cf" . MarkdownRtf.ColorCode
                . "\highlight" . MarkdownRtf.ColorCodeBg
            if (token["Bold"] or (kind = "heading"))
                out .= "\b"
            if (token["Italic"] or kind = "quote")
                out .= "\i"
            if token["Strike"]
                out .= "\strike"
            if token["Link"]
                out .= "\ul\cf" . MarkdownRtf.ColorLink
            return out
        }
        if (kind = "heading") {
            out := "\f0\fs" . MarkdownRtf.HeadingFs[level] . "\cf" . MarkdownRtf.ColorText . "\b"
            if token["Italic"]
                out .= "\i"
            if token["Strike"]
                out .= "\strike"
            if token["Link"]
                out .= "\ul\cf" . MarkdownRtf.ColorLink
            return out
        }
        out := "\f0\fs" . MarkdownRtf.BodyFs
        if (kind = "quote") {
            out .= "\cf" . MarkdownRtf.ColorMuted . "\i"
            if token["Bold"]
                out .= "\b"
        } else {
            out .= "\cf" . MarkdownRtf.ColorText
            if token["Bold"]
                out .= "\b"
            if token["Italic"]
                out .= "\i"
        }
        if token["Strike"]
            out .= "\strike"
        if token["Link"]
            out .= "\ul\cf" . MarkdownRtf.ColorLink
        return out
    }

    static _WrapCode(text, maxWidthPx, measure) {
        sourceLines := MarkdownRtf._SplitLines(StrReplace(text, "`t", "    "))
        wrapped := []
        width := Max(1, maxWidthPx)
        for sourceLine in sourceLines {
            if (sourceLine = "") {
                wrapped.Push("")
                continue
            }
            line := ""
            lineW := 0
            loop StrLen(sourceLine) {
                ch := SubStr(sourceLine, A_Index, 1)
                chW := measure.Call(ch, "code")
                if (line != "" and lineW + chW > width) {
                    wrapped.Push(line)
                    line := ""
                    lineW := 0
                }
                line .= ch
                lineW += chW
            }
            wrapped.Push(line)
        }
        if (wrapped.Length = 0)
            wrapped.Push("")
        return wrapped
    }

    static _CodeRtf(lines) {
        out := "\pard\ql\sb" . MarkdownRtf.CodeTop . "\sa" . MarkdownRtf.CodeAfter
            . "\sl-" . MarkdownRtf.CodeLine . "\fs" . MarkdownRtf.CodeFs
            . "\cf" . MarkdownRtf.ColorText . " {\f1\fs" . MarkdownRtf.CodeFs
            . "\cf" . MarkdownRtf.ColorText . "\highlight" . MarkdownRtf.ColorCodeBg . " "
        for index, line in lines {
            if (index > 1)
                out .= "\line "
            if (line = "")
                out .= "\~"
            else
                out .= MarkdownRtf.EscapeRtf(line)
        }
        return out . "}\par "
    }

    static IsBreakChar(ch) {
        code := Ord(ch)
        return (code >= 0x2E80) or (code >= 0x2000 and code <= 0x206F)
    }

    static EscapeRtf(text) {
        out := ""
        loop StrLen(text) {
            ch := SubStr(text, A_Index, 1)
            code := Ord(ch)
            if (ch = "\" or ch = "{" or ch = "}")
                out .= "\" . ch
            else if (code = 10 or code = 13)
                continue
            else if (code = 9)
                out .= " "
            else if (code < 128)
                out .= ch
            else if (code > 0xFFFF) {
                code -= 0x10000
                hi := 0xD800 + (code >> 10)
                lo := 0xDC00 + (code & 0x3FF)
                out .= "\u" . (hi > 32767 ? hi - 65536 : hi) . "?\u" . (lo > 32767 ? lo - 65536 : lo) . "?"
            } else
                out .= "\u" . (code > 32767 ? code - 65536 : code) . "?"
        }
        return out
    }
}
