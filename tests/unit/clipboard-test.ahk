#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\text.ahk
#Include ..\..\lib\vendor\json.ahk
#Include ..\..\lib\core\json.ahk
#Include ..\..\lib\platform\system.ahk
#Include ..\..\lib\services\clipboard_history.ahk
#Include ..\lib\assert.ahk

class LauncherSearch {
    static Tokenize(query) {
        tokens := []
        for part in StrSplit(Trim(query), " ") {
            if (part != "")
                tokens.Push(StrLower(part))
        }
        return tokens
    }
}

class ClipConfig {
    Get(section, key) {
        if (key = "Enabled")
            return 1
        if (key = "Limit")
            return 50
        return ""
    }
}

class ClipReporter {
    Warnings := []
    Warn(msg, context := "") {
        this.Warnings.Push(msg)
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    range := ClipboardService.PackedSelection((18 << 16) | 3)
    Assert.Equal(range.Start, 3, "packed selection start")
    Assert.Equal(range.End, 18, "packed selection end")

    Assert.Equal(ClipboardService.ExtractSelection("hello world", 0, 5), "hello", "extract prefix")
    Assert.Equal(ClipboardService.ExtractSelection("hello", 1, 4), "ell", "extract middle")
    Assert.Equal(ClipboardService.ExtractSelection("hello", 2, 99), "", "extract out of range")
    Assert.Equal(ClipboardService.ExtractSelection("hello", 3, 3), "", "extract empty range")

    Assert.True(ClipboardService.IsPasswordStyle(0x20), "password style")
    Assert.False(ClipboardService.IsPasswordStyle(0x00), "plain edit style")

    ; EM_GETSEL offsets are 16-bit; a longer document must fall back to the
    ; clipboard instead of returning the wrapped slice.
    Assert.True(ClipboardService.SelectionInRange(1), "small edit is readable")
    Assert.True(ClipboardService.SelectionInRange(0xFFFF), "largest 16-bit position is readable")
    Assert.False(ClipboardService.SelectionInRange(0x10000), "64K+ document falls back")
    Assert.False(ClipboardService.SelectionInRange(0), "empty document is not readable")

    ; A corrupt history file must not look like an empty one. Before the first
    ; overwrite it is preserved as a quarantine backup; a failed backup blocks
    ; the save instead of destroying the original.
    dir := A_Temp . "\capslock2-clipboard-history-test-" . Random(100000, 999999)
    DirCreate(dir)
    broken := dir . "\clipboard-history.json"
    corruptText := "{not valid json"
    WriteText(broken, corruptText)
    history := ClipboardHistory(ClipConfig(), ClipReporter(), broken, false)
    Assert.True(history.LoadFailed(), "corrupt history is flagged as failed load")
    Assert.Equal(history.Count(), 0, "corrupt history starts with no usable entries")
    Assert.True(history.RecordText("fresh entry"), "new copy is still recorded")
    Assert.True(FileExist(broken), "history file exists after save")
    Assert.False(history.LoadFailed(), "successful save clears the failed-load flag")
    backup := ""
    Loop Files, dir . "\clipboard-history.json.bak-*", "F" {
        backup := A_LoopFileFullPath
        break
    }
    Assert.True(backup != "", "corrupt history was quarantined before overwrite")
    if (backup != "")
        Assert.Equal(FileRead(backup, "UTF-8"), corruptText, "quarantine keeps the original bytes")
    reloaded := ClipboardHistory(ClipConfig(), ClipReporter(), broken, false)
    Assert.False(reloaded.LoadFailed(), "new history file loads cleanly")
    Assert.Equal(reloaded.Count(), 1, "new history entry persists")

    structural := dir . "\structural.json"
    WriteText(structural, '{"Items":"not-an-array","Favorites":[]}')
    badShape := ClipboardHistory(ClipConfig(), ClipReporter(), structural, false)
    Assert.True(badShape.LoadFailed(), "structurally invalid history is flagged")

    dirAsFile := dir . "\unreadable.json"
    DirCreate(dirAsFile)
    blocker := ClipReporter()
    unreadable := ClipboardHistory(ClipConfig(), blocker, dirAsFile, false)
    Assert.True(unreadable.LoadFailed(), "unreadable history path is flagged")
    unreadable.RecordText("cannot overwrite")
    Assert.True(unreadable.LoadFailed(), "failed quarantine keeps the failed-load flag")
    Assert.True(DirExist(dirAsFile), "unreadable original is left in place")
    Assert.True(blocker.Warnings.Length >= 1, "failed quarantine is reported")

    try DirDelete(dir, true)

    Assert.Done()
}

WriteText(path, text) {
    handle := FileOpen(path, "w", "UTF-8-RAW")
    handle.Write(text)
    handle.Close()
}
