#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\bootstrap.ahk
#Include ..\lib\assert.ahk

class CapsHudTestConfig {
    Enabled := 1
    __New(enabled) {
        this.Enabled := enabled
    }
    Get(section, key) => (section = "Basic" and key = "ShowCapsHud") ? this.Enabled : ""
}

class CapsHudTestKeymap {
    Items := []
    EffectiveBindings(exe) => this.Items
    Warnings() => []
}

class CapsHudTestWindow {
    _exe := "code.exe"
    _own := false
    Fullscreen := false
    ActiveExe() => this._exe
    ActiveHwnd() => 0
    IsOwnExe(exe) => this._own
    IsFullScreenActive() => this.Fullscreen
    IsDesktopActive() => false
}

class CapsHudTestInput {
    Capturing := false
    LatchedFlag := false
    SuspendedFlag := false
    Layer := "base"
    IsCapturing {
        get {
            return this.Capturing
        }
    }
    IsLatched() => this.LatchedFlag
    IsSuspended() => this.SuspendedFlag
    CurrentLayer() => this.Layer
}

class CapsHudTestTasks {
    Handlers := Map()
    Delays := Map()
    After(name, delay, fn) {
        this.Handlers[name] := fn
        this.Delays[name] := delay
    }
    Cancel(name) {
        if this.Handlers.Has(name) {
            this.Handlers.Delete(name)
            this.Delays.Delete(name)
        }
    }
    Has(name) => this.Handlers.Has(name)
    Delay(name) => this.Delays.Has(name) ? this.Delays[name] : -1
    Fire(name) {
        if not this.Handlers.Has(name)
            return
        fn := this.Handlers[name]
        this.Handlers.Delete(name)
        fn.Call()
    }
}

