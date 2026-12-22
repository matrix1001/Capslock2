#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

TestMain()

TestMain() {
    Assert.Begin()

    shot := ScreenImage(8, 6)
    Assert.Equal(shot.Width, 8, "image width")
    Assert.Equal(shot.Height, 6, "image height")
    Assert.Equal(shot.Stride, 32, "image stride")
    shot.SetPixel(2, 3, 12, 34, 56)
    pixel := shot.Pixel(2, 3)
    Assert.Equal(pixel.R, 12, "pixel red")
    Assert.Equal(pixel.G, 34, "pixel green")
    Assert.Equal(pixel.B, 56, "pixel blue")
    Assert.Equal(shot.HexAt(2, 3), "0C2238", "hex color uses RRGGBB")
    Assert.Equal(shot.HexAt(-1, 0), "000000", "out-of-bounds color is black")

    cropped := shot.Crop(1, 2, 4, 3)
    Assert.Equal(cropped.Width, 4, "crop width")
    Assert.Equal(cropped.Height, 3, "crop height")
    Assert.Equal(cropped.Pixel(1, 1).R, 12, "crop preserves pixels at offset")
    Assert.Equal(cropped.Pixel(0, 0).G, 0, "crop excludes source origin")
    cropped.SetPixel(0, 0, 1, 2, 3)
    Assert.Equal(shot.Pixel(1, 2).R, 0, "crop owns independent pixels")
    cropped.Destroy()
    shot.Destroy()

    rect := ScreenshotOverlay.NormalizeRect(-5, 20, 12, -5, 100, 90)
    Assert.Equal(rect.X, 0, "normalized left clamps to monitor")
    Assert.Equal(rect.Y, 0, "normalized top clamps to monitor")
    Assert.Equal(rect.W, 12, "normalized width after reverse drag")
    Assert.Equal(rect.H, 20, "normalized height after reverse drag")
    moved := ScreenshotOverlay.MoveRect({X: 95, Y: 88, W: 10, H: 10}, 20, 20, 100, 90)
    Assert.Equal(moved.X, 90, "move clamps right")
    Assert.Equal(moved.Y, 80, "move clamps bottom")
    Assert.Equal(moved.W, 10, "move keeps width")
    resized := ScreenshotOverlay.ResizeRect({X: 90, Y: 80, W: 10, H: 10}, 50, 50, 100, 90)
    Assert.Equal(resized.W, 10, "resize clamps right edge")
    Assert.Equal(resized.H, 10, "resize clamps bottom edge")
    tiny := ScreenshotOverlay.ResizeRect({X: 10, Y: 10, W: 4, H: 4}, -5, -5, 100, 90)
    Assert.Equal(tiny.W, ScreenshotOverlay.MinSelection, "resize keeps minimum width")
    Assert.Equal(tiny.H, ScreenshotOverlay.MinSelection, "resize keeps minimum height")
    edgeRight := ScreenshotOverlay.ResizeByEdges({X: 20, Y: 20, W: 100, H: 80}, "R", 30, 0, 300, 200)
    Assert.Equal(edgeRight.W, 130, "right-edge drag changes width")
    Assert.Equal(edgeRight.H, 80, "right-edge drag keeps height")
    edgeTopLeft := ScreenshotOverlay.ResizeByEdges({X: 20, Y: 20, W: 100, H: 80}, "LT", 5, 7, 300, 200)
    Assert.Equal(edgeTopLeft.X, 25, "top-left corner drag moves left")
    Assert.Equal(edgeTopLeft.Y, 27, "top-left corner drag moves top")
    Assert.Equal(edgeTopLeft.W, 95, "top-left corner drag shrinks width")
    Assert.Equal(edgeTopLeft.H, 73, "top-left corner drag shrinks height")
    edgeClamp := ScreenshotOverlay.ResizeByEdges({X: 20, Y: 20, W: 100, H: 80}, "L", 200, 0, 300, 200)
    Assert.Equal(edgeClamp.W, ScreenshotOverlay.MinSelection, "edge drag stops at minimum width")
    Assert.Equal(edgeClamp.X, 116, "left-edge drag cannot pass right edge")
    edgeBottomRight := ScreenshotOverlay.ResizeByEdges({X: 20, Y: 20, W: 100, H: 80}, "RB", 500, 500, 300, 200)
    Assert.Equal(edgeBottomRight.W, 280, "corner drag clamps right to monitor")
    Assert.Equal(edgeBottomRight.H, 180, "corner drag clamps bottom to monitor")

    pngShot := ScreenImage(6, 4)
    pngShot.SetPixel(3, 2, 240, 120, 60)
    pngPath := A_Temp . "\capslock2-screenshot-test-" . Random(100000, 999999) . ".png"
    pngSaved := pngShot.SavePng(pngPath)
    Assert.True(pngSaved.Ok, "PNG save succeeds")
    Assert.True(FileExist(pngPath), "PNG file exists")
    if FileExist(pngPath) {
        pngFile := FileOpen(pngPath, "r")
        pngHeader := Buffer(8, 0)
        pngRead := pngFile.RawRead(pngHeader, 8)
        pngFile.Close()
        Assert.Equal(pngRead, 8, "PNG signature readable")
        Assert.True(NumGet(pngHeader, 0, "UChar") = 0x89 and NumGet(pngHeader, 1, "UChar") = 0x50
            and NumGet(pngHeader, 2, "UChar") = 0x4E and NumGet(pngHeader, 3, "UChar") = 0x47,
            "PNG signature matches")
        FileDelete(pngPath)
    }
    pngShot.Destroy()

    drawShot := ScreenImage(64, 48)
    loop 48 {
        drawY := A_Index - 1
        loop 64
            drawShot.SetPixel(A_Index - 1, drawY, 255, 255, 255)
    }
    drawShot.DrawRect(4, 4, 20, 12, 0xFF5A36, 3)
    Assert.True(drawShot.HexAt(4, 4) != "FFFFFF", "rectangle annotation draws pixels")
    drawShot.DrawArrow(8, 30, 40, 20, 0xFF5A36, 3)
    Assert.True(drawShot.HexAt(24, 25) != "FFFFFF", "arrow annotation draws pixels")
    drawShot.DrawText("T", 45, 4, 18, 0xFFFFFF)
    drawShot.Pixelate(0, 10, 30, 30, 8)
    Assert.True(drawShot.Width = 64, "pixelate keeps image size")
    drawShot.Blur(0, 20, 30, 20, 8)
    drawShot.Destroy()

    fillShot := ScreenImage(3, 2)
    fillShot.Fill(0x4DA3FF)
    Assert.Equal(fillShot.HexAt(1, 1), "4DA3FF", "fill paints the full image")
    fillUrl := fillShot.ToPngDataUrl()
    Assert.True(fillUrl.Ok, "PNG data URL is built")
    if fillUrl.Ok {
        Assert.Equal(SubStr(fillUrl.Value, 1, 22), "data:image/png;base64,", "data URL has PNG prefix")
        decodedPng := DecodeScreenshotPngUrl(fillUrl.Value)
        Assert.True(IsObject(decodedPng), "PNG data URL decodes")
        if IsObject(decodedPng) {
            Assert.True(decodedPng.Size >= 8, "decoded PNG has a signature")
            Assert.Equal(NumGet(decodedPng, 0, "UChar"), 137, "PNG signature byte 0")
            Assert.Equal(NumGet(decodedPng, 1, "UChar"), 80, "PNG signature byte 1")
            Assert.Equal(NumGet(decodedPng, 2, "UChar"), 78, "PNG signature byte 2")
        }
    }
    fillShot.Destroy()

    Assert.Done()
}

DecodeScreenshotPngUrl(dataUrl) {
    prefix := "data:image/png;base64,"
    if SubStr(dataUrl, 1, StrLen(prefix)) != prefix
        return ""
    encoded := SubStr(dataUrl, StrLen(prefix) + 1)
    byteCount := 0
    if not DllCall("crypt32\CryptStringToBinaryW", "Ptr", StrPtr(encoded),
        "UInt", StrLen(encoded), "UInt", 1, "Ptr", 0, "UInt*", &byteCount, "Ptr", 0, "Ptr", 0)
        return ""
    raw := Buffer(byteCount, 0)
    if not DllCall("crypt32\CryptStringToBinaryW", "Ptr", StrPtr(encoded),
        "UInt", StrLen(encoded), "UInt", 1, "Ptr", raw.Ptr, "UInt*", &byteCount, "Ptr", 0, "Ptr", 0)
        return ""
    return raw
}
