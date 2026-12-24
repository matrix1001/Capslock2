; Local plain-text clipboard history. Entries are kept in a JSON file under
; LocalAppData, apart from the configuration file, and recorded only while
; ClipboardHistory is enabled.
class ClipboardHistory {
    static MaxTextChars := 100000

    _config := ""
    _reporter := ""
    _path := ""
    _items := []
    _favorites := []
    _handler := ""
    _paused := false
    _loadFailed := false

    __New(config, reporter := "", path := "", monitor := true) {
        this._config := config
        this._reporter := reporter
        this._path := path = "" ? ClipboardHistory.DefaultPath() : path
        loaded := this._Load()
        this._items := loaded.Items
        this._favorites := loaded.Favorites
        if monitor {
            this._handler := this._OnClipboardChange.Bind(this)
            try OnClipboardChange(this._handler, 1)
        }
    }

    static DefaultPath() {
        base := EnvGet("LOCALAPPDATA")
        if (base = "")
            base := A_AppData
        return base . "\Capslock2\clipboard-history.json"
    }

    RecordText(text) {
        if not this._config.Get("ClipboardHistory", "Enabled")
            return false
        if this._paused
            return false
        if (text = "" or Trim(text) = "")
            return false
        if (StrLen(text) > ClipboardHistory.MaxTextChars)
            return false
        favIdx := this._FavoriteIndex(text)
        if (favIdx > 0) {
            if (favIdx > 1) {
                this._favorites.RemoveAt(favIdx)
                this._favorites.InsertAt(1, text)
                this._Save()
            }
            return true
        }
        idx := this._IndexOf(text)
        if (idx > 0)
            this._items.RemoveAt(idx)
        this._items.InsertAt(1, text)
        limit := this._Limit()
        while (this._items.Length > limit)
            this._items.Pop()
        this._Save()
        return true
    }

    Remove(text) {
        idx := this._IndexOf(text)
        favIdx := this._FavoriteIndex(text)
        if (idx = 0 and favIdx = 0)
            return false
        if (favIdx > 0)
            this._favorites.RemoveAt(favIdx)
        if (idx > 0)
            this._items.RemoveAt(idx)
        this._Save()
        return true
    }

    Clear() {
        this._items := []
        this._Save()
    }

    ClearFavorites() {
        this._favorites := []
        this._Save()
    }

    Count() {
        return this._items.Length
    }

    LoadFailed() => this._loadFailed

    FavoriteCount() {
        return this._favorites.Length
    }

    IsFavorite(text) {
        return this._FavoriteIndex(text) > 0
    }

    Favorite(text) {
        if (text = "" or Trim(text) = "" or StrLen(text) > ClipboardHistory.MaxTextChars)
            return false
        if (this._FavoriteIndex(text) > 0)
            return true
        idx := this._IndexOf(text)
        if (idx > 0)
            this._items.RemoveAt(idx)
        this._favorites.InsertAt(1, text)
        this._Save()
        return true
    }

    Unfavorite(text) {
        idx := this._FavoriteIndex(text)
        if (idx = 0)
            return false
        this._favorites.RemoveAt(idx)
        normalIdx := this._IndexOf(text)
        if (normalIdx > 0)
            this._items.RemoveAt(normalIdx)
        this._items.InsertAt(1, text)
        limit := this._Limit()
        while (this._items.Length > limit)
            this._items.Pop()
        this._Save()
        return true
    }

    ToggleFavorite(text) {
        if this.IsFavorite(text) {
            this.Unfavorite(text)
            return false
        }
        return this.Favorite(text)
    }

    Pause() {
        this._paused := true
    }

    Resume() {
        this._paused := false
    }

    TogglePause() {
        this._paused := not this._paused
        return this._paused
    }

    Paused() {
        return this._paused
    }

    SearchItems(query, limit := 8) {
        if not this._config.Get("ClipboardHistory", "Enabled")
            return []
        tokens := LauncherSearch.Tokenize(query)
        if (tokens.Length = 0)
            return []
        lowerQuery := StrLower(Trim(query))
        listAll := (lowerQuery = StrLower(Strings.T("剪贴板")) or lowerQuery = "clipboard"
            or lowerQuery = "cb")
        out := []
        for text in this._favorites {
            if (out.Length >= limit)
                break
            if (listAll or this._MatchesText(text, tokens))
                out.Push(this._ItemFor(text, true))
        }
        for text in this._items {
            if (out.Length >= limit)
                break
            if (listAll or this._MatchesText(text, tokens))
                out.Push(this._ItemFor(text, false))
        }
        return out
    }

    _MatchesText(text, tokens) {
        lowerText := StrLower(text)
        for token in tokens {
            if not InStr(lowerText, token, true)
                return false
        }
        return true
    }

