; Creates/repairs the Startup shortcut without knowing anything about the app.
class AutostartService {
    _startupDir := ""
    _ahkPath := ""
    _scriptPath := ""

    __New(startupDir, ahkPath, scriptPath) {
        this._startupDir := startupDir
        this._ahkPath := ahkPath
        this._scriptPath := scriptPath
    }

    LinkPath() => this._startupDir . "\CapsLock2.lnk"

    Ensure(configPath, enabled, allowRewrite := true) {
        lnk := this.LinkPath()
        if enabled {
            if FileExist(lnk) and this.Matches(lnk, configPath)
                return Result.Success(lnk)
            ; Do not silently retarget an existing shortcut just because the
            ; app was launched once without --config; that is how a machine
            ; ended up reading a different (empty Managed) config.
            if FileExist(lnk) and not allowRewrite
                return Result.Success(lnk)
            try {
                SplitPath(configPath, , &dir)
                if (dir = "" or not DirExist(dir))
                    SplitPath(this._scriptPath, , &dir)
                args := '"' . this._scriptPath . '" --config "' . configPath . '"'
                FileCreateShortcut(this._ahkPath, lnk, dir, args, "Capslock2")
            } catch as e {
                return Result.FailWith("autostart", e.Message, lnk)
            }
            return Result.Success(lnk)
        }
        if FileExist(lnk) {
            try FileDelete(lnk)
            catch as e
                return Result.FailWith("autostart", e.Message, lnk)
        }
        return Result.Success("")
    }

    Matches(lnk, configPath) {
        try FileGetShortcut(lnk, &target, &dir, &args)
        catch
            return false
        return (target = this._ahkPath
            and InStr(args, this._scriptPath)
            and InStr(args, configPath))
    }
}
