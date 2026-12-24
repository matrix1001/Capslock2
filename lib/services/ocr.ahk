; Screenshot OCR. The default is the on-device Windows.Media.Ocr engine and
; never uploads the screenshot. The explicit cloud mode uses the DeepSeek OCR
; endpoint (official DeepSeek only) and can fall back to local OCR; the result
; records that fallback so the UI can show it. The service owns one active job:
; the cropped image, temp files, async HTTP request and polling timer are all
; released on completion or cancel.
class OcrService {
    static TimerName := "ocr.poll"
    static PollMs := 80
    static LocalTimeoutMs := 30000

    _config := ""
    _http := ""
    _tasks := ""
    _reporter := ""

    _busy := false
    _onDone := ""
    _image := ""
    _imagePath := ""
    _workerPath := ""
    _localOut := ""
    _request := ""
    _cloudBody := ""
    _localPid := 0
    _localExitAt := 0
    _phase := ""
    _deadline := 0
    _cloudError := ""

    __New(config, http, tasks, reporter) {
        this._config := config
        this._http := http
        this._tasks := tasks
        this._reporter := reporter
    }

    ; Takes ownership of image. Returns false only when another OCR job is active.
    Recognize(image, onDone) {
        if this._busy
            return false
        this._busy := true
        this._onDone := onDone
        this._image := image
        this._cloudError := ""
        this._phase := ""
        this._request := ""
        this._cloudBody := ""
        this._localPid := 0
        this._localExitAt := 0
        this._imagePath := A_Temp . "\Capslock2-ocr-"
            . DllCall("GetCurrentProcessId", "UInt") . "-" . A_TickCount . ".png"
        this._workerPath := this._imagePath . ".ps1"
        this._localOut := this._imagePath . ".txt"
        saved := ""
        try saved := image.SavePng(this._imagePath)
        catch as err {
            this._Finish({Ok: false, Message: err.Message, CloudError: ""})
            return true
        }
        if not saved.Ok {
            this._Finish({Ok: false, Message: saved.Failure.Message, CloudError: ""})
            return true
        }
        plan := OcrService.Plan(this._config)
        if (plan.Engine = "cloud") {
            if not OcrService.CloudAvailable(this._config) {
                this._Finish({Ok: false, Message: Strings.T("云端 OCR 需要官方 DeepSeek 地址和 API Key；请在设置中选择本机 OCR 或补齐配置。"), CloudError: ""})
                return true
            }
            if not this._StartCloud()
                this._StartLocal(plan.LanguageTag)
        } else {
            this._StartLocal(plan.LanguageTag)
        }
        if this._busy
            this._tasks.Every(OcrService.TimerName, OcrService.PollMs, this._Poll.Bind(this))
        return true
    }

    Cancel() {
        if not this._busy
            return
        this._busy := false
        this._onDone := ""
        this._ReleaseResources()
    }

    _StartCloud() {
        endpoint := OcrService.BuildEndpoint(this._config.Get("AI", "BaseUrl"))
        if not endpoint.Ok {
            this._cloudError := endpoint.Failure.Message
            return false
        }
        built := OcrService.BuildMultipart(this._imagePath)
        if not built.Ok {
            this._cloudError := built.Failure.Message
            return false
        }
        apiKey := Trim(this._config.Get("AI", "ApiKey"))
        timeoutSec := 60
        try timeoutSec := Integer(this._config.Get("AI", "Timeout"))
        timeoutSec := Min(Max(timeoutSec, 5), 30)
        headers := Map(
            "Content-Type", built.Value.ContentType,
            "User-Agent", "Capslock2/" . AppVersion.Value
        )
        if (apiKey != "")
            headers["Authorization"] := "Bearer " . apiKey
        started := this._http.BeginPostBytes(endpoint.Value, built.Value.Body, headers,
            timeoutSec * 1000, this._config.Get("Basic", "Proxy"))
        if not started.Ok {
            this._cloudError := started.Failure.Message
            return false
        }
        this._cloudBody := built.Value.Body
        this._request := started.Value
        this._phase := "cloud"
        this._deadline := A_TickCount + timeoutSec * 1000
        return true
    }

