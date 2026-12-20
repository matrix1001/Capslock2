; Polls the config file and lib/; emits callbacks, does not notify.
class ConfigWatcher {
    _config := ""
    _tasks := ""
    _onSettings := ""
    _onScript := ""
    _dirs := []
    _rootFile := ""
    _configSeen := ""
    _scriptSeen := Map()

    __New(config, tasks, onSettings, onScript, dirs, rootFile := "") {
        this._config := config
        this._tasks := tasks
        this._onSettings := onSettings
        this._onScript := onScript
        this._dirs := dirs
        this._rootFile := rootFile
    }

    Start() {
        this._configSeen := this._ConfigStamp()
        this._scriptSeen := this._ScanScripts()
        ; One timer per source. A shared Poll() would read the config and walk
        ; lib/ twice every tick.
        this._tasks.Every("config.watch", 1000, () => this._CheckConfig())
        this._tasks.Every("script.watch", 1000, () => this._CheckScripts())
    }

    Stop() {
        this._tasks.Cancel("config.watch")
        this._tasks.Cancel("script.watch")
    }

    ; Called after the app saves the config, so the write does not look external.
    Touch() {
        this._configSeen := this._ConfigStamp()
    }

    ; Runs both checks; kept for tests and manual probes. The timers call the
    ; two _Check* methods directly.
    Poll() {
        this._CheckConfig()
        this._CheckScripts()
    }

    _CheckConfig() {
        if this._config.Get("Basic", "SettingMonitor") = 0
            return
        current := this._ConfigStamp()
        if (current = "")
            return
        if (this._configSeen = "") {
            this._configSeen := current
            return
        }
        if (current != this._configSeen) {
            this._configSeen := current
            this._onSettings.Call()
        }
    }

    _CheckScripts() {
        if this._config.Get("Basic", "ScriptMonitor") = 0
            return
        current := this._ScanScripts()
        changed := false

        for path, mtime in this._scriptSeen {
            if not current.Has(path) {
                changed := true
                continue
            }
            if (current[path] != mtime)
                changed := true
        }
        for path, mtime in current {
            if not this._scriptSeen.Has(path)
                changed := true
        }

        this._scriptSeen := current
        if changed
            this._onScript.Call()
    }

    _ScanScripts() {
        out := Map()
        for dir in this._dirs {
            if not DirExist(dir)
                continue
            Loop Files, dir . "\*.ahk", "FR" {
                try out[A_LoopFileFullPath] := this._Stamp(A_LoopFileFullPath)
                catch
                    continue
            }
        }
        if (this._rootFile != "" and FileExist(this._rootFile)) {
            try out[this._rootFile] := this._Stamp(this._rootFile)
        }
        return out
    }

    _ConfigStamp() {
        return this._Stamp(this._config.Path(), true)
    }

    ; FileGetTime has one-second resolution, so two quick same-size saves can
    ; look unchanged. Use the native 100ns write time plus size, and for the
    ; config also a content fingerprint (small file, read once per tick).
    _Stamp(path, withContent := false) {
        if (path = "" or not FileExist(path))
            return ""
        stamp := ""
        try {
            info := Buffer(36, 0)
            if DllCall("GetFileAttributesExW", "Str", path, "Int", 0, "Ptr", info)
                stamp := Format("{}-{}-{}-{}", NumGet(info, 20, "UInt"), NumGet(info, 24, "UInt"),
                    NumGet(info, 28, "UInt"), NumGet(info, 32, "UInt"))
        }
        if (stamp = "") {
            try stamp := FileGetTime(path) . ":" . FileGetSize(path)
            catch
                return ""
        }
        if (withContent) {
            try content := FileRead(path, "UTF-8")
            catch
                return ""
            hash := 2166136261
            loop Parse content
                hash := ((hash ^ Ord(A_LoopField)) * 16777619) & 0xFFFFFFFF
            stamp .= ":" . StrLen(content) . ":" . hash
        }
        return stamp
    }
}
