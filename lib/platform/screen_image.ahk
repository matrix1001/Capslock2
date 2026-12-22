; In-memory 32-bit top-down DIB used by the screenshot overlay. Owns its GDI
; bitmap/DC until Destroy(); no disk or network side effects.
class ScreenImage {
    static _gdiplusToken := 0
    Width := 0
    Height := 0
    Stride := 0
    HBitmap := 0
    HDC := 0
    Bits := 0
    _oldBitmap := 0

    __New(width, height) {
        if (width <= 0 or height <= 0)
            throw ValueError("invalid bitmap size")
        this.Width := width
        this.Height := height
        this.Stride := width * 4
        header := Buffer(40, 0)
        NumPut("UInt", 40, header, 0)
        NumPut("Int", width, header, 4)
        NumPut("Int", -height, header, 8)
        NumPut("UShort", 1, header, 12)
        NumPut("UShort", 32, header, 14)
        bits := 0
        bitmap := DllCall("gdi32\CreateDIBSection", "Ptr", 0, "Ptr", header.Ptr,
            "UInt", 0, "Ptr*", &bits, "Ptr", 0, "UInt", 0, "Ptr")
        if (not bitmap or not bits)
            throw Error("CreateDIBSection failed")
        dc := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
        if not dc {
            DllCall("gdi32\DeleteObject", "Ptr", bitmap)
            throw Error("CreateCompatibleDC failed")
        }
        this.HBitmap := bitmap
        this.HDC := dc
        this.Bits := bits
        this._oldBitmap := DllCall("gdi32\SelectObject", "Ptr", dc, "Ptr", bitmap, "Ptr")
    }

