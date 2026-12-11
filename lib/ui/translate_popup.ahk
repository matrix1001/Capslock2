; Result popup: display, copy, scroll, temporary Esc. No translation logic.
class TranslatePopup {
    _tasks := ""
    _hotkeys := ""
    _gui := ""
    _text := ""

    __New(tasks, hotkeys) {
        this._tasks := tasks
        this._hotkeys := hotkeys
    }

    Show(text, title := Strings.T("翻译")) {
        this._Dismiss()
        this._text := text

        maxChars := 0
        for line in StrSplit(text, "`n", "`r") {
            n := StrLen(line)
            if (n > maxChars)
                maxChars := n
        }
        ; Chinese glyphs are roughly twice as wide as Latin ones; 22px per
        ; character keeps mixed CJK/Latin text from being clipped.
        charWidth := 22
        editW := Min(Max(maxChars * charWidth + 50, 320), Floor(A_ScreenWidth * 0.7))

        charsPerLine := Max(Floor(editW / charWidth), 1)
        totalLines := 0
        for line in StrSplit(text, "`n", "`r")
            totalLines += Max(Ceil(StrLen(line) / charsPerLine), 1)
        editH := Min(Max(totalLines * 22 + 12, 70), Floor(A_ScreenHeight * 0.6))

        g := Gui(, Strings.T("Capslock2 翻译"))
        g.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale")
        g.BackColor := "c282828"
        g.MarginX := 16
        g.MarginY := 14
        g.OnEvent("Escape", (*) => this._Dismiss())

        g.SetFont("s8 cC0C0C0", "Segoe UI")
        dragBar := g.Add("Text", Format("x16 y16 w{} h24", editW - 100), title)
        dragBar.OnEvent("Click", (*) => PostMessage(0xA1, 2, 0, , g.Hwnd))

        g.SetFont("s8 c808080", "Segoe UI")
        copyBtn := g.Add("Text", Format("x{} y17 +0x200", editW - 76), Strings.T("复制"))
        copyBtn.OnEvent("Click", (*) => this._Copy(copyBtn))

        g.SetFont("s10 c808080", "Segoe UI")
        closeBtn := g.Add("Text", Format("x{} y14 +0x200", editW + 4), Chr(0x2715))
        closeBtn.OnEvent("Click", (*) => this._Dismiss())

        g.SetFont("s12 cFFFFFF", "Segoe UI")
        g.Add("Edit", Format("ReadOnly -E0x200 +Wrap +VScroll x16 y46 w{} h{} +Backgroundc282828", editW, editH), text)

        g.Show("NoActivate Hide")
        WinGetPos(, , &winW, &winH, g)
        if (winW <= 0 or winH <= 0) {
            winW := Max(editW + 32, 320)
            winH := editH + 60
        }
        ; MouseGetPos defaults are not guaranteed to be screen coordinates;
        ; request them explicitly. Use the monitor under the cursor, not always
        ; the primary one, or the popup can jump to another display.
        CoordMode("Mouse", "Screen")
        MouseGetPos(&mouseX, &mouseY)
        mon := TranslatePopup._MonitorAt(mouseX, mouseY)
        MonitorGetWorkArea(mon, &workLeft, &workTop, &workRight, &workBottom)
        posX := mouseX - winW // 2
        posX := Max(workLeft + 8, Min(posX, workRight - winW - 8))
        posY := mouseY - winH - 12
        if (posY < workTop + 8)
            posY := mouseY + 24
        if (posY + winH > workBottom - 8)
            posY := workBottom - winH - 8
        posY := Max(workTop + 8, posY)
        g.Show("NoActivate x" . posX . " y" . posY)
        WinSetRegion("0-0 w" . winW . " h" . winH . " r8-8", g.Hwnd)

        this._gui := g
        this._hotkeys.TempBind("$Esc", this._Dismiss.Bind(this))
    }

    static _MonitorAt(mouseX, mouseY) {
        Loop MonitorGetCount() {
            MonitorGet(A_Index, &monLeft, &monTop, &monRight, &monBottom)
            if (mouseX >= monLeft and mouseX < monRight and mouseY >= monTop and mouseY < monBottom)
                return A_Index
        }
        return MonitorGetPrimary()
    }

    ShowBusy(text := Strings.T("正在翻译...")) {
        this.Show(text, Strings.T("翻译中"))
    }

    Dismiss() {
        this._Dismiss()
    }

    _Copy(btn) {
        A_Clipboard := this._text
        btn.Opt("c4A90D9")
        this._tasks.After("popup.copy", 800, (*) => btn.Opt("c808080"))
    }

    _Dismiss() {
        this._hotkeys.TempUnbind("$Esc")
        if IsObject(this._gui) {
            try this._gui.Destroy()
            this._gui := ""
        }
    }
}
