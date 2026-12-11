#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\platform\system.ahk
#Include ..\lib\assert.ahk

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

    Assert.Done()
}