TestMain() {
    Assert.Begin()
    Strings.Init("zh")

    config := CapsHudTestConfig(1)
    tasks := CapsHudTestTasks()
    keymapSvc := CapsHudTestKeymap()
    window := CapsHudTestWindow()
    input := CapsHudTestInput()
    hud := CapsHudUi(tasks, config, keymapSvc, window, input, NullReporter(), true)
    hud.Configure()
    Assert.Equal(hud.Mode(), "hidden", "HUD starts hidden")

    ; Short tap: schedule the delayed strip, then cancel when Caps is released.
    input.Capturing := true
    hud.Sync()
    Assert.Equal(hud.Mode(), "holdWait", "holding Caps waits before showing the HUD")
    Assert.True(tasks.Has(CapsHudUi.HoldTimer), "hold delay is scheduled")
    Assert.Equal(tasks.Delay(CapsHudUi.HoldTimer), CapsHudUi.HoldDelayMs,
        "hold delay is the recommended duration")
    input.Capturing := false
    hud.Sync()
    Assert.Equal(hud.Mode(), "hidden", "short tap never flashes the HUD")
    Assert.False(tasks.Has(CapsHudUi.HoldTimer), "short tap cancels the pending HUD")

; A real hold shows the strip; without a KeyHelp binding it points at the tray.
    input.Capturing := true
    hud.Sync()
    tasks.Fire(CapsHudUi.HoldTimer)
    Assert.Equal(hud.Mode(), "expanded", "hold timer expands the HUD")
    Assert.Contains(hud.HeaderText(), "Caps · BASE", "HUD names the base layer")
    Assert.Contains(hud.HintText(), Strings.T("托盘 → 键位速查"),
        "HUD without a Caps+/ binding points at the tray entry")
    Assert.Contains(hud.HintText(), Strings.T("该层暂无绑定"), "empty layer has an explanation")
    window.Fullscreen := true
    hud._shown := true
    hud._Guard()
    Assert.Equal(hud.Mode(), "hidden", "fullscreen guard hides an already visible HUD")
    window.Fullscreen := false
    hud.Sync()
    tasks.Fire(CapsHudUi.HoldTimer)
    Assert.Equal(hud.Mode(), "expanded", "HUD can return after leaving fullscreen")
    keymapSvc.Items := [
        {Key: "h", Binding: {Raw: "Send({Blind}^{Insert})", Section: "Keymap",
            Args: ["{Blind}^{Insert}"], Adapter: {Name: "Send", Help: Strings.T("发送按键")}}},
        {Key: "x", Binding: {Raw: "Screenshot", Section: "Keymap", Args: [],
            Adapter: {Name: "Screenshot", Help: Strings.T("框选屏幕并复制图片")}}},
        {Key: "z", Binding: {Raw: "WindowKill", Section: "Keymap", Args: [],
            Adapter: {Name: "WindowKill", Help: Strings.T("关闭当前窗口")}}},
        {Key: "slash", Binding: {Raw: "KeyHelp", Section: "Keymap", Args: [],
            Adapter: {Name: "KeyHelp", Help: Strings.T("打开键位速查")}}}
    ]
    hud.Sync()
    Assert.Contains(hud.HintText(), "/ " . Strings.T("速查"), "HUD keeps the Caps+/ binding in the list")
    Assert.False(InStr(hud.HintText(), "Caps+/ " . Strings.T("速查")),
        "HUD does not repeat Caps+/ in the footer when it is already listed")
    Assert.Contains(hud.HintText(), Strings.T("截图"),
        "HUD includes a custom binding outside the old preferred list")
    Assert.Contains(hud.HintText(), Strings.T("关闭窗口"), "HUD includes the last configured binding")
    Assert.Contains(hud.HintText(), Format(Strings.T("共 {} 项"), 4), "HUD shows the complete binding count")
    input.Layer := "alt"
    hud.Sync()
    Assert.Contains(hud.HeaderText(), "ALT", "layer change updates the visible HUD")
    Assert.Contains(hud.HintText(), "Caps+/ " . Strings.T("速查"),
        "a layer without the Caps+/ item still points at it in the footer")
    input.Layer := "base"

    ; Double-tap latch: full strip, then a persistent badge until unlock.
    input.LatchedFlag := true
    hud.Sync()
    Assert.Equal(hud.Mode(), "expanded", "latched state shows the full strip first")
    Assert.Contains(hud.HeaderText(), Strings.T("已锁定"), "full latch strip says it is latched")
    Assert.True(tasks.Has(CapsHudUi.ShrinkTimer), "latch shrink is scheduled")
    Assert.Equal(tasks.Delay(CapsHudUi.ShrinkTimer), CapsHudUi.LatchFullMs,
        "full strip stays for the recommended duration")
    before := tasks.Delay(CapsHudUi.ShrinkTimer)
    hud.Sync()
    Assert.Equal(tasks.Delay(CapsHudUi.ShrinkTimer), before, "layer refresh does not reset shrink")
    tasks.Fire(CapsHudUi.ShrinkTimer)
    Assert.Equal(hud.Mode(), "badge", "latched HUD shrinks to the small badge")
    Assert.Equal(hud.HintText(), "", "badge has no hint line")
    Assert.Contains(hud.HeaderText(), Strings.T("已锁定"), "badge stays latched")
    input.Layer := "win"
    hud.Sync()
    Assert.Equal(hud.Mode(), "badge", "badge updates on a modifier layer change")
    Assert.Contains(hud.HeaderText(), "WIN", "badge shows the current layer")
    input.Layer := "base"

    input.LatchedFlag := false
    input.Capturing := false
    hud.Sync()
    Assert.Equal(hud.Mode(), "hidden", "unlock hides the HUD")
    Assert.False(tasks.Has(CapsHudUi.ShrinkTimer), "unlock cancels any shrink")

    ; While owned foreground is active (settings, screenshot, reference), hide.
    input.Capturing := true
    window._own := true
    hud.Sync()
    Assert.Equal(hud.Mode(), "hidden", "own-foreground UI suppresses the HUD")
    Assert.False(tasks.Has(CapsHudUi.HoldTimer), "suppression schedules no HUD")
    window._own := false
    input.SuspendedFlag := true
    hud.Sync()
    Assert.Equal(hud.Mode(), "hidden", "suspended state suppresses the HUD")
    input.SuspendedFlag := false
    input.Capturing := false
    hud.Sync()

    ; Disabling the preference in config leaves the HUD silent.
    config.Enabled := 0
    hud.Configure()
    input.Capturing := true
    hud.Sync()
    Assert.Equal(hud.Mode(), "hidden", "disabled HUD stays hidden")
    Assert.False(tasks.Has(CapsHudUi.HoldTimer), "disabled HUD schedules no timers")
    config.Enabled := 1
    hud.Configure()
    hud.Sync()
    Assert.Equal(hud.Mode(), "holdWait", "re-enabling the HUD restores hold timing")
    Assert.False(hud.ShowUnbound("j"), "a hidden HUD ignores unbound-key notices")
    tasks.Fire(CapsHudUi.HoldTimer)
    Assert.Equal(hud.Mode(), "expanded", "hold strip is visible for the unbound notice test")
    hud._shown := true
    Assert.True(hud.ShowUnbound("j"), "a visible HUD shows an unbound-key notice")
    Assert.Equal(hud.HintText(), Format(Strings.T("当前层未绑定：{}"), KeyHelpModel.KeyText("j")),
        "unbound notice names the key and layer")
    Assert.True(tasks.Has(CapsHudUi.NoticeTimer), "unbound notice has a timeout")
    tasks.Fire(CapsHudUi.NoticeTimer)
    Assert.Equal(hud.Mode(), "expanded", "unbound notice returns to the normal strip")
    Assert.Contains(hud.HintText(), "/ " . Strings.T("速查"), "normal hints return after the unbound notice")
    Assert.False(tasks.Has(CapsHudUi.NoticeTimer), "unbound notice timer is consumed")
    hud.Hide()
    Assert.Equal(hud.Mode(), "hidden", "explicit hide resets the HUD")
    Assert.False(tasks.Has(CapsHudUi.HoldTimer), "explicit hide cancels timers")

    Assert.Done()
}
TestMain()
