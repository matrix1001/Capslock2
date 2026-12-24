#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\services\config_store.ahk
#Include ..\lib\assert.ahk

class SafetyReporter {
    Configure(config) {
    }
    Log(level, msg, context := "") {
    }
    Warn(msg, context := "") {
    }
    Error(msg, context := "") {
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    caseDir := A_Temp . "\capslock2-config-safety-" . Random(100000, 999999)
    DirCreate(caseDir)

    ; Lowercase [switch] must load, be readable case-insensitively, and save
    ; back as the canonical [Switch].
    casePath := caseDir . "\switch.ini"
    FileAppend("[Meta]`nVersion=2`n[Basic]`nStartUp=0`n[switch]`nFoo=notepad.exe`n", casePath, "UTF-8-RAW")
    caseStore := ConfigStore({Path: casePath, Explicit: true}, SafetyReporter())
    caseLoaded := caseStore.Load()
    Assert.True(caseLoaded.Ok, "lowercase switch loads")
    Assert.True(caseStore.GetSection("Switch").Has("Foo"), "lowercase switch entry visible")
    Assert.Equal(caseStore.GetRaw("Switch", "foo"), "notepad.exe", "switch key is case-insensitive")
    Assert.True(caseStore.Save().Ok, "lowercase switch saves")
    caseText := FileRead(casePath, "UTF-8")
    Assert.Contains(caseText, "[Switch]", "switch section canonicalized")
    Assert.False(RegExMatch(caseText, "\[switch\]"), "lowercase switch section removed")

    ; A newer lowercase [meta] must be refused, not downgraded.
    newerPath := caseDir . "\newer.ini"
    FileAppend("[meta]`nVersion=3`n[Basic]`nStartUp=0`n", newerPath, "UTF-8-RAW")
    newerStore := ConfigStore({Path: newerPath, Explicit: true}, SafetyReporter())
    newerLoaded := newerStore.Load()
    Assert.True(newerLoaded.Ok, "newer config still loads read-only")
    Assert.True(newerStore.RefuseWrite(), "newer config refuses writes")
    Assert.False(newerStore.Save().Ok, "newer config save rejected")
    Assert.Contains(FileRead(newerPath, "UTF-8"), "[meta]", "newer config untouched")

    ; A non-empty file with no readable sections must not be replaced.
    commentPath := caseDir . "\comments.ini"
    FileAppend("; only comments`n", commentPath, "UTF-8-RAW")
    commentStore := ConfigStore({Path: commentPath, Explicit: true}, SafetyReporter())
    commentLoaded := commentStore.Load()
    Assert.False(commentLoaded.Ok, "comments-only config reported unreadable")
    Assert.True(commentStore.ReadFailed(), "comments-only read failure flagged")
    Assert.True(commentStore.RefuseWrite(), "comments-only config is read-only")
    Assert.False(commentStore.Save().Ok, "comments-only config cannot be overwritten")
    Assert.Contains(FileRead(commentPath, "UTF-8"), "; only comments", "comments-only file untouched")

    ; A zero-byte existing file can be the transient middle of an external
    ; truncate-and-write. It must not be replaced by defaults; deleting it is
    ; the explicit way to request a fresh config.
    emptyPath := caseDir . "\empty.ini"
    emptyFile := FileOpen(emptyPath, "w")
    emptyFile.Close()
    emptyStore := ConfigStore({Path: emptyPath, Explicit: true}, SafetyReporter())
    emptyLoaded := emptyStore.Load()
    Assert.False(emptyLoaded.Ok, "empty existing file is reported unreadable")
    Assert.True(emptyStore.ReadFailed(), "empty existing file flags read failure")
    Assert.True(emptyStore.RefuseWrite(), "empty existing file is read-only")
    Assert.Equal(FileGetSize(emptyPath), 0, "empty existing file is not overwritten with defaults")
    Assert.False(emptyStore.Save().Ok, "empty existing file cannot be overwritten")

    ; Backup is a safety net: report success and actually copy the file.
    backupPath := caseDir . "\backup.ini"
    FileAppend("[Meta]`nVersion=2`n[Basic]`nStartUp=0`n", backupPath, "UTF-8-RAW")
    backupStore := ConfigStore({Path: backupPath, Explicit: true}, SafetyReporter())
    backupStore.Load()
    backupResult := backupStore.Backup()
    Assert.True(backupResult.Ok, "backup succeeds for a writable file")
    Assert.True(FileExist(backupPath . ".bak"), "backup file created")
    Assert.Contains(FileRead(backupPath . ".bak", "UTF-8"), "StartUp=0", "backup keeps the content")

    autoPath := caseDir . "\auto-backup.ini"
    FileAppend("[Meta]`nVersion=2`n[Basic]`nStartUp=0`n", autoPath, "UTF-8-RAW")
    autoStore := ConfigStore({Path: autoPath, Explicit: true}, SafetyReporter())
    autoStore.Load()
    originalBytes := FileRead(autoPath, "UTF-8")
    autoStore.Set("Basic", "StartUp", 1)
    Assert.True(autoStore.Save().Ok, "save with automatic backup succeeds")
    Assert.Equal(FileRead(autoPath . ".bak", "UTF-8"), originalBytes,
        "automatic save backup holds the pre-save file")
    autoStore.Set("Basic", "StartUp", 0)
    Assert.True(autoStore.Save().Ok, "second automatic-backup save succeeds")
    Assert.Contains(FileRead(autoPath . ".bak", "UTF-8"), "StartUp=1",
        "the automatic backup is the immediately previous saved state")
    Assert.True(autoStore.RestoreBackup().Ok, "last-save backup restores")
    autoStore.Reload()
    Assert.Equal(autoStore.Get("Basic", "StartUp"), 1, "restored backup is read back")
    beforeRestore := ""
    Loop Files, autoPath . ".before-restore-*", "F"
        beforeRestore := A_LoopFileFullPath
    Assert.True(beforeRestore != "", "restoring keeps a timestamped copy of the replaced config")

    try DirDelete(caseDir, true)
    Assert.Done()
}
