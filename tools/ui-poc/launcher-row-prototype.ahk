#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\..\tests\lib\harness.ahk
#Include ..\..\lib\ui\ui_theme.ahk
#Include ..\..\tests\lib\assert.ahk

; Isolated GDI double-buffer prototype for the launcher result surface.
; No production include and no hotkey registration. It verifies whether one
; HWND can draw, hit-test, hover, scroll and navigate a realistic result list
; without the seven native child controls used by each LauncherUi row.
;
; Usage:
;   AutoHotkey64.exe tools\ui-poc\launcher-row-prototype.ahk
;   AutoHotkey64.exe tools\ui-poc\launcher-row-prototype.ahk --interactive
;   ... --theme=light --scale=1.25 --tag=125-light

global Proto := {}

RunPrototype()

RunPrototype() {
    global Proto
    opts := ProtoParseArgs()
    UiTheme.Apply(opts.Theme)
    scale := opts.Scale > 0 ? opts.Scale : A_ScreenDPI / 96
    Proto.hwnd := 0
    Proto.gui := ""
    Proto.scale := scale
    ; Match LauncherUi.Width (600 logical pixels) for a fair A/B with the
    ; real native-control launcher.
    Proto.width := Round(600 * scale)
    Proto.maxRows := 8
    Proto.rowH := Round(46 * scale)
    Proto.topPad := Round(12 * scale)
    Proto.titleH := Round(22 * scale)
    Proto.searchH := Round(32 * scale)
    Proto.searchY := Proto.topPad + Proto.titleH + Round(4 * scale)
    Proto.headerH := Proto.titleH + Round(4 * scale) + Proto.searchH
    Proto.gap := Round(8 * scale)
    Proto.footerH := Round(26 * scale)
    Proto.bottomPad := Round(10 * scale)
    Proto.pad := Round(14 * scale)
    Proto.searchX := Proto.pad
    Proto.searchW := Proto.width - Proto.pad * 2
    Proto.editX := Proto.searchX + Round(2 * scale)
    Proto.editY := Proto.searchY + Round(2 * scale)
    Proto.editW := Proto.searchW - Round(4 * scale)
    Proto.editH := Proto.searchH - Round(4 * scale)
    Proto.bodyTop := Proto.topPad + Proto.headerH + Proto.gap
    Proto.bodyH := Proto.maxRows * Proto.rowH
    Proto.footerY := Proto.bodyTop + Proto.bodyH + Proto.gap
    Proto.height := Proto.footerY + Proto.footerH + Proto.bottomPad
    Proto.scrollX := Proto.width - Round(12 * scale)
    Proto.scrollW := Round(4 * scale)
    Proto.allItems := ProtoItems()
    Proto.items := Proto.allItems
    Proto.query := ""
    Proto.actionRows := []
    Proto.actionParent := -1
    Proto.returnSelected := 1
    Proto.returnScroll := 0
    Proto.mode := "list"
    Proto.selected := ProtoFirstSelectable(Proto.items, 0)
    Proto.hover := -1
    Proto.scroll := 0
    Proto.dragging := false
    Proto.dragOffset := 0
    Proto.status := ""
    Proto.exiting := false
    Proto.paintCount := 0
    Proto.paintTicks := 0
    Proto.freq := 0
    Proto.icons := Map()
    Proto.fonts := []
    DllCall("QueryPerformanceFrequency", "Int64*", &freq := 0)
    Proto.freq := freq

    CreateFonts(scale)
    g := Gui(, "Caps 启动器 · 自绘列表原型")
    g.Opt("+AlwaysOnTop +ToolWindow -Caption -DPIScale")
    g.BackColor := "c" . UiTheme.Bg
    g.MarginX := 0
    g.MarginY := 0
    g.OnEvent("Close", (*) => ProtoExit(0))
    g.SetFont(UiTheme.FontBody . " c" . UiTheme.TextPrimary, UiTheme.Font)
    Proto.edit := g.Add("Edit", Format("x{} y{} w{} h{} +0x80 -E0x200 +Background{} c{}",
        Proto.editX, Proto.editY, Proto.editW, Proto.editH, UiTheme.ControlBg, UiTheme.TextPrimary), "")
    Proto.edit.OnEvent("Change", (*) => ProtoOnQueryChange())
    try SendMessage(0x1501, 1, StrPtr("搜索应用、窗口、命令或动作…"), , "ahk_id " . Proto.edit.Hwnd)

    if opts.Interactive {
        MonitorGetWorkArea(, &workLeft, &workTop, &workRight, &workBottom)
        x := workLeft + Max(0, (workRight - workLeft - Proto.width) // 2)
        y := workTop + Max(0, (workBottom - workTop - Proto.height) // 2)
        g.Show(Format("x{} y{} w{} h{}", x, y, Proto.width, Proto.height))
    } else {
        g.Show(Format("NoActivate x-10000 y-10000 w{} h{}", Proto.width, Proto.height))
    }
    Proto.gui := g
    Proto.hwnd := g.Hwnd
    Proto.editHwnd := Proto.edit.Hwnd

    OnMessage(0x000F, ProtoPaint, 1)
    OnMessage(0x0014, ProtoErase, 1)
    OnMessage(0x0317, ProtoPrint, 1)
    OnMessage(0x0200, ProtoMouseMove, 1)
    OnMessage(0x0201, ProtoLButtonDown, 1)
    OnMessage(0x0202, ProtoLButtonUp, 1)
    OnMessage(0x0203, ProtoDoubleClick, 1)
    OnMessage(0x0205, ProtoRButtonUp, 1)
    OnMessage(0x020A, ProtoMouseWheel, 1)
    OnMessage(0x0100, ProtoKeyDown, 1)

    ProtoRedraw()
    if opts.Interactive {
        WinActivate("ahk_id " . Proto.hwnd)
        Proto.edit.Focus()
        return
    }
    Sleep(80)
    ProtoSelfTest()

    ; Reset to a representative state for the saved screenshots.
    Proto.mode := "list"
    Proto.scroll := 0
    Proto.hover := ProtoFindId("app:vscode")
    Proto.selected := ProtoFindId("ai:translate")
    Proto.status := ""
    ProtoRedraw()
    Sleep(50)
    ProtoShot("launcher-row-prototype" . (opts.Tag != "" ? "-" . opts.Tag : "") . ".png")

    actionsShot := "launcher-row-prototype-actions" . (opts.Tag != "" ? "-" . opts.Tag : "") . ".png"
    ProtoOpenActions(Proto.selected)
    ProtoRedraw()
    Sleep(50)
    ProtoShot(actionsShot)
    ProtoLeaveActions()
    Proto.hover := ProtoFindId("app:vscode")

    ProtoToggleTheme()
    ProtoRedraw()
    Sleep(50)
    ProtoShot("launcher-row-prototype-light" . (opts.Tag != "" ? "-" . opts.Tag : "") . ".png")
    ProtoToggleTheme()
    ProtoRedraw()
    Sleep(50)

    ProtoBenchmark()
    ProtoBenchmarkAB()
    ProtoStress()
    ProtoWriteMetrics(opts.Tag)
    if Assert.Failed = 0 {
        FileAppend("DONE`n", Assert._Path(), "UTF-8")
        ProtoCleanup()
        ExitApp(0)
    }
    FileAppend("FAILED " . Assert.Failed . "`n", Assert._Path(), "UTF-8")
    ProtoCleanup()
    ExitApp(1)
}

ProtoParseArgs() {
    opts := {Interactive: false, Theme: "dark", Scale: 0, Tag: ""}
    for arg in A_Args {
        if (arg = "--interactive")
            opts.Interactive := true
        else if (SubStr(arg, 1, 8) = "--theme=")
            opts.Theme := SubStr(arg, 9)
        else if (SubStr(arg, 1, 8) = "--scale=") {
            try {
                opts.Scale := Float(SubStr(arg, 9))
            } catch {
                opts.Scale := 0
            }
        } else if (SubStr(arg, 1, 6) = "--tag=")
            opts.Tag := SubStr(arg, 7)
    }
    return opts
}

CreateFonts(scale) {
    global Proto
    for spec in [[10, 400], [13, 600], [9, 600], [9, 400], [11, 600]]
        Proto.fonts.Push(DllCall("gdi32\CreateFontW", "Int", -Round(spec[1] * scale), "Int", 0,
            "Int", 0, "Int", 0, "Int", spec[2], "Int", 0, "Int", 0, "Int", 0, "Int", 1,
            "Int", 0, "Int", 0, "Int", 5, "Int", 0, "WStr", "Microsoft YaHei UI", "Ptr"))
}

ProtoHeader(title) {
    return Map("Header", true, "Id", "", "Kind", "header", "Title", title,
        "Subtitle", "", "Badge", "", "Hint", "", "IconSource", "", "Pinned", false)
}

ProtoResult(id, title, subtitle, badge, hint, iconSource := "", pinned := false) {
    return Map("Header", false, "Id", id, "Kind", "result", "Title", title,
        "Subtitle", subtitle, "Badge", badge, "Hint", hint,
        "IconSource", iconSource, "Pinned", pinned)
}

ProtoItems() {
    winExe := A_WinDir . "\explorer.exe"
    notepadExe := A_WinDir . "\System32\notepad.exe"
    cmdExe := A_WinDir . "\System32\cmd.exe"
    shellDll := A_WinDir . "\System32\shell32.dll"
    missingExe := A_WinDir . "\System32\__capslock2_missing_icon__.exe"
    items := []
    items.Push(ProtoHeader("常用命令"))
    items.Push(ProtoResult("cmd:settings", "Capslock2 设置…", "配置 · 界面主题与启动器", "命令", "Caps+Alt+1"))
    items.Push(ProtoResult("cmd:notes", "打开记事本", "自定义命令 · notes", "命令", "Caps+Alt+2"))
    items.Push(ProtoResult("ai:translate", "翻译选中的文字", "AI 动作 · Translate", "AI", "Caps+S", "", true))
    items.Push(ProtoHeader("应用程序"))
    items.Push(ProtoResult("app:vscode", "Visual Studio Code", "应用程序 · Code.exe", "应用", "运行", notepadExe))
    items.Push(ProtoResult("app:chrome", "Google Chrome", "应用程序 · chrome.exe", "应用", "运行", winExe))
    items.Push(ProtoResult("app:terminal", "Windows 终端", "应用程序 · WindowsTerminal.exe", "应用", "运行", cmdExe))
    items.Push(ProtoResult("app:explorer", "文件资源管理器", "应用程序 · explorer.exe", "应用", "运行", winExe))
    items.Push(ProtoResult("app:long", "A very long application title that should be clipped with an ellipsis cleanly", "应用程序 · long-name.exe", "应用", "运行", shellDll))
    items.Push(ProtoResult("app:paint", "画图", "应用程序 · mspaint.exe", "应用", "运行", shellDll))
    items.Push(ProtoHeader("窗口"))
    items.Push(ProtoResult("win:1", "文档 - 记事本", "窗口 · notepad.exe", "窗口", "切换"))
    items.Push(ProtoResult("win:2", "Capslock2 设置 — 超出宽度时应该用省略号截断的超长窗口标题", "窗口 · AutoHotkey64.exe", "窗口", "切换"))
    items.Push(ProtoResult("win:3", "季度报告 - 2026 年 12 月.xlsx", "窗口 · EXCEL.EXE", "窗口", "切换"))
    items.Push(ProtoHeader("文件搜索"))
    items.Push(ProtoResult("file:1", "项目计划书_最终版_v2.docx", "文档 · D:\work\docs", "文件", "打开", notepadExe))
    items.Push(ProtoResult("file:2", "quarterly-report-2026-q4-final-version.pdf", "文档 · D:\work\reports", "文件", "打开", shellDll))
    items.Push(ProtoResult("file:3", "screenshot_2026-12-18_224501.png", "图片 · D:\work\captures", "文件", "打开", missingExe))
    items.Push(ProtoResult("file:4", "notes-about-launcher-rendering.txt", "文档 · D:\work\notes", "文件", "打开", notepadExe, true))
    items.Push(ProtoHeader("剪贴板历史"))
    items.Push(ProtoResult("clip:1", "https://example.com/docs/capslock2/launcher?tab=design&preview=1", "剪贴板 · 2 分钟前", "剪贴", "粘贴"))
    items.Push(ProtoResult("clip:2", "这是一段很长的剪贴板文本，用来确认单行显示会正确处理中文省略号，而不会覆盖到右侧的操作提示。", "剪贴板 · 5 分钟前", "剪贴", "粘贴"))
    items.Push(ProtoResult("clip:3", "SELECT id, title, updated_at FROM items WHERE status = 'active' ORDER BY updated_at DESC;", "剪贴板 · 10 分钟前", "剪贴", "粘贴"))
    items.Push(ProtoHeader("AI 动作"))
    items.Push(ProtoResult("ai:summarize", "总结要点", "AI 动作 · Summarize", "AI", "Caps+S"))
    items.Push(ProtoResult("ai:reply", "帮我回复邮件", "AI 动作 · Reply", "AI", "Caps+S"))
    items.Push(ProtoHeader("文本片段"))
    items.Push(ProtoResult("snip:mail", "我的邮箱", "Mail · mail,email", "文本", "Alt+M"))
    items.Push(ProtoResult("snip:meeting", "会议记录模板", "Meeting · 会议模板", "文本", "未设置"))
    items.Push(ProtoResult("snip:english", "Best regards from Capslock2 team", "Signature · 英文签名", "文本", "Alt+B"))
    return items
}

ProtoRows() {
    global Proto
    return Proto.mode = "actions" ? Proto.actionRows : Proto.items
}

ProtoFirstSelectable(rows, start) {
    index := Max(0, start)
    while (index < rows.Length) {
        if not rows[index + 1]["Header"]
            return index
        index += 1
    }
    return -1
}

ProtoLastSelectable(rows) {
    index := rows.Length - 1
    while (index >= 0) {
        if not rows[index + 1]["Header"]
            return index
        index -= 1
    }
    return -1
}

ProtoFindId(id) {
    global Proto
    for index, row in Proto.items
        if (row["Id"] = id)
            return index - 1
    return -1
}

ProtoRedraw() {
    global Proto
    if Proto.hwnd {
        DllCall("InvalidateRect", "Ptr", Proto.hwnd, "Ptr", 0, "Int", 1)
        DllCall("UpdateWindow", "Ptr", Proto.hwnd)
    }
}

ProtoScrollMax() {
    global Proto
    return Max(0, ProtoRows().Length - Proto.maxRows)
}

ProtoClampScroll() {
    global Proto
    Proto.scroll := Max(0, Min(Proto.scroll, ProtoScrollMax()))
}

ProtoEnsureSelectionVisible() {
    global Proto
    rows := ProtoRows()
    if (rows.Length = 0) {
        Proto.selected := -1
        return
    }
    if (Proto.selected < Proto.scroll or Proto.selected >= Proto.scroll + Proto.maxRows) {
        found := ProtoFirstSelectable(rows, Proto.scroll)
        if (found >= 0 and found < Proto.scroll + Proto.maxRows)
            Proto.selected := found
    }
}

ProtoRevealSelection() {
    global Proto
    if (Proto.selected < 0)
        return
    if (Proto.selected < Proto.scroll)
        Proto.scroll := Proto.selected
    else if (Proto.selected >= Proto.scroll + Proto.maxRows)
        Proto.scroll := Proto.selected - Proto.maxRows + 1
    ProtoClampScroll()
}

ProtoScrollBy(delta) {
    global Proto
    before := Proto.scroll
    Proto.scroll += delta
    ProtoClampScroll()
    Proto.hover := -1
    ProtoEnsureSelectionVisible()
    if (Proto.scroll != before)
        ProtoRedraw()
}

ProtoRowPoint(index) {
    global Proto
    x := Round(36 * Proto.scale)
    y := Proto.bodyTop + (index - Proto.scroll) * Proto.rowH + Proto.rowH // 2
    return [x, y]
}

ProtoIndexAt(x, y) {
    global Proto
    if (y < Proto.bodyTop or y >= Proto.bodyTop + Proto.maxRows * Proto.rowH)
        return -1
    rows := ProtoRows()
    index := Proto.scroll + (y - Proto.bodyTop) // Proto.rowH
    if (index < 0 or index >= rows.Length)
        return -1
    if rows[index + 1]["Header"]
        return -1
    return index
}

ProtoScrollMetrics() {
    global Proto
    rows := ProtoRows()
    total := rows.Length
    bodyH := Proto.bodyH
    maxScroll := ProtoScrollMax()
    thumbH := bodyH
    if (maxScroll > 0)
        thumbH := Max(Round(20 * Proto.scale), Round(bodyH * Proto.maxRows / total))
    travel := Max(0, bodyH - thumbH)
    thumbTop := Proto.bodyTop
    if (maxScroll > 0)
        thumbTop += Round(travel * Proto.scroll / maxScroll)
    return Map("Top", Proto.bodyTop, "H", bodyH, "ThumbTop", thumbTop,
        "ThumbH", thumbH, "MaxScroll", maxScroll, "X", Proto.scrollX, "W", Proto.scrollW)
}

ProtoScrollDragTo(y) {
    global Proto
    m := ProtoScrollMetrics()
    if (m["MaxScroll"] <= 0)
        return
    travel := Max(1, m["H"] - m["ThumbH"])
    fraction := (y - Proto.dragOffset - m["Top"]) / travel
    Proto.scroll := Round(Max(0, Min(1, fraction)) * m["MaxScroll"])
    Proto.hover := -1
    ProtoEnsureSelectionVisible()
    ProtoRedraw()
}

ProtoMouseMove(wParam, lParam, msg, hwnd) {
    global Proto
    if (hwnd = Proto.editHwnd) {
        if (Proto.hover != -1) {
            Proto.hover := -1
            ProtoRedraw()
        }
        return
    }
    if (hwnd != Proto.hwnd)
        return
    x := lParam & 0xFFFF
    y := (lParam >> 16) & 0xFFFF
    if Proto.dragging {
        ProtoScrollDragTo(y)
        return 0
    }
    index := ProtoIndexAt(x, y)
    if (index != Proto.hover) {
        Proto.hover := index
        ProtoRedraw()
    }
    return 0
}

ProtoLButtonDown(wParam, lParam, msg, hwnd) {
    global Proto
    if (hwnd != Proto.hwnd)
        return
    x := lParam & 0xFFFF
    y := (lParam >> 16) & 0xFFFF
    if (x >= Proto.scrollX - Round(3 * Proto.scale) and x <= Proto.scrollX + Proto.scrollW + Round(3 * Proto.scale)
        and y >= Proto.bodyTop and y < Proto.bodyTop + Proto.bodyH and ProtoScrollMax() > 0) {
        m := ProtoScrollMetrics()
        if (y >= m["ThumbTop"] and y < m["ThumbTop"] + m["ThumbH"])
            Proto.dragOffset := y - m["ThumbTop"]
        else
            Proto.dragOffset := m["ThumbH"] // 2
        Proto.dragging := true
        DllCall("SetCapture", "Ptr", Proto.hwnd)
        ProtoScrollDragTo(y)
        return 0
    }
    index := ProtoIndexAt(x, y)
    if (index >= 0) {
        Proto.selected := index
        Proto.hover := index
        ProtoRedraw()
    }
    return 0
}

ProtoLButtonUp(wParam, lParam, msg, hwnd) {
    global Proto
    if (hwnd != Proto.hwnd)
        return
    if Proto.dragging {
        Proto.dragging := false
        DllCall("ReleaseCapture")
    }
    return 0
}

ProtoDoubleClick(wParam, lParam, msg, hwnd) {
    global Proto
    if (hwnd != Proto.hwnd)
        return
    x := lParam & 0xFFFF
    y := (lParam >> 16) & 0xFFFF
    index := ProtoIndexAt(x, y)
    if (index >= 0 and index = Proto.selected)
        ProtoActivateSelected()
    return 0
}

ProtoRButtonUp(wParam, lParam, msg, hwnd) {
    global Proto
    if (hwnd != Proto.hwnd or Proto.mode != "list")
        return
    x := lParam & 0xFFFF
    y := (lParam >> 16) & 0xFFFF
    index := ProtoIndexAt(x, y)
    if (index >= 0) {
        Proto.selected := index
        ProtoOpenActions(index)
    }
    return 0
}

ProtoMouseWheel(wParam, lParam, msg, hwnd) {
    global Proto
    if (hwnd != Proto.hwnd and hwnd != Proto.editHwnd)
        return
    delta := (wParam >> 16) & 0xFFFF
    if (delta >= 0x8000)
        delta -= 0x10000
    if (delta = 0)
        return 0
    ProtoScrollBy(delta > 0 ? -2 : 2)
    return 0
}

ProtoKeyDown(wParam, lParam, msg, hwnd) {
    global Proto
    if (hwnd != Proto.hwnd and hwnd != Proto.editHwnd)
        return
    if (hwnd = Proto.editHwnd and ProtoIsComposing(hwnd))
        return
    switch wParam {
        case 0x26:
            ProtoMoveSelection(-1)
            return 0
        case 0x28:
            ProtoMoveSelection(1)
            return 0
        case 0x21:
            ProtoMoveSelection(-Proto.maxRows)
            return 0
        case 0x22:
            ProtoMoveSelection(Proto.maxRows)
            return 0
        case 0x24:
            Proto.selected := ProtoFirstSelectable(ProtoRows(), 0)
            ProtoRevealSelection()
            ProtoRedraw()
            return 0
        case 0x23:
            Proto.selected := ProtoLastSelectable(ProtoRows())
            ProtoRevealSelection()
            ProtoRedraw()
            return 0
        case 0x0D:
            ProtoActivateSelected()
            return 0
        case 0x1B:
            if (Proto.mode = "actions") {
                ProtoLeaveActions()
                return 0
            }
            ProtoExit(0)
            return 0
        case 0x71:
            ProtoToggleTheme()
            return 0
    }
}

ProtoMoveSelection(delta) {
    global Proto
    rows := ProtoRows()
    if (rows.Length = 0)
        return
    direction := delta > 0 ? 1 : -1
    target := Proto.selected
    loop Abs(delta) {
        next := target + direction
        while (next >= 0 and next < rows.Length and rows[next + 1]["Header"])
            next += direction
        if (next < 0 or next >= rows.Length)
            break
        target := next
    }
    Proto.selected := target
    ProtoRevealSelection()
    ProtoRedraw()
}

ProtoActivateSelected() {
    global Proto
    rows := ProtoRows()
    if (Proto.selected < 0 or Proto.selected >= rows.Length)
        return
    row := rows[Proto.selected + 1]
    if row["Header"]
        return
    if (Proto.mode = "actions") {
        actionId := row["ActionId"]
        title := row["Title"]
        if (actionId = "pin") {
            parent := Proto.items[Proto.actionParent + 1]
            parent["Pinned"] := not parent["Pinned"]
            title := parent["Title"]
        }
        ProtoLeaveActions()
        Proto.status := "已执行：" . title
        ProtoRedraw()
        return
    }
    Proto.status := "触发：" . row["Title"]
    ProtoRedraw()
}

ProtoOpenActions(index) {
    global Proto
    row := Proto.items[index + 1]
    if row["Header"]
        return
    Proto.returnSelected := index
    Proto.returnScroll := Proto.scroll
    Proto.actionParent := index
    Proto.actionRows := ProtoActionRows(row)
    Proto.mode := "actions"
    Proto.selected := 0
    Proto.scroll := 0
    Proto.hover := -1
    Proto.status := ""
    ProtoRedraw()
}

ProtoActionRows(row) {
    return [
        ProtoAction("pin", row["Pinned"] ? "取消固定" : "固定到首页", row["Title"], "Enter"),
        ProtoAction("copyTitle", "复制标题", row["Title"], "Enter"),
        ProtoAction("copySubtitle", "复制副标题", row["Subtitle"], "Enter"),
        ProtoAction("inspect", "查看详情", "只读交互原型", "Enter")
    ]
}

ProtoAction(id, title, subtitle, hint) {
    return Map("Header", false, "Id", "action:" . id, "ActionId", id, "Kind", "action",
        "Title", title, "Subtitle", subtitle, "Badge", "操作", "Hint", hint,
        "IconSource", "", "Pinned", false)
}

ProtoLeaveActions() {
    global Proto
    Proto.mode := "list"
    Proto.selected := Proto.returnSelected
    Proto.scroll := Proto.returnScroll
    Proto.hover := -1
    Proto.actionRows := []
    Proto.actionParent := -1
    ProtoRedraw()
}

ProtoToggleTheme() {
    global Proto
    UiTheme.Apply(UiTheme.CurrentTheme = "light" ? "dark" : "light")
    if IsObject(Proto.edit) {
        try Proto.edit.Opt("+Background" . UiTheme.ControlBg)
        try Proto.edit.SetFont(UiTheme.FontBody . " c" . UiTheme.TextPrimary, UiTheme.Font)
        try DllCall("RedrawWindow", "Ptr", Proto.edit.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0101)
    }
    ProtoRedraw()
}

ProtoOnQueryChange(*) {
    global Proto
    Proto.query := Trim(Proto.edit.Value)
    Proto.mode := "list"
    Proto.actionRows := []
    Proto.actionParent := -1
    Proto.hover := -1
    Proto.status := ""
    if (Proto.query = "") {
        Proto.items := Proto.allItems
    } else {
        filtered := []
        pendingHeader := ""
        needle := StrLower(Proto.query)
        for item in Proto.allItems {
            if item["Header"] {
                pendingHeader := item
                continue
            }
            haystack := StrLower(item["Title"] . " " . item["Subtitle"] . " " . item["Badge"])
            if InStr(haystack, needle) {
                if IsObject(pendingHeader) {
                    filtered.Push(pendingHeader)
                    pendingHeader := ""
                }
                filtered.Push(item)
            }
        }
        Proto.items := filtered
    }
    Proto.selected := ProtoFirstSelectable(Proto.items, 0)
    Proto.scroll := 0
    ProtoRedraw()
}

ProtoIsComposing(hwnd) {
    try {
        himc := DllCall("imm32\ImmGetContext", "Ptr", hwnd, "Ptr")
        if not himc
            return false
        length := DllCall("imm32\ImmGetCompositionStringW", "Ptr", himc, "UInt", 8,
            "Ptr", 0, "UInt", 0, "Int")
        DllCall("imm32\ImmReleaseContext", "Ptr", hwnd, "Ptr", himc)
        return length > 0
    } catch {
        return false
    }
}

ProtoPaint(wParam, lParam, msg, hwnd) {
    global Proto
    if (hwnd != Proto.hwnd)
        return
    ps := Buffer(72, 0)
    hdc := DllCall("BeginPaint", "Ptr", hwnd, "Ptr", ps.Ptr, "Ptr")
    if not hdc
        return 0
    rect := Buffer(16, 0)
    DllCall("GetClientRect", "Ptr", hwnd, "Ptr", rect.Ptr)
    w := NumGet(rect, 8, "Int")
    h := NumGet(rect, 12, "Int")
    mem := DllCall("gdi32\CreateCompatibleDC", "Ptr", hdc, "Ptr")
    bmp := DllCall("gdi32\CreateCompatibleBitmap", "Ptr", hdc, "Int", w, "Int", h, "Ptr")
    oldBmp := DllCall("gdi32\SelectObject", "Ptr", mem, "Ptr", bmp, "Ptr")
    t1 := ProtoQpc()
    ProtoDrawSurface(mem, w, h)
    DllCall("gdi32\BitBlt", "Ptr", hdc, "Int", 0, "Int", 0, "Int", w, "Int", h,
        "Ptr", mem, "Int", 0, "Int", 0, "UInt", 0x00CC0020)
    t2 := ProtoQpc()
    DllCall("gdi32\SelectObject", "Ptr", mem, "Ptr", oldBmp, "Ptr")
    DllCall("gdi32\DeleteObject", "Ptr", bmp)
    DllCall("gdi32\DeleteDC", "Ptr", mem)
    DllCall("EndPaint", "Ptr", hwnd, "Ptr", ps.Ptr)
    Proto.paintCount += 1
    Proto.paintTicks += t2 - t1
    return 0
}

ProtoErase(wParam, lParam, msg, hwnd) {
    global Proto
    if (hwnd = Proto.hwnd)
        return 1
}

ProtoPrint(wParam, lParam, msg, hwnd) {
    global Proto
    if (hwnd != Proto.hwnd)
        return
    rect := Buffer(16, 0)
    DllCall("GetClientRect", "Ptr", hwnd, "Ptr", rect.Ptr)
    ProtoDrawSurface(wParam, NumGet(rect, 8, "Int"), NumGet(rect, 12, "Int"))
    return 0
}

ProtoDrawSurface(hdc, width, height) {
    global Proto
    scale := Proto.scale
    rows := ProtoRows()
    total := rows.Length
    FillRect(hdc, 0, 0, width, height, UiTheme.Bg)

    headerTitle := "Caps 启动器 · 自绘列表原型"
    rightText := total . " 项"
    if (Proto.mode = "actions") {
        headerTitle := "动作 · " . Proto.items[Proto.actionParent + 1]["Title"]
        rightText := "Esc 返回"
    } else if Proto.status != "" {
        rightText := Proto.status
    }
    DrawText(hdc, headerTitle, Proto.pad, Proto.topPad, width - Proto.pad * 2 - Round(150 * scale),
        Proto.titleH, Proto.fonts[5], 0x00008824, UiTheme.TextPrimary)
    DrawText(hdc, rightText, width - Proto.pad - Round(150 * scale), Proto.topPad,
        Round(150 * scale), Proto.titleH, Proto.fonts[4], 0x00008826,
        Proto.mode = "list" and Proto.status != "" ? UiTheme.AiAccent : UiTheme.TextMuted)
    FillRect(hdc, Proto.searchX, Proto.searchY, width - Proto.pad,
        Proto.searchY + Proto.searchH, UiTheme.Accent)
    FillRect(hdc, Proto.searchX + Round(2 * scale), Proto.searchY + Round(2 * scale),
        width - Proto.pad - Round(2 * scale), Proto.searchY + Proto.searchH - Round(2 * scale),
        UiTheme.ControlBg)
    FillRect(hdc, Proto.pad, Proto.bodyTop - Round(4 * scale),
        width - Proto.pad, Proto.bodyTop - Round(4 * scale) + Max(1, Round(scale)), UiTheme.Divider)

    visible := Min(Proto.maxRows, Max(0, total - Proto.scroll))
    loop visible {
        index := Proto.scroll + A_Index - 1
        row := rows[index + 1]
        rowTop := Proto.bodyTop + (A_Index - 1) * Proto.rowH
        ProtoDrawRow(hdc, index, row, rowTop, width)
    }
    if (total = 0)
        DrawText(hdc, "没有匹配的条目，试试更短的关键词", Proto.pad, Proto.bodyTop + Round(32 * scale),
            width - Proto.pad * 2, Proto.rowH, Proto.fonts[5], 0x00008824, UiTheme.TextMuted)
    if (total > Proto.maxRows)
        ProtoDrawScrollbar(hdc, total)

    footerText := "↑↓ 选择 · Enter 执行 · 右键/动作 菜单 · 滚轮滚动 · 拖滚动条 · Esc 退出 · F2 主题"
    if (Proto.mode = "actions")
        footerText := "↑↓ 选择动作 · Enter 执行 · Esc 返回列表 · F2 主题"
    DrawText(hdc, footerText, Proto.pad, Proto.footerY, width - Proto.pad * 2,
        Proto.footerH, Proto.fonts[4], 0x00008820, UiTheme.TextMuted)
    pageText := ""
    if (total > 0)
        pageText := Format("{}–{} / {}", Proto.scroll + 1, Min(total, Proto.scroll + Proto.maxRows), total)
    if (pageText != "")
        DrawText(hdc, pageText, width - Proto.pad - Round(100 * scale), Proto.footerY,
            Round(100 * scale), Proto.footerH, Proto.fonts[4], 0x00008822, UiTheme.TextMuted)
}

ProtoDrawRow(hdc, index, row, top, width) {
    global Proto
    scale := Proto.scale
    selected := index = Proto.selected
    hovered := index = Proto.hover
    if row["Header"] {
        DrawText(hdc, row["Title"], Proto.pad + Round(18 * scale), top,
            width - Proto.pad * 2, Proto.rowH, Proto.fonts[5], 0x00008824, UiTheme.TextSecondary)
        return
    }
    rowBg := selected ? UiTheme.Hover : (hovered ? ProtoBlend(UiTheme.Bg, UiTheme.Hover, 0.55) : UiTheme.Bg)
    FillRect(hdc, 0, top, width, top + Proto.rowH, rowBg)
    if selected
        FillRect(hdc, 0, top, Round(4 * scale), top + Proto.rowH, UiTheme.Accent)

    pad := Proto.pad
    iconSize := Round(20 * scale)
    hIcon := ProtoIconFor(row)
    if hIcon {
        DllCall("user32\DrawIconEx", "Ptr", hdc, "Int", pad, "Int", top + (Proto.rowH - iconSize) // 2,
            "Ptr", hIcon, "Int", iconSize, "Int", iconSize, "UInt", 0, "Ptr", 0, "UInt", 3)
    } else if (row["Badge"] != "") {
        badgeW := Round(36 * scale)
        badgeH := Round(18 * scale)
        badgeX := pad + Round(28 * scale)
        FillRect(hdc, badgeX, top + (Proto.rowH - badgeH) // 2, badgeX + badgeW,
            top + (Proto.rowH + badgeH) // 2, selected ? UiTheme.Accent : UiTheme.BadgeBg)
        DrawText(hdc, row["Badge"], badgeX, top + (Proto.rowH - badgeH) // 2, badgeW, badgeH,
            Proto.fonts[3], 0x00008825, selected ? "FFFFFF" : UiTheme.BadgeText)
    }

    titleX := Round(88 * scale)
    hintW := Round(84 * scale)
    hintX := width - hintW - Round(18 * scale)
    textW := Max(Round(80 * scale), hintX - titleX - Round(8 * scale))
    titleValue := (row["Pinned"] ? Chr(0x2605) . " " : "") . row["Title"]
    DrawText(hdc, titleValue, titleX, top + Round(7 * scale), textW, Round(22 * scale),
        Proto.fonts[2], 0x00008824, UiTheme.TextPrimary)
    DrawText(hdc, row["Subtitle"], titleX, top + Round(29 * scale), textW, Round(18 * scale),
        Proto.fonts[1], 0x00008824, selected ? UiTheme.AiText : UiTheme.TextMuted)
    DrawText(hdc, row["Hint"], hintX, top, hintW, Proto.rowH, Proto.fonts[4],
        0x00008826, UiTheme.AiAccent)
    if index < ProtoRows().Length - 1
        FillRect(hdc, titleX, top + Proto.rowH - Max(1, Round(scale)), width - Round(14 * scale),
            top + Proto.rowH, UiTheme.Divider)
}

ProtoDrawScrollbar(hdc, total) {
    global Proto
    m := ProtoScrollMetrics()
    FillRect(hdc, m["X"], m["Top"], m["X"] + m["W"], m["Top"] + m["H"], UiTheme.Divider)
    FillRect(hdc, m["X"], m["ThumbTop"], m["X"] + m["W"], m["ThumbTop"] + m["ThumbH"], UiTheme.Thumb)
}

ProtoIconFor(row) {
    global Proto
    source := row["IconSource"]
    if (source = "")
        return 0
    key := StrLower(source)
    if Proto.icons.Has(key)
        return Proto.icons[key]
    hIcon := 0
    try count := DllCall("user32\PrivateExtractIconsW", "WStr", source, "Int", 0,
        "Int", Round(20 * Proto.scale), "Int", Round(20 * Proto.scale), "Ptr*", &hIcon,
        "Ptr", 0, "UInt", 1, "UInt", 0, "UInt")
    catch
        count := 0
    if (count = 0 or not hIcon)
        hIcon := 0
    Proto.icons[key] := hIcon
    return hIcon
}

ProtoShot(name) {
    global Proto
    capture := A_ScriptDir . "\capture-window.ps1"
    if (Proto.hwnd and FileExist(capture))
        RunWait('powershell.exe -NoProfile -ExecutionPolicy Bypass -File "' . capture . '" '
            . Proto.hwnd . ' "' . A_ScriptDir . '\' . name . '" -Flags 0', , "Hide")
}

ProtoBenchmark() {
    global Proto
    beforeCount := Proto.paintCount
    beforeTicks := Proto.paintTicks
    t1 := ProtoQpc()
    Loop 100
        DllCall("RedrawWindow", "Ptr", Proto.hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0181)
    t2 := ProtoQpc()
    paints := Proto.paintCount - beforeCount
    ticks := Proto.paintTicks - beforeTicks
    Proto.benchPaints := paints
    Proto.benchAvgWallMs := (t2 - t1) / 100 / Proto.freq * 1000
    Proto.benchAvgDrawMs := paints > 0 ? ticks / paints / Proto.freq * 1000 : -1
}

ProtoBenchmarkAB() {
    global Proto
    rows := []
    for item in Proto.items {
        if (not item["Header"] and rows.Length < 8)
            rows.Push(item)
    }
    savedItems := Proto.items
    savedMode := Proto.mode
    savedSelected := Proto.selected
    savedScroll := Proto.scroll
    savedHover := Proto.hover
    savedStatus := Proto.status
    savedActions := Proto.actionRows
    savedParent := Proto.actionParent

    ; Same eight result rows and same geometry for both sides. This is a
    ; synthetic old-style control tree, not a measurement of the live
    ; LauncherUi; the summary in README.md calls that out.
    Proto.items := rows
    Proto.mode := "list"
    Proto.actionRows := []
    Proto.actionParent := -1
    Proto.scroll := 0
    Proto.selected := 0
    Proto.hover := -1
    Proto.status := ""
    ProtoRedraw()
    Sleep(80)
    t1 := ProtoQpc()
    Loop 100
        DllCall("RedrawWindow", "Ptr", Proto.hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0181)
    t2 := ProtoQpc()
    Proto.abNewMs := (t2 - t1) / 100 / Proto.freq * 1000
    Proto.abRows := rows.Length

    legacy := ProtoLegacyBench(rows)
    Proto.abLegacyMs := legacy.Ms
    Proto.abLegacyControls := legacy.Controls

    Proto.items := savedItems
    Proto.mode := savedMode
    Proto.selected := savedSelected
    Proto.scroll := savedScroll
    Proto.hover := savedHover
    Proto.status := savedStatus
    Proto.actionRows := savedActions
    Proto.actionParent := savedParent
    ProtoRedraw()
    Sleep(50)
}

ProtoStress() {
    global Proto
    process := DllCall("GetCurrentProcess", "Ptr")
    gdiBefore := DllCall("GetGuiResources", "Ptr", process, "UInt", 0, "UInt")
    userBefore := DllCall("GetGuiResources", "Ptr", process, "UInt", 1, "UInt")
    startPaints := Proto.paintCount
    Loop 300 {
        Proto.hover := (Mod(A_Index, 2) = 0) ? ProtoFindId("app:vscode") : ProtoFindId("cmd:settings")
        Proto.selected := (Mod(A_Index, 2) = 0) ? ProtoFindId("app:vscode") : ProtoFindId("ai:translate")
        DllCall("RedrawWindow", "Ptr", Proto.hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0181)
    }
    Sleep(30)
    Proto.stressPaints := Proto.paintCount - startPaints
    Proto.stressCycles := 300
    Proto.gdiBefore := gdiBefore
    Proto.userBefore := userBefore
    Proto.gdiAfter := DllCall("GetGuiResources", "Ptr", process, "UInt", 0, "UInt")
    Proto.userAfter := DllCall("GetGuiResources", "Ptr", process, "UInt", 1, "UInt")
    Proto.iconCount := Proto.icons.Count
}

ProtoLegacyBench(rows) {
    global Proto
    scale := Proto.scale
    width := Proto.width
    rowH := Proto.rowH
    g := Gui(, "legacy-equivalent")
    g.Opt("+AlwaysOnTop +ToolWindow -Caption -DPIScale")
    g.BackColor := "c" . UiTheme.Bg
    g.MarginX := 0
    g.MarginY := 0
    badgeW := Round(36 * scale)
    badgeH := Round(18 * scale)
    iconSize := Round(20 * scale)
    for index, row in rows {
        y := (index - 1) * rowH
        background := g.Add("Text", Format("x0 y{} w{} h{} Background{}", y, width, rowH, UiTheme.Bg), "")
        bar := g.Add("Text", Format("x0 y{} w{} h{} Background{}", y, Round(4 * scale), rowH, UiTheme.Bg), "")
        g.SetFont("s8 bold c" . UiTheme.BadgeText, UiTheme.Font)
        badgeCtrl := g.Add("Text", Format("x{} y{} w{} h{} +0x1 +0x200 +0x80 Background{}",
            Round(42 * scale), y + (rowH - badgeH) // 2, badgeW, badgeH, UiTheme.BadgeBg), row["Badge"])
        g.SetFont("s10 c" . UiTheme.TextPrimary, UiTheme.Font)
        titleCtrl := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 +0x4000 Background{}",
            Round(88 * scale), y + Round(7 * scale), width - Round(210 * scale), Round(22 * scale), UiTheme.Bg), row["Title"])
        g.SetFont("s8 c" . UiTheme.TextMuted, UiTheme.Font)
        subCtrl := g.Add("Text", Format("x{} y{} w{} h{} +0x200 +0x80 +0x4000 Background{}",
            Round(88 * scale), y + Round(29 * scale), width - Round(210 * scale), Round(18 * scale), UiTheme.Bg), row["Subtitle"])
        g.SetFont("s8 c" . UiTheme.AiAccent, UiTheme.Font)
        hintCtrl := g.Add("Text", Format("x{} y{} w{} h{} +0x2 +0x200 +0x80 Background{}",
            width - Round(102 * scale), y, Round(84 * scale), rowH, UiTheme.Bg), row["Hint"])
        iconCtrl := g.Add("Picture", Format("x{} y{} w{} h{} +BackgroundTrans",
            Proto.pad, y + (rowH - iconSize) // 2, iconSize, iconSize), "")
    }
    g.Show(Format("NoActivate x-10000 y-10000 w{} h{}", width, Proto.maxRows * rowH))
    Sleep(100)
    children := WinGetControls("ahk_id " . g.Hwnd)
    t1 := ProtoQpc()
    Loop 50
        DllCall("RedrawWindow", "Ptr", g.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x0181)
    t2 := ProtoQpc()
    ms := (t2 - t1) / 50 / Proto.freq * 1000
    count := children.Length
    g.Destroy()
    return {Ms: ms, Controls: count}
}

ProtoWriteMetrics(tag) {
    global Proto
    metricsFile := A_ScriptDir . "\launcher-row-prototype.metrics.txt"
    try FileDelete(metricsFile)
    children := WinGetControls("ahk_id " . Proto.hwnd)
    text := "mode=" . (Proto.hwnd ? "interactive-selftest" : "closed") . "`n"
        . "single_hwnd=1`nchild_controls=" . children.Length . "`nresult_row_child_controls=0`n"
        . "rows_total=" . Proto.items.Length . "`nvisible_rows=" . Proto.maxRows . "`n"
        . "scale=" . Proto.scale . "`nwidth=" . Proto.width . " height=" . Proto.height . "`n"
        . "paint_count=" . Proto.benchPaints . "`navg_paint_ms=" . Format("{:.3}", Proto.benchAvgWallMs)
        . "`navg_draw_ms=" . Format("{:.3}", Proto.benchAvgDrawMs)
        . "`nlegacy_controls_per_visible_row=7`n"
        . "ab_rows=" . Proto.abRows . "`nab_new_ms=" . Format("{:.3}", Proto.abNewMs)
        . "`nab_legacy_ms=" . Format("{:.3}", Proto.abLegacyMs)
        . "`nab_legacy_controls=" . Proto.abLegacyControls . "`n"
        . "stress_cycles=" . Proto.stressCycles
        . "`nstress_paints=" . Proto.stressPaints . "`n"
        . "gdi_before=" . Proto.gdiBefore . "`ngdi_after=" . Proto.gdiAfter
        . "`ngdi_delta=" . (Proto.gdiAfter - Proto.gdiBefore) . "`n"
        . "user_before=" . Proto.userBefore . "`nuser_after=" . Proto.userAfter
        . "`nuser_delta=" . (Proto.userAfter - Proto.userBefore) . "`n"
        . "icon_cache=" . Proto.iconCount . "`n"
    FileAppend(text, metricsFile, "UTF-8")
}

ProtoSelfTest() {
    global Proto
    Assert.Begin()
    Assert.Equal(Proto.items.Length, 31, "realistic dataset has 31 rows including group headings")
    Assert.Equal(Proto.selected, ProtoFirstSelectable(Proto.items, 0), "first selectable row is selected")
    Assert.True(Proto.maxRows = 8, "viewport has eight rows")
    Assert.Equal(ProtoScrollMax(), 23, "scroll range is derived from total minus viewport")
    Assert.True(IsObject(Proto.edit) and DllCall("IsWindow", "Ptr", Proto.editHwnd, "Int"),
        "the native search Edit exists")
    Assert.Equal(WinGetControls("ahk_id " . Proto.hwnd).Length, 1,
        "only the native search Edit is a child control; the result list has none")
    Assert.False(ProtoIsComposing(Proto.editHwnd), "IME composition probe is safe while idle")

    SendMessage(0x000C, 0, StrPtr("设置"), , "ahk_id " . Proto.editHwnd)
    Sleep(50)
    if (Proto.query != "设置")
        ProtoOnQueryChange()
    Assert.Equal(Proto.query, "设置", "typing in the native Edit drives query filtering")
    Assert.True(ProtoFindId("cmd:settings") >= 0, "filter keeps matching rows")
    Assert.False(ProtoFindId("app:vscode") >= 0, "filter removes nonmatching rows")
    Assert.True(Proto.items[1].Has("Header") and Proto.items[1]["Header"], "filter preserves the matching group header")
    SendMessage(0x000C, 0, StrPtr("no-such-result-xyz"), , "ahk_id " . Proto.editHwnd)
    Sleep(50)
    if (Proto.query != "no-such-result-xyz")
        ProtoOnQueryChange()
    Assert.Equal(Proto.items.Length, 0, "no-match query yields an empty list")
    Assert.Equal(Proto.selected, -1, "empty filtered list has no selection")
    SendMessage(0x000C, 0, StrPtr(""), , "ahk_id " . Proto.editHwnd)
    Sleep(50)
    if (Proto.query != "")
        ProtoOnQueryChange()
    Assert.Equal(Proto.query, "", "clearing the Edit restores the catalog")
    Assert.Equal(Proto.items.Length, 31, "clearing the query restores all rows")
    Assert.Equal(Proto.selected, ProtoFirstSelectable(Proto.items, 0), "clearing the query restores selection")

    target := ProtoFindId("ai:translate")
    point := ProtoRowPoint(target)
    PostProto(0x0200, 0, ProtoLParam(point[1], point[2]))
    Assert.Equal(Proto.hover, target, "WM_MOUSEMOVE hit-tests the row under the pointer")
    PostProto(0x0201, 1, ProtoLParam(point[1], point[2]))
    PostProto(0x0202, 0, ProtoLParam(point[1], point[2]))
    Assert.Equal(Proto.selected, target, "WM_LBUTTONDOWN selects the hit row")
    before := Proto.selected
    PostProto(0x0100, 0x28, 0)
    Assert.True(Proto.selected > before, "Down moves to the next selectable row")
    afterDown := Proto.selected
    Assert.False(Proto.items[afterDown + 1]["Header"], "keyboard navigation skips group headings")
    PostProto(0x0100, 0x26, 0)
    Assert.Equal(Proto.selected, before, "Up returns to the previous selectable row")
    PostProto(0x0100, 0x22, 0)
    Assert.True(Proto.selected > before, "PageDown moves the selection")
    PostProto(0x0100, 0x24, 0)
    Assert.Equal(Proto.selected, ProtoFirstSelectable(Proto.items, 0), "Home selects the first result")
    PostProto(0x0100, 0x23, 0)
    Assert.Equal(Proto.selected, ProtoLastSelectable(Proto.items), "End selects the last result")
    PostProto(0x0100, 0x24, 0)

    ProtoScrollBy(2)
    Assert.Equal(Proto.scroll, 3, "wheel-equivalent scroll moves the viewport")
    PostProto(0x020A, 120 << 16, 0)
    Assert.Equal(Proto.scroll, 1, "WM_MOUSEWHEEL scrolls the viewport back up")

    m := ProtoScrollMetrics()
    trackY := m["Top"] + m["H"] - 2
    PostProto(0x0201, 1, ProtoLParam(m["X"] + 1, trackY))
    Assert.True(Proto.scroll > 0, "clicking the scrollbar track scrolls the list")
    PostProto(0x0202, 0, ProtoLParam(m["X"] + 1, trackY))
    Assert.False(Proto.dragging, "button up ends scrollbar dragging")
    Proto.scroll := 0
    Proto.selected := ProtoFindId("ai:translate")
    ProtoRedraw()

    target := ProtoFindId("ai:translate")
    point := ProtoRowPoint(target)
    PostProto(0x0205, 0, ProtoLParam(point[1], point[2]))
    Assert.Equal(Proto.mode, "actions", "right click opens the in-canvas action page")
    Assert.True(Proto.actionRows.Length >= 3, "action page has selectable actions")
    Assert.Equal(Proto.actionRows[1]["ActionId"], "pin", "first action targets pin state")
    beforePin := Proto.items[target + 1]["Pinned"]
    PostProto(0x0100, 0x0D, 0)
    Assert.Equal(Proto.mode, "list", "Enter on an action returns to the list")
    Assert.Equal(Proto.items[target + 1]["Pinned"], not beforePin, "pin action updates the source row")
    Proto.items[target + 1]["Pinned"] := beforePin
    Assert.Equal(Proto.actionParent, -1, "leaving actions clears the parent index")

    PostProto(0x0205, 0, ProtoLParam(point[1], point[2]))
    PostProto(0x0100, 0x1B, 0)
    Assert.Equal(Proto.mode, "list", "Esc leaves the action page")
    Assert.Equal(Proto.selected, target, "leaving actions restores the selected row")

    beforeTheme := UiTheme.CurrentTheme
    PostProto(0x0100, 0x71, 0)
    Assert.True(UiTheme.CurrentTheme != beforeTheme, "F2 toggles the theme")
    ProtoToggleTheme()
    Assert.Equal(UiTheme.CurrentTheme, beforeTheme, "theme returns to its starting value")

    Proto.mode := "list"
    Proto.scroll := 0
    Proto.selected := ProtoFindId("ai:translate")
    Proto.hover := ProtoFindId("app:vscode")
    Proto.status := ""
    ProtoRedraw()
}

ProtoLParam(x, y) {
    return (y << 16) | (x & 0xFFFF)
}

PostProto(msg, wParam, lParam) {
    global Proto
    targetHwnd := Proto.hwnd
    if ((msg = 0x0100 or msg = 0x020A) and Proto.editHwnd)
        targetHwnd := Proto.editHwnd
    DllCall("PostMessageW", "Ptr", targetHwnd, "UInt", msg, "UPtr", wParam, "Ptr", lParam)
    Sleep(30)
}

ProtoQpc() {
    DllCall("QueryPerformanceCounter", "Int64*", &ticks := 0)
    return ticks
}

ProtoBlend(hex1, hex2, fraction) {
    r1 := Integer("0x" . SubStr(hex1, 1, 2))
    g1 := Integer("0x" . SubStr(hex1, 3, 2))
    b1 := Integer("0x" . SubStr(hex1, 5, 2))
    r2 := Integer("0x" . SubStr(hex2, 1, 2))
    g2 := Integer("0x" . SubStr(hex2, 3, 2))
    b2 := Integer("0x" . SubStr(hex2, 5, 2))
    return Format("{:02X}{:02X}{:02X}", Round(r1 + (r2 - r1) * fraction),
        Round(g1 + (g2 - g1) * fraction), Round(b1 + (b2 - b1) * fraction))
}

FillRect(hdc, left, top, right, bottom, hex) {
    rect := Buffer(16, 0)
    NumPut("Int", Round(left), rect, 0)
    NumPut("Int", Round(top), rect, 4)
    NumPut("Int", Round(right), rect, 8)
    NumPut("Int", Round(bottom), rect, 12)
    brush := DllCall("gdi32\CreateSolidBrush", "UInt", ProtoColorRef(hex), "Ptr")
    DllCall("user32\FillRect", "Ptr", hdc, "Ptr", rect.Ptr, "Ptr", brush)
    DllCall("gdi32\DeleteObject", "Ptr", brush)
}

DrawText(hdc, str, left, top, width, height, font, flags, hex) {
    rect := Buffer(16, 0)
    NumPut("Int", Round(left), rect, 0)
    NumPut("Int", Round(top), rect, 4)
    NumPut("Int", Round(left + width), rect, 8)
    NumPut("Int", Round(top + height), rect, 12)
    oldFont := DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", font, "Ptr")
    DllCall("gdi32\SetBkMode", "Ptr", hdc, "Int", 1)
    DllCall("gdi32\SetTextColor", "Ptr", hdc, "UInt", ProtoColorRef(hex))
    DllCall("user32\DrawTextW", "Ptr", hdc, "Ptr", StrPtr(str), "Int", -1, "Ptr", rect.Ptr, "UInt", flags)
    if oldFont
        DllCall("gdi32\SelectObject", "Ptr", hdc, "Ptr", oldFont, "Ptr")
}

ProtoColorRef(hex) {
    r := Integer("0x" . SubStr(hex, 1, 2))
    g := Integer("0x" . SubStr(hex, 3, 2))
    b := Integer("0x" . SubStr(hex, 5, 2))
    return (b << 16) | (g << 8) | r
}

ProtoExit(code := 0) {
    global Proto
    if Proto.exiting
        return
    Proto.exiting := true
    ProtoCleanup()
    ExitApp(code)
}

ProtoCleanup() {
    global Proto
    OnMessage(0x000F, ProtoPaint, 0)
    OnMessage(0x0014, ProtoErase, 0)
    OnMessage(0x0317, ProtoPrint, 0)
    OnMessage(0x0200, ProtoMouseMove, 0)
    OnMessage(0x0201, ProtoLButtonDown, 0)
    OnMessage(0x0202, ProtoLButtonUp, 0)
    OnMessage(0x0203, ProtoDoubleClick, 0)
    OnMessage(0x0205, ProtoRButtonUp, 0)
    OnMessage(0x020A, ProtoMouseWheel, 0)
    OnMessage(0x0100, ProtoKeyDown, 0)
    for source, hIcon in Proto.icons
        if hIcon
            try DllCall("user32\DestroyIcon", "Ptr", hIcon)
    Proto.icons := Map()
    for font in Proto.fonts
        DllCall("gdi32\DeleteObject", "Ptr", font)
    Proto.fonts := []
    Proto.edit := ""
    Proto.editHwnd := 0
    if IsObject(Proto.gui) {
        oldGui := Proto.gui
        Proto.gui := ""
        Proto.hwnd := 0
        try oldGui.Destroy()
    }
}
