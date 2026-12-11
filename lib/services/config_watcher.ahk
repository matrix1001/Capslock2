; Polls the config file and script folders; emits callbacks, does not notify.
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
        this._configSeen := this._Mtime(this._config.Path())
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
        this._configSeen := this._Mtime(this._config.Path())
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
        current := this._Mtime(this._config.Path())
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
                try out[A_LoopFileFullPath] := A_LoopFileTimeModified
                catch
                    continue
            }
        }
        if (this._rootFile != "" and FileExist(this._rootFile)) {
            try out[this._rootFile] := FileGetTime(this._rootFile)
        }
        return out
    }

    _Mtime(path) {
        if (path = "" or not FileExist(path))
            return ""
        try return FileGetTime(path)
        catch
            return ""
    }
}
