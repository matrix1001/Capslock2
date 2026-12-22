; Explicit, user-triggered update check. No startup polling, telemetry or
; automatic download: Check() contacts GitHub Releases once and reports a
; Result to the caller. The network work stays async through HttpClient.
class UpdateChecker {
    static LatestUrl := "https://api.github.com/repos/matrix1001/Capslock2/releases/latest"
    static FallbackUrl := "https://github.com/matrix1001/Capslock2/releases/latest"
    static _timerName := "update.poll"

    _http := ""
    _tasks := ""
    _request := ""
    _deadline := 0
    _onDone := ""

    __New(http, tasks) {
        this._http := http
        this._tasks := tasks
    }

    Check(currentVersion, proxyMode, onDone) {
        this.Cancel()
        this._onDone := onDone
        headers := Map(
            "Accept", "application/vnd.github+json",
            "User-Agent", "Capslock2/" . currentVersion
        )
        started := this._http.BeginGet(UpdateChecker.LatestUrl, headers, 10000, proxyMode)
        if not started.Ok {
            this._Complete(started)
            return
        }
        this._request := started.Value
        this._deadline := A_TickCount + 15000
        this._tasks.Every(UpdateChecker._timerName, 100, this._Poll.Bind(this, currentVersion))
    }

    Cancel() {
        this._tasks.Cancel(UpdateChecker._timerName)
        if IsObject(this._request) {
            try this._request.Abort()
        }
        this._request := ""
        this._deadline := 0
        this._onDone := ""
    }

    _Poll(currentVersion) {
        if not IsObject(this._request) {
            this._tasks.Cancel(UpdateChecker._timerName)
            return
        }
        outcome := this._request.Poll()
        if (outcome.State = "pending") {
            if (A_TickCount < this._deadline)
                return
            this._request := ""
            this._tasks.Cancel(UpdateChecker._timerName)
            this._Complete(Result.FailWith("timeout", "update check timed out", "update"))
            return
        }
        this._request := ""
        this._deadline := 0
        this._tasks.Cancel(UpdateChecker._timerName)
        if (outcome.State = "error") {
            this._Complete(Result.Fail(outcome.Failure))
            return
        }
        this._Complete(UpdateChecker.ParseRelease(outcome.Text, currentVersion))
    }

    _Complete(outcome) {
        callback := this._onDone
        this._onDone := ""
        if IsObject(callback)
            try callback.Call(outcome)
    }

    ; Returns {Version, Url, Body, Newer}. Release URLs are restricted to this
    ; repository; malformed tags fall back to a safe "no usable release" error.
    static ParseRelease(bodyText, currentVersion) {
        parsed := Json.Parse(bodyText)
        if not parsed.Ok or not IsObject(parsed.Value) or not (parsed.Value is Map)
            return Result.FailWith("parse", "invalid release response", "update")
        data := parsed.Value
        if not data.Has("tag_name")
            return Result.FailWith("parse", "release response has no tag", "update")
        version := RegExReplace(Trim("" . data["tag_name"]), "^[vV]")
        if not RegExMatch(version, "^\d+\.\d+\.\d+$")
            return Result.FailWith("parse", "unsupported release version: " . version, "update")
        url := data.Has("html_url") ? Trim("" . data["html_url"]) : ""
        if not RegExMatch(url, "i)^https://github\.com/matrix1001/Capslock2/releases/")
            url := UpdateChecker.FallbackUrl
        body := data.Has("body") ? "" . data["body"] : ""
        return Result.Success({
            Version: version,
            Url: url,
            Body: body,
            Newer: UpdateChecker.CompareVersions(currentVersion, version) < 0
        })
    }

    ; Numeric semantic-version comparison; supports an optional leading v.
    ; Pre-release suffixes are ignored for the release feed comparison.
    static CompareVersions(left, right) {
        leftParts := UpdateChecker._VersionParts(left)
        rightParts := UpdateChecker._VersionParts(right)
        if not IsObject(leftParts) or not IsObject(rightParts)
            return 0
        loop 3 {
            if (leftParts[A_Index] < rightParts[A_Index])
                return -1
            if (leftParts[A_Index] > rightParts[A_Index])
                return 1
        }
        return 0
    }

    static _VersionParts(version) {
        if not RegExMatch("" . version, "^[vV]?(\d+)\.(\d+)\.(\d+)", &match)
            return ""
        return [Integer(match[1]), Integer(match[2]), Integer(match[3])]
    }
}
