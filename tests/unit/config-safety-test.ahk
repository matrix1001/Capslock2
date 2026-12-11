#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\reporter.ahk
#Include ..\..\lib\core\schema.ahk
#Include ..\..\lib\core\migrate.ahk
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

; Simulates the safety net failing to write (stale/read-only/locked .bak).
class FailingBackupStore extends ConfigStore {
    Backup() {
        return Result.FailWith("backup_failed", "simulated", this.Path())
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
    Assert.True(caseStore.GetSwitchEntries().Has("Foo"), "lowercase switch entry visible")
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

    ; A zero-byte file has no data to lose and may be initialized.
    emptyPath := caseDir . "\empty.ini"
    emptyFile := FileOpen(emptyPath, "w")
    emptyFile.Close()
    emptyStore := ConfigStore({Path: emptyPath, Explicit: true}, SafetyReporter())
    emptyLoaded := emptyStore.Load()
    Assert.True(emptyLoaded.Ok, "empty file initialized")
    Assert.True(FileExist(emptyPath), "empty file written")
    Assert.Contains(FileRead(emptyPath, "UTF-8"), "[Meta]", "empty file gets defaults")

    ; Backup is a safety net: report success and actually copy the file.
    backupPath := caseDir . "\backup.ini"
    FileAppend("[Meta]`nVersion=2`n[Basic]`nStartUp=0`n", backupPath, "UTF-8-RAW")
    backupStore := ConfigStore({Path: backupPath, Explicit: true}, SafetyReporter())
    backupStore.Load()
    backupResult := backupStore.Backup()
    Assert.True(backupResult.Ok, "backup succeeds for a writable file")
    Assert.True(FileExist(backupPath . ".bak"), "backup file created")
    Assert.Contains(FileRead(backupPath . ".bak", "UTF-8"), "StartUp=0", "backup keeps the content")

    ; A migration must not overwrite the config when the backup cannot be
    ; written. There is no portable way to make FileCopy fail on demand, so the
    ; store's Backup() is overridden: that is exactly the contract Load() must
    ; honour when a real copy fails.
    guardPath := caseDir . "\guard.ini"
    FileAppend("[Basic]`nShortPress=1`nStartUp=0`n", guardPath, "UTF-8-RAW")
    guardStore := FailingBackupStore({Path: guardPath, Explicit: true}, SafetyReporter())
    guardStore.Load()
    Assert.True(guardStore.RefuseWrite(), "failed backup leaves the config read-only")
    Assert.False(guardStore.Save().Ok, "read-only after a failed backup")
    Assert.Contains(FileRead(guardPath, "UTF-8"), "ShortPress=1", "unmigrated config left intact")

    try DirDelete(caseDir, true)
    Assert.Done()
}

