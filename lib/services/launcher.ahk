; Search, scoring and result shapes for the Caps launcher. UI-independent so
; tests can exercise ranking and history without creating windows.
class LauncherSearch {
    static Normalize(value) {
        return StrLower(Trim(value))
    }

    static Tokenize(query) {
        tokens := []
        for part in StrSplit(LauncherSearch.Normalize(query), " ", "`t") {
            part := Trim(part)
            if (part != "")
                tokens.Push(part)
        }
        return tokens
    }

    static ScoreItem(item, query) {
        tokens := LauncherSearch.Tokenize(query)
        if (tokens.Length = 0)
            return 0
        total := 0
        for token in tokens {
            best := LauncherSearch._ScoreText(item["Title"], token, 1000)
            best := Max(best, LauncherSearch._ScoreText(item["Subtitle"], token, 420))
            for keyword in item["Keywords"]
                best := Max(best, LauncherSearch._ScoreText(keyword, token, 620))
            if (best <= 0)
                return 0
            total += best
        }
        if item["Pinned"]
            total += 60
        if item.Has("Favorite") and item["Favorite"]
            total += 240
        rank := item["RecentRank"]
        if (rank > 0)
            total += Max(10, 52 - rank * 3)
        return total
    }

    static _ScoreText(haystack, needle, base) {
        hay := StrLower(Trim(haystack))
        if (hay = "" or needle = "")
            return 0
        if (hay = needle)
            return base * 2
        if (SubStr(hay, 1, StrLen(needle)) = needle)
            return base
        pos := InStr(hay, needle, true)
        if (pos > 0) {
            if pos > 1 and RegExMatch(SubStr(hay, pos - 1, 1), "[\s\W_]")
                return Round(base * 0.8)
            return Round(base * 0.65)
        }
        if LauncherSearch._AcronymMatch(haystack, needle)
            return Round(base * 0.35)
        if (StrLen(needle) >= 4 and LauncherSearch._NearWord(haystack, needle))
            return Round(base * 0.25)
        return 0
    }

    static _AcronymMatch(haystack, needle) {
        if RegExMatch(needle, "[^A-Za-z0-9]")
            return false
        acronym := ""
        pos := 1
        while RegExMatch(haystack, "[A-Za-z0-9]+", &wordMatch, pos) {
            acronym .= SubStr(wordMatch[0], 1, 1)
            pos := wordMatch.Pos + wordMatch.Len
        }
        return acronym != "" and InStr(StrLower(acronym), needle, true) > 0
    }

    static _NearWord(haystack, needle) {
        if RegExMatch(needle, "[^a-z0-9]")
            return false
        pos := 1
        while RegExMatch(haystack, "[A-Za-z0-9]+", &wordMatch, pos) {
            candidate := StrLower(wordMatch[0])
            pos := wordMatch.Pos + wordMatch.Len
            if (Abs(StrLen(candidate) - StrLen(needle)) > 1)
                continue
            if (LauncherSearch._Levenshtein(candidate, needle) <= 1)
                return true
        }
        return false
    }

    static _Levenshtein(a, b) {
        lenB := StrLen(b)
        prev2 := []
        prev := []
        loop lenB + 1
            prev.Push(A_Index - 1)
        loop StrLen(a) {
            i := A_Index
            cur := [i]
            loop lenB {
                j := A_Index
                cost := SubStr(a, i, 1) = SubStr(b, j, 1) ? 0 : 1
                distance := Min(cur[j] + 1, Min(prev[j + 1] + 1, prev[j] + cost))
                if (i > 1 and j > 1 and SubStr(a, i, 1) = SubStr(b, j - 1, 1)
                    and SubStr(a, i - 1, 1) = SubStr(b, j, 1))
                    distance := Min(distance, prev2[j - 1] + 1)
                cur.Push(distance)
            }
            prev2 := prev
            prev := cur
        }
        return prev[lenB + 1]
    }

    static Search(items, query) {
        scored := []
        order := 0
        for item in items {
            order += 1
            points := LauncherSearch.ScoreItem(item, query)
            if (points > 0)
                scored.Push({Item: item, Score: points, Order: order})
        }
        ; Stable insertion sort: score first, then the kind priority. Around two
        ; hundred entries keeps this simple and independent of native Sort.
        loop scored.Length - 1 {
            i := A_Index + 1
            current := scored[i]
            j := i - 1
            while j >= 1 and LauncherSearch._Before(current, scored[j]) {
                scored[j + 1] := scored[j]
                j -= 1
            }
            scored[j + 1] := current
        }
        out := []
        for entry in scored
            out.Push(entry.Item)
        return out
    }

    ; Splits launcher query into file-only filters (ext: and in:) and the
    ; remaining words. Quoted filter values may contain spaces.
    static ParseFileQuery(query) {
        source := "" . query
        exts := []
        extSeen := Map()
        inParts := []
        words := []
        pos := 1
        len := StrLen(source)
        while (pos <= len) {
            while (pos <= len) {
                ch := SubStr(source, pos, 1)
                if (ch = " " or ch = "`t")
                    pos += 1
                else
                    break
            }
            if (pos > len)
                break
            token := ""
            quoted := false
            while (pos <= len) {
                ch := SubStr(source, pos, 1)
                if (ch = Chr(34)) {
                    quoted := not quoted
                    pos += 1
                    continue
                }
                if (not quoted and (ch = " " or ch = "`t"))
                    break
                token .= ch
                pos += 1
            }
            lower := StrLower(token)
            if (SubStr(lower, 1, 4) = "ext:") {
                for part in StrSplit(RegExReplace(SubStr(token, 5), "[,;|]", ","), ",") {
                    part := Trim(part, " `t.")
                    if (part = "")
                        continue
                    lowPart := StrLower(part)
                    if not extSeen.Has(lowPart) {
                        extSeen[lowPart] := true
                        exts.Push(lowPart)
                    }
                }
            } else if (SubStr(lower, 1, 3) = "in:") {
                part := Trim(SubStr(token, 4), " `t")
                if (part != "")
                    inParts.Push(part)
            } else if (token != "") {
                words.Push(token)
            }
        }
        rest := ""
        for word in words {
            if (rest != "")
                rest .= " "
            rest .= word
        }
        return {Exts: exts, InPaths: inParts, Text: rest,
            HasFilters: exts.Length > 0 or inParts.Length > 0}
    }