    _StartLocal(languageTag := "") {
        this._phase := "local"
        this._localExitAt := 0
        try {
            if FileExist(this._localOut)
                FileDelete(this._localOut)
            worker := FileOpen(this._workerPath, "w", "UTF-8-RAW")
            if not IsObject(worker)
                throw Error(Strings.T("无法写入本机 OCR 脚本"))
            worker.Write(OcrService.WorkerScript())
            worker.Close()
            if (languageTag = "")
                languageTag := OcrService.Plan(this._config).LanguageTag
            command := 'powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "'
                . this._workerPath . '" -InputPath "' . this._imagePath
                . '" -OutputPath "' . this._localOut . '" -LanguageTag ' . languageTag
            Run(command, , "Hide", &pid)
            this._localPid := pid
            this._deadline := A_TickCount + OcrService.LocalTimeoutMs
            return true
        } catch as err {
            this._FinishLocalError(err.Message)
            return false
        }
    }

    _Poll() {
        if not this._busy
            return
        if (this._phase = "cloud") {
            outcome := ""
            try outcome := this._request.Poll()
            catch as err {
                this._cloudError := err.Message
                this._AbortCloud()
                this._StartLocal()
                return
            }
            if (outcome.State = "pending") {
                if (A_TickCount < this._deadline)
                    return
                this._cloudError := Strings.T("请求超时")
                this._AbortCloud()
                this._StartLocal()
                return
            }
            this._request := ""
            if (outcome.State != "done") {
                this._cloudError := outcome.Failure.Message
                this._StartLocal()
                return
            }
            parsed := OcrService.ParseCloud(outcome.Text)
            if not parsed.Ok {
                this._cloudError := parsed.Failure.Message
                this._StartLocal()
                return
            }
            this._Finish({Ok: true, Text: parsed.Value.Text, Source: "cloud",
                Truncated: parsed.Value.Truncated, Fallback: false, CloudError: ""})
            return
        }
        if (this._phase != "local")
            return
        if FileExist(this._localOut) {
            raw := ""
            try raw := FileRead(this._localOut, "UTF-8")
            catch as err {
                this._FinishLocalError(err.Message)
                return
            }
            if (SubStr(raw, 1, 3) = "OK`n") {
                recognized := StrReplace(SubStr(raw, 4), "`r`n", "`n")
                if (Trim(recognized) = "")
                    this._FinishLocalError(Strings.T("OCR 未识别到文字"))
                else
                    this._Finish({Ok: true, Text: recognized, Source: "local",
                        Truncated: false, Fallback: this._cloudError != "",
                        CloudError: this._cloudError})
            } else if (SubStr(raw, 1, 4) = "ERR`n") {
                this._FinishLocalError(Trim(SubStr(raw, 5), " `t`r`n"))
            } else {
                this._FinishLocalError(Strings.T("无法解析本机 OCR 结果"))
            }
            return
        }
        if (this._localPid and not ProcessExist(this._localPid)) {
            if not this._localExitAt
                this._localExitAt := A_TickCount
            else if (A_TickCount - this._localExitAt > 250)
                this._FinishLocalError(Strings.T("本机 OCR 没有返回结果"))
            return
        }
        if (A_TickCount >= this._deadline) {
            if this._localPid
                try ProcessClose(this._localPid)
            this._FinishLocalError(Strings.T("本机 OCR 超时"))
        }
    }

    _FinishLocalError(message) {
        combined := message
        if (this._cloudError != "")
            combined := Format(Strings.T("DeepSeek OCR：{}；本机 OCR：{}"),
                this._cloudError, message)
        this._Finish({Ok: false, Message: combined, CloudError: this._cloudError})
    }

    _Finish(result) {
        if not this._busy
            return
        done := this._onDone
        this._busy := false
        this._onDone := ""
        this._ReleaseResources()
        if IsObject(done)
            done.Call(result)
    }

    _AbortCloud() {
        if IsObject(this._request)
            try this._request.Abort()
        this._request := ""
    }

    _ReleaseResources() {
        this._tasks.Cancel(OcrService.TimerName)
        this._AbortCloud()
        if this._localPid and ProcessExist(this._localPid)
            try ProcessClose(this._localPid)
        this._localPid := 0
        this._DeleteTemp(this._localOut)
        this._DeleteTemp(this._localOut . ".tmp")
        this._DeleteTemp(this._workerPath)
        this._DeleteTemp(this._imagePath)
        if IsObject(this._image)
            this._image.Destroy()
        this._image := ""
        this._imagePath := ""
        this._workerPath := ""
        this._localOut := ""
        this._cloudBody := ""
        this._phase := ""
    }

    _DeleteTemp(path) {
        if path != "" and FileExist(path)
            try FileDelete(path)
    }

