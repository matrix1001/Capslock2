#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\ui\ui_theme.ahk
#Include ..\lib\assert.ahk

UiContrastLuminance(hex) {
    values := []
    loop 3 {
        c := Integer("0x" . SubStr(hex, (A_Index - 1) * 2 + 1, 2)) / 255
        values.Push(c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4)
    }
    return 0.2126 * values[1] + 0.7152 * values[2] + 0.0722 * values[3]
}
UiContrastRatio(foreground, background) {
    a := UiContrastLuminance(foreground)
    b := UiContrastLuminance(background)
    if (a < b) {
        swap := a
        a := b
        b := swap
    }
    return (a + 0.05) / (b + 0.05)
}
UiContrastCheck(themeName, label, foreground, background) {
    ratio := UiContrastRatio(foreground, background)
    Assert.True(ratio >= 4.5,
        Format("{} {} contrast is {:.2} >= 4.5", themeName, label, ratio))
}
UiContrastCheckTheme(themeName) {
    UiContrastCheck(themeName, "TextPrimary/Bg", UiTheme.TextPrimary, UiTheme.Bg)
    UiContrastCheck(themeName, "TextSecondary/Bg", UiTheme.TextSecondary, UiTheme.Bg)
    UiContrastCheck(themeName, "TextMuted/Bg", UiTheme.TextMuted, UiTheme.Bg)
    UiContrastCheck(themeName, "TextError/Bg", UiTheme.TextError, UiTheme.Bg)
    UiContrastCheck(themeName, "TextPrimary/ControlBg", UiTheme.TextPrimary, UiTheme.ControlBg)
    UiContrastCheck(themeName, "TextMuted/ControlBg", UiTheme.TextMuted, UiTheme.ControlBg)
    UiContrastCheck(themeName, "AiText/Bg", UiTheme.AiText, UiTheme.Bg)
    UiContrastCheck(themeName, "AiAccent/Bg", UiTheme.AiAccent, UiTheme.Bg)
    UiContrastCheck(themeName, "AiAccent/GhostBg", UiTheme.AiAccent, UiTheme.GhostBg)
    UiContrastCheck(themeName, "AiSourceText/Bg", UiTheme.AiSourceText, UiTheme.Bg)
    UiContrastCheck(themeName, "GhostText/GhostBg", UiTheme.GhostText, UiTheme.GhostBg)
    UiContrastCheck(themeName, "BadgeText/BadgeBg", UiTheme.BadgeText, UiTheme.BadgeBg)
    UiContrastCheck(themeName, "OnAccent/Accent", UiTheme.OnAccent, UiTheme.Accent)
    UiContrastCheck(themeName, "TextPrimary/Hover", UiTheme.TextPrimary, UiTheme.Hover)
    UiContrastCheck(themeName, "OnBrand/Brand", UiTheme.OnBrand, UiTheme.Brand)
    UiContrastCheck(themeName, "BrandText/Bg", UiTheme.BrandText, UiTheme.Bg)
}
TestMain() {
    Assert.Begin()
    UiTheme.Apply("dark")
    UiContrastCheckTheme("dark")
    UiTheme.Apply("light")
    UiContrastCheckTheme("light")
    Assert.Done()
}
TestMain()
