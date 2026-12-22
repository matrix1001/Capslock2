#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
; Developer-only local benchmark. It starts a hermetic App (no global hotkeys,
; tray notifications or user config), measures hidden launcher work and a
; small file-index rebuild, then deletes its own temp files. No network or
; product telemetry is involved. Run through tools\performance-baseline.ps1.
#Include ..\tests\lib\harness.ahk
#Include ..\lib\bootstrap.ahk
#Include ..\tests\lib\app-test-doubles.ahk

RunPerformanceBaseline()

RunPerformanceBaseline() {
    A_IconHidden := true
    workDir := A_Temp . "\capslock2-perf-" . Random(100000, 999999)
    fixtureDir := workDir . "\perf-files"
    DirCreate(fixtureDir)
    configPath := workDir . "\Settings.ini"
    FileAppend("[Basic]`nStartUp=0`nAdmin=0`nSettingMonitor=0`nScriptMonitor=0`nPanicHotkey=`nTheme=dark`n[FileSearch]`nEnabled=0`n[ClipboardHistory]`nEnabled=0`n[AI]`nEnabled=0`n[Keymap]`nh=Send({Blind}{Left})`n", configPath, "UTF-8-RAW")

    capture := CaptureReporter()
    started := QpcMs()
    instance := App(true, false, {Reporter: capture, Hotkeys: RecordingHotkeyBinder(capture), DataDir: workDir})
    instance.Start(configPath)
    InstallHarnessErrorHandler()
    startupMs := QpcMs() - started
    if capture.Errors.Length > 0
        throw Error("startup error: " . capture.Errors[1])

    appsVersionBefore := LauncherUi._appsVersion
    showStart := QpcMs()
    instance.ShowLauncher(true)
    launcherShowMs := QpcMs() - showStart
    ; With no memory or disk snapshot, Show now returns immediately with local
    ; entries and lets the first app scan run after the frame. Measure that
    ; second phase separately rather than presenting first paint as full
    ; app-search readiness.
    appsDeadline := A_TickCount + 15000
    while (LauncherUi._appsVersion = appsVersionBefore and A_TickCount < appsDeadline)
        Sleep(10)
    launcherAppsReadyMs := QpcMs() - showStart
    ui := instance.launcher
    Sleep(80)
    ui._RefreshResults()
    Sleep(20)

    queryTimes := []
    queries := ["s", "se", "set", "sett", "setti", "settings", "c", "ca", "cal", "calc", "clip", "tr"]
    loop 3 {
        for query in queries {
            ui._edit.Value := query
            queryStart := QpcMs()
            ui._RefreshResults()
            queryTimes.Push(QpcMs() - queryStart)
        }
    }
    medianQueryMs := Median(queryTimes)
    p95QueryMs := Percentile(queryTimes, 0.95)
    try ui._Close(false)

    ; Simulate a new process: drop the in-memory scan and let the disk snapshot
    ; populate the catalog. The OS file cache is warm, so this is the most
    ; favourable case for the persistence layer.
    LauncherUi._apps := []
    LauncherUi._appsTick := 0
    cachedStart := QpcMs()
    instance.ShowLauncher(true)
    cachedShowMs := QpcMs() - cachedStart
    cachedAppCount := LauncherUi._apps.Length
    cachedCatalogCount := instance.launcher._catalogMap["Items"].Length
    instance.launcher._Close(false)

    ; Settings UI construction and page switching (hidden). This includes
    ; complete control creation and the first page layout, but not a visible
    ; screen paint.
    ConfigCompare.ExampleOverride := A_ScriptDir . "\..\Settings.ini.example"
    settingsStart := QpcMs()
    settingsUi := SettingsGui(SettingsModel(instance.config, instance.registry, instance.window),
        instance.commands, capture, instance.input, instance.tasks, instance.hotkeys,
        instance.ai, instance.fileIndex, instance.clipboardHistory)
    settingsUi.Show(true)
    settingsOpenMs := QpcMs() - settingsStart
    settingsPageFirstOpenTimes := []
    slowestPageIndex := 0
    slowestPageMs := -1
    for pageIndex in [2, 3, 4, 5, 6, 7, 8] {
        pageStart := QpcMs()
        settingsUi._SelectPage(pageIndex)
        elapsedPage := QpcMs() - pageStart
        settingsPageFirstOpenTimes.Push(elapsedPage)
        if (elapsedPage > slowestPageMs) {
            slowestPageMs := elapsedPage
            slowestPageIndex := pageIndex
        }
    }
    settingsPageTimes := []
    loop 2 {
        for pageIndex in [2, 3, 4, 5, 6, 7, 8, 1] {
            pageStart := QpcMs()
            settingsUi._SelectPage(pageIndex)
            settingsPageTimes.Push(QpcMs() - pageStart)
        }
    }
    settingsUi._SelectPage(7)
    launcherSubpageTimes := []
    loop 2 {
        for subpageIndex in [2, 3, 4, 1] {
            settingsUi._launcherSectionSelect.Value := subpageIndex
            subpageStart := QpcMs()
            settingsUi._ShowLauncherSection(subpageIndex)
            launcherSubpageTimes.Push(QpcMs() - subpageStart)
        }
    }
    settingsUi._Destroy()
    ConfigCompare.ExampleOverride := ""

    ; Internal keymap work only: lookup of an existing binding plus invocation
    ; of a harmless registered adapter. Physical InputHook latency and first
    ; paint are deliberately outside this automated probe.
    lookupTimes := []
    actionTimes := []
    instance.registry.Register("BenchmarkNoop", (*) => 0, 0, 0, "", "Benchmark")
    noopDescriptor := instance.registry.Get("BenchmarkNoop")
    noopBinding := Binding("BenchmarkNoop", "__benchmark__", "x", noopDescriptor, [])
    loop 3 {
        loop 200 {
            lookupStart := QpcMs()
            resolvedBinding := instance.keymap.Resolve("", "h", false, false)
            lookupTimes.Push(QpcMs() - lookupStart)
            if not IsObject(resolvedBinding)
                throw Error("benchmark keymap binding could not be resolved")
        }
        loop 200 {
            actionStart := QpcMs()
            noopBinding.Call()
            actionTimes.Push(QpcMs() - actionStart)
        }
    }
    keyResolveMedianMs := Median(lookupTimes)
    keyResolveP95Ms := Percentile(lookupTimes, 0.95)
    keyActionMedianMs := Median(actionTimes)
    keyActionP95Ms := Percentile(actionTimes, 0.95)

    ; Create a deterministic small tree for the chunked indexer. 2000 files is
    ; deliberately modest: it exercises the real scanner without polluting the
    ; timing with minutes of fixture creation.
    fileCount := 0
    loop 20 {
        group := Format("group{:02}", A_Index)
        DirCreate(fixtureDir . "\" . group)
        loop 100 {
            filePath := fixtureDir . "\" . group . "\report-" . A_Index . ".txt"
            handle := FileOpen(filePath, "w", "UTF-8-RAW")
            handle.Write("x")
            handle.Close()
            fileCount += 1
        }
    }
    instance.config.Set("FileSearch", "Enabled", 1)
    instance.config.Set("FileSearch", "Dirs", fixtureDir)
    instance.config.Set("FileSearch", "Exclude", "")
    indexStart := QpcMs()
    instance.fileIndex.Refresh()
    indexDeadline := A_TickCount + 20000
    while (instance.fileIndex.State() != "ready" and A_TickCount < indexDeadline)
        Sleep(5)
    indexMs := QpcMs() - indexStart
    indexedCount := instance.fileIndex.EntryCount()
    indexState := instance.fileIndex.State()
    errorCount := capture.Errors.Length

    instance.watcher.Stop()
    instance.tasks.CancelAll()
    instance.hotkeys.UnbindAll()
    InstallHarnessErrorHandler()
    try DirDelete(workDir, true)

    out := "{`n"
    out .= '  "startupMs": ' . Round(startupMs, 2) . ",`n"
    out .= '  "launcherShowMs": ' . Round(launcherShowMs, 2) . ",`n"
    out .= '  "launcherAppsReadyMs": ' . Round(launcherAppsReadyMs, 2) . ",`n"
    out .= '  "launcherCachedShowMs": ' . Round(cachedShowMs, 2) . ",`n"
    out .= '  "launcherCachedApps": ' . cachedAppCount . ",`n"
    out .= '  "launcherCachedCatalogItems": ' . cachedCatalogCount . ",`n"
    out .= '  "queryMedianMs": ' . Round(medianQueryMs, 3) . ",`n"
    out .= '  "queryP95Ms": ' . Round(p95QueryMs, 3) . ",`n"
    out .= '  "querySamples": ' . queryTimes.Length . ",`n"
    out .= '  "settingsOpenMs": ' . Round(settingsOpenMs, 2) . ",`n"
    out .= '  "settingsPageFirstOpenMedianMs": ' . Round(Median(settingsPageFirstOpenTimes), 3) . ",`n"
    out .= '  "settingsPageFirstOpenP95Ms": ' . Round(Percentile(settingsPageFirstOpenTimes, 0.95), 3) . ",`n"
    out .= '  "settingsPageFirstOpenMaxMs": ' . Round(slowestPageMs, 3) . ",`n"
    out .= '  "settingsPageFirstOpenSlowest": ' . slowestPageIndex . ",`n"
    out .= '  "settingsPageFirstOpenSamples": ' . settingsPageFirstOpenTimes.Length . ",`n"
    out .= '  "settingsPageSwitchMedianMs": ' . Round(Median(settingsPageTimes), 3) . ",`n"
    out .= '  "settingsPageSwitchP95Ms": ' . Round(Percentile(settingsPageTimes, 0.95), 3) . ",`n"
    out .= '  "settingsPageSwitchSamples": ' . settingsPageTimes.Length . ",`n"
    out .= '  "launcherSubpageSwitchMedianMs": ' . Round(Median(launcherSubpageTimes), 3) . ",`n"
    out .= '  "launcherSubpageSwitchP95Ms": ' . Round(Percentile(launcherSubpageTimes, 0.95), 3) . ",`n"
    out .= '  "launcherSubpageSwitchSamples": ' . launcherSubpageTimes.Length . ",`n"
    out .= '  "keyResolveMedianMs": ' . Round(keyResolveMedianMs, 4) . ",`n"
    out .= '  "keyResolveP95Ms": ' . Round(keyResolveP95Ms, 4) . ",`n"
    out .= '  "keyActionMedianMs": ' . Round(keyActionMedianMs, 4) . ",`n"
    out .= '  "keyActionP95Ms": ' . Round(keyActionP95Ms, 4) . ",`n"
    out .= '  "keySamples": ' . lookupTimes.Length . ",`n"
    out .= '  "fileIndexMs": ' . Round(indexMs, 2) . ",`n"
    out .= '  "fileIndexCount": ' . indexedCount . ",`n"
    out .= '  "fileIndexFixture": ' . fileCount . ",`n"
    out .= '  "fileIndexState": "' . indexState . '",`n'
    out .= '  "startupErrors": ' . errorCount . "`n"
    out .= "}`n"
    outPath := A_ScriptDir . "\..\temp\performance-baseline.raw.json"
    if FileExist(outPath)
        FileDelete(outPath)
    FileAppend(out, outPath, "UTF-8-RAW")
    ExitApp(errorCount > 0 or indexState != "ready" ? 1 : 0)
}

QpcMs() {
    static freq := 0
    if not freq
        DllCall("QueryPerformanceFrequency", "Int64*", &freq)
    counter := 0
    DllCall("QueryPerformanceCounter", "Int64*", &counter)
    return counter * 1000.0 / freq
}

Median(values) {
    ordered := SortBenchValues(values)
    middle := ordered.Length // 2 + 1
    if Mod(ordered.Length, 2)
        return ordered[middle]
    return (ordered[middle - 1] + ordered[middle]) / 2
}

Percentile(values, fraction) {
    ordered := SortBenchValues(values)
    index := Max(1, Min(ordered.Length, Ceil(ordered.Length * fraction)))
    return ordered[index]
}

SortBenchValues(values) {
    out := []
    for value in values
        out.Push(value)
    loop out.Length - 1 {
        i := A_Index + 1
        current := out[i]
        j := i - 1
        while j >= 1 and out[j] > current {
            out[j + 1] := out[j]
            j -= 1
        }
        out[j + 1] := current
    }
    return out
}
