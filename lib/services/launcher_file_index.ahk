; Lazy, chunked file-name index for the launcher. Only names and parent paths
; are kept in memory; directory contents are never read. Scanning runs through
; TaskHost so the UI thread yields between chunks.
class LauncherFileIndex {
    static RefreshMs := 300000
    static ChunkMs := 8
    static ChunkDelayMs := 15
    static MaxEntries := 30000
    static MaxScanMs := 20000

    _config := ""
    _tasks := ""
    _reporter := ""
    _entries := []
    _pending := []
    _queue := []
    _queueIndex := 1
    _rootKey := ""
    _state := "idle"
    _scanStart := 0
    _lastReady := 0
    _lastReadyText := ""
    _version := 0
    _seen := ""
    _excludeNames := ""
    _excludePaths := []

    __New(config, tasks := "", reporter := "") {
        this._config := config
        this._tasks := tasks
        this._reporter := reporter
    }

    Warm() {
        if not this._config.Get("FileSearch", "Enabled") {
            this._Reset()
            return
        }
        roots := this._BuildRoots()
        key := this._MakeRootKey(roots)
        same := key = this._rootKey
        if (same and this._state = "scanning")
            return
        if (same and this._state = "ready"
            and (A_TickCount - this._lastReady) < LauncherFileIndex.RefreshMs)
            return
        this._Begin(roots, key)
    }

    Refresh() {
        if not this._config.Get("FileSearch", "Enabled") {
            this._Reset()
            return
        }
        roots := this._BuildRoots()
        this._Begin(roots, this._MakeRootKey(roots))
    }

    SearchItems(query, limit := 24) {
        filters := LauncherSearch.ParseFileQuery(query)
        if not filters.HasFilters
            filters.Text := query
        return this.SearchFiltered(filters, limit)
    }

    SearchFiltered(filters, limit := 24, recentPaths := "") {
        if not this._config.Get("FileSearch", "Enabled")
            return []
        tokens := LauncherSearch.Tokenize(filters.Text)
        if (tokens.Length = 0 and not filters.HasFilters)
            return []
        recentRanks := Map()
        if IsObject(recentPaths) {
            for rank, path in recentPaths {
                lowerPath := StrLower("" . path)
                if (lowerPath != "" and not recentRanks.Has(lowerPath))
                    recentRanks[lowerPath] := rank
            }
        }
        top := []
        order := 0
        for entry in this._entries {
            order += 1
            if not LauncherFileIndex._MatchesFilters(entry, filters)
                continue
            if (tokens.Length = 0)
                points := 1
            else
                points := LauncherFileIndex._ScoreEntry(entry, tokens)
            if (points <= 0)
                continue
            pathLower := entry.Has("PathLower") ? entry["PathLower"] : StrLower(entry["Path"])
            if recentRanks.Has(pathLower)
                points += Max(100, 1200 - (recentRanks[pathLower] - 1) * 80)
            candidate := Map("Entry", entry, "Points", points, "Order", order)
            if (tokens.Length = 0)
                candidate["NameLower"] := entry["NameLower"]
            top.Push(candidate)
            idx := top.Length
            while (idx > 1 and LauncherFileIndex._BeforeCandidate(top[idx], top[idx - 1])) {
                swap := top[idx - 1]
                top[idx - 1] := top[idx]
                top[idx] := swap
                idx -= 1
            }
            if (top.Length > limit)
                top.Pop()
        }
        items := []
        for candidate in top
            items.Push(LauncherFileIndex._ItemFor(candidate["Entry"]))
        return items
    }

    static _MatchesFilters(entry, filters) {
        if filters.Exts.Length > 0 {
            if entry["IsDir"]
                return false
            matchedExt := false
            for ext in filters.Exts {
                suffix := "." . ext
                if (StrLen(entry["NameLower"]) > StrLen(suffix)
                    and SubStr(entry["NameLower"], -StrLen(suffix)) = suffix) {
                    matchedExt := true
                    break
                }
            }
            if not matchedExt
                return false
        }
        if filters.InPaths.Length > 0 {
            lowerPath := entry.Has("PathLower") ? entry["PathLower"] : StrLower(entry["Path"])
            for part in filters.InPaths {
                if not LauncherFileIndex._PathMatchesPart(lowerPath, part)
                    return false
            }
        }
        return true
    }

    EntryCount() => this._entries.Length
    PendingCount() => this._pending.Length
    LastReadyText() => this._lastReadyText
    State() => this._state
    Version() => this._version

