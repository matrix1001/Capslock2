; Shared visual tokens for every Capslock2 surface.
; Colors are bare RGB strings so callers can prefix them with "c"/"Background"
; for Gui options. UiTheme.Apply switches the dark (default) and light palettes.
class UiTheme {
    static Font := "Segoe UI"
    static CurrentTheme := "dark"
    static FontCaption := "s9"
    static FontBody := "s10"
    static FontTitle := "s11"
    static SpaceXS := 4
    static SpaceS := 8
    static SpaceM := 12
    static SpaceL := 16
    static ControlHeight := 28
    static SettingsW := 760
    static SettingsH := 500
    static SettingsNavW := 170
    static NavItemH := 34
    static DialogButtonW := 78
    static DialogButtonGap := 8
    static Brand := "F9CE1D"
    static OnBrand := "1C1C1C"
    static BrandText := "F9CE1D"
    static Bg := "282828"
    static Hover := "304F73"
    static Accent := "4A90D9"
    static OnAccent := "0A1929"
    static Divider := "3E3E3E"
    static CardBorder := "3A3A3A"
    static Thumb := "5A5A5A"
    static TextPrimary := "FFFFFF"
    static TextSecondary := "C0C0C0"
    static TextMuted := "A6A6A6"
    static TextError := "E57373"
    static ControlBg := "1F1F1F"
    static ToastInfo := "4A90D9"
    static ToastWarn := "D8A04A"
    static ToastError := "D86A6A"
    static BadgeBg := "313A45"
    static BadgeText := "C0CBD8"
    static GhostBg := "2F2F2F"
    static GhostText := "D0D0D0"
    static AiAccent := "8FC1F0"
    static AiAccentSoft := "9EC5EC"
    static AiText := "EEF0F3"
    static AiSourceText := "C6C6C6"
    static AiCode := "9EC5EC"
    static AiCodeBg := "1F1F1F"
    static AiTableHeaderBg := "313A45"
    static AiTableBorder := "3E3E3E"

    ; Logical (96 DPI) metrics; callers scale by A_ScreenDPI/96.
    static Radius := 8
    static RadiusSmall := 6
    static PanelWidth := 420
    static ToastWidth := 340

    ; Motion: short fades for transient surfaces. Hover/selection stays instant.
    static FadeInMs := 120
    static FadeOutMs := 90
    static MotionStepMs := 16

    static Apply(theme) {
        light := (theme = "light")
        UiTheme.CurrentTheme := light ? "light" : "dark"
        ; Brand yellow stays the same in both themes; contrast is guaranteed
        ; by pairing it with the dark OnBrand ink rather than light text.
        UiTheme.Brand := "F9CE1D"
        UiTheme.OnBrand := "1C1C1C"
        if light {
            UiTheme.Bg := "F3F3F3"
            UiTheme.BrandText := "8A6500"
            UiTheme.Hover := "DCEBFA"
            UiTheme.Accent := "0067C0"
            UiTheme.OnAccent := "FFFFFF"
            UiTheme.Divider := "DADADA"
            UiTheme.CardBorder := "D0D0D0"
            UiTheme.Thumb := "A0A0A0"
            UiTheme.TextPrimary := "1A1A1A"
            UiTheme.TextSecondary := "3C3C3C"
            UiTheme.TextMuted := "5D5D5D"
            UiTheme.TextError := "B3261E"
            UiTheme.ControlBg := "FFFFFF"
            UiTheme.ToastInfo := "0067C0"
            UiTheme.ToastWarn := "9D5D00"
            UiTheme.ToastError := "C42B1C"
            UiTheme.BadgeBg := "005A9E"
            UiTheme.BadgeText := "FFFFFF"
            UiTheme.GhostBg := "E7E7E7"
            UiTheme.GhostText := "333333"
            UiTheme.AiAccent := "005A9E"
            UiTheme.AiAccentSoft := "D6E7F8"
            UiTheme.AiText := "1A1A1A"
            UiTheme.AiSourceText := "555555"
            UiTheme.AiCode := "0B4F7A"
            UiTheme.AiCodeBg := "E8EEF5"
            UiTheme.AiTableHeaderBg := "DCEBFA"
            UiTheme.AiTableBorder := "C8CDD3"
        } else {
            UiTheme.Bg := "282828"
            UiTheme.BrandText := "F9CE1D"
            UiTheme.Hover := "304F73"
            UiTheme.Accent := "4A90D9"
            UiTheme.OnAccent := "0A1929"
            UiTheme.Divider := "3E3E3E"
            UiTheme.CardBorder := "3A3A3A"
            UiTheme.Thumb := "5A5A5A"
            UiTheme.TextPrimary := "FFFFFF"
            UiTheme.TextSecondary := "C0C0C0"
            UiTheme.TextMuted := "A6A6A6"
            UiTheme.TextError := "E57373"
            UiTheme.ControlBg := "1F1F1F"
            UiTheme.ToastInfo := "4A90D9"
            UiTheme.ToastWarn := "D8A04A"
            UiTheme.ToastError := "D86A6A"
            UiTheme.BadgeBg := "313A45"
            UiTheme.BadgeText := "C0CBD8"
            UiTheme.GhostBg := "2F2F2F"
            UiTheme.GhostText := "D0D0D0"
            UiTheme.AiAccent := "8FC1F0"
            UiTheme.AiAccentSoft := "9EC5EC"
            UiTheme.AiText := "EEF0F3"
            UiTheme.AiSourceText := "C6C6C6"
            UiTheme.AiCode := "9EC5EC"
            UiTheme.AiCodeBg := "1F1F1F"
            UiTheme.AiTableHeaderBg := "313A45"
            UiTheme.AiTableBorder := "3E3E3E"
        }
    }
}

