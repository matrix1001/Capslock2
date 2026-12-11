; Dark non-modal notifications + the event log. Never a modal dialog.
class Notifier extends Reporter {
    _level := 1
    _tasks := ""
    _logPath := ""
    _gui := ""
    _recentErrors := []
    _recentWarnings := []
    _lastShown := Map()
    _toastCount := 0
    _silent := false

    __New(logPath := "", silent := false) {
        this._logPath := logPath
        this._silent := silent
    }

    SetTasks(tasks) {
        this._tasks := tasks
    }

    Configure(config) {
        this._level := Notifier.ClampLevel(config.Get("Notify", "MsgLevel"))
    }

    SetLevel(level) {
        this._level := Notifier.ClampLevel(level)
    }

    Level() => this._level
    ToastCount() => this._toastCount

    static ClampLevel(level) {
        try n := Integer(level)
        catch
            return 1
        return (n >= 0 and n <= 3) ? n : 1
    }

    Debug(msg) {
        if (this._level <= 0)
            this._Toast(msg, 3000)
    }

    Info(msg) {
        if (this._level <= 1)
            this._Toast(msg, 3000)
    }

    Warn(msg, context := "") {
        this._Record(this._recentWarnings, "WARN", msg, context)
        if (this._level > 2)
            return
        key := StrLower(context . "|" . msg)
        if this._Deduped(key)
            return
        this._Toast(msg, 6000)
    }

    Error(msg, context := "") {
        this._Record(this._recentErrors, "ERROR", msg, context)
        if (this._level > 3)
            return
        key := StrLower(context . "|" . msg)
        if this._Deduped(key)
            return
        this._Toast(Strings.T("错误") . "`n" . msg, 8000)
    }

    Log(level, msg, context := "") {
        if (level = "ERROR")
            this._Record(this._recentErrors, "ERROR", msg, context)
        else
            this._Record(this._recentWarnings, "WARN", msg, context)
    }

    RecentErrors() => this._recentErrors
    RecentWarnings() => this._recentWarnings

    LogPath() {
        if (this._logPath != "")
            return this._logPath
        base := EnvGet("LOCALAPPDATA")
        if (base = "")
            base := A_AppData
        return base . "\Capslock2\error.log"
    }

    OpenLog() {
        path := this.LogPath()
        if not FileExist(path) {
            this.Info(Strings.T("还没有错误记录"))
            return
        }
        try Run('"' . path . '"')
        catch
            Run('notepad.exe "' . path . '"')
    }

    _Deduped(key) {
        now := A_TickCount
        if (this._lastShown.Has(key) and now - this._lastShown[key] < 10000)
            return true
        this._lastShown[key] := now
        return false
    }

    _Record(list, level, msg, context) {
        list.Push(Map("Time", FormatTime(, "HH:mm:ss"), "Msg", msg))
        while (list.Length > 20)
            list.RemoveAt(1)

        path := this.LogPath()
        try {
            SplitPath(path, , &dir)
            if (dir != "" and not DirExist(dir))
                DirCreate(dir)
            try {
                if (FileExist(path) and FileGetSize(path) > 200000)
                    FileMove(path, path . ".1", true)
            }
            line := FormatTime(, "yyyy-MM-dd HH:mm:ss") . " [" . level . "] "
            if (context != "")
                line .= context . ": "
            line .= StrReplace(msg, "`n", " | ")
            FileAppend(line . "`n", path, "UTF-8")
        }
    }

    _Toast(msg, timeout) {
        this._toastCount += 1
        if this._silent or not IsObject(this._tasks)
            return
        if IsObject(this._gui) {
            try this._gui.Destroy()
            this._gui := ""
        }
        MonitorGetWorkArea(, , , &right, &bottom)
        g := Gui()
        g.Opt("+AlwaysOnTop +ToolWindow -SysMenu -Caption -DPIScale")
        g.BackColor := "c282828"
        g.MarginX := 18
        g.MarginY := 10
        g.SetFont("s9 c808080", "Segoe UI")
        g.Add("Text", , "CAPSLOCK2")
        g.SetFont("s14 cFFFFFF", "Segoe UI")
        g.Add("Text", , msg)
        g.Show("NoActivate Hide")
        WinGetPos(, , &w, &h, g)
        g.Show("NoActivate x" . (right - w - 10) . " y" . (bottom - h - 10))
        WinSetRegion("0-0 w" . w . " h" . h . " r8-8", g.Hwnd)
        this._gui := g
        this._tasks.After("notify.hide", timeout, this._Hide.Bind(this))
    }

    _Hide() {
        if IsObject(this._gui) {
            try this._gui.Destroy()
            this._gui := ""
        }
    }
}