    static MatchHint(item, query) {
        tokens := LauncherSearch.Tokenize(query)
        if (tokens.Length = 0)
            return ""
        titleLower := StrLower(item["Title"])
        subtitleLower := StrLower(item["Subtitle"])
        notes := []
        seen := Map()
        for token in tokens {
            if (notes.Length >= 2)
                break
            if (InStr(titleLower, token, true) or InStr(subtitleLower, token, true))
                continue
            note := ""
            for keyword in item["Keywords"] {
                if InStr(StrLower(keyword), token, true) {
                    note := LauncherSearch._KeywordNote(keyword, "alias")
                    break
                }
            }
            if (note = "") {
                if (LauncherSearch._AcronymMatch(item["Title"], token)
                    or LauncherSearch._AcronymMatch(item["Subtitle"], token))
                    note := Strings.T("首字母缩写")
                else if (LauncherSearch._NearWord(item["Title"], token)
                    or LauncherSearch._NearWord(item["Subtitle"], token))
                    note := Strings.T("近似匹配")
            }
            if (note = "") {
                for keyword in item["Keywords"] {
                    if LauncherSearch._AcronymMatch(keyword, token) {
                        note := LauncherSearch._KeywordNote(keyword, "acronym")
                        break
                    }
                }
            }
            if (note = "") {
                for keyword in item["Keywords"] {
                    if LauncherSearch._NearWord(keyword, token) {
                        note := LauncherSearch._KeywordNote(keyword, "near")
                        break
                    }
                }
            }
            if (note != "" and not seen.Has(note)) {
                seen[note] := true
                notes.Push(note)
            }
        }
        out := ""
        for note in notes {
            if (out != "")
                out .= " · "
            out .= note
        }
        return out
    }

    static _KeywordNote(keyword, kind) {
        text := Trim("" . keyword)
        if (text = "" or StrLen(text) > 20 or InStr(text, "\") or InStr(text, "/")
            or RegExMatch(text, "\d{4,}"))
            return kind = "alias" ? Strings.T("别名匹配") : (kind = "acronym" ? Strings.T("缩写匹配") : Strings.T("近似匹配"))
        if (kind = "alias")
            return Format(Strings.T("别名 {}"), text)
        if (kind = "acronym")
            return Format(Strings.T("缩写 {}"), text)
        return Format(Strings.T("近似 {}"), text)
    }

    static _Before(a, b) {
        if (a.Score != b.Score)
            return a.Score > b.Score
        aOrder := LauncherSearch.KindOrder(a.Item["Kind"])
        bOrder := LauncherSearch.KindOrder(b.Item["Kind"])
        if (aOrder != bOrder)
            return aOrder < bOrder
        return a.Order < b.Order
    }

    static KindOrder(kind) {
        switch kind {
            case "app": return 0
            case "window": return 1
            case "named": return 2
            case "quick": return 3
            case "command": return 4
            case "ai": return 5
            case "managed": return 6
            case "keymap": return 7
        }
        return 8
    }

    static KeyLabel(normalizedKey) {
        key := StrLower(normalizedKey)
        prefix := ""
        while RegExMatch(key, "^(alt|win)_", &m) {
            prefix .= (m[1] = "alt" ? "Alt+" : "Win+")
            key := SubStr(key, StrLen(m[0]) + 1)
        }
        switch key {
            case "space": key := "Space"
            case "tab": key := "Tab"
            case "enter": key := "Enter"
            case "esc", "escape": key := "Esc"
            case "pgup": key := "PgUp"
            case "pgdn": key := "PgDn"
            case "wheelup": key := "WheelUp"
            case "wheeldown": key := "WheelDown"
            case "slash": key := "/"
            case "minus": key := "-"
            case "equal": key := "="
            case "dot": key := "."
            case "comma": key := ","
            case "semicolon": key := ";"
            case "quote": key := "'"
            case "lbracket": key := "["
            case "rbracket": key := "]"
            case "backslash": key := "\"
            case "backquote": key := "``"
            default: key := StrUpper(SubStr(key, 1, 1)) . SubStr(key, 2)
        }
        return "Caps+" . prefix . key
    }
}

; Enumerates installed/launchable applications from several Windows sources.
; No source alone is complete: AppsFolder adds UWP/MSIX entries, shortcut files
; contribute their original arguments, and App Paths catches registered
; executables without a Start-menu entry.
class LauncherAppScanner {
    static AppExtensions := Map("exe", true, "com", true, "bat", true, "cmd", true, "msc", true)

    static Scan() {
        out := []
        seen := Map()
        exeIndex := Map()
        LauncherAppScanner._ScanShortcutFolders(out, seen, exeIndex)
        LauncherAppScanner._ScanAppPaths(out, exeIndex)
        LauncherAppScanner._ScanAppsFolder(out, exeIndex)
        return out
    }

    static _ScanShortcutFolders(out, seen, exeIndex) {
        for link in LauncherAppScanner._ShortcutLinks()
            try LauncherAppScanner._AddShortcut(out, seen, exeIndex, link)
    }

    static _ShortcutLinks() {
        links := []
        dirs := []
        appData := EnvGet("APPDATA")
        programData := EnvGet("ProgramData")
        userProfile := EnvGet("USERPROFILE")
        publicDir := EnvGet("PUBLIC")
        if (appData != "")
            dirs.Push(appData . "\Microsoft\Windows\Start Menu\Programs")
        if (programData != "")
            dirs.Push(programData . "\Microsoft\Windows\Start Menu\Programs")
        if (userProfile != "")
            dirs.Push(userProfile . "\Desktop")
        if (publicDir != "")
            dirs.Push(publicDir . "\Desktop")
        for folder in dirs {
            if not DirExist(folder)
                continue
            try {
                Loop Files, folder . "\*.lnk", "FR" {
                    links.Push(A_LoopFileFullPath)
                }
            }
        }
        return links
    }

