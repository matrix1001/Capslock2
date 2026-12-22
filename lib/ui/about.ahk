; Small About window; all data is passed in so this stays a pure view. Update
; checks are explicit only: the caller owns the network work and invokes the
; completion callback with a Result.
class AboutUi {
    static Show(info, onCheckUpdate := "") {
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
        checkBtn := aboutGui.Add("Button", "x124 y188 w100", Strings.T("检查更新"))
        downloadBtn := aboutGui.Add("Button", "x230 y188 w100", Strings.T("下载新版"))
        downloadBtn.Visible := false
        closeBtn := aboutGui.Add("Button", "x348 y188 w90", Strings.T("关闭"))
        aboutGui.SetFont("s9 c" . UiTheme.TextMuted, "Segoe UI")
        status := aboutGui.Add("Text", "x18 y222 w420 h24", "")
        state := {Closed: false, Checking: false, onCheckUpdate: onCheckUpdate, onDone: "", Url: ""}
        if IsObject(onCheckUpdate) {
            state.onDone := (outcome) => AboutUi._UpdateOutcome(state, status, checkBtn, downloadBtn, info["Version"], outcome)
            checkBtn.OnEvent("Click", (*) => AboutUi._StartUpdateCheck(state, status, checkBtn))
        } else {
            checkBtn.Enabled := false
        }
        downloadBtn.OnEvent("Click", (*) => (state.Url != "" ? Run(state.Url) : 0))
        closeBtn.OnEvent("Click", (*) => (state.Closed := true, aboutGui.Destroy()))
        aboutGui.OnEvent("Escape", (*) => (state.Closed := true, aboutGui.Destroy()))
        aboutGui.OnEvent("Close", (*) => (state.Closed := true))
        UiDark.Apply(aboutGui)
        aboutGui.Show("w456 h264")
        UiDark.AfterShow(aboutGui)
    }

    static _StartUpdateCheck(state, status, checkBtn) {
        if state.Checking or state.Closed
            return
        state.Checking := true
        checkBtn.Enabled := false
        status.Value := Strings.T("正在检查更新…")
        state.onCheckUpdate.Call(state.onDone)
    }

    static _UpdateOutcome(state, status, checkBtn, downloadBtn, currentVersion, outcome) {
        if state.Closed
            return
        state.Checking := false
        try checkBtn.Enabled := true
        if not outcome.Ok {
            status.Value := Strings.T("检查更新失败：") . outcome.Failure.Message
            return
        }
        release := outcome.Value
        if release.Newer {
            state.Url := release.Url
            downloadBtn.Visible := true
            status.Value := Format(Strings.T("发现新版本 {}（当前 {}）"), release.Version, currentVersion)
        } else {
            status.Value := Format(Strings.T("已是最新版本（{}）"), currentVersion)
        }
    }
}
