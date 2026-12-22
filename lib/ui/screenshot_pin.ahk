; Topmost screenshot pins. Each pin owns its cropped bitmap and presents it
; through UpdateLayeredWindow so moving or zooming never exposes a blank frame.
class ScreenshotPin {
    static Instances := Map()
    static HintShown := false
    static Frame := 2

    _gui := ""
    _base := ""
    _shown := ""
    _x := 0
    _y := 0

    static Show(image, x, y, reporter := "") {
        pin := ScreenshotPin()
        pin._base := image
        pin._x := x - ScreenshotPin.Frame
        pin._y := y - ScreenshotPin.Frame
        try pin._Open()
        catch as err {
            pin.Close()
            if IsObject(reporter)
                reporter.Warn(Strings.T("贴图失败：") . err.Message, "screenshot")
            return ""
        }
        if not ScreenshotPin.HintShown and IsObject(reporter) {
            ScreenshotPin.HintShown := true
            reporter.Info(Strings.T("贴图：拖动移动 · 滚轮缩放 · 右键关闭"))
        }
        return pin
    }

    static Find(hwnd) {
        if ScreenshotPin.Instances.Has(hwnd)
            return ScreenshotPin.Instances[hwnd]
        return ""
    }

    static HandleClick(kind, hwnd) {
        pin := ScreenshotPin.Find(hwnd)
        if not IsObject(pin)
            return false
        if (kind = "right") {
            pin.Close()
            return true
        }
        pin._Drag()
        return true
    }

    static HandleWheel(wParam, hwnd) {
        if IsObject(ScreenshotOverlay._current)
            return ""
        pin := ScreenshotPin.Find(hwnd)
        if not IsObject(pin)
            return ""
        delta := (wParam >> 16) & 0xFFFF
        if (delta >= 0x8000)
            delta -= 0x10000
        if (delta = 0)
            return ""
        pin._Zoom(1.1 ** (delta / 120))
        return 0
    }

    _Open() {
        w := this._base.Width + ScreenshotPin.Frame * 2
        h := this._base.Height + ScreenshotPin.Frame * 2
        this._gui := Gui("-Caption +AlwaysOnTop +ToolWindow -DPIScale +E0x08000000",
            "Capslock2 screenshot pin")
        this._gui.Opt("+E0x00080000")
        this._gui.Show(Format("NoActivate x{} y{} w{} h{} Hide", this._x, this._y, w, h))
        this._shown := this._BuildShown(this._base.Width, this._base.Height)
        this._Present()
        ScreenshotPin.Instances[this._gui.Hwnd] := this
        this._gui.Show("NoActivate")
    }

    _BuildShown(contentW, contentH) {
        frame := ScreenshotPin.Frame
        out := ScreenImage(contentW + frame * 2, contentH + frame * 2)
        out.Fill(0x4DA3FF)
        DllCall("gdi32\SetStretchBltMode", "Ptr", out.HDC, "Int", 4)
        DllCall("gdi32\SetBrushOrgEx", "Ptr", out.HDC, "Int", 0, "Int", 0, "Ptr", 0, "Int")
        DllCall("gdi32\StretchBlt", "Ptr", out.HDC, "Int", frame, "Int", frame,
            "Int", contentW, "Int", contentH, "Ptr", this._base.HDC, "Int", 0, "Int", 0,
            "Int", this._base.Width, "Int", this._base.Height, "UInt", 0x00CC0020, "Int")
        out.MakeOpaque()
        return out
    }

