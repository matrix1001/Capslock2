#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\ui\markdown_rtf.ahk
#Include ..\lib\assert.ahk

MdTestWidth(text, style) {
    width := 0
    loop StrLen(text) {
        width += Ord(SubStr(text, A_Index, 1)) >= 0x2E80 ? 16 : 8
    }
    return width
}

TestMain()
TestMain() {
    Assert.Begin()
    bt := Chr(96)

    ; Block classification: headings, paragraphs, lists, quotes, rules and
    ; fenced code blocks; consecutive inline-capable lines join into a paragraph.
    mdBlocks := MarkdownRtf.ParseBlocks(
        "## Heading`n`npara one`npara two`n`n- item`n1. ordered`n`n> quoted`n`n---`n`n~~~js`nlet a = 1`n~~~")
    kinds := ""
    for block in mdBlocks
        kinds .= (kinds = "" ? "" : ",") . block["Kind"]
    Assert.Equal(kinds, "heading,para,list,list,quote,rule,code", "block kinds parsed")
    Assert.Equal(mdBlocks[1]["Level"], 2, "heading level is captured")
    Assert.Equal(mdBlocks[2]["Text"], "para one`npara two", "soft lines stay in one paragraph")
    Assert.Equal(mdBlocks[3]["Marker"], "• ", "unordered list marker is normalized")
    Assert.Equal(mdBlocks[4]["Marker"], "1. ", "ordered list marker is preserved")

    mdNested := MarkdownRtf.ParseBlocks("- top`n  - nested")
    Assert.Equal(mdNested.Length, 2, "nested list lines parse")
    Assert.Equal(mdNested[1]["Depth"], 0, "top-level list depth")
    Assert.Equal(mdNested[2]["Depth"], 1, "nested list depth")

    mdTable := MarkdownRtf.ParseBlocks("| A | B | C |`n| :--- | :---: | ---: |`n| 1 | 2 | 3 |`n| 4 |")
    Assert.Equal(mdTable.Length, 1, "table is one block")
    Assert.Equal(mdTable[1]["Kind"], "table", "table parsed as a real table")
    Assert.Equal(mdTable[1]["Header"].Length, 3, "header has three cells")
    Assert.Equal(mdTable[1]["Header"][2], "B", "header cells split")
    Assert.Equal(mdTable[1]["Align"][1], "ql", "left alignment parsed")
    Assert.Equal(mdTable[1]["Align"][2], "qc", "center alignment parsed")
    Assert.Equal(mdTable[1]["Align"][3], "qr", "right alignment parsed")
    Assert.Equal(mdTable[1]["Rows"].Length, 2, "body rows parsed")
    Assert.Equal(mdTable[1]["Rows"][2][2], "", "missing trailing cell is padded")
    Assert.Equal(mdTable[1]["Rows"][2][3], "", "all missing trailing cells are padded")
    Assert.Contains(mdTable[1]["Raw"], "| :--- | :---: | ---: |", "raw table text kept for fallback")

    mdSplit := MarkdownRtf._SplitTableRow("| a \| b | " . bt . "x|y" . bt . " | c |")
    Assert.Equal(mdSplit.Length, 3, "escaped and code-span pipes do not split cells")
    Assert.Equal(mdSplit[1], "a \| b", "escaped pipe stays inside its cell")
    Assert.Equal(mdSplit[2], bt . "x|y" . bt, "pipe inside a code span stays inside its cell")

    ; Inline syntax and a safe fallback for malformed or unsupported input.
    mdInline := MarkdownRtf.Render("**bold** *italic* ~~gone~~", 400, MdTestWidth)
    mdRtf := mdInline["Rtf"]
    Assert.Contains(mdRtf, "\b bold}", "bold formatting rendered")
    Assert.Contains(mdRtf, "\i italic}", "italic formatting rendered")
    Assert.Contains(mdRtf, "\strike gone}", "strikethrough rendered")

    mdCodeSpan := MarkdownRtf.Render("Use " . bt . "x * y" . bt . " now", 400, MdTestWidth)
    Assert.Contains(mdCodeSpan["Rtf"], "x * y", "code span content kept")
    Assert.True(InStr(mdCodeSpan["Rtf"], "\i") = 0, "markdown inside a code span is not parsed")

    mdBroken := MarkdownRtf.Render("**unclosed bold", 400, MdTestWidth)
    Assert.Contains(mdBroken["Rtf"], "**unclosed bold", "unclosed bold markers stay literal")
    mdEscaped := MarkdownRtf.Render("\*not italic\*", 400, MdTestWidth)
    Assert.Contains(mdEscaped["Rtf"], "*not italic*", "escaped emphasis is literal")
    Assert.True(InStr(mdEscaped["Rtf"], "\i") = 0, "escaped emphasis is not styled")

    ; Headings, lists, quotes, rules and fenced code use the intended RTF.
    mdDoc := "# H1`n`n## H2`n`n### H3`n`n- bullet`n1. number`n`n> quoted`n`n---`n`n~~~js`n  if (a < b) {`n~~~"
    mdDocPlan := MarkdownRtf.Render(mdDoc, 400, MdTestWidth)
    mdDocRtf := mdDocPlan["Rtf"]
    Assert.Contains(mdDocRtf, "\fs30", "h1 size")
    Assert.Contains(mdDocRtf, "\fs26", "h2 size")
    Assert.Contains(mdDocRtf, "\fs22", "h3 size")
    Assert.Contains(mdDocRtf, "\u8226?", "unordered bullet rendered")
    Assert.Contains(mdDocRtf, "1. ", "ordered marker rendered")
    Assert.Contains(mdDocRtf, "quoted", "quote text rendered")
    Assert.Contains(mdDocRtf, "\i quoted}", "quote text rendered in italic muted style")
    Assert.Contains(mdDocRtf, "\u9472?", "horizontal rule rendered")
    Assert.Contains(mdDocRtf, "\f1\fs18", "code block uses monospace font")
    Assert.Contains(mdDocRtf, "\highlight7", "code block has background")
    Assert.Contains(mdDocRtf, "  if (a < b) \{", "code indentation and characters kept")

    mdUnclosedCode := MarkdownRtf.Render("~~~`nSTILL CODE", 400, MdTestWidth)
    Assert.Contains(mdUnclosedCode["Rtf"], "STILL CODE", "unclosed fence falls back to code text")
    Assert.Contains(mdUnclosedCode["Rtf"], "\f1\fs18", "unclosed fence keeps code style")

    ; Links show their label and destination, but only http(s) becomes a link.
    mdLink := MarkdownRtf.Render("[OpenAI](https://openai.com)", 400, MdTestWidth)
    Assert.Contains(mdLink["Rtf"], "OpenAI", "link label shown")
    Assert.Contains(mdLink["Rtf"], "https://openai.com", "link destination shown")
    Assert.Contains(mdLink["Rtf"], "\ul\cf4", "link gets underline and link color")
    mdWiki := MarkdownRtf.Render("[Wiki](https://en.wikipedia.org/wiki/X_(disambiguation))", 400, MdTestWidth)
    Assert.Contains(mdWiki["Rtf"], "https://en.wikipedia.org/wiki/X_(disambiguation)", "parentheses inside a link URL are balanced")
    mdImage := MarkdownRtf.Render("![diagram](https://example.com/a.png)", 400, MdTestWidth)
    Assert.Contains(mdImage["Rtf"], "diagram", "image alt text shown")
    Assert.Contains(mdImage["Rtf"], "https://example.com/a.png", "image URL shown as text")
    mdUnsafe := MarkdownRtf.Render("[x](javascript:alert(1))", 400, MdTestWidth)
    Assert.Contains(mdUnsafe["Rtf"], "[x](javascript:alert(1))", "unsupported URL stays literal")
    Assert.True(InStr(mdUnsafe["Rtf"], "\ul") = 0, "unsupported URL is not link-styled")

    ; Layout: wrapping changes line count and height; headings/tables stay counted.
    mdLong := "aaaa bbbb cccc dddd eeee ffff"
    mdWide := MarkdownRtf.Render(mdLong, 1000, MdTestWidth)
    mdNarrow := MarkdownRtf.Render(mdLong, 48, MdTestWidth)
    Assert.True(mdNarrow["Height"] > mdWide["Height"], "narrow width increases wrapped height")
    Assert.True(InStr(mdNarrow["Rtf"], "\line ") > 0, "wrapped paragraph emits line breaks")
    Assert.Equal(mdWide["Height"], 495, "one body paragraph reports its line and paragraph spacing")
    mdTablePlan := MarkdownRtf.Render(
        "| Name | Value |`n| :--- | ---: |`n| **alpha** | " . bt . "code" . bt . " |`n| beta | 2 |",
        400, MdTestWidth)
    mdTableRtf := mdTablePlan["Rtf"]
    Assert.True(mdTablePlan["Height"] > 0, "table has height")
    Assert.Contains(mdTableRtf, "\trowd", "RTF row definition present")
    Assert.Contains(mdTableRtf, "\cellx", "RTF cell boundaries present")
    Assert.Contains(mdTableRtf, "\clcbpat8", "table header has shading")
    Assert.Contains(mdTableRtf, "\clbrdrl", "table cells have borders")
    Assert.Contains(mdTableRtf, "\trrh", "table row height set")
    Assert.Contains(mdTableRtf, "\pard\intbl\ql", "left-aligned table column")
    Assert.Contains(mdTableRtf, "\pard\intbl\qr", "right-aligned table column")
    Assert.Contains(mdTableRtf, "\b alpha}", "inline bold survives inside a cell")
    Assert.Contains(mdTableRtf, "\f1\fs18", "inline code inside a cell stays monospace")
    Assert.True(InStr(mdTableRtf, "| Name |") = 0, "pipe syntax is not shown in a rendered table")

    mdTooWide := "| A | B | C | D | E | F |`n| - | - | - | - | - | - |`n| 1 | 2 | 3 | 4 | 5 | 6 |"
    mdFallback := MarkdownRtf.Render(mdTooWide, 400, MdTestWidth)
    Assert.True(InStr(mdFallback["Rtf"], "\trowd") = 0, "six-column table falls back to text")
    Assert.Contains(mdFallback["Rtf"], "\f1\fs18", "table fallback uses monospace code style")
    Assert.Contains(mdFallback["Rtf"], "| A | B | C |", "table fallback keeps the original pipe text")
    mdTiny := MarkdownRtf.Render("| A | B | C |`n|---|---|---|`n| 1 | 2 | 3 |", 50, MdTestWidth)
    Assert.True(InStr(mdTiny["Rtf"], "\trowd") = 0, "table falls back when the window is too narrow")

    mdCellNarrow := MarkdownRtf.Render(
        "| A | B |`n|---|---|`n| alpha beta gamma delta epsilon | 2 |", 200, MdTestWidth)
    mdCellWide := MarkdownRtf.Render(
        "| A | B |`n|---|---|`n| alpha beta gamma delta epsilon | 2 |", 800, MdTestWidth)
    Assert.True(mdCellNarrow["Height"] > mdCellWide["Height"], "wrapped table cells increase row height")
    Assert.True(InStr(mdCellNarrow["Rtf"], "\line ") > 0, "wrapped cell text emits an internal line break")

    Assert.Done()
}