    ; Capture a screen rectangle into an independent bitmap. The source is the
    ; desktop DC in virtual-screen coordinates; callers pass monitor bounds in
    ; the same coordinate space.
    static Capture(left, top, width, height) {
        if (width <= 0 or height <= 0)
            return Result.FailWith("invalid_capture", Strings.T("截图区域为空"), "screenshot")
        shot := ""
        try shot := ScreenImage(width, height)
        catch as err
            return Result.FailWith("capture_failed", err.Message, "screenshot")
        screenDc := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
        if not screenDc {
            shot.Destroy()
            return Result.FailWith("capture_failed", Strings.T("无法读取屏幕"), "screenshot")
        }
        ok := DllCall("gdi32\BitBlt", "Ptr", shot.HDC, "Int", 0, "Int", 0,
            "Int", width, "Int", height, "Ptr", screenDc, "Int", left, "Int", top,
            "UInt", 0x00CC0020)
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDc, "Int")
        if not ok {
            shot.Destroy()
            return Result.FailWith("capture_failed", Strings.T("屏幕复制失败"), "screenshot")
        }
        return Result.Success(shot)
    }

    ; Copy a sub-rectangle into a new owned image.
    Crop(x, y, width, height) {
        if (width <= 0 or height <= 0)
            throw ValueError("invalid crop size")
        if (x < 0 or y < 0 or x + width > this.Width or y + height > this.Height)
            throw ValueError("crop outside image")
        out := ScreenImage(width, height)
        ok := DllCall("gdi32\BitBlt", "Ptr", out.HDC, "Int", 0, "Int", 0,
            "Int", width, "Int", height, "Ptr", this.HDC, "Int", x, "Int", y,
            "UInt", 0x00CC0020)
        if not ok {
            out.Destroy()
            throw Error("bitmap crop failed")
        }
        return out
    }

    ; Native CF_BITMAP clipboard write. The clipboard takes ownership of the
    ; copied bitmap on success; the session image remains reusable.
    CopyToClipboard() {
        screenDc := DllCall("user32\GetDC", "Ptr", 0, "Ptr")
        if not screenDc
            return Result.FailWith("clipboard_failed", Strings.T("无法访问剪贴板"), "screenshot")
        copyDc := DllCall("gdi32\CreateCompatibleDC", "Ptr", screenDc, "Ptr")
        copyBitmap := DllCall("gdi32\CreateCompatibleBitmap", "Ptr", screenDc,
            "Int", this.Width, "Int", this.Height, "Ptr")
        if (copyDc and copyBitmap) {
            oldBitmap := DllCall("gdi32\SelectObject", "Ptr", copyDc, "Ptr", copyBitmap, "Ptr")
            DllCall("gdi32\BitBlt", "Ptr", copyDc, "Int", 0, "Int", 0,
                "Int", this.Width, "Int", this.Height, "Ptr", this.HDC,
                "Int", 0, "Int", 0, "UInt", 0x00CC0020)
            DllCall("gdi32\SelectObject", "Ptr", copyDc, "Ptr", oldBitmap, "Ptr")
        }
        if copyDc
            DllCall("gdi32\DeleteDC", "Ptr", copyDc)
        DllCall("user32\ReleaseDC", "Ptr", 0, "Ptr", screenDc, "Int")
        if not copyBitmap
            return Result.FailWith("clipboard_failed", Strings.T("无法创建剪贴板图片"), "screenshot")
        opened := false
        loop 3 {
            if DllCall("user32\OpenClipboard", "Ptr", 0, "Int")
                opened := true
            if opened
                break
            Sleep(10)
        }
        if not opened {
            DllCall("gdi32\DeleteObject", "Ptr", copyBitmap)
            return Result.FailWith("clipboard_busy", Strings.T("剪贴板不可用"), "screenshot")
        }
        DllCall("user32\EmptyClipboard")
        stored := DllCall("user32\SetClipboardData", "UInt", 2, "Ptr", copyBitmap, "Ptr")
        DllCall("user32\CloseClipboard")
        if not stored
            DllCall("gdi32\DeleteObject", "Ptr", copyBitmap)
        return stored ? Result.Success() : Result.FailWith("clipboard_failed", Strings.T("无法写入剪贴板"), "screenshot")
    }

    SavePng(path) {
        if not path
            return Result.FailWith("save_failed", Strings.T("保存路径为空"), "screenshot")
        if not ScreenImage._gdiplusToken {
            gpInput := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
            NumPut("UInt", 1, gpInput, 0)
            gpToken := 0
            DllCall("gdiplus\GdiplusStartup", "UPtr*", &gpToken, "Ptr", gpInput.Ptr, "Ptr", 0)
            ScreenImage._gdiplusToken := gpToken
            if not ScreenImage._gdiplusToken
                return Result.FailWith("save_failed", Strings.T("无法初始化 PNG 保存"), "screenshot")
        }
        previous := DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", this._oldBitmap, "Ptr")
        gpBitmap := 0
        gpStatus := DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "Ptr", this.HBitmap,
            "Ptr", 0, "Ptr*", &gpBitmap, "Int")
        DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", previous, "Ptr")
        if (gpStatus != 0 or not gpBitmap)
            return Result.FailWith("save_failed", Format(Strings.T("无法创建 PNG 图像（GDI+ 状态 {}）"), gpStatus), "screenshot")
        clsid := Buffer(16, 0)
        NumPut("UInt", 0x557CF406, clsid, 0)
        NumPut("UShort", 0x1A04, clsid, 4)
        NumPut("UShort", 0x11D3, clsid, 6)
        NumPut("UChar", 0x9A, clsid, 8)
        NumPut("UChar", 0x73, clsid, 9)
        NumPut("UChar", 0xF8, clsid, 12)
        NumPut("UChar", 0x1E, clsid, 13)
        NumPut("UChar", 0xF3, clsid, 14)
        NumPut("UChar", 0x2E, clsid, 15)
        gpStatus := DllCall("gdiplus\GdipSaveImageToFile", "Ptr", gpBitmap, "WStr", path,
            "Ptr", clsid.Ptr, "Ptr", 0, "Int")
        DllCall("gdiplus\GdipDisposeImage", "Ptr", gpBitmap)
        if gpStatus != 0
            return Result.FailWith("save_failed", Format(Strings.T("PNG 保存失败（GDI+ 状态 {}）"), gpStatus), "screenshot")
        return Result.Success(path)
    }

    ; PNG data URL for multimodal AI requests. The temporary file exists only
    ; for the duration of this call and is removed on every success/failure path.
    ToPngDataUrl() {
        tempPath := A_Temp . "\Capslock2-ai-"
            . DllCall("GetCurrentProcessId", "UInt") . "-" . A_TickCount . ".png"
        saved := ""
        try saved := this.SavePng(tempPath)
        catch as err {
            return Result.FailWith("save_failed", err.Message, "ai")
        }
        if not saved.Ok
            return saved
        fh := 0
        try fh := FileOpen(tempPath, "r")
        if not IsObject(fh) {
            try FileDelete(tempPath)
            return Result.FailWith("save_failed", Strings.T("无法读取截图文件"), "ai")
        }
        size := fh.Length
        raw := Buffer(size, 0)
        read := fh.RawRead(raw, size)
        fh.Close()
        try FileDelete(tempPath)
        if (size < 1 or read != size)
            return Result.FailWith("save_failed", Strings.T("无法读取截图文件"), "ai")
        chars := 0
        flags := 0x40000001
        if not DllCall("crypt32\CryptBinaryToStringW", "Ptr", raw.Ptr, "UInt", size,
            "UInt", flags, "Ptr", 0, "UInt*", &chars)
            return Result.FailWith("encode_failed", Strings.T("无法编码截图"), "ai")
        encodedBuf := Buffer((chars + 1) * 2, 0)
        if not DllCall("crypt32\CryptBinaryToStringW", "Ptr", raw.Ptr, "UInt", size,
            "UInt", flags, "Ptr", encodedBuf.Ptr, "UInt*", &chars)
            return Result.FailWith("encode_failed", Strings.T("无法编码截图"), "ai")
        encoded := StrGet(encodedBuf.Ptr, "UTF-16")
        return Result.Success("data:image/png;base64," . RTrim(encoded, "`r`n"))
    }

    Pixel(x, y) {
        if (x < 0 or y < 0 or x >= this.Width or y >= this.Height)
            return {R: 0, G: 0, B: 0}
        offset := y * this.Stride + x * 4
        return {B: NumGet(this.Bits, offset, "UChar"),
            G: NumGet(this.Bits, offset + 1, "UChar"),
            R: NumGet(this.Bits, offset + 2, "UChar")}
    }

    HexAt(x, y) {
        pixel := this.Pixel(x, y)
        return Format("{:02X}{:02X}{:02X}", pixel.R, pixel.G, pixel.B)
    }

    Clone() {
        return this.Crop(0, 0, this.Width, this.Height)
    }

    DrawRect(x, y, width, height, color, thickness := 3) {
        if (width <= 0 or height <= 0)
            return
        pen := DllCall("gdi32\CreatePen", "Int", 0, "Int", Max(1, thickness),
            "UInt", ScreenImage._Bgr(color), "Ptr")
        if not pen
            return
        oldPen := DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", pen, "Ptr")
        oldBrush := DllCall("gdi32\SelectObject", "Ptr", this.HDC,
            "Ptr", DllCall("gdi32\GetStockObject", "Int", 5, "Ptr"), "Ptr")
        DllCall("gdi32\Rectangle", "Ptr", this.HDC, "Int", x, "Int", y,
            "Int", x + width, "Int", y + height, "Int")
        DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", oldBrush, "Ptr")
        DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", oldPen, "Ptr")
        DllCall("gdi32\DeleteObject", "Ptr", pen)
    }

    Fill(color) {
        brush := DllCall("gdi32\CreateSolidBrush", "UInt", ScreenImage._Bgr(color), "Ptr")
        if not brush
            return
        rect := Buffer(16, 0)
        NumPut("Int", 0, rect, 0)
        NumPut("Int", 0, rect, 4)
        NumPut("Int", this.Width, rect, 8)
        NumPut("Int", this.Height, rect, 12)
        DllCall("user32\FillRect", "Ptr", this.HDC, "Ptr", rect.Ptr, "Ptr", brush, "Int")
        DllCall("gdi32\DeleteObject", "Ptr", brush)
    }

    DrawArrow(x1, y1, x2, y2, color, thickness := 3) {
        pen := DllCall("gdi32\CreatePen", "Int", 0, "Int", Max(1, thickness),
            "UInt", ScreenImage._Bgr(color), "Ptr")
        if not pen
            return
        oldPen := DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", pen, "Ptr")
        DllCall("gdi32\MoveToEx", "Ptr", this.HDC, "Int", x1, "Int", y1, "Ptr", 0, "Int")
        DllCall("gdi32\LineTo", "Ptr", this.HDC, "Int", x2, "Int", y2, "Int")
        dx := x2 - x1
        dy := y2 - y1
        length := Sqrt(dx * dx + dy * dy)
        if length > 2 {
            angle := DllCall("msvcrt\atan2", "Double", dy, "Double", dx, "Double")
            head := Max(10, thickness * 4)
            ax := x2 - head * Cos(angle - 0.45)
            ay := y2 - head * Sin(angle - 0.45)
            bx := x2 - head * Cos(angle + 0.45)
            by := y2 - head * Sin(angle + 0.45)
            DllCall("gdi32\MoveToEx", "Ptr", this.HDC, "Int", x2, "Int", y2, "Ptr", 0, "Int")
            DllCall("gdi32\LineTo", "Ptr", this.HDC, "Int", Round(ax), "Int", Round(ay), "Int")
            DllCall("gdi32\MoveToEx", "Ptr", this.HDC, "Int", x2, "Int", y2, "Ptr", 0, "Int")
            DllCall("gdi32\LineTo", "Ptr", this.HDC, "Int", Round(bx), "Int", Round(by), "Int")
        }
        DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", oldPen, "Ptr")
        DllCall("gdi32\DeleteObject", "Ptr", pen)
    }

    DrawLine(x1, y1, x2, y2, color, thickness := 1) {
        pen := DllCall("gdi32\CreatePen", "Int", 0, "Int", Max(1, thickness),
            "UInt", ScreenImage._Bgr(color), "Ptr")
        if not pen
            return
        oldPen := DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", pen, "Ptr")
        DllCall("gdi32\MoveToEx", "Ptr", this.HDC, "Int", x1, "Int", y1, "Ptr", 0, "Int")
        DllCall("gdi32\LineTo", "Ptr", this.HDC, "Int", x2, "Int", y2, "Int")
        DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", oldPen, "Ptr")
        DllCall("gdi32\DeleteObject", "Ptr", pen)
    }

    DrawText(text, x, y, height := 22, color := 0xFFFFFF) {
        if (text = "")
            return
        font := DllCall("gdi32\CreateFontW", "Int", -Max(8, height), "Int", 0,
            "Int", 0, "Int", 0, "Int", 600, "Int", 0, "Int", 0, "Int", 0,
            "Int", 0, "Int", 0, "Int", 0, "Int", 0, "Int", 0,
            "WStr", "Microsoft YaHei", "Ptr")
        if not font
            return
        oldFont := DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", font, "Ptr")
        DllCall("gdi32\SetBkMode", "Ptr", this.HDC, "Int", 1, "Int")
        DllCall("gdi32\SetTextColor", "Ptr", this.HDC, "UInt", 0, "UInt")
        DllCall("gdi32\TextOutW", "Ptr", this.HDC, "Int", x + 2, "Int", y + 2,
            "WStr", text, "Int", StrLen(text), "Int")
        DllCall("gdi32\SetTextColor", "Ptr", this.HDC, "UInt", ScreenImage._Bgr(color), "UInt")
        DllCall("gdi32\TextOutW", "Ptr", this.HDC, "Int", x, "Int", y,
            "WStr", text, "Int", StrLen(text), "Int")
        DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", oldFont, "Ptr")
        DllCall("gdi32\DeleteObject", "Ptr", font)
    }

    Pixelate(x, y, width, height, block := 12) {
        if (width <= 2 or height <= 2 or block <= 1)
            return
        smallW := Max(1, width // block)
        smallH := Max(1, height // block)
        temp := ScreenImage(smallW, smallH)
        DllCall("gdi32\SetStretchBltMode", "Ptr", temp.HDC, "Int", 4)
        DllCall("gdi32\SetBrushOrgEx", "Ptr", temp.HDC, "Int", 0, "Int", 0, "Ptr", 0, "Int")
        DllCall("gdi32\StretchBlt", "Ptr", temp.HDC, "Int", 0, "Int", 0, "Int", smallW,
            "Int", smallH, "Ptr", this.HDC, "Int", x, "Int", y, "Int", width, "Int", height,
            "UInt", 0x00CC0020, "Int")
        DllCall("gdi32\SetStretchBltMode", "Ptr", this.HDC, "Int", 3)
        DllCall("gdi32\StretchBlt", "Ptr", this.HDC, "Int", x, "Int", y, "Int", width,
            "Int", height, "Ptr", temp.HDC, "Int", 0, "Int", 0, "Int", smallW, "Int", smallH,
            "UInt", 0x00CC0020, "Int")
        temp.Destroy()
    }

    Blur(x, y, width, height, block := 10) {
        if (width <= 2 or height <= 2 or block <= 1)
            return
        smallW := Max(1, width // block)
        smallH := Max(1, height // block)
        temp := ScreenImage(smallW, smallH)
        DllCall("gdi32\SetStretchBltMode", "Ptr", temp.HDC, "Int", 4)
        DllCall("gdi32\SetBrushOrgEx", "Ptr", temp.HDC, "Int", 0, "Int", 0, "Ptr", 0, "Int")
        DllCall("gdi32\StretchBlt", "Ptr", temp.HDC, "Int", 0, "Int", 0, "Int", smallW,
            "Int", smallH, "Ptr", this.HDC, "Int", x, "Int", y, "Int", width, "Int", height,
            "UInt", 0x00CC0020, "Int")
        DllCall("gdi32\SetStretchBltMode", "Ptr", this.HDC, "Int", 4)
        DllCall("gdi32\SetBrushOrgEx", "Ptr", this.HDC, "Int", 0, "Int", 0, "Ptr", 0, "Int")
        DllCall("gdi32\StretchBlt", "Ptr", this.HDC, "Int", x, "Int", y, "Int", width,
            "Int", height, "Ptr", temp.HDC, "Int", 0, "Int", 0, "Int", smallW, "Int", smallH,
            "UInt", 0x00CC0020, "Int")
        temp.Destroy()
    }

    MakeOpaque(x := 0, y := 0, width := 0, height := 0) {
        if (width <= 0)
            width := this.Width - x
        if (height <= 0)
            height := this.Height - y
        left := Max(0, x)
        top := Max(0, y)
        right := Min(this.Width, x + width)
        bottom := Min(this.Height, y + height)
        row := top
        while row < bottom {
            offset := row * this.Stride + left * 4 + 3
            col := left
            while col < right {
                NumPut("UChar", 255, this.Bits, offset)
                offset += 4
                col += 1
            }
            row += 1
        }
    }

    static _Bgr(rgb) {
        return ((rgb & 0xFF) << 16) | (rgb & 0xFF00) | ((rgb >> 16) & 0xFF)
    }

    SetPixel(x, y, red, green, blue) {
        if (x < 0 or y < 0 or x >= this.Width or y >= this.Height)
            return
        offset := y * this.Stride + x * 4
        NumPut("UChar", blue, this.Bits, offset)
        NumPut("UChar", green, this.Bits, offset + 1)
        NumPut("UChar", red, this.Bits, offset + 2)
        NumPut("UChar", 255, this.Bits, offset + 3)
    }

    Destroy() {
        if IsObject(this.HBitmap) or this.HBitmap {
            if this.HDC and this._oldBitmap
                DllCall("gdi32\SelectObject", "Ptr", this.HDC, "Ptr", this._oldBitmap, "Ptr")
            if this.HDC
                DllCall("gdi32\DeleteDC", "Ptr", this.HDC)
            DllCall("gdi32\DeleteObject", "Ptr", this.HBitmap)
        }
        this.HBitmap := 0
        this.HDC := 0
        this._oldBitmap := 0
        this.Bits := 0
    }
}