    _BuildRoots() {
        raw := Trim(this._config.Get("FileSearch", "Dirs"))
        candidates := []
        if (raw = "") {
            candidates.Push(A_Desktop)
            candidates.Push(A_MyDocuments)
            userProfile := EnvGet("USERPROFILE")
            if (userProfile != "")
                candidates.Push(userProfile . "\Downloads")
        } else {
            for part in StrSplit(StrReplace(raw, "|", ";"), ";") {
                expanded := LauncherFileIndex._ExpandEnv(Trim(part))
                if (expanded != "")
                    candidates.Push(expanded)
            }
        }
        roots := []
        seen := Map()
        for candidate in candidates {
            path := LauncherFileIndex._NormalizePath(candidate)
            if (path = "" or not DirExist(path))
                continue
            lower := StrLower(RTrim(path, "\"))
            if seen.Has(lower)
                continue
            seen[lower] := true
            roots.Push(Map("Path", path, "Key", lower))
        }
        return roots
    }

    _MakeRootKey(roots) {
        key := ""
        for root in roots
            key .= root["Key"] . "|"
        key .= "`n" . StrLower(Trim(this._config.Get("FileSearch", "Exclude")))
        return key
    }

    _Reset() {
        if IsObject(this._tasks)
            this._tasks.Cancel("launcher.fileIndex")
        this._state := "idle"
        this._rootKey := ""
        this._entries := []
        this._pending := []
        this._queue := []
        this._queueIndex := 1
        this._seen := Map()
        this._excludeNames := Map()
        this._excludePaths := []
        this._lastReadyText := ""
        this._version += 1
    }

    _Begin(roots, key) {
        if IsObject(this._tasks)
            this._tasks.Cancel("launcher.fileIndex")
        this._rootKey := key
        this._pending := []
        this._excludeNames := Map()
        this._excludePaths := []
        this._BuildExcludeRules()
        this._queue := []
        for root in roots
            this._queue.Push(root["Path"])
        this._queueIndex := 1
        this._scanStart := A_TickCount
        this._seen := Map()
        if (this._queue.Length = 0) {
            this._Finish()
            return
        }
        this._state := "scanning"
        if IsObject(this._tasks)
            this._tasks.After("launcher.fileIndex", 0, this._Tick.Bind(this))
        else
            this._ScanAll()
    }

    _Tick() {
        if (this._state != "scanning")
            return
        this._ScanChunk()
        if (this._queueIndex > this._queue.Length
            or this._pending.Length >= LauncherFileIndex.MaxEntries
            or A_TickCount - this._scanStart >= LauncherFileIndex.MaxScanMs) {
            this._Finish()
            return
        }
        this._tasks.After("launcher.fileIndex", LauncherFileIndex.ChunkDelayMs, this._Tick.Bind(this))
    }

    _ScanAll() {
        while (this._state = "scanning"
            and (A_TickCount - this._scanStart) < LauncherFileIndex.MaxScanMs) {
            this._ScanChunk()
            if (this._queueIndex > this._queue.Length
                or this._pending.Length >= LauncherFileIndex.MaxEntries)
                break
        }
        this._Finish()
    }

    _Finish() {
        this._entries := this._pending
        this._pending := []
        this._state := "ready"
        this._lastReady := A_TickCount
        this._lastReadyText := FormatTime(, "yyyy-MM-dd HH:mm:ss")
        this._version += 1
    }

    _ScanChunk() {
        started := A_TickCount
        while (this._queueIndex <= this._queue.Length
            and this._pending.Length < LauncherFileIndex.MaxEntries
            and (A_TickCount - started) < LauncherFileIndex.ChunkMs) {
            dir := this._queue[this._queueIndex]
            this._queueIndex += 1
            try {
                Loop Files, dir . "\*", "FD" {
                    attr := A_LoopFileAttrib
                    if (InStr(attr, "H", true) or InStr(attr, "S", true))
                        continue
                    isDir := InStr(attr, "D", true) != 0
                    if (isDir and InStr(attr, "L", true))
                        continue
                    path := A_LoopFileFullPath
                    name := A_LoopFileName
                    if (isDir and this._IsExcludedDir(path, name))
                        continue
                    lowerPath := StrLower(path)
                    if this._seen.Has(lowerPath)
                        continue
                    this._seen[lowerPath] := true
                    parent := A_LoopFileDir
                    this._pending.Push(Map(
                        "Name", name, "NameLower", StrLower(name),
                        "Path", path, "Dir", parent, "DirLower", StrLower(parent),
                        "PathLower", lowerPath,
                        "IsDir", isDir
                    ))
                    if (isDir and this._queue.Length < LauncherFileIndex.MaxEntries)
                        this._queue.Push(path)
                    if (this._pending.Length >= LauncherFileIndex.MaxEntries)
                        break
                }
            } catch {
            }
        }
    }

    _BuildExcludeRules() {
        raw := Trim(this._config.Get("FileSearch", "Exclude"))
        if (raw = "")
            return
        for part in StrSplit(StrReplace(raw, "|", ";"), ";") {
            value := Trim(LauncherFileIndex._ExpandEnv(part))
            if (value = "")
                continue
            if (InStr(value, "\") or InStr(value, "/") or RegExMatch(value, "^[A-Za-z]:")) {
                normalized := LauncherFileIndex._NormalizePath(value)
                if (normalized != "")
                    this._excludePaths.Push(StrLower(RTrim(normalized, "\")))
            } else {
                this._excludeNames[StrLower(value)] := true
            }
        }
    }

    _IsExcludedDir(path, name) {
        if this._excludeNames.Has(StrLower(name))
            return true
        if (this._excludePaths.Length = 0)
            return false
        lowerPath := StrLower(RTrim(path, "\"))
        for prefix in this._excludePaths {
            if (lowerPath = prefix
                or SubStr(lowerPath, 1, StrLen(prefix) + 1) = prefix . "\")
                return true
        }
        return false
    }

    static _NormalizePath(path) {
        normalized := Trim("" . path)
        if (normalized = "")
            return ""
        normalized := RTrim(normalized, "\/")
        if RegExMatch(normalized, "^[A-Za-z]:$")
            normalized .= "\"
        return normalized
    }

    static _ExpandEnv(text) {
        out := ""
        pos := 1
        while (pos <= StrLen(text) and RegExMatch(text, "%([^%]+)%", &m, pos)) {
            out .= SubStr(text, pos, m.Pos - pos)
            out .= EnvGet(m[1])
            pos := m.Pos + m.Len
        }
        if (pos <= StrLen(text))
            out .= SubStr(text, pos)
        return out
    }

    static _ScoreEntry(entry, tokens) {
        total := 0
        nameLower := entry["NameLower"]
        dirLower := entry["DirLower"]
        for token in tokens {
            best := 0
            if (nameLower = token)
                best := 3000
            else if (SubStr(nameLower, 1, StrLen(token)) = token)
                best := 1800
            else if (InStr(nameLower, token, true) > 0)
                best := 1100
            else if (InStr(dirLower, token, true) > 0)
                best := 500
            if (best = 0)
                return 0
            total += best
        }
        return Max(1, total - Min(StrLen(nameLower), 60))
    }

    ; `in:Downloads` must match a folder/path segment, not a prefix of an
    ; unrelated name such as `Downloads-old`.
    static _PathMatchesPart(path, part) {
        hay := StrLower(StrReplace("" . path, "/", "\"))
        needle := StrLower(StrReplace("" . part, "/", "\"))
        needle := RTrim(LTrim(Trim(needle), "\"), "\")
        if (needle = "")
            return true
        pos := 1
        while (found := InStr(hay, needle, true, pos)) {
            before := found = 1 ? "" : SubStr(hay, found - 1, 1)
            afterPos := found + StrLen(needle)
            after := afterPos > StrLen(hay) ? "" : SubStr(hay, afterPos, 1)
            if ((before = "" or before = "\" or before = ":")
                and (after = "" or after = "\"))
                return true
            pos := found + 1
        }
        return false
    }

    static _BeforeCandidate(a, b) {
        if (a["Points"] != b["Points"])
            return a["Points"] > b["Points"]
        if (a.Has("NameLower") and b.Has("NameLower") and a["NameLower"] != b["NameLower"])
            return StrCompare(a["NameLower"], b["NameLower"]) < 0
        return a["Order"] < b["Order"]
    }

    static _ItemFor(entry) {
        return Map(
            "Id", "file:" . StrLower(entry["Path"]),
            "Kind", "file",
            "Badge", entry["IsDir"] ? Strings.T("文件夹") : Strings.T("文件"),
            "Title", entry["Name"], "Subtitle", entry["Dir"], "Keywords", [],
            "Stable", false, "Pinned", false, "PinRank", 0, "RecentRank", 0,
            "Hint", "", "FullPath", entry["Path"], "IsDir", entry["IsDir"],
            "IconPath", entry["Path"]
        )
    }
}