    _OnClipboardChange(dataType) {
        if (dataType != 1)
            return
        if ClipboardService.HistorySuppressed()
            return
        if ClipboardService.IsHistoryExcluded()
            return
        text := ""
        try text := A_Clipboard
        catch
            return
        this.RecordText(text)
    }

    _IndexOf(text) {
        for index, existing in this._items {
            if (existing = text)
                return index
        }
        return 0
    }

    _FavoriteIndex(text) {
        for index, existing in this._favorites {
            if (existing = text)
                return index
        }
        return 0
    }

    _Limit() {
        limit := 100
        try limit := Integer(this._config.Get("ClipboardHistory", "Limit"))
        catch
            limit := 100
        return Max(5, Min(500, limit))
    }

    _ItemFor(text, favorite := false) {
        preview := RegExReplace(text, "\s+", " ")
        preview := TextUtil.Truncate(preview, 96)
        return Map(
            "Id", "clip:" . ClipboardHistory._Fingerprint(text),
            "Kind", "clip", "Badge", favorite ? Strings.T("收藏") : Strings.T("剪贴"),
            "Title", preview, "Subtitle", Strings.T("剪贴板历史"),
            "Keywords", [text, Strings.T("剪贴板")], "Stable", false,
            "Pinned", false, "PinRank", 0, "RecentRank", 0, "Hint", "",
            "ClipText", text, "Favorite", favorite
        )
    }

    static _Fingerprint(text) {
        h := 0
        limit := Min(StrLen(text), 512)
        loop limit
            h := Mod(h * 33 + Ord(SubStr(text, A_Index, 1)), 2147483647)
        return h . "-" . StrLen(text)
    }

    _Load() {
        this._loadFailed := false
        if not FileExist(this._path)
            return {Items: [], Favorites: []}
        content := ""
        try content := FileRead(this._path, "UTF-8")
        catch
            return this._Unreadable()
        parsed := Json.Parse(content)
        if (not parsed.Ok or not IsObject(parsed.Value))
            return this._Unreadable()
        rawItems := []
        rawFavorites := []
        if (parsed.Value is Array) {
            rawItems := parsed.Value
        } else if (parsed.Value is Map) {
            if (parsed.Value.Has("Items")) {
                if not (parsed.Value["Items"] is Array)
                    return this._Unreadable()
                rawItems := parsed.Value["Items"]
            }
            if (parsed.Value.Has("Favorites")) {
                if not (parsed.Value["Favorites"] is Array)
                    return this._Unreadable()
                rawFavorites := parsed.Value["Favorites"]
            }
        } else {
            return this._Unreadable()
        }
        out := []
        for value in rawItems {
            if (out.Length >= this._Limit())
                break
            if ((value is String) and value != "" and StrLen(value) <= ClipboardHistory.MaxTextChars)
                out.Push(value)
        }
        favorites := []
        seen := Map()
        for value in rawFavorites {
            if ((value is String) and value != "" and StrLen(value) <= ClipboardHistory.MaxTextChars
                and not seen.Has(value)) {
                seen[value] := true
                favorites.Push(value)
            }
        }
        return {Items: out, Favorites: favorites}
    }

    _Unreadable() {
        this._loadFailed := true
        return {Items: [], Favorites: []}
    }

    _Save() {
        temp := this._path . ".tmp"
        try {
            SplitPath(this._path, , &dirPath)
            if (dirPath != "" and not DirExist(dirPath))
                DirCreate(dirPath)
            ; The existing file could not be read into this model. Keep it as a
            ; quarantine copy before the first write replaces it; if the backup
            ; cannot be made, fail the save instead of destroying old history.
            if (this._loadFailed and FileExist(this._path))
                this._Quarantine()
            handle := FileOpen(temp, "w", "UTF-8-RAW")
            if not IsObject(handle)
                throw Error("cannot open history file")
            handle.Write(Json.Stringify(Map("Version", 2, "Items", this._items,
                "Favorites", this._favorites)))
            handle.Close()
            FileMove(temp, this._path, 1)
            this._loadFailed := false
            return true
        } catch as e {
            try FileDelete(temp)
            if IsObject(this._reporter)
                this._reporter.Warn(Format(Strings.T("保存剪贴板历史失败：{}"), e.Message), "clipboard")
            return false
        }
    }

    _Quarantine() {
        stamp := FormatTime(, "yyyyMMdd-HHmmss")
        backup := this._path . ".bak-" . stamp
        index := 1
        while FileExist(backup) {
            index += 1
            backup := this._path . ".bak-" . stamp . "-" . index
        }
        FileCopy(this._path, backup)
        if not FileExist(backup)
            throw Error("cannot back up unreadable history")
        return backup
    }
}
