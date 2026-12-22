#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

TestMain()

TestMain() {
    Assert.Begin()
    Strings.Init("zh")

    endpoint := OcrService.BuildEndpoint("https://api.deepseek.com")
    Assert.True(endpoint.Ok, "endpoint accepts the default base URL")
    Assert.Equal(endpoint.Value, "https://api.deepseek.com/v1/tools/ocr", "default OCR endpoint")
    endpointV1 := OcrService.BuildEndpoint("https://api.deepseek.com/v1/")
    Assert.Equal(endpointV1.Value, "https://api.deepseek.com/v1/tools/ocr", "v1 base is not doubled")
    endpointChat := OcrService.BuildEndpoint("https://api.deepseek.com/chat/completions")
    Assert.Equal(endpointChat.Value, "https://api.deepseek.com/v1/tools/ocr", "chat completion suffix is removed")
    badEndpoint := OcrService.BuildEndpoint("ftp://example.test")
    Assert.False(badEndpoint.Ok, "non-http base URL is rejected")

    cleaned := OcrService.CleanText("<｜ref｜>标题<｜/ref｜><｜box｜>[[1, 2, 3, 4]]<｜/box｜>`n正文")
    Assert.Equal(cleaned, "标题`n正文", "ref cleanup keeps text and removes box coordinates")
    asciiCleaned := OcrService.CleanText("<|ref|>Hello<|/ref|><|box|>[[5, 6, 7, 8]]<|/box|> world")
    Assert.Equal(asciiCleaned, "Hello world", "ASCII pipe markers are cleaned too")

    page := Map("index", 0, "text", "<｜ref｜>标题<｜/ref｜><｜box｜>[[1, 2, 3, 4]]<｜/box｜>`n正文",
        "finish_reason", "stop")
    body := Json.Stringify(Map("object", "ocr.result", "page_count", 1, "pages", [page]))
    parsed := OcrService.ParseCloud(body)
    Assert.True(parsed.Ok, "OCR JSON parses")
    Assert.Equal(parsed.Value.Text, "标题`n正文", "OCR text is cleaned")
    Assert.Equal(parsed.Value.Truncated, false, "finished page is not truncated")
    Assert.Equal(parsed.Value.PageCount, 1, "page count is retained")

    lengthBody := Json.Stringify(Map("pages", [Map("text", "part", "finish_reason", "length")]))
    lengthParsed := OcrService.ParseCloud(lengthBody)
    Assert.True(lengthParsed.Ok and lengthParsed.Value.Truncated, "length finish reason marks truncation")
    emptyParsed := OcrService.ParseCloud(Json.Stringify(Map("pages", [Map("text", "   ", "finish_reason", "stop")])))
    Assert.False(emptyParsed.Ok, "empty OCR text is a failure")
    invalidParsed := OcrService.ParseCloud("{not json")
    Assert.False(invalidParsed.Ok, "invalid JSON is a failure")
    errorParsed := OcrService.ParseCloud(Json.Stringify(Map("error", Map("message", "bad key"))))
    Assert.False(errorParsed.Ok, "provider error is a failure")
    Assert.Contains(errorParsed.Failure.Message, "bad key", "provider error message is preserved")

    tmpImage := ScreenImage(3, 2)
    tmpImage.Fill(0x4DA3FF)
    tmpPath := A_Temp . "\capslock2-ocr-test-" . A_TickCount . ".png"
    saved := tmpImage.SavePng(tmpPath)
    Assert.True(saved.Ok, "test PNG saved")
    multipart := OcrService.BuildMultipart(tmpPath)
    Assert.True(multipart.Ok, "multipart body is built")
    Assert.Contains(multipart.Value.ContentType, "multipart/form-data; boundary=----Capslock2OCR",
        "multipart content type includes boundary")
    Assert.True(multipart.Value.Body.Size > 3 * 2, "multipart body includes the PNG")
    if FileExist(tmpPath)
        FileDelete(tmpPath)
    tmpImage.Destroy()

    byteSource := Buffer(4, 0)
    NumPut("UChar", 65, byteSource, 0)
    NumPut("UChar", 0, byteSource, 1)
    NumPut("UChar", 255, byteSource, 2)
    NumPut("UChar", 9, byteSource, 3)
    byteArray := HttpClient.ByteArrayFromBuffer(byteSource)
    Assert.Equal(byteArray[0], 65, "byte array keeps first byte")
    Assert.Equal(byteArray[1], 0, "byte array keeps NUL")
    Assert.Equal(byteArray[2], 255, "byte array keeps high byte")
    Assert.Equal(byteArray[3], 9, "byte array keeps last byte")

    Assert.Done()
}