; Window-shape helper. On Windows 11, let DWM round the window so the edge is
; antialiased and follows the system shadow; older systems keep the region
; fallback. A window region disables DWM rounding, so the two paths are
; mutually exclusive.
class UiSurface {
    static Round(hwnd, width, height, radius) {
        if UiSurface._IsWindows11() {
            preference := 2  ; DWMWCP_ROUND
            try {
                if DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 33,
                    "Int*", &preference, "Int", 4) = 0
                    return true
            }
        }
        try {
            WinSetRegion("0-0 w" . width . " h" . height . " r" . radius . "-" . radius, hwnd)
            return true
        } catch {
            return false
        }
    }

    static ClearRegion(hwnd) {
        try DllCall("user32\SetWindowRgn", "Ptr", hwnd, "Ptr", 0, "Int", 1)
    }

    static _IsWindows11() {
        if InStr(A_OSVersion, "WIN_11")
            return true
        if RegExMatch(A_OSVersion, "^10\.0\.(\d+)", &m)
            return Integer(m[1]) >= 22000
        return false
    }
}

; One-pixel themed edge shared by the floating surfaces. The four thin Static
; controls sit above the content and are transparent to the mouse so the
; launcher, action menu, translation/result windows and AI chat all show the
; same visible border in dark and light themes.
class UiFrameBorder {
    Controls := []
    Thickness := 1
    Color := ""

    __New(gui, width, height, thickness := 0, color := "") {
        if (thickness <= 0)
            thickness := Max(1, Round(A_ScreenDPI / 96))
        if (color = "")
            color := UiTheme.Divider
        this.Thickness := thickness
        this.Color := color
        this.Top := gui.Add("Text", Format("x0 y0 w{} h{} +E0x20 Background{}",
            width, thickness, color), "")
        this.Bottom := gui.Add("Text", Format("x0 y{} w{} h{} +E0x20 Background{}",
            height - thickness, width, thickness, color), "")
        this.Left := gui.Add("Text", Format("x0 y0 w{} h{} +E0x20 Background{}",
            thickness, height, color), "")
        this.Right := gui.Add("Text", Format("x{} y0 w{} h{} +E0x20 Background{}",
            width - thickness, thickness, height, color), "")
        this.Controls := [this.Top, this.Bottom, this.Left, this.Right]
    }

    Resize(width, height) {
        this.Top.Move(, , width, this.Thickness)
        this.Bottom.Move(, height - this.Thickness, width, this.Thickness)
        this.Left.Move(, , this.Thickness, height)
        this.Right.Move(width - this.Thickness, , this.Thickness, height)
    }

    SetVisible(visible) {
        for ctrl in this.Controls
            try ctrl.Visible := visible
    }
}
