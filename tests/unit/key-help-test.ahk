#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class KeyHelpTestConfig {
    _sections := ""
    __New(sections) {
        this._sections := sections
    }
    GetKeymapSections() => this._sections
    Get(section, key) => ""
}

class KeyHelpTestWindow {
    _exe := ""
    _title := ""
    ByHwnd := Map()
    __New(exe, title) {
        this._exe := exe
        this._title := title
    }
    ActiveHwnd() => 0
    ActiveExe() => this._exe
    ExeOf(hwnd) => this.ByHwnd.Has(hwnd) ? this.ByHwnd[hwnd].Exe : this._exe
    TitleOf(hwnd) => this.ByHwnd.Has(hwnd) ? this.ByHwnd[hwnd].Title : this._title
    IsOwnExe(exe) => false
}

KeyHelpTestFindItem(view, layer, wanted) {
    for item in view["Layers"][layer] {
        if (item["Key"] = wanted)
            return item
    }
    return ""
}

KeyHelpTestListText(listCtrl, row, column) {
    return listCtrl.GetText(row, column)
}

TestMain() {
    Assert.Begin()
    Strings.Init("zh")

    registry := AdapterRegistry()
    registry.Register("Send", (*) => 0, 1, 1, Strings.T("发送按键"), "System")
    registry.Register("Palette", (*) => 0, 0, 0, Strings.T("打开 Caps 启动器"), "System")
    registry.Register("WindowToggleOnTop", (*) => 0, 0, 0, Strings.T("切换窗口置顶"), "Window")
    registry.Register("WindowKill", (*) => 0, 0, 0, Strings.T("关闭当前窗口"), "Window")
    registry.Register("TranslateSelected", (*) => 0, 0, 0, Strings.T("翻译选中的文本"), "System")
    registry.Register("KeyHelp", (*) => 0, 0, 0, Strings.T("打开键位速查"), "System")
    registry.Register("QWindowBind", (*) => 0, 1, 1, Strings.T("把当前窗口绑定到 N"), "Window")

    base := Map(
        "h", "Send({Blind}{Left})",
        "j", "Send({Blind}{Down})",
        "k", "Send({Blind}{Up})",
        "l", "Send({Blind}{Right})",
        "i", "Send({Blind}{Home})",
        "space", "Palette",
        "t", "TranslateSelected",
        "alt_space", "WindowToggleOnTop",
        "alt_1", "QWindowBind(1)",
        "slash", "KeyHelp",
        "g", "WindowKill"
    )
    codeLayer := Map("h", "Send({Blind}^{Insert})", "g", "NoSuchAdapter()")
    sections := Map("Keymap", base, "Keymap_code", codeLayer)
    service := KeymapService(registry, KeyHelpTestConfig(sections), NullReporter())

    view := KeyHelpModel.Build(service, "code.exe", "main.ahk - Visual Studio Code")
    Assert.Equal(view["Layers"]["base"].Length, 8, "invalid app override is blocked and absent")
    Assert.Equal(view["OverrideCount"], 1, "one valid app-specific override")
    Assert.Equal(view["Warnings"].Length, 1, "invalid app override is reported to the reference")
    hItem := KeyHelpTestFindItem(view, "base", "h")
    Assert.Equal(hItem["Title"], Strings.T("复制"), "app override gets a readable Send label")
    Assert.True(hItem["Override"], "app override is marked")
    Assert.Equal(KeyHelpTestFindItem(view, "base", "g"), "", "invalid app binding blocks base action")
    slashItem := KeyHelpTestFindItem(view, "base", "slash")
    Assert.Equal(slashItem["KeyLabel"], "Caps+/", "slash key has a compact label")
    Assert.Equal(slashItem["Title"], Strings.T("打开键位速查"), "KeyHelp adapter has readable help")
    altItem := KeyHelpTestFindItem(view, "alt", "1")
    Assert.Equal(altItem["Title"], Format(Strings.T("把当前窗口绑定到快速窗口 {}"), "1"),
        "parameterized adapter includes its argument")
    Assert.Equal(altItem["ShortTitle"], Format(Strings.T("绑定窗口 {}"), "1"),
        "HUD short title includes its argument")
    spaceItem := KeyHelpTestFindItem(view, "base", "space")
    Assert.Equal(spaceItem["ShortTitle"], Strings.T("启动器"), "HUD uses a short known action name")
    Assert.Equal(KeyHelpModel.ShortTitle({Adapter: {Name: "Window", Help: ""}, Args: ["Edge"]}), "Edge",
        "HUD names a Window binding by its app/entry name")
    Assert.Equal(KeyHelpModel.ShortTitle({Adapter: {Name: "Screenshot",
        Help: Strings.T("框选屏幕并复制图片")}, Args: []}), Strings.T("截图"),
        "HUD shortens the Screenshot help")
    Assert.Equal(KeyHelpModel.ShortTitle({Adapter: {Name: "KeyHelp",
        Help: Strings.T("打开键位速查")}, Args: []}), Strings.T("速查"),
        "HUD shortens the key reference help")

    other := KeyHelpModel.Build(service, "notepad.exe", "Notepad")
    Assert.Equal(other["OverrideCount"], 0, "other apps keep the base bindings")
    Assert.Equal(KeyHelpTestFindItem(other, "base", "h")["Title"], Strings.T("光标左移"),
        "base Send binding gets a readable label")
    Assert.True(IsObject(KeyHelpTestFindItem(other, "base", "g")), "other apps still have base g")

    hints := KeyHelpModel.HudItems(view, "base")
    Assert.Equal(hints.Length, view["Layers"]["base"].Length,
        "HUD shows every effective binding in the layer")
    Assert.Equal(hints[1]["Key"], "h", "HUD keeps a stable useful order")
    Assert.Equal(hints[2]["Key"], "j", "HUD includes vertical navigation")
    Assert.Contains(KeyHelpModel.HintJoiner(hints, 2), Strings.T("复制"),
        "HUD joins key and full title")
    fullHint := KeyHelpModel.HintJoiner(hints, hints.Length)
    Assert.Contains(fullHint, Strings.T("行首"), "HUD keeps non-preferred configured bindings")
    Assert.Contains(fullHint, "/ " . Strings.T("速查"), "HUD keeps the Caps+/ binding")
    Assert.Equal(KeyHelpModel.HudItems(view, "win").Length, 0, "missing layer has no hints")

    windowSvc := KeyHelpTestWindow("code.exe", "main.ahk - Visual Studio Code")
    edited := []
    ui := KeyHelpUi.Show(service, windowSvc, NullReporter(), true, 0,
        (section, key) => edited.Push([section, key]))
    Assert.True(IsObject(ui._list), "reference window is built")
    expectedRows := view["Layers"]["base"].Length + view["Layers"]["alt"].Length
        + view["Layers"]["win"].Length + 1 + 1
    Assert.Equal(ui._list.GetCount(), expectedRows,
        "reference lists all effective bindings, an empty-layer hint and a warning")
    Assert.True(InStr(ui._status.Value, "项") > 0, "status shows item count")
    foundSlash := false
    loop ui._list.GetCount() {
        index := A_Index
        if (ui._list.GetText(index, 2) = "Caps+/")
            foundSlash := InStr(ui._list.GetText(index, 3), Strings.T("打开键位速查")) > 0
    }
    Assert.True(foundSlash, "reference shows Caps+/ and its action")
    foundOverride := false
    loop ui._list.GetCount() {
        index := A_Index
        if (ui._list.GetText(index, 2) = "Caps+h")
            foundOverride := InStr(ui._list.GetText(index, 3), Strings.T("应用覆盖")) > 0
    }
    Assert.True(foundOverride, "reference marks app-specific overrides")
    foundEmptyWin := false
    loop ui._list.GetCount() {
        if (ui._list.GetText(A_Index, 1) = Strings.T("Win 层 (WIN)"))
            foundEmptyWin := ui._list.GetText(A_Index, 3) = Strings.T("该层暂无绑定")
    }
    Assert.True(foundEmptyWin, "reference shows an empty layer instead of hiding it")
    ui._search.Value := "启动器"
    ui._RenderList()
    Assert.Equal(ui._list.GetCount(), 1, "search filters by action text")
    ui._search.Value := "no-such-binding"
    ui._RenderList()
    Assert.Equal(ui._list.GetCount(), 0, "search can have no results")
    Assert.Equal(ui._status.Value, Strings.T("未找到匹配的键位"), "empty search explains itself")
    ui._search.Value := ""
    ui._RenderList()
    targetRow := 0
    loop ui._list.GetCount() {
        if (ui._list.GetText(A_Index, 2) = "Caps+h")
            targetRow := A_Index
    }
    ui._list.Modify(targetRow, "Select")
    ui._EditSelected()
    Assert.Equal(edited.Length, 1, "edit button invokes the settings callback")
    Assert.Equal(edited[1][1], "Keymap_code", "edit callback receives the override section")
    Assert.Equal(edited[1][2], "h", "edit callback receives the binding key")
    Assert.Equal(KeyHelpUi._current, "", "closing clears the reference instance")

    contextGui := Gui("-ToolWindow")
    contextGui.Show("Hide")
    oldDetectHidden := A_DetectHiddenWindows
    DetectHiddenWindows(true)
    windowSvc.ByHwnd[contextGui.Hwnd] := {Exe: "code.exe", Title: "main.ahk - Visual Studio Code"}
    windowSvc._exe := "wrong.exe"
    windowSvc._title := "Wrong window"
    Assert.True(WinExist("ahk_id " . contextGui.Hwnd) > 0,
        "context fixture window is visible to AHK lookup")
    contextUi := KeyHelpUi.Show(service, windowSvc, NullReporter(), true, contextGui.Hwnd)
    Assert.Equal(contextUi._model["Exe"], "code.exe", "explicit context keeps the prior app")
    Assert.Equal(contextUi._model["Title"], "main.ahk - Visual Studio Code",
        "explicit context keeps the prior window title")
    Assert.True(contextUi._model["OverrideCount"] > 0, "explicit context uses its app layer")
    contextUi._Close()
    contextGui.Destroy()
    DetectHiddenWindows(oldDetectHidden)

    ; New configurations get Caps+/ by default; old configs are not rewritten.
    defaultDir := A_Temp . "\capslock2-key-help-test-" . Random(100000, 999999)
    DirCreate(defaultDir)
    store := ConfigStore({Path: defaultDir . "\Settings.ini", Explicit: true}, NullReporter())
    store.Load()
    Assert.Equal(store.GetRaw("Keymap", "slash"), "KeyHelp", "default keymap binds Caps+/")
    Assert.Equal(store.GetRaw("Keymap", "x"), "Screenshot", "default keymap binds Caps+x to Screenshot")
    Assert.True(store.Get("Basic", "ShowCapsHud") = 1, "Caps HUD is enabled by default")
    try FileDelete(defaultDir . "\Settings.ini")
    try DirDelete(defaultDir)

    foundCommand := false
    for spec in LauncherCatalog.CommandSpecs() {
        if (spec["Id"] = "keyHelp")
            foundCommand := true
    }
    Assert.True(foundCommand, "launcher catalog includes the shortcut reference command")

    Strings.Init("en")
    Assert.Equal(KeyHelpModel.ShortTitle({Adapter: {Name: "Send", Help: ""}, Args: ["{Home}"]}), "Home",
        "English HUD shortens the caret home label")
    Assert.Equal(KeyHelpModel.ShortTitle({Adapter: {Name: "Send", Help: ""}, Args: ["{PgDn}"]}), "PgDn",
        "English HUD shortens the page-down label")
    Assert.Equal(KeyHelpModel.ShortTitle({Adapter: {Name: "Send", Help: ""}, Args: ["{Volume_Up}"]}), "Vol+",
        "English HUD shortens the volume-up label")
    Strings.Init("zh")

    Assert.Done()
}
TestMain()