    static _AddShortcut(out, seen, exeIndex, link) {
        targetName := ""
        SplitPath(link, , , , &targetName)
        shortcutWord := Chr(0x5FEB) . Chr(0x6377) . Chr(0x65B9) . Chr(0x5F0F)
        targetName := RegExReplace(targetName, "i)\s*-\s*(Shortcut|" . shortcutWord . ")$", "")
        targetName := Trim(targetName)
        if (targetName = "")
            return
        targetPath := ""
        workDir := ""
        args := ""
        description := ""
        iconFile := ""
        iconIndex := 0
        showState := 0
        try FileGetShortcut(link, &targetPath, &workDir, &args, &description, &iconFile, &iconIndex, &showState)
        catch
            return
        if not FileExist(targetPath)
            return
        SplitPath(targetPath, , , &targetExt)
        if not LauncherAppScanner.AppExtensions.Has(StrLower(targetExt))
            return
        if LauncherAppScanner._BadName(targetName)
            return
        args := Trim(args)
        key := StrLower(targetPath) . "|" . StrLower(args)
        if seen.Has(key) {
            index := seen[key]
            LauncherAppScanner._AddKeyword(out[index], targetName)
            return
        }
        keywords := [targetName]
        exeBase := ""
        SplitPath(targetPath, , , , &exeBase)
        LauncherAppScanner._AddKeywordValue(keywords, exeBase)
        LauncherAppScanner._AddKeywordValue(keywords, description)
        index := out.Length + 1
        out.Push(Map(
            "Title", targetName,
            "LaunchKind", "link",
            "LaunchPath", link,
            "ExePath", targetPath,
            "Args", args,
            "IconSource", link,
            "Keywords", keywords,
            "Id", "app:link:" . StrLower(link)
        ))
        seen[key] := index
        exeKey := StrLower(targetPath)
        if not exeIndex.Has(exeKey)
            exeIndex[exeKey] := index
    }

