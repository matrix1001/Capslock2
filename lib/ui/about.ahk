; Small About window; all data is passed in so this stays a pure view.
class AboutUi {
    static Show(info) {
        aboutGui := Gui(, Strings.T("关于 Capslock2"))
        aboutGui.BackColor := "c" . UiTheme.Bg
        aboutGui.SetFont("s12 c" . UiTheme.TextPrimary, "Segoe UI")
        aboutGui.Add("Text", "x18 y16 w420", "Capslock2")
        aboutGui.SetFont("s9 c" . UiTheme.TextMuted, "Segoe UI")
        aboutGui.Add("Text", "x18 y46 w420", Format(Strings.T("版本 {}   ·   AutoHotkey {}"), info["Version"], info["AhkVersion"]))
        aboutGui.SetFont("s9 c" . UiTheme.TextPrimary, "Segoe UI")
        aboutGui.Add("Text", "x18 y78 w420", Strings.T("配置文件"))
        aboutGui.Add("Edit", "x18 y96 w420 ReadOnly", info["Config"])
        aboutGui.Add("Text", "x18 y130 w420", Strings.T("脚本"))
        aboutGui.Add("Edit", "x18 y148 w420 ReadOnly", info["Script"])
        aboutGui.Add("Button", "x18 y188 w100", "GitHub").OnEvent("Click", (*) => Run(info["Repo"]))
        aboutGui.Add("Button", "x348 y188 w90", Strings.T("关闭")).OnEvent("Click", (*) => aboutGui.Destroy())
        aboutGui.OnEvent("Escape", (*) => aboutGui.Destroy())
        aboutGui.OnEvent("Close", (*) => aboutGui.Destroy())
        UiDark.Apply(aboutGui)
        aboutGui.Show("w456 h232")
        UiDark.AfterShow(aboutGui)
    }
}
