; Local, non-telemetry UI state. Kept outside Settings.ini so showing a
; one-time upgrade notice never rewrites the user's configuration or comments.
class UiState {
    _path := ""
    __New(path) {
        this._path := path
    }

    GetLastSeenVersion() {
        if (this._path = "")
            return ""
        try return Trim(FileRead(this._path, "UTF-8"))
        catch
            return ""
    }

    SetLastSeenVersion(version) {
        if (this._path = "")
            return Result.FailWith("ui_state_path", "UI state path is empty", "ui_state")
        temp := this._path . ".tmp"
        try {
            SplitPath(this._path, , &dir)
            if dir and not DirExist(dir)
                DirCreate(dir)
            if FileExist(temp)
                FileDelete(temp)
            handle := FileOpen(temp, "w", "UTF-8-RAW")
            if not IsObject(handle)
                throw Error("cannot open " . temp)
            handle.Write("" . version)
            handle.Close()
            FileMove(temp, this._path, 1)
            return Result.Success(version)
        } catch as e {
            try {
                if FileExist(temp)
                    FileDelete(temp)
            }
            return Result.FailWith("ui_state_write", e.Message, this._path)
        }
    }
}