    static _ScanAppPaths(out, exeIndex) {
        roots := [
            "HKCU\Software\Microsoft\Windows\CurrentVersion\App Paths",
            "HKLM\Software\Microsoft\Windows\CurrentVersion\App Paths",
            "HKLM\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths"
        ]
        for root in roots {
            Loop Reg, root, "K" {
                subName := A_LoopRegName
                raw := ""
                try raw := Trim(RegRead(root . "\" . subName, ""))
                catch
                    continue
                exePath := LauncherAppScanner._ExtractExePath(raw)
                if (exePath = "" or not FileExist(exePath))
                    continue
                alias := RegExReplace(subName, "i)\.exe$", "")
                lowerExe := StrLower(exePath)
                if exeIndex.Has(lowerExe) {
                    LauncherAppScanner._AddKeyword(out[exeIndex[lowerExe]], alias)
                }
                ; App Paths is mostly an alias source. Adding every registered
                ; helper executable here produced Office/IE/UWP internals and
                ; unhelpful background programs. Unknown App Paths entries are
                ; left to AppsFolder and the explicit app list instead.
            }
        }
    }

    static _ScanAppsFolder(out, exeIndex) {
        try {
            shellApp := ComObject("Shell.Application")
            folder := shellApp.Namespace("shell:AppsFolder")
            if not IsObject(folder)
                return
            items := folder.Items()
            titleIndex := Map()
            for existing in out {
                lowerTitle := StrLower(existing["Title"])
                if (lowerTitle != "" and not titleIndex.Has(lowerTitle))
                    titleIndex[lowerTitle] := existing
            }
            for folderItem in items
                LauncherAppScanner._AddAppsFolderItem(out, exeIndex, titleIndex, folderItem)
        } catch {
        }
    }

    static _AddAppsFolderItem(out, exeIndex, titleIndex, folderItem) {
        name := ""
        rawPath := ""
        try name := Trim(folderItem.Name)
        try rawPath := Trim(folderItem.Path)
        if (name = "" or rawPath = "" or LauncherAppScanner._BadName(name))
            return
        if RegExMatch(rawPath, "i)^(https?|mailto|ms-settings|ms-windows-store|shell):")
            return
        if (SubStr(rawPath, 1, 2) = "::")
            return
        if RegExMatch(rawPath, "i)\.(chm|pdf|url|htm|html|txt|rtf|doc|docx|xls|xlsx|ppt|pptx)$")
            return
        lowerTitle := StrLower(name)
        if titleIndex.Has(lowerTitle) {
            LauncherAppScanner._AddKeyword(titleIndex[lowerTitle], rawPath)
            return
        }
        isFile := FileExist(rawPath) != ""
        if isFile {
            SplitPath(rawPath, , , &rawExt)
            if not LauncherAppScanner.AppExtensions.Has(StrLower(rawExt))
                return
            lowerExe := StrLower(rawPath)
            if exeIndex.Has(lowerExe) {
                LauncherAppScanner._AddKeyword(out[exeIndex[lowerExe]], name)
                LauncherAppScanner._AddKeyword(out[exeIndex[lowerExe]], rawPath)
                return
            }
            keywords := [name]
            exeBase := ""
            SplitPath(rawPath, , , , &exeBase)
            LauncherAppScanner._AddKeywordValue(keywords, exeBase)
            out.Push(Map(
                "Title", name,
                "LaunchKind", "exe",
                "LaunchPath", rawPath,
                "ExePath", rawPath,
                "Args", "",
                "IconSource", rawPath,
                "Keywords", keywords,
                "Id", "app:exe:" . lowerExe
            ))
            exeIndex[lowerExe] := out.Length
            titleIndex[lowerTitle] := out[out.Length]
            return
        }
        if RegExMatch(rawPath, "\\")
            return
        keywords := [name, rawPath]
        out.Push(Map(
            "Title", name,
            "LaunchKind", "aumid",
            "LaunchPath", rawPath,
            "ExePath", "",
            "Args", "",
            "IconSource", "",
            "Keywords", keywords,
            "Id", "app:aumid:" . StrLower(rawPath)
        ))
        titleIndex[lowerTitle] := out[out.Length]
    }

    static _ExtractExePath(raw) {
        s := Trim(raw)
        if (s = "")
            return ""
        if RegExMatch(s, '^"([^"]+)"', &m)
            return m[1]
        if RegExMatch(s, "i)^(.+?\.exe)(?:\s|$)", &m)
            return m[1]
        return s
    }

    static _BadName(name) {
        uninstallWord := Chr(0x5378) . Chr(0x8F7D)
        return RegExMatch(name, "i)^(" . uninstallWord . "|uninstall\b)") > 0
            or RegExMatch(name, "i)(user manual|user guide|eula\b|license agreement|frequently asked questions|\bfaq\b)") > 0
    }

    static _AddKeyword(rowItem, keyword) {
        LauncherAppScanner._AddKeywordValue(rowItem["Keywords"], keyword)
    }

    static _AddKeywordValue(keywords, keyword) {
        keyword := Trim(keyword)
        if (keyword = "")
            return
        lower := StrLower(keyword)
        for existing in keywords
            if (StrLower(existing) = lower)
                return
        keywords.Push(keyword)
    }
}

; Resumable version of LauncherAppScanner.Scan(). Each TaskHost turn processes
; shortcuts or AppsFolder items for a small time budget, so refreshing the app
; list never holds the single AutoHotkey thread long enough to stall typing.
class LauncherAppScanJob {
    static SliceMs := 8
    static TimerName := "launcher.appScan.step"

    _tasks := ""
    _onDone := ""
    _out := []
    _seen := Map()
    _exeIndex := Map()
    _links := []
    _linkIndex := 1
    _titleIndex := ""
    _items := ""
    _itemIndex := 0
    _phase := "shortcuts"
    _finished := false

    __New(tasks, onDone) {
        this._tasks := tasks
        this._onDone := onDone
    }

    Start() {
        try {
            this._links := LauncherAppScanner._ShortcutLinks()
            this._Schedule()
        } catch as e {
            this._Complete("", e.Message)
        }
    }

    _Schedule() {
        if not this._finished
            this._tasks.After(LauncherAppScanJob.TimerName, 0, this._Step.Bind(this))
    }

    _Step() {
        if this._finished
            return
        try {
            if this._RunSlice()
                this._Complete(this._out, "")
            else
                this._Schedule()
        } catch as e {
            this._Complete("", e.Message)
        }
    }

    _RunSlice() {
        deadline := A_TickCount + LauncherAppScanJob.SliceMs
        loop {
            if (A_TickCount >= deadline)
                return false
            if (this._phase = "shortcuts") {
                while (this._linkIndex <= this._links.Length) {
                    link := this._links[this._linkIndex]
                    this._linkIndex += 1
                    try LauncherAppScanner._AddShortcut(this._out, this._seen, this._exeIndex, link)
                    if (A_TickCount >= deadline)
                        break
                }
                if (this._linkIndex <= this._links.Length)
                    return false
                this._phase := "apppaths"
            } else if (this._phase = "apppaths") {
                try LauncherAppScanner._ScanAppPaths(this._out, this._exeIndex)
                this._phase := "appsinit"
            } else if (this._phase = "appsinit") {
                this._titleIndex := Map()
                for existing in this._out {
                    lowerTitle := StrLower(existing["Title"])
                    if (lowerTitle != "" and not this._titleIndex.Has(lowerTitle))
                        this._titleIndex[lowerTitle] := existing
                }
                try {
                    shellApp := ComObject("Shell.Application")
                    folder := shellApp.Namespace("shell:AppsFolder")
                    if IsObject(folder) {
                        items := folder.Items()
                        if IsObject(items)
                            this._items := items
                    }
                } catch {
                }
                this._phase := IsObject(this._items) ? "appsfolder" : "done"
            } else if (this._phase = "appsfolder") {
                while IsObject(this._items) {
                    itemIndex := this._itemIndex
                    this._itemIndex += 1
                    folderItem := ""
                    try folderItem := this._items.Item(itemIndex)
                    if not IsObject(folderItem) {
                        this._phase := "done"
                        break
                    }
                    try LauncherAppScanner._AddAppsFolderItem(this._out, this._exeIndex, this._titleIndex, folderItem)
                    if (A_TickCount >= deadline)
                        break
                }
                if (this._phase != "done")
                    return false
            } else {
                return true
            }
            if (this._phase = "done")
                return this._phase = "done"
        }
    }

    _Complete(apps, errorMessage) {
        if this._finished
            return
        this._finished := true
        this._items := ""
        this._links := []
        try this._onDone.Call(apps, errorMessage)
    }
}

; Builds every launcher result from the current config/runtime state. Pure value
; maps are returned; LauncherUi only has to draw, filter and execute them.
class LauncherCatalog {
    _commands := ""
    _config := ""
    _window := ""
    _keymap := ""
    _managed := ""
    _ai := ""
    _input := ""
    _pinIds := []
    _recentIds := []

    __New(commands, config, windowSvc, keymapSvc, managedSvc, aiSvc, inputSvc, pinIds, recentIds) {
        this._commands := commands
        this._config := config
        this._window := windowSvc
        this._keymap := keymapSvc
        this._managed := managedSvc
        this._ai := aiSvc
        this._input := inputSvc
        this._pinIds := pinIds
        this._recentIds := recentIds
    }

    Build(apps, sourceExe) {
        items := []
        byId := Map()
        windowRows := []
        hwndRows := Map()
        exePathRows := Map()
        exeNameRows := Map()
        exeCounts := Map()

        ; Windows are the primary navigation targets. Keep their order (the
        ; enumeration follows Z order) and let app rows below point at them.
        for live in this._window.ListVisible() {
            title := RegExReplace(live["Title"], "\s+", " ")
            exeName := live["Exe"]
            exePath := live["ExePath"]
            rowItem := this._BaseItem("win:" . live["Hwnd"], "window", Strings.T("窗口"),
                title, Strings.T("窗口") . " · " . exeName,
                [title, exeName, LauncherCatalog._Stem(exeName), exePath])
            rowItem["Stable"] := false
            rowItem["Hwnd"] := live["Hwnd"]
            rowItem["ExeName"] := exeName
            rowItem["ExePath"] := exePath
            items.Push(rowItem)
            windowRows.Push(rowItem)
            byId["win:" . live["Hwnd"]] := rowItem
            hwndRows["" . live["Hwnd"]] := rowItem
            lowerPath := StrLower(exePath)
            if (lowerPath != "") {
                if not exePathRows.Has(lowerPath)
                    exePathRows[lowerPath] := rowItem
                exeCounts[lowerPath] := exeCounts.Get(lowerPath, 0) + 1
            }
            lowerName := StrLower(exeName)
            if (lowerName != "") {
                if not exeNameRows.Has(lowerName)
                    exeNameRows[lowerName] := rowItem
                exeCounts[lowerName] := exeCounts.Get(lowerName, 0) + 1
            }
        }

        ; [Switch] names become aliases when their window is already listed;
        ; otherwise they stay as launchable named-window entries.
        switchFields := this._config.GetSection("Switch")
        for name, rawPath in switchFields {
            if (Trim(name) = "" or Trim(rawPath) = "")
                continue
            split := WindowService.SplitSwitchEntry(rawPath)
            hwnd := 0
            try hwnd := WinExist(split.Title)
            if (hwnd and hwndRows.Has("" . hwnd)) {
                LauncherCatalog._AddKeyword(hwndRows["" . hwnd], name)
                LauncherCatalog._AddKeyword(hwndRows["" . hwnd], split.Launch)
                continue
            }
            rowItem := this._BaseItem("named:" . StrLower(name), "named", Strings.T("窗口"),
                name, Strings.T("命名窗口") . " · " . rawPath,
                [name, rawPath, split.Title, split.Launch])
            rowItem["SwitchName"] := name
            rowItem["SwitchPath"] := rawPath
            this._Push(items, byId, rowItem)
        }

        for quick in this._window.QuickWindows() {
            hwndKey := "" . quick["Hwnd"]
            if hwndRows.Has(hwndKey) {
                LauncherCatalog._AddKeyword(hwndRows[hwndKey], Strings.T("快速窗口") . " " . quick["Index"])
                LauncherCatalog._AddKeyword(hwndRows[hwndKey], "q" . quick["Index"])
                continue
            }
            title := quick["Title"] != "" ? quick["Title"] : Strings.T("快速窗口") . " " . quick["Index"]
            rowItem := this._BaseItem("quick:" . quick["Index"], "quick", Strings.T("窗口"),
                title, Strings.T("快速窗口") . " " . quick["Index"],
                [title, quick["Exe"], "q" . quick["Index"]])
            rowItem["Stable"] := false
            rowItem["QuickIndex"] := quick["Index"]
            rowItem["Hwnd"] := quick["Hwnd"]
            this._Push(items, byId, rowItem)
        }

        ; Application rows. A running app with a single/no-argument shortcut
        ; points its Enter action at its most recent window; "new window" stays
        ; available in the action menu.
        for rawApp in apps {
            rowItem := this._BaseItem(rawApp["Id"], "app", Strings.T("应用"),
                rawApp["Title"], Strings.T("应用程序"),
                rawApp["Keywords"])
            for key, value in rawApp {
                if (key = "Title" or key = "Keywords" or key = "Id")
                    continue
                rowItem[key] := value
            }
            rowItem["CanLaunchNew"] := true
            rowItem["CanAdmin"] := rawApp["LaunchKind"] = "link" or rawApp["LaunchKind"] = "exe"
            rowItem["CanReveal"] := rawApp["ExePath"] != "" and FileExist(rawApp["ExePath"])
            mergePath := ""
            if (rawApp["LaunchKind"] = "link" and Trim(rawApp["Args"]) = "")
                mergePath := StrLower(rawApp["ExePath"])
            else if (rawApp["LaunchKind"] = "exe")
                mergePath := StrLower(rawApp["ExePath"])
            if (mergePath != "" and not LauncherCatalog._IsHostExe(rawApp["ExePath"])) {
                matchWindow := ""
                if exePathRows.Has(mergePath)
                    matchWindow := exePathRows[mergePath]
                else {
                    baseName := StrLower(LauncherCatalog._BaseName(rawApp["ExePath"]))
                    if exeNameRows.Has(baseName)
                        matchWindow := exeNameRows[baseName]
                }
                if IsObject(matchWindow) {
                    rowItem["WindowHwnd"] := matchWindow["Hwnd"]
                    count := exeCounts.Get(mergePath, 0)
                    if (count = 0)
                        count := exeCounts.Get(StrLower(LauncherCatalog._BaseName(rawApp["ExePath"])), 0)
                    rowItem["WindowCount"] := Max(1, count)
                    rowItem["Subtitle"] := Format(Strings.T("应用 · {} 个窗口"), Max(1, count))
                }
            }
            this._Push(items, byId, rowItem)
        }

        ; Capslock2 commands (safe subset only).
        for spec in LauncherCatalog.CommandSpecs() {
            if not this._commands.Has(spec["Id"])
                continue
            title := spec["Title"]
            if (spec["Id"] = "toggleSuspend")
                title := this._input.IsSuspended() ? Strings.T("恢复 Capslock2") : Strings.T("暂停 Capslock2")
            rowItem := this._BaseItem("cmd:" . spec["Id"], "command", Strings.T("命令"),
                title, spec["Subtitle"], spec["Keywords"])
            rowItem["CommandId"] := spec["Id"]
            this._Push(items, byId, rowItem)
        }

        ; User text snippets from [Snippet.<name>] sections.
        for snippet in this._config.GetSnippets() {
            if not snippet["Enabled"]
                continue
            id := snippet["Id"]
            label := snippet["Label"]
            decoded := LauncherSnippets.Decode(snippet["Text"])
            keywords := [id, label]
            for term in LauncherSnippets.AliasTerms(snippet["Alias"])
                keywords.Push(term)
            rowItem := this._BaseItem("snippet:" . StrLower(id), "snippet", Strings.T("片段"),
                label, LauncherSnippets.Preview(decoded), keywords)
            rowItem["SnippetId"] := id
            rowItem["SnippetText"] := decoded
            this._Push(items, byId, rowItem)
        }

        ; User custom commands from [LauncherCommand.<name>] sections.
        for custom in this._config.GetCustomCommands() {
            if not custom["Enabled"]
                continue
            id := custom["Id"]
            label := custom["Label"]
            program := custom["Program"]
            keywords := [id, label, program, LauncherCatalog._BaseName(program),
                "command", "cmd", Strings.T("命令")]
            for term in LauncherSnippets.AliasTerms(custom["Alias"])
                keywords.Push(term)
            subtitle := Strings.T("自定义命令") . " · " . TextUtil.Truncate(program, 72)
            if (custom["Arguments"] != "")
                subtitle .= " " . TextUtil.Truncate(custom["Arguments"], 48)
            rowItem := this._BaseItem("custom:" . StrLower(id), "custom", Strings.T("命令"),
                label, subtitle, keywords)
            rowItem["CustomId"] := id
            rowItem["CustomProgram"] := program
            rowItem["CustomArguments"] := custom["Arguments"]
            rowItem["CustomWorkingDir"] := custom["WorkingDir"]
            rowItem["CustomRunAsAdmin"] := custom["RunAsAdmin"]
            this._Push(items, byId, rowItem)
        }

        if this._ai.Enabled() {
            for action in this._ai.Actions() {
                promptPreview := RegExReplace(action["Prompt"], "\s+", " ")
                aiKeywords := [action["Id"], action["Label"], action["Prompt"], "AI"]
                for aliasWord in LauncherCatalog._AiAliases(action["Id"])
                    aiKeywords.Push(aliasWord)
                rowItem := this._BaseItem("ai:" . StrLower(action["Id"]), "ai", "AI",
                    action["Label"],
                    Strings.T("AI 动作") . " · " . TextUtil.Truncate(promptPreview, 72),
                    aiKeywords)
                rowItem["AiId"] := action["Id"]
                rowItem["Hint"] := action["Favorite"] ? "★" : ""
                this._Push(items, byId, rowItem)
            }
            assistantRow := this._BaseItem("ai:__assistant__", "ai", "AI",
                Strings.T("AI 小助手"), Strings.T("打开空白对话，直接提问"),
                ["assistant", "AI", Strings.T("小助手"), Strings.T("助手"), Strings.T("AI 小助手"),
                    "xzs", "xiaozhushou", "zs"])
            assistantRow["AiAssistant"] := true
            this._Push(items, byId, assistantRow)
            customRow := this._BaseItem("ai:__custom__", "ai", "AI",
                Strings.T("AI 临时提示词…"), Strings.T("打开动作菜单并输入自定义提示词"),
                ["prompt", "custom", "AI", Strings.T("提示词"), Strings.T("自定义"),
                    "tsc", "tishici", "lsss"])
            customRow["AiCustom"] := true
            this._Push(items, byId, customRow)
        }

        for managedEntry in this._managed.GetEntries() {
            state := managedEntry["State"]
            stateText := LauncherCatalog._ManagedState(state)
            if (state = "Disabled")
                continue
            action := "start"
            if (state = "Running" or state = "StartPending")
                action := "stop"
            else if (state = "StopPending")
                action := "openPanel"
            rowItem := this._BaseItem("managed:" . StrLower(managedEntry["Name"]), "managed",
                Strings.T("托管"), managedEntry["Name"],
                Strings.T("托管") . " · " . stateText . " · " . managedEntry["Detail"],
                [managedEntry["Name"], state, stateText, managedEntry["Detail"], "managed", Strings.T("托管")])
            rowItem["ManagedName"] := managedEntry["Name"]
            rowItem["ManagedAction"] := action
            rowItem["HasOpenUI"] := Trim(managedEntry["OpenUI"]) != ""
            this._Push(items, byId, rowItem)
        }

        for effective in this._keymap.EffectiveBindings(sourceExe) {
            action := effective.Binding
            if (action.Adapter.Name = "Palette")
                continue
            helpText := KeyHelpModel.Describe(action)
            if (helpText = "")
                helpText := action.Adapter.Name
            keyLabel := LauncherSearch.KeyLabel(effective.Key)
            keywordList := [effective.Key, keyLabel, action.Raw, action.Adapter.Name, helpText]
            for argValue in action.Args
                keywordList.Push("" . argValue)
            rowItem := this._BaseItem("key:" . StrLower(action.Section) . ":" . StrLower(action.Key),
                "keymap", Strings.T("键位"), helpText, action.Raw, keywordList)
            rowItem["Hint"] := keyLabel
            rowItem["BindingObject"] := action
            this._Push(items, byId, rowItem)
        }

        for index, pinId in this._pinIds {
            if byId.Has(pinId) {
                byId[pinId]["Pinned"] := true
                byId[pinId]["PinRank"] := index
            }
        }
        for index, recentId in this._recentIds {
            if byId.Has(recentId)
                byId[recentId]["RecentRank"] := index
        }

        return Map("Items", items, "ById", byId, "Windows", windowRows)
    }

    static Home(resultMap, pinIds, recentIds) {
        out := []
        seen := Map()
        byId := resultMap["ById"]
        for pinId in pinIds {
            if (byId.Has(pinId) and not seen.Has(pinId)) {
                seen[pinId] := true
                out.Push(byId[pinId])
            }
        }
        for recentId in recentIds {
            if (byId.Has(recentId) and not seen.Has(recentId)) {
                seen[recentId] := true
                out.Push(byId[recentId])
            }
        }
        for rowItem in resultMap["Windows"] {
            id := rowItem["Id"]
            if not seen.Has(id) {
                seen[id] := true
                out.Push(rowItem)
            }
        }
        return out
    }

    static HomeGroups(resultMap, pinIds, recentIds) {
        groups := []
        byId := resultMap["ById"]
        seen := Map()
        pinnedItems := []
        for pinId in pinIds {
            if (byId.Has(pinId) and not seen.Has(pinId)) {
                seen[pinId] := true
                pinnedItems.Push(byId[pinId])
            }
        }
        if (pinnedItems.Length > 0)
            groups.Push(Map("Key", "pinned", "Title", Strings.T("固定"), "Items", pinnedItems))
        recentItems := []
        for recentId in recentIds {
            if (byId.Has(recentId) and not seen.Has(recentId)) {
                seen[recentId] := true
                recentItems.Push(byId[recentId])
            }
        }
        if (recentItems.Length > 0)
            groups.Push(Map("Key", "recent", "Title", Strings.T("最近使用"), "Items", recentItems))
        if (pinnedItems.Length = 0 and recentItems.Length = 0) {
            suggestedItems := []
            for suggestedId in LauncherCatalog.SuggestedHomeIds() {
                if (byId.Has(suggestedId) and not seen.Has(suggestedId)) {
                    seen[suggestedId] := true
                    suggestedItems.Push(byId[suggestedId])
                }
            }
            if (suggestedItems.Length > 0)
                groups.Push(Map("Key", "suggested", "Title", Strings.T("常用命令"), "Items", suggestedItems))
        }
        windowItems := []
        for rowItem in resultMap["Windows"] {
            id := rowItem["Id"]
            if not seen.Has(id) {
                seen[id] := true
                windowItems.Push(rowItem)
            }
        }
        if (windowItems.Length > 0)
            groups.Push(Map("Key", "windows", "Title", Strings.T("已打开的窗口"), "Items", windowItems))
        return groups
    }

    static SuggestedHomeIds() {
        return ["cmd:settings", "cmd:diagnostics", "cmd:managedPanel", "cmd:about"]
    }

    static DirectItem(query) {
        q := Trim(query)
        if (q = "")
            return ""
        if RegExMatch(q, "i)^(https?://|www\.)\S+$") {
            url := RegExMatch(q, "i)^www\.") ? "https://" . q : q
            return Map("Id", "direct:url:" . StrLower(url), "Kind", "direct", "Badge", Strings.T("打开"),
                "Title", Strings.T("打开网址"), "Subtitle", url, "Keywords", [q, url],
                "Stable", false, "Pinned", false, "RecentRank", 0, "Hint", "",
                "DirectKind", "url", "OpenTarget", url)
        }
        if FileExist(q) {
            return Map("Id", "direct:path:" . StrLower(q), "Kind", "direct", "Badge", Strings.T("打开"),
                "Title", Strings.T("打开路径"), "Subtitle", q, "Keywords", [q],
                "Stable", false, "Pinned", false, "RecentRank", 0, "Hint", "",
                "DirectKind", "path", "OpenTarget", q)
        }
        return ""
    }

    static CommandSpecs() {
        return [
            Map("Id", "settings", "Title", Strings.T("Capslock2 设置…"),
                "Subtitle", Strings.T("修改 Capslock2 的配置"),
                "Keywords", ["settings", "config", "sz", "shezhi", Strings.T("设置"), Strings.T("配置")]),
            Map("Id", "keyHelp", "Title", Strings.T("键位速查…"),
                "Subtitle", Strings.T("查看当前应用的全部 Caps 键位"),
                "Keywords", ["keys", "shortcuts", "help", "cheatsheet", Strings.T("快捷键"),
                    Strings.T("键位速查"), Strings.T("速查")]),
            Map("Id", "diagnostics", "Title", Strings.T("Capslock2 诊断…"),
                "Subtitle", Strings.T("查看运行状态、配置警告和日志"),
                "Keywords", ["diagnostics", "doctor", "zd", "zhenduan", Strings.T("诊断"), Strings.T("日志")]),
            Map("Id", "managedPanel", "Title", Strings.T("后台托管面板…"),
                "Subtitle", Strings.T("查看并控制托管应用"),
                "Keywords", ["managed", "tg", "tuoguan", "gl", "guanli", Strings.T("托管"), Strings.T("后台"), "panel"]),
            Map("Id", "configFolder", "Title", Strings.T("打开配置文件夹"),
                "Subtitle", Strings.T("打开 Settings.ini 所在目录"),
                "Keywords", ["config", "folder", "pz", "peizhi", Strings.T("配置"), Strings.T("文件夹")]),
            Map("Id", "scriptFolder", "Title", Strings.T("打开脚本文件夹"),
                "Subtitle", Strings.T("打开 Capslock2 程序目录"),
                "Keywords", ["script", "folder", "jb", "jiaoben", Strings.T("脚本"), Strings.T("文件夹")]),
            Map("Id", "errorLog", "Title", Strings.T("打开错误日志"),
                "Subtitle", Strings.T("查看 Capslock2 错误日志"),
                "Keywords", ["log", "error", "rz", "rizhi", Strings.T("日志"), Strings.T("错误")]),
            Map("Id", "toggleFullScreen", "Title", Strings.T("切换全屏时禁用"),
                "Subtitle", Strings.T("全屏应用中是否禁用 Caps 层"),
                "Keywords", ["fullscreen", "qp", "quanping", Strings.T("全屏"), Strings.T("游戏"), Strings.T("禁用")]),
            Map("Id", "toggleStartup", "Title", Strings.T("切换开机启动"),
                "Subtitle", Strings.T("是否随 Windows 启动"),
                "Keywords", ["startup", "login", "kj", "kaiji", Strings.T("开机"), Strings.T("启动")]),
            Map("Id", "about", "Title", Strings.T("关于 Capslock2…"),
                "Subtitle", Strings.T("版本和项目信息"),
                "Keywords", ["about", "version", "gy", "guanyu", Strings.T("关于"), Strings.T("版本")]),
            Map("Id", "resetLauncherPosition", "Title", Strings.T("恢复启动器居中"),
                "Subtitle", Strings.T("清除记住的窗口位置，下次从屏幕中央打开"),
                "Keywords", ["launcher", "position", "center", "reset", "jz", "juzhong",
                    Strings.T("启动器"), Strings.T("居中"), Strings.T("位置")]),
            Map("Id", "clearClipboardHistory", "Title", Strings.T("清空剪贴板历史"),
                "Subtitle", Strings.T("删除未收藏的剪贴板历史（收藏保留）"),
                "Keywords", ["clipboard", "history", "clear", "cb", "qljtb", "qingkong",
                    Strings.T("剪贴板"), Strings.T("清空")]),
            Map("Id", "rebuildFileIndex", "Title", Strings.T("重建文件索引"),
                "Subtitle", Strings.T("清空文件索引并在后台重新扫描配置的目录"),
                "Keywords", ["file", "index", "rebuild", "refresh", "cjwj", "chongjian", "suoyin"]),
            Map("Id", "toggleClipboardHistoryPause", "Title", Strings.T("暂停/恢复剪贴板记录"),
                "Subtitle", Strings.T("暂停只在本次运行有效；已有历史仍可搜索"),
                "Keywords", ["clipboard", "pause", "resume", "ztjtb", "zanting", "huifu"]),
            Map("Id", "reload", "Title", Strings.T("重载配置"),
                "Subtitle", Strings.T("重新读取 Settings.ini"),
                "Keywords", ["reload", "config", "cz", "chongzai", Strings.T("重载"), Strings.T("刷新")]),
            Map("Id", "reloadScript", "Title", Strings.T("重载脚本（重启）"),
                "Subtitle", Strings.T("重启 Capslock2 并加载代码改动"),
                "Keywords", ["reload", "restart", "script", "cq", "chongqi", Strings.T("重启"), Strings.T("重载")]),
            Map("Id", "toggleSuspend", "Title", Strings.T("暂停 Capslock2"),
                "Subtitle", Strings.T("暂时停用或恢复 Capslock2"),
                "Keywords", ["suspend", "resume", "zt", "zanting", "hf", "huifu", Strings.T("暂停"), Strings.T("恢复"), Strings.T("禁用")])
        ]
    }

    static _ManagedState(state) {
        switch state {
            case "Running": return Strings.T("运行中")
            case "Stopped": return Strings.T("已停止")
            case "StartPending": return Strings.T("启动中")
            case "StopPending": return Strings.T("停止中")
            case "Error": return Strings.T("错误")
            case "Disabled": return Strings.T("已禁用")
            case "Unknown": return Strings.T("未知")
        }
        return state
    }

    static _AiAliases(id) {
        switch StrLower(id) {
            case "translate": return ["fy", "fanyi"]
            case "translateen": return ["ycxw", "yicheng"]
            case "explain": return ["js", "jieshi"]
            case "summarize": return ["zj", "zongjie"]
            case "polish": return ["rs", "runse"]
            case "reply": return ["hf", "huifu"]
            case "review": return ["sc", "shencha"]
        }
        return []
    }

    static DecodeIds(raw) {
        ids := []
        if (Trim(raw) = "")
            return ids
        parsed := Json.Parse(raw)
        if not parsed.Ok or not IsObject(parsed.Value) or not (parsed.Value is Array)
            return ids
        seen := Map()
        for value in parsed.Value {
            if not (value is String)
                continue
            value := Trim(value)
            lower := StrLower(value)
            if (value = "" or seen.Has(lower))
                continue
            seen[lower] := true
            ids.Push(value)
        }
        return ids
    }

    static EncodeIds(ids) {
        trimmed := []
        for value in ids
            trimmed.Push("" . value)
        return Json.Stringify(trimmed)
    }

    _BaseItem(id, kind, badge, title, subtitle, keywords) {
        copied := []
        for value in keywords {
            if (value != "")
                copied.Push("" . value)
        }
        return Map(
            "Id", id,
            "Kind", kind,
            "Badge", badge,
            "Title", title,
            "Subtitle", subtitle,
            "Keywords", copied,
            "Stable", true,
            "Pinned", false,
            "PinRank", 0,
            "RecentRank", 0,
            "Hint", ""
        )
    }

    _Push(items, byId, rowItem) {
        if byId.Has(rowItem["Id"])
            return
        byId[rowItem["Id"]] := rowItem
        items.Push(rowItem)
    }

    static _AddKeyword(rowItem, keyword) {
        keyword := Trim("" . keyword)
        if (keyword = "")
            return
        lower := StrLower(keyword)
        for value in rowItem["Keywords"] {
            if (StrLower(value) = lower)
                return
        }
        rowItem["Keywords"].Push(keyword)
    }

    static _Stem(fileName) {
        return RegExReplace(fileName, "i)\.[^.]+$", "")
    }

    static _BaseName(pathValue) {
        SplitPath(pathValue, &name)
        return name
    }

    static _IsHostExe(pathValue) {
        baseName := StrLower(LauncherCatalog._BaseName(pathValue))
        return baseName = "explorer.exe" or baseName = "cmd.exe" or baseName = "rundll32.exe"
    }
}
