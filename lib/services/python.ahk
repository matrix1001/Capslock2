class PythonService {
    _config := ""
    _process := ""

    __New(config, process) {
        this._config := config
        this._process := process
    }

    Run(code, maxOutput := 65536) {
        python := Trim(this._config.Get("Basic", "Python"))
        if (python = "")
            return Result.FailWith("not_configured", Strings.T("未配置 Python 路径"), "python")
        timeout := this._config.Get("Basic", "PythonTimeout")

        rnd := Random(100000, 999999)
        tmpPy := Format("{}\capslock2_py_{}.py", A_Temp, rnd)
        tmpOut := Format("{}\capslock2_py_{}.txt", A_Temp, rnd)
        tmpBat := Format("{}\capslock2_py_{}.bat", A_Temp, rnd)
        tmpCode := Format("{}\capslock2_py_{}.code", A_Temp, rnd)

        try {
            FileAppend(code, tmpPy, "UTF-8")
            ; cmd.exe reads .bat with the console code page; switch to UTF-8
            ; first so non-ASCII Python/temp paths and Python output survive.
            ; The exit-code file lets us distinguish "printed an error" from
            ; "ran successfully", which RunBounded alone cannot see.
            FileAppend(Format('@chcp 65001 >nul`n@set "PYTHONIOENCODING=utf-8"`n@call "{}" "{}" > "{}" 2>&1`n@echo %ERRORLEVEL% > "{}"', python, tmpPy, tmpOut, tmpCode), tmpBat, "UTF-8-RAW")
            outcome := this._process.RunBounded('"' . tmpBat . '"', timeout, "Hide")
            if not outcome.Ok
                return outcome
            output := ""
            if FileExist(tmpOut) {
                ; Read only what we will return: a runaway print loop must not
                ; pull the whole temp file into memory just to truncate it.
                handle := FileOpen(tmpOut, "r", "UTF-8")
                output := handle.Read(maxOutput + 1)
                handle.Close()
                output := Trim(output, "`r`n ")
            }
            exitCode := 0
            if FileExist(tmpCode) {
                rawCode := Trim(FileRead(tmpCode, "UTF-8"), "`r`n ")
                if RegExMatch(rawCode, "^-?\d+$")
                    exitCode := Integer(rawCode)
            } else {
                return Result.FailWith("failed", Strings.T("Python 未报告退出码") . (output != "" ? Strings.T("：") . TextUtil.Truncate(output, 1000) : ""), "python")
            }
            if (exitCode != 0)
                return Result.FailWith("failed", Strings.T("Python 退出码 ") . exitCode . (output != "" ? Strings.T("：") . TextUtil.Truncate(output, 1000) : ""), "python")
            return Result.Success(TextUtil.Truncate(output, maxOutput))
        } catch as e {
            return Result.FailWith("failed", e.Message, "python")
        } finally {
            try FileDelete(tmpPy)
            try FileDelete(tmpOut)
            try FileDelete(tmpBat)
            try FileDelete(tmpCode)
        }
    }
}
