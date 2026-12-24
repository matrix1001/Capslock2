#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class ExtrasTestReporter {
    Warnings := []
    Warn(msg, context := "") {
        this.Warnings.Push(msg)
    }
}

class ExtrasTestApp {
    config := ""
    reporter := ""
    __New(config, reporter) {
        this.config := config
        this.reporter := reporter
    }
}

TestLauncherExtras()
TestLauncherExtras() {
    Assert.Begin()
    Strings.Init("zh")

    ; Snippet decoding, aliases and placeholders.
    Assert.Equal(LauncherSnippets.Decode("line1\nline2\tend\\"), "line1`nline2`tend\", "snippet escapes decode")
    snippetRoundTrip := "line1`nline2`tend\"
    Assert.Equal(LauncherSnippets.Decode(LauncherSnippets.Encode(snippetRoundTrip)), snippetRoundTrip,
        "snippet text survives encode/decode round trip")
    terms := LauncherSnippets.AliasTerms("mail, email；work")
    Assert.Equal(terms.Length, 3, "aliases split on ASCII and fullwidth separators")
    Assert.Equal(terms[1], "mail", "first alias")
    Assert.Equal(terms[3], "work", "last alias")
    Assert.True(RegExMatch(LauncherSnippets.Expand("{{date}}"), "^\d{4}-\d{2}-\d{2}$"),
        "date placeholder expands")
    Assert.True(RegExMatch(LauncherSnippets.Expand("{{time}}"), "^\d{2}:\d{2}$"),
        "time placeholder expands")
    Assert.True(RegExMatch(LauncherSnippets.Expand("{{date:yyyy}}"), "^\d{4}$"),
        "custom date format expands")
    Assert.True(RegExMatch(LauncherSnippets.Expand("{{time:HH:mm:ss}}"), "^\d{2}:\d{2}:\d{2}$"),
        "custom time format expands")
    Assert.True(RegExMatch(LauncherSnippets.Expand("{{datetime:yyyy-MM-dd HH:mm}}"),
        "^\d{4}-\d{2}-\d{2} \d{2}:\d{2}$"), "datetime format expands")
    Assert.Equal(LauncherSnippets.Expand("{{unknown}} {{clipboard:raw}}"), "{{unknown}} {{clipboard:raw}}",
        "unknown or malformed placeholders stay literal")

    haveClip := false
    oldClip := ""
    try {
        oldClip := ClipboardAll()
        haveClip := true
    }
    try {
        A_Clipboard := "CLIP-ONE"
        Assert.Equal(LauncherSnippets.Expand("a{{clipboard}}b"), "aCLIP-ONEb",
            "clipboard placeholder expands")
        Assert.Equal(LauncherActions.ExpandArguments("pre {{clipboard}} post"), "pre CLIP-ONE post",
            "custom command arguments expand clipboard")
        A_Clipboard := "{{date}}"
        Assert.Equal(LauncherSnippets.Expand("x{{clipboard}}y"), "x{{date}}y",
            "placeholder output is not expanded again")
        Assert.Equal(LauncherActions.ExpandArguments("x {{clipboard}} y"), "x {{date}} y",
            "custom command arguments are expanded only once")
    } finally {
        if haveClip
            ClipboardService.Restore(oldClip, 3)
    }

    ; ConfigStore exposes dynamic [Snippet.*] sections.
    tmpDir := A_Temp . "\capslock2-launcher-extras-test-" . Random(100000, 999999)
    DirCreate(tmpDir)
    tmpDir := LongTestPath(tmpDir)
    cfg := ConfigStore({Path: tmpDir . "\Settings.ini", Explicit: true}, NullReporter())
    cfg.Load()
    cfg.Replace("Snippet.Mail", Map("Label", "我的邮箱", "Alias", "mail, email",
        "Text", "first\nsecond", "Enabled", "1"))
    cfg.Replace("Snippet.Disabled", Map("Label", "禁用片段", "Text", "hidden", "Enabled", "0"))
    snips := cfg.GetSnippets()
    Assert.Equal(snips.Length, 2, "dynamic snippet sections are parsed")
    mailSnip := ""
    for snip in snips {
        if (snip["Id"] = "Mail")
            mailSnip := snip
    }
    Assert.True(IsObject(mailSnip), "snippet id comes from the section suffix")
    if IsObject(mailSnip) {
        Assert.Equal(mailSnip["Label"], "我的邮箱", "snippet label")
        Assert.Equal(mailSnip["Alias"], "mail, email", "snippet aliases")
        Assert.Equal(mailSnip["Text"], "first\nsecond", "snippet raw text keeps escapes")
        Assert.True(mailSnip["Enabled"], "enabled snippet")
    }
    saved := cfg.Save()
    Assert.True(saved.Ok, "config with snippet sections saves")
    Assert.True(IsObject(LauncherActions.FindSnippet(cfg, "mail")), "snippet helper finds by id case-insensitively")
    shortcutReporter := ExtrasTestReporter()
    shortcutAdapters := BuiltinAdapters(ExtrasTestApp(cfg, shortcutReporter))
    shortcutAdapters.Snippet(["missing"])
    Assert.True(shortcutReporter.Warnings.Length = 1 and InStr(shortcutReporter.Warnings[1], "missing") > 0,
        "missing snippet shortcut reports the id")
    shortcutAdapters.Snippet(["disabled"])
    Assert.True(shortcutReporter.Warnings.Length = 2 and InStr(shortcutReporter.Warnings[2], "disabled") > 0,
        "disabled snippet shortcut is rejected")

    ; Dynamic [LauncherCommand.*] sections parse and survive save/reload.
    cfg.Replace("LauncherCommand.OpenDocs", Map(
        "Label", "打开文档", "Alias", "docs,doc", "Program", "notepad.exe",
        "Arguments", "C:\tmp\doc.txt", "WorkingDir", tmpDir,
        "RunAsAdmin", "1", "Enabled", "1"))
    cfg.Replace("LauncherCommand.Off", Map(
        "Label", "关闭命令", "Program", "calc.exe", "Enabled", "0"))
    commands := cfg.GetCustomCommands()
    Assert.Equal(commands.Length, 2, "dynamic custom-command sections are parsed")
    openCmd := ""
    offCmd := ""
    for custom in commands {
        if (custom["Id"] = "OpenDocs")
            openCmd := custom
        else if (custom["Id"] = "Off")
            offCmd := custom
    }
    Assert.True(IsObject(openCmd), "custom command id comes from the section suffix")
    if IsObject(openCmd) {
        Assert.Equal(openCmd["Label"], "打开文档", "custom command label")
        Assert.Equal(openCmd["Program"], "notepad.exe", "custom command program")
        Assert.Equal(openCmd["Arguments"], "C:\tmp\doc.txt", "custom command arguments")
        Assert.Equal(openCmd["WorkingDir"], tmpDir, "custom command working directory")
        Assert.True(openCmd["RunAsAdmin"], "custom command RunAsAdmin flag")
        Assert.True(openCmd["Enabled"], "enabled custom command")
    }
    if IsObject(offCmd)
        Assert.False(offCmd["Enabled"], "disabled custom command keeps its flag")
    savedCommands := cfg.Save()
    Assert.True(savedCommands.Ok, "config with custom-command sections saves")
    reloadedCfg := ConfigStore({Path: tmpDir . "\Settings.ini", Explicit: true}, NullReporter())
    reloadedCfg.Load()
    reloadedCommands := reloadedCfg.GetCustomCommands()
    Assert.Equal(reloadedCommands.Length, 2, "custom-command sections survive save/reload")
    reloadedOpen := ""
    for custom in reloadedCommands {
        if (custom["Id"] = "OpenDocs")
            reloadedOpen := custom
    }
    Assert.True(IsObject(reloadedOpen) and reloadedOpen["RunAsAdmin"],
        "custom-command flags survive save/reload")
    Assert.True(IsObject(LauncherActions.FindCustomCommand(cfg, "opendocs")),
        "custom-command helper finds by id case-insensitively")
    shortcutAdapters.LauncherCommand(["missing"])
    Assert.True(shortcutReporter.Warnings.Length = 3 and InStr(shortcutReporter.Warnings[3], "missing") > 0,
        "missing custom-command shortcut reports the id")
    shortcutAdapters.LauncherCommand(["off"])
    Assert.True(shortcutReporter.Warnings.Length = 4 and InStr(shortcutReporter.Warnings[4], "off") > 0,
        "disabled custom-command shortcut is rejected")
    Assert.Equal(LauncherActions.BuildTarget("notepad.exe", "C:\a b.txt", false),
        '"notepad.exe" C:\a b.txt', "custom command target appends arguments verbatim")
    Assert.Equal(LauncherActions.BuildTarget("notepad.exe", "", true),
        '*RunAs "notepad.exe"', "custom command target supports RunAs")

    ; File-name index: names and paths only, hidden items skipped, refreshable.
    filesRoot := tmpDir . "\files"
    subDir := filesRoot . "\sub"
    spaceDir := filesRoot . "\with space"
    DirCreate(subDir)
    DirCreate(spaceDir)
    FileAppend("alpha", filesRoot . "\report.txt", "UTF-8")
    FileAppend("beta", subDir . "\report-2024.txt", "UTF-8")
    FileAppend("gamma", subDir . "\notes.md", "UTF-8")
    FileAppend("delta", spaceDir . "\deep-note.txt", "UTF-8")
    FileAppend("marker-content", filesRoot . "\plain.txt", "UTF-8")
    hiddenPath := subDir . "\hidden-secret.txt"
    FileAppend("hidden", hiddenPath, "UTF-8")
    FileSetAttrib("+H", hiddenPath)
    excludedNameDir := filesRoot . "\node_modules"
    excludedPathDir := filesRoot . "\skipme"
    DirCreate(excludedNameDir)
    DirCreate(excludedPathDir)
    FileAppend("excluded by name", excludedNameDir . "\excluded-by-name.txt", "UTF-8")
    FileAppend("excluded by path", excludedPathDir . "\excluded-by-path.txt", "UTF-8")
    cfg.Set("FileSearch", "Dirs", filesRoot)
    cfg.Set("FileSearch", "Exclude", "node_modules;" . excludedPathDir)
    index := LauncherFileIndex(cfg, "", NullReporter())
    index.Warm()
    Assert.Equal(index.State(), "ready", "file index completes synchronously without tasks")
    Assert.True(index.EntryCount() >= 4, "visible files and folders are indexed")
    Assert.True(index.LastReadyText() != "", "file index exposes its last completion time")
    Assert.Equal(index.PendingCount(), 0, "completed index has no pending entries")
    Assert.Equal(index.SearchItems("excluded-by-name").Length, 0, "excluded directory names skip their subtree")
    Assert.Equal(index.SearchItems("node_modules").Length, 0, "excluded directory itself is not indexed")
    Assert.Equal(index.SearchItems("excluded-by-path").Length, 0, "excluded path prefixes skip their subtree")
    hits := index.SearchItems("report")
    Assert.Equal(hits.Length, 2, "filename search finds both reports")
    Assert.Equal(hits[1]["Kind"], "file", "file result kind")
    Assert.Equal(hits[1]["Title"], "report.txt", "shorter exact-prefix file ranks first")
    Assert.Equal(hits[1]["Badge"], "文件", "file badge")
    Assert.True(hits[1]["FullPath"] = filesRoot . "\report.txt", "result keeps the full path")
    Assert.Equal(index.SearchItems("report-2024")[1]["Title"], "report-2024.txt",
        "filename substring search")
    dirHits := index.SearchItems("sub")
    Assert.True(dirHits.Length > 0, "folder names are searchable")
    Assert.True(dirHits[1]["IsDir"], "folder result is marked")
    Assert.Equal(dirHits[1]["Badge"], "文件夹", "folder badge")
    Assert.Equal(index.SearchItems("secret").Length, 0, "hidden files are skipped")
    Assert.Equal(index.SearchItems("marker-content").Length, 0, "file content is not indexed")
    parsedFilters := LauncherSearch.ParseFileQuery("ext:pdf,docx in:" . Chr(34) . "with space" . Chr(34) . " report")
    Assert.Equal(parsedFilters.Exts.Length, 2, "extension filter parses a comma list")
    Assert.Equal(parsedFilters.Exts[2], "docx", "extension filter entries are normalized")
    Assert.Equal(parsedFilters.InPaths[1], "with space", "quoted path filter keeps spaces")
    Assert.Equal(parsedFilters.Text, "report", "filter words are removed from the remaining query")
    Assert.False(LauncherSearch.ParseFileQuery("plain report").HasFilters,
        "ordinary words are not file filters")
    txtHits := index.SearchItems("ext:txt report")
    Assert.Equal(txtHits.Length, 2, "extension filter narrows keyword matches")
    Assert.Equal(index.SearchItems("ext:md report").Length, 0, "extension filter excludes other types")
    Assert.Equal(index.SearchItems("in:sub report")[1]["Title"], "report-2024.txt",
        "path filter narrows keywords to a folder")
    mdHits := index.SearchItems("in:sub ext:md")
    Assert.Equal(mdHits.Length, 1, "filter-only query lists matching files")
    Assert.Equal(mdHits[1]["Title"], "notes.md", "filter-only query resolves the expected file")
    Assert.Equal(index.SearchItems("in:" . Chr(34) . "with space" . Chr(34) . " deep")[1]["Title"], "deep-note.txt",
        "quoted path filters can contain spaces")
    Assert.True(LauncherFileIndex._PathMatchesPart("C:\Users\me\Downloads\report.txt", "Downloads"),
        "in: matches a path segment")
    Assert.False(LauncherFileIndex._PathMatchesPart("C:\Users\me\Downloads-old\report.txt", "Downloads"),
        "in: does not match a longer folder name")
    Assert.True(LauncherFileIndex._PathMatchesPart("C:\Users\me\with space\deep-note.txt", "with space"),
        "in: matches a segment containing spaces")
    allTxt := index.SearchItems("ext:txt")
    Assert.True(allTxt.Length >= 4, "extension-only query lists matching text files")
    Assert.True(allTxt[1].Has("IconPath") and allTxt[1]["IconPath"] != "", "file rows carry a shell icon path")
    recentHits := index.SearchFiltered(LauncherSearch.ParseFileQuery("ext:txt report"), 24,
        [subDir . "\report-2024.txt"])
    Assert.Equal(recentHits[1]["Title"], "report-2024.txt", "recently opened file ranks before other matches")
    Assert.True(LauncherUi._ExtractFileIcon(filesRoot . "\report.txt", 16) != 0,
        "Windows shell icon extraction works for a file")

    FileAppend("later", filesRoot . "\later-found.txt", "UTF-8")
    index.Refresh()
    Assert.Equal(index.State(), "ready", "forced refresh completes synchronously without tasks")
    Assert.Equal(index.SearchItems("later-found")[1]["Title"], "later-found.txt", "refresh sees new files")
    asyncTasks := TaskHost((msg) => true)
    asyncIndex := LauncherFileIndex(cfg, asyncTasks, NullReporter())
    asyncIndex.Warm()
    waitTicks := 0
    while (asyncIndex.State() = "scanning" and waitTicks < 2000) {
        Sleep(5)
        waitTicks += 1
    }
    Assert.Equal(asyncIndex.State(), "ready", "task-driven file index completes")
    oldCount := asyncIndex.EntryCount()
    FileAppend("during-rebuild", filesRoot . "\during-rebuild.txt", "UTF-8")
    asyncIndex.Refresh()
    Assert.Equal(asyncIndex.State(), "scanning", "refresh enters the scanning state")
    Assert.Equal(asyncIndex.EntryCount(), oldCount, "previous index snapshot survives while rebuilding")
    Assert.True(asyncIndex.SearchItems("report").Length > 0, "previous snapshot is searchable while rebuilding")
    waitTicks := 0
    while (asyncIndex.State() = "scanning" and waitTicks < 2000) {
        Sleep(5)
        waitTicks += 1
    }
    Assert.Equal(asyncIndex.SearchItems("during-rebuild")[1]["Title"], "during-rebuild.txt",
        "rebuilt index includes files added before the refresh")
    cfg.Set("FileSearch", "Enabled", 0)
    Assert.Equal(index.SearchItems("report").Length, 0, "disabled file search returns nothing")

    ; Clipboard history: dedupe/move-to-top, limit, persistence, remove/clear,
    ; and OnClipboardChange filtering/suppression.
    cfg.Set("ClipboardHistory", "Limit", 5)
    clipPath := tmpDir . "\clipboard-history.json"
    history := ClipboardHistory(cfg, NullReporter(), clipPath, false)
    Assert.Equal(history.Count(), 0, "clipboard history starts empty")
    Assert.True(history.RecordText("alpha"), "first clipboard text is recorded")
    Assert.Equal(history.SearchItems("alpha")[1]["ClipText"], "alpha", "clipboard text is searchable")
    Assert.Equal(history.SearchItems("alpha")[1]["Kind"], "clip", "clipboard item kind")
    Assert.True(history.RecordText("beta"), "second clipboard text is recorded")
    Assert.Equal(history.SearchItems("剪贴板")[1]["ClipText"], "beta", "clipboard keyword lists newest first")
    history.RecordText("alpha")
    Assert.Equal(history.Count(), 2, "duplicate text is not stored twice")
    Assert.Equal(history.SearchItems("剪贴板")[1]["ClipText"], "alpha", "duplicate text moves to the top")
    for value in ["one", "two", "three", "four"]
        history.RecordText(value)
    Assert.Equal(history.Count(), 5, "history is capped by the configured limit")
    Assert.Equal(history.SearchItems("beta").Length, 0, "oldest entries are evicted")
    reloaded := ClipboardHistory(cfg, NullReporter(), clipPath, false)
    Assert.Equal(reloaded.Count(), 5, "clipboard history persists across instances")
    Assert.Equal(reloaded.SearchItems("alpha")[1]["ClipText"], "alpha", "persisted item is searchable")
    Assert.True(history.Remove("one"), "single clipboard entry can be removed")
    Assert.Equal(history.Count(), 4, "remove updates the item count")
    Assert.Equal(ClipboardHistory(cfg, NullReporter(), clipPath, false).Count(), 4, "remove persists")
    history.Clear()
    Assert.Equal(ClipboardHistory(cfg, NullReporter(), clipPath, false).Count(), 0, "clear persists")

    hadClip := false
    priorClip := ""
    try {
        priorClip := ClipboardAll()
        hadClip := true
    }
    try {
        ClipboardService.SuppressHistory(0)
        A_Clipboard := "clip-event-text"
        history._OnClipboardChange(1)
        Assert.Equal(history.Count(), 1, "text clipboard change is recorded")
        A_Clipboard := "clip-event-nontext"
        history._OnClipboardChange(2)
        Assert.Equal(history.Count(), 1, "non-text clipboard change is ignored")
        A_Clipboard := "clip-event-excluded"
        AddClipboardFormatDword("ExcludeClipboardContentFromMonitorProcessing", 0)
        history._OnClipboardChange(1)
        Assert.Equal(history.Count(), 1, "Windows-excluded clipboard content is not recorded")
        A_Clipboard := "clip-event-noinclude"
        AddClipboardFormatDword("CanIncludeInClipboardHistory", 0)
        history._OnClipboardChange(1)
        Assert.Equal(history.Count(), 1, "CanIncludeInClipboardHistory=0 is not recorded")
        A_Clipboard := "clip-event-include"
        AddClipboardFormatDword("CanIncludeInClipboardHistory", 1)
        history._OnClipboardChange(1)
        Assert.Equal(history.Count(), 2, "explicit CanIncludeInClipboardHistory=1 is recorded")
        history.Remove("clip-event-include")
        ClipboardService.SuppressHistory(1000)
        A_Clipboard := "clip-event-suppressed"
        history._OnClipboardChange(1)
        Assert.Equal(history.Count(), 1, "suppressed clipboard changes are ignored")
        ClipboardService.SuppressHistory(0)
    } finally {
        if hadClip
            ClipboardService.Restore(priorClip, 3)
    }

    history.Pause()
    Assert.True(history.Paused(), "clipboard history can pause for this run")
    Assert.False(history.RecordText("blocked-by-pause"), "paused clipboard history stops recording")
    Assert.Equal(history.Count(), 1, "paused recording leaves the history intact")
    Assert.Equal(history.SearchItems("clip-event-text")[1]["ClipText"], "clip-event-text",
        "existing history remains searchable while paused")
    Assert.False(history.TogglePause(), "toggle resumes clipboard recording")
    Assert.False(history.Paused(), "clipboard history pause is cleared")
    Assert.True(history.RecordText("after-resume"), "clipboard history records again after resume")
    history.Clear()

    ; Favorites are stored separately from ordinary history: they do not use
    ; the normal limit and survive Clear, with an automatic migration from the
    ; old top-level array file format.
    Assert.True(history.RecordText("fav-one"), "clipboard favorite candidate is recorded")
    Assert.True(history.Favorite("fav-one"), "clipboard entry can be favorited")
    Assert.Equal(history.Count(), 0, "favoriting moves an entry out of ordinary history")
    Assert.Equal(history.FavoriteCount(), 1, "favorite count updates")
    Assert.True(history.IsFavorite("fav-one"), "favorite lookup is exact")
    Assert.True(history.RecordText("normal-after-fav"), "ordinary history still records")
    Assert.True(history.RecordText("fav-one"), "copying an existing favorite succeeds")
    Assert.Equal(history.Count(), 1, "copying a favorite does not duplicate ordinary history")
    favItem := history.SearchItems("fav-one")[1]
    Assert.True(favItem["Favorite"], "search result from favorites is marked")
    Assert.Equal(favItem["Badge"], "收藏", "favorite result uses the favorite badge")
    favWithoutFlag := favItem.Clone()
    favWithoutFlag["Favorite"] := false
    Assert.True(LauncherSearch.ScoreItem(favItem, "fav-one") > LauncherSearch.ScoreItem(favWithoutFlag, "fav-one"),
        "favorites get a search score boost")
    for value in ["n1", "n2", "n3", "n4", "n5"]
        history.RecordText(value)
    Assert.Equal(history.Count(), 5, "ordinary history is still capped by Limit")
    Assert.Equal(history.FavoriteCount(), 1, "favorites do not count against the ordinary limit")
    reopenedFav := ClipboardHistory(cfg, NullReporter(), clipPath, false)
    Assert.Equal(reopenedFav.FavoriteCount(), 1, "favorites persist across instances")
    Assert.True(reopenedFav.IsFavorite("fav-one"), "persisted favorite is found")
    history.Clear()
    Assert.Equal(history.Count(), 0, "clear removes ordinary history")
    Assert.Equal(history.FavoriteCount(), 1, "clear keeps favorites")
    Assert.Equal(ClipboardHistory(cfg, NullReporter(), clipPath, false).FavoriteCount(), 1,
        "favorites survive clear on disk")
    Assert.True(history.Unfavorite("fav-one"), "favorite can be removed")
    Assert.Equal(history.FavoriteCount(), 0, "unfavorite updates the favorite count")
    Assert.False(history.SearchItems("fav-one")[1]["Favorite"], "unfavorited entry returns to ordinary history")
    history.Favorite("fav-one")
    history.ClearFavorites()
    Assert.Equal(history.FavoriteCount(), 0, "clear favorites empties only the favorite list")
    FileDelete(clipPath)
    FileAppend('["legacy-a","legacy-b"]', clipPath, "UTF-8-RAW")
    legacy := ClipboardHistory(cfg, NullReporter(), clipPath, false)
    Assert.Equal(legacy.Count(), 2, "old clipboard array format loads")
    Assert.Equal(legacy.FavoriteCount(), 0, "old format starts without favorites")
    legacy.Favorite("legacy-a")
    migrated := ClipboardHistory(cfg, NullReporter(), clipPath, false)
    Assert.Equal(migrated.Count(), 1, "migrated history keeps the ordinary entry")
    Assert.Equal(migrated.FavoriteCount(), 1, "migrated history persists the favorite")

    FileSetAttrib("-H", hiddenPath)
    try DirDelete(tmpDir, true)
    Assert.Done()
}

LongTestPath(path) {
    ; GitHub's Windows runner exposes TEMP through an 8.3 short name. File
    ; enumeration returns the long form, so tests compare paths in long form.
    capacity := 32768
    buf := Buffer(capacity * 2, 0)
    length := DllCall("kernel32\GetLongPathNameW", "Str", path, "Ptr", buf.Ptr,
        "UInt", capacity, "UInt")
    if (length = 0 or length >= capacity)
        return path
    return StrGet(buf, "UTF-16")
}

AddClipboardFormatDword(name, value) {
    opened := false
    loop 20 {
        if DllCall("user32\OpenClipboard", "Ptr", 0) {
            opened := true
            break
        }
        Sleep(15)
    }
    if not opened
        throw Error("OpenClipboard failed")
    try {
        clipFormat := DllCall("user32\RegisterClipboardFormatW", "WStr", name, "UInt")
        memory := DllCall("kernel32\GlobalAlloc", "UInt", 0x2, "UPtr", 4, "Ptr")
        pointer := DllCall("kernel32\GlobalLock", "Ptr", memory, "Ptr")
        NumPut("UInt", value, pointer, 0)
        DllCall("kernel32\GlobalUnlock", "Ptr", memory)
        if not DllCall("user32\SetClipboardData", "UInt", clipFormat, "Ptr", memory, "Ptr") {
            DllCall("kernel32\GlobalFree", "Ptr", memory)
            throw Error("SetClipboardData failed")
        }
    } finally {
        DllCall("user32\CloseClipboard")
    }
}