    static BuildEndpoint(raw) {
        base := Trim(raw)
        if (base = "")
            return Result.FailWith("bad_config", Strings.T("BaseUrl 为空"), "ocr")
        if not RegExMatch(base, "i)^\w+://")
            base := "https://" . base
        if not RegExMatch(base, "i)^https?://")
            return Result.FailWith("bad_config",
                Strings.T("BaseUrl 必须以 http:// 或 https:// 开头"), "ocr")
        base := RTrim(base, "/")
        base := RegExReplace(base, "i)/chat/completions$", "")
        if RegExMatch(base, "i)/v1$")
            return Result.Success(base . "/tools/ocr")
        return Result.Success(base . "/v1/tools/ocr")
    }

    ; Keep the OCR privacy decision separate from the AI settings. Only the
    ; explicit cloud mode can upload, and it only supports DeepSeek's OCR API.
    static Plan(config) {
        engine := "local"
        try engine := Trim(config.Get("OCR", "Engine"))
        catch
            engine := "local"
        if (engine != "cloud")
            engine := "local"
        language := "auto"
        try language := Trim(config.Get("OCR", "Language"))
        catch
            language := "auto"
        if (language = "" or language = "auto") {
            uiLanguage := ""
            try uiLanguage := Strings.Resolve(config.Get("Basic", "Language"))
            catch
                uiLanguage := ""
            language := uiLanguage = "en" ? "en-US" : "zh-Hans-CN"
        }
        if (language != "zh-Hans-CN" and language != "en-US")
            language := "zh-Hans-CN"
        return {Engine: engine, LanguageTag: language}
    }

    static CloudAvailable(config) {
        try {
            if (Trim(config.Get("AI", "ApiKey")) = "")
                return false
            return AiService.IsOfficialDeepSeek(config.Get("AI", "BaseUrl"))
        } catch {
            return false
        }
    }

    static BuildMultipart(filePath) {
        fh := 0
        try fh := FileOpen(filePath, "r")
        if not IsObject(fh)
            return Result.FailWith("file", Strings.T("无法读取截图文件"), "ocr")
        size := fh.Length
        if (size < 1) {
            fh.Close()
            return Result.FailWith("file", Strings.T("无法读取截图文件"), "ocr")
        }
        fileBytes := Buffer(size, 0)
        read := fh.RawRead(fileBytes, size)
        fh.Close()
        if (read != size)
            return Result.FailWith("file", Strings.T("无法读取截图文件"), "ocr")
        boundary := "----Capslock2OCR" . DllCall("GetCurrentProcessId", "UInt")
            . Format("{:X}", A_TickCount)
        prefix := "--" . boundary . "`r`nContent-Disposition: form-data; name=`"purpose`"`r`n`r`n"
            . "text_recognition`r`n--" . boundary
            . "`r`nContent-Disposition: form-data; name=`"file`"; filename=`"screenshot.png`"`r`n"
            . "Content-Type: image/png`r`n`r`n"
        suffix := "`r`n--" . boundary . "--`r`n"
        prefixLen := StrPut(prefix, "UTF-8") - 1
        suffixLen := StrPut(suffix, "UTF-8") - 1
        prefixBuf := Buffer(prefixLen + 1, 0)
        suffixBuf := Buffer(suffixLen + 1, 0)
        StrPut(prefix, prefixBuf, "UTF-8")
        StrPut(suffix, suffixBuf, "UTF-8")
        body := Buffer(prefixLen + size + suffixLen, 0)
        DllCall("kernel32\RtlMoveMemory", "Ptr", body.Ptr, "Ptr", prefixBuf.Ptr, "UPtr", prefixLen)
        DllCall("kernel32\RtlMoveMemory", "Ptr", body.Ptr + prefixLen, "Ptr", fileBytes.Ptr,
            "UPtr", size)
        DllCall("kernel32\RtlMoveMemory", "Ptr", body.Ptr + prefixLen + size, "Ptr", suffixBuf.Ptr,
            "UPtr", suffixLen)
        return Result.Success({Body: body,
            ContentType: "multipart/form-data; boundary=" . boundary})
    }