    _Present() {
        if not IsObject(this._gui) or not IsObject(this._shown)
            return
        screenDC := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
        ptDst := Buffer(8, 0)
        NumPut("Int", this._x, ptDst, 0)
        NumPut("Int", this._y, ptDst, 4)
        size := Buffer(8, 0)
        NumPut("Int", this._shown.Width, size, 0)
        NumPut("Int", this._shown.Height, size, 4)
        ptSrc := Buffer(8, 0)
        blend := Buffer(4, 0)
        NumPut("UChar", 0, blend, 0)
        NumPut("UChar", 0, blend, 1)
        NumPut("UChar", 255, blend, 2)
        NumPut("UChar", 1, blend, 3)
        DllCall("user32\UpdateLayeredWindow", "Ptr", this._gui.Hwnd, "Ptr", screenDC,
            "Ptr", ptDst.Ptr, "Ptr", size.Ptr, "Ptr", this._shown.HDC, "Ptr", ptSrc.Ptr,
            "UInt", 0, "Ptr", blend.Ptr, "UInt", 2, "Int")
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDC, "Int")
    }

    _Zoom(factor) {
        if not IsObject(this._shown) or not IsObject(this._base)
            return
        frame := ScreenshotPin.Frame
        oldW := this._shown.Width - frame * 2
        oldH := this._shown.Height - frame * 2
        newW := Round(oldW * factor)
        newH := Round(oldH * factor)
        if (newW < 24 or newH < 24 or newW > 8000 or newH > 8000)
            return
        if (newW = oldW and newH = oldH)
            return
        if (newW * newH > 16000000)
            return
        point := Buffer(8, 0)
        DllCall("user32\GetCursorPos", "Ptr", point.Ptr)
        cursorX := NumGet(point, 0, "Int")
        cursorY := NumGet(point, 4, "Int")
        newX := Round(cursorX - (cursorX - (this._x + frame)) * newW / oldW - frame)
        newY := Round(cursorY - (cursorY - (this._y + frame)) * newH / oldH - frame)
        bounds := this._Bounds()
        this._x := Max(bounds.Left, Min(bounds.Right - newW - frame * 2, newX))
        this._y := Max(bounds.Top, Min(bounds.Bottom - newH - frame * 2, newY))
        scaled := ""
        try scaled := this._BuildShown(newW, newH)
        catch
            return
        old := this._shown
        this._shown := scaled
        this._Present()
        old.Destroy()
    }

    _Drag() {
        point := Buffer(8, 0)
        DllCall("user32\GetCursorPos", "Ptr", point.Ptr)
        startX := NumGet(point, 0, "Int")
        startY := NumGet(point, 4, "Int")
        originX := this._x
        originY := this._y
        bounds := this._Bounds()
        w := this._shown.Width
        h := this._shown.Height
        while GetKeyState("LButton", "P") {
            Sleep(10)
            DllCall("user32\GetCursorPos", "Ptr", point.Ptr)
            nx := Max(bounds.Left, Min(bounds.Right - w,
                originX + NumGet(point, 0, "Int") - startX))
            ny := Max(bounds.Top, Min(bounds.Bottom - h,
                originY + NumGet(point, 4, "Int") - startY))
            if (nx = this._x and ny = this._y)
                continue
            this._x := nx
            this._y := ny
            DllCall("user32\SetWindowPos", "Ptr", this._gui.Hwnd, "Ptr", 0,
                "Int", nx, "Int", ny, "Int", 0, "Int", 0, "UInt", 0x0015)
        }
    }

    _Bounds() {
        count := MonitorGetCount()
        left := 0
        top := 0
        right := 0
        bottom := 0
        loop count {
            MonitorGet(A_Index, &monLeft, &monTop, &monRight, &monBottom)
            if (A_Index = 1) {
                left := monLeft
                top := monTop
                right := monRight
                bottom := monBottom
            } else {
                left := Min(left, monLeft)
                top := Min(top, monTop)
                right := Max(right, monRight)
                bottom := Max(bottom, monBottom)
            }
        }
        return {Left: left, Top: top, Right: right, Bottom: bottom}
    }

    Close() {
        if IsObject(this._gui) {
            try ScreenshotPin.Instances.Delete(this._gui.Hwnd)
            try this._gui.Destroy()
        }
        if IsObject(this._shown)
            this._shown.Destroy()
        if IsObject(this._base)
            this._base.Destroy()
        this._gui := ""
        this._shown := ""
        this._base := ""
    }
}
