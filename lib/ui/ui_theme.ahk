; Shared visual tokens for the dark overlay surfaces (action menu, result
; popup, prompt input, toasts). Colors are bare RGB strings so callers can
; prefix them with "c"/"Background" for Gui options. Keeping them here is what
; keeps the four overlays looking like one family.
class UiTheme {
    static Font := "Segoe UI"
    static Bg := "282828"
    static Hover := "3D4A59"
    static Accent := "4A90D9"
    static Divider := "3E3E3E"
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

    ; Logical (96 DPI) metrics; callers scale by A_ScreenDPI/96.
    static Radius := 8
    static PanelWidth := 420
    static ToastWidth := 340

    ; Motion: short fades for transient surfaces. Hover/selection stays instant.
    static FadeInMs := 120
    static FadeOutMs := 90
    static MotionStepMs := 16
}