    static ParseCloud(bodyText) {
        parsed := Json.Parse(Trim(bodyText))
        if not parsed.Ok or not IsObject(parsed.Value) or not (parsed.Value is Map)
            return Result.FailWith("parse", Strings.T("无法解析 OCR 响应"), "ocr")
        data := parsed.Value
        if data.Has("error")
            return Result.FailWith("provider",
                Strings.T("DeepSeek OCR 错误：") . AiService.ErrorMessage(data["error"]), "ocr")
        if not data.Has("pages") or not IsObject(data["pages"]) or not (data["pages"] is Array)
            return Result.FailWith("parse", Strings.T("OCR 响应缺少文字页"), "ocr")
        parts := []
        truncated := false
        for page in data["pages"] {
            if not IsObject(page) or not page.Has("text")
                continue
            pageText := OcrService.CleanText(page["text"])
            if page.Has("finish_reason") and page["finish_reason"] = "length"
                truncated := true
            if (Trim(pageText) != "")
                parts.Push(pageText)
        }
        joined := ""
        for index, part in parts {
            if (index > 1)
                joined .= "`n`n"
            joined .= part
        }
        if (Trim(joined) = "")
            return Result.FailWith("empty", Strings.T("OCR 未识别到文字"), "ocr")
        return Result.Success({Text: joined, Truncated: truncated,
            PageCount: data["pages"].Length})
    }

    static CleanText(raw) {
        cleaned := raw
        cleaned := RegExReplace(cleaned,
            "<[|\x{FF5C}](?:box|polygon)[|\x{FF5C}][\s\S]*?<[|\x{FF5C}]/(?:box|polygon)[|\x{FF5C}]>", "")
        cleaned := RegExReplace(cleaned, "<[|\x{FF5C}](?:ref|/ref)[|\x{FF5C}]>", "")
        cleaned := RegExReplace(cleaned, "<[|\x{FF5C}][^<>]*[|\x{FF5C}]>", "")
        cleaned := StrReplace(cleaned, "`r`n", "`n")
        cleaned := StrReplace(cleaned, "`r", "`n")
        cleaned := RegExReplace(cleaned, "[ `t]+\n", "`n")
        cleaned := RegExReplace(cleaned, "\n{3,}", "`n`n")
        return Trim(cleaned, " `t`r`n")
    }

    static WorkerScript() {
        return "
        (`
        param(
            [Parameter(Mandatory=$true)][string]$InputPath,
            [Parameter(Mandatory=$true)][string]$OutputPath,
            [string]$LanguageTag = 'zh-Hans-CN')
        $ErrorActionPreference = 'Stop'
        $tmpOutput = $OutputPath + '.tmp'
        try {
            Add-Type -AssemblyName System.Runtime.WindowsRuntime
            [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime] | Out-Null
            [Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime] | Out-Null
            [Windows.Globalization.Language, Windows.Foundation, ContentType = WindowsRuntime] | Out-Null
            [Windows.Storage.Streams.IRandomAccessStream, Windows.Foundation, ContentType = WindowsRuntime] | Out-Null

            function Await-WinRt($WinRtTask, $ResultType) {
                $asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
                    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
                })[0]
                $asTask = $asTaskGeneric.MakeGenericMethod($ResultType)
                $netTask = $asTask.Invoke($null, @($WinRtTask))
                $netTask.Wait(-1) | Out-Null
                $netTask.Result
            }

            $fullInput = (Resolve-Path -LiteralPath $InputPath).Path
            $netStream = [System.IO.File]::OpenRead($fullInput)
            $stream = [System.IO.WindowsRuntimeStreamExtensions]::AsRandomAccessStream($netStream)
            $decoder = Await-WinRt ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
            $bitmap = Await-WinRt ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
            $language = [Windows.Globalization.Language]::new($LanguageTag)
            $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromLanguage($language)
            if ($null -eq $engine) {
                $engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
            }
            if ($null -eq $engine) {
                throw ('No OCR engine for language ' + $LanguageTag)
            }
            $result = Await-WinRt ($engine.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])
            $lines = @()
            foreach ($line in $result.Lines) { $lines += $line.Text }
            $text = ($lines -join "`r`n")
            $cjk = '[\u3400-\u9FFF\uF900-\uFAFF]'
            $punct = '[\u3000-\u303F\uFF00-\uFFEF]'
            $text = [regex]::Replace($text, '(?<=' + $cjk + ')[ \t]+(?=' + $cjk + ')', '')
            $text = [regex]::Replace($text, '(?<=' + $cjk + ')[ \t]+(?=' + $punct + ')', '')
            $text = [regex]::Replace($text, '(?<=' + $punct + ')[ \t]+(?=' + $cjk + ')', '')
            [System.IO.File]::WriteAllText($tmpOutput, "OK`n" + $text, (New-Object System.Text.UTF8Encoding($false)))
        } catch {
            [System.IO.File]::WriteAllText($tmpOutput, "ERR`n" + $_.Exception.Message, (New-Object System.Text.UTF8Encoding($false)))
        }
        try {
            Move-Item -LiteralPath $tmpOutput -Destination $OutputPath -Force
        } catch {
            exit 1
        }
        exit 0
        )"
    }
}
