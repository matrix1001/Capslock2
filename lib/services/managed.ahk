; Managed processes/tasks/services. State changes are reported through a
; callback; the panel and tray are UI concerns.
class ManagedService {
    _config := ""
    _process := ""
    _reporter := ""
    _tasks := ""
    _entries := []
    _byName := Map()
    _pending := Map()
    _listeners := []
    _generation := 0
    _opSeq := 0

    __New(config, process, reporter, tasks) {
        this._config := config
        this._process := process
        this._reporter := reporter
        this._tasks := tasks
        this.Reload()
    }

    AddListener(fn) {
        this._listeners.Push(fn)
    }

    Reload() {
        ; A reload can happen while an action is queued or polling. Only an
        ; operation whose target definition is unchanged survives: it keeps the
        ; lock and later writes into the new entry. A changed/removed definition
        ; cancels the old operation (its timer callbacks check the token and
        ; generation), so it can never start an obsolete target or mark the new
        ; definition Running/Stopped.
        inFlight := this._pending
        for key, op in inFlight
            op.Cancelled := true
        this._generation += 1
        this._entries := this._config.GetManagedEntries()
        this._byName := Map()
        this._pending := Map()
        for entry in this._entries {
            key := StrLower(entry["Name"])
            this._byName[key] := entry
            if inFlight.Has(key) {
                op := inFlight[key]
                if (op.Definition != this._DefinitionKey(entry))
                    continue
                op.Cancelled := false
                op.Generation := this._generation
                op.Name := entry["Name"]
                this._pending[key] := op
                entry["State"] := op.Action = "start" ? "StartPending" : "StopPending"
                entry["Detail"] := Strings.T("已排队")
            }
        }
        this.Refresh()
    }

    Refresh() {
        for entry in this._entries {
            if this._pending.Has(StrLower(entry["Name"]))
                continue
            probed := this._SafeProbe(entry)
            entry["State"] := probed.State
            entry["Detail"] := probed.Detail
        }
        this._Changed()
    }

    GetEntries() => this._entries

    Counts() {
        counts := Map(
            "Total", this._entries.Length,
            "Running", 0, "Error", 0, "Pending", 0,
            "Startable", 0, "Stoppable", 0
        )
        for entry in this._entries {
            state := entry["State"]
            if (state = "Running")
                counts["Running"] += 1
            else if (state = "Error")
                counts["Error"] += 1
            else if (state = "StartPending" or state = "StopPending")
                counts["Pending"] += 1
            if (state = "Stopped" or state = "Error")
                counts["Startable"] += 1
            if (state = "Running" or state = "StartPending")
                counts["Stoppable"] += 1
        }
        return counts
    }

    StartAll() {
        queued := 0
        for entry in this._entries {
            state := entry["State"]
            if (state = "Stopped" or state = "Error") {
                outcome := this.Start(entry["Name"])
                if outcome.Ok
                    queued += 1
            }
        }
        return Result.Success(queued)
    }

    StopAll() {
        queued := 0
        for entry in this._entries {
            state := entry["State"]
            if (state = "Running" or state = "StartPending") {
                outcome := this.Stop(entry["Name"])
                if outcome.Ok
                    queued += 1
            }
        }
        return Result.Success(queued)
    }

    OpenUI(name) {
        entry := this._Find(name)
        if not IsObject(entry) or entry["OpenUI"] = ""
            return Result.FailWith("bad_config", Strings.T("没有配置 OpenUI 命令"), name)
        try Run(entry["OpenUI"])
        catch as e
            return Result.FailWith("failed", e.Message, name)
        return Result.Success()
    }

    Snapshot() {
        out := []
        for entry in this._entries {
            out.Push(Map(
                "Name", entry["Name"],
                "Kind", entry["Kind"],
                "State", entry["State"],
                "Detail", entry["Detail"]
            ))
        }
        return out
    }

    GetStatus(name) {
        entry := this._Find(name)
        if not IsObject(entry)
            return {State: "Unknown", Detail: Strings.T("条目不存在")}
        return {State: entry["State"], Detail: entry["Detail"]}
    }

    Start(name) => this._Queue(name, "start")
    Stop(name) => this._Queue(name, "stop")

    Toggle(name) {
        entry := this._Find(name)
        if not IsObject(entry)
            return Result.FailWith("bad_config", Strings.T("后台托管条目不存在"), name)
        if (entry["State"] = "Running" or entry["State"] = "StartPending")
            return this.Stop(name)
        return this.Start(name)
    }

    _Queue(name, action) {
        entry := this._Find(name)
        if not IsObject(entry)
            return Result.FailWith("bad_config", Strings.T("后台托管条目不存在"), name)
        key := StrLower(entry["Name"])
        if this._pending.Has(key)
            return Result.FailWith("busy", Strings.T("已有操作在执行"), name)

        target := action = "start" ? "Running" : "Stopped"
        if (entry["State"] = target)
            return Result.Success("noop")

        op := {
            Token: ++this._opSeq,
            Name: entry["Name"],
            NameKey: key,
            Action: action,
            Definition: this._DefinitionKey(entry),
            Generation: this._generation,
            Cancelled: false,
            Expected: target,
            TimeoutMs: 0,
            TimeoutFailure: "",
            Deadline: 0,
            ServicePid: 0,
            CodeFile: "",
            OutFile: ""
        }
        this._pending[key] := op
        entry["State"] := action = "start" ? "StartPending" : "StopPending"
        entry["Detail"] := Strings.T("已排队")
        this._Changed()
        this._tasks.Once(() => this._RunAction(op))
        return Result.Success("queued")
    }

    _DefinitionKey(entry) {
        return entry["Kind"] . "|" . entry["Process"] . "|" . entry["Task"] . "|"
            . entry["Service"] . "|" . entry["StartCommand"] . "|" . entry["StopCommand"]
    }

    _IsCurrent(op) {
        if op.Cancelled
            return false
        key := op.NameKey
        if not this._pending.Has(key) or this._pending[key].Token != op.Token
            return false
        entry := this._Find(op.Name)
        return IsObject(entry) and this._DefinitionKey(entry) = op.Definition
    }

    _ClearPending(op) {
        key := op.NameKey
        if (this._pending.Has(key) and this._pending[key].Token = op.Token)
            this._pending.Delete(key)
    }

    _RunAction(op) {
        if not this._IsCurrent(op)
            return
        entry := this._Find(op.Name)
        if not IsObject(entry)
            return
        if (op.Action = "start")
            this._BeginStart(op, entry)
        else
            this._BeginStop(op, entry)
    }

    ; Polling is done from TaskHost timers so a slow start/stop never sleeps
    ; inside the UI thread. Each tick re-checks the operation token; Reload can
    ; cancel the operation between ticks.
    _BeginWait(op, entry, expected, timeoutMs, timeoutFailure := "") {
        op.Expected := expected
        op.TimeoutMs := timeoutMs
        op.TimeoutFailure := timeoutFailure
        op.Deadline := A_TickCount + timeoutMs
        this._PollWait(op)
    }

    _PollWait(op) {
        if not this._IsCurrent(op)
            return
        entry := this._Find(op.Name)
        if not IsObject(entry)
            return
        probed := this._SafeProbe(entry)
        if (probed.State = op.Expected) {
            this._CompleteProbe(op, entry, probed)
            return
        }
        if (A_TickCount >= op.Deadline) {
            if (op.TimeoutFailure != "") {
                this._CompleteFailure(op, entry, Failure("timeout", op.TimeoutFailure, entry["Name"]))
                return
            }
            probed.Detail := probed.Detail . " (no change after " . Round(op.TimeoutMs / 1000) . "s)"
            this._CompleteProbe(op, entry, probed)
            return
        }
        this._tasks.Once(() => this._PollWait(op), 150)
    }

    _CompleteProbe(op, entry, final) {
        if not this._IsCurrent(op)
            return
        entry["State"] := final.State
        entry["Detail"] := final.Detail
        this._ClearPending(op)
        this._Changed()
        if (final.State != op.Expected)
            this._reporter.Warn(entry["Name"] . (op.Action = "start" ? Strings.T(" 未能启动：") : Strings.T(" 未能停止：")) . final.Detail)
    }

    _CompleteFailure(op, entry, fail) {
        if not this._IsCurrent(op)
            return
        entry["State"] := "Error"
        entry["Detail"] := fail.Message
        this._ClearPending(op)
        this._Changed()
        this._reporter.Warn(Strings.T("后台托管 ") . entry["Name"] . " " . (op.Action = "start" ? Strings.T("启动失败：") : Strings.T("停止失败：")) . fail.Message)
    }

    _TimeoutFor(entry) {
        return entry["Kind"] = "service" ? 30000 : 5000
    }

    _Find(name) {
        key := StrLower(name)
        return this._byName.Has(key) ? this._byName[key] : ""
    }

    _Changed() {
        for fn in this._listeners
            try fn.Call()
    }

    ; === Probes ===
    _SafeProbe(entry) {
        try {
            return this._Probe(entry)
        } catch as e {
            return {State: "Error", Detail: e.Message}
        }
    }

    _Probe(entry) {
        switch entry["Kind"] {
            case "process":
                return this._ProbeProcess(entry)
            case "task":
                return this._ProbeTask(entry)
            case "service":
                return this._ProbeService(entry)
            default:
                return {State: "Error", Detail: Strings.T("Kind 必须是 process、task 或 service")}
        }
    }

    _ProbeProcess(entry) {
        if (entry["Process"] = "")
            return {State: "Error", Detail: Strings.T("Process 为空")}
        pid := this._process.Exists(entry["Process"])
        return pid ? {State: "Running", Detail: "PID " . pid} : {State: "Stopped", Detail: Strings.T("未运行")}
    }

    _ProbeTask(entry) {
        if (entry["Task"] = "")
            return {State: "Error", Detail: Strings.T("Task 为空")}
        try {
            task := this._GetTask(entry["Task"])
            switch task.State {
                case 1:
                    return {State: "Disabled", Detail: Strings.T("任务已禁用")}
                case 2:
                    return {State: "StartPending", Detail: Strings.T("已排队")}
                case 3:
                    return {State: "Stopped", Detail: Strings.T("就绪")}
                case 4:
                    return {State: "Running", Detail: Strings.T("运行中")}
                default:
                    return {State: "Unknown", Detail: Strings.T("任务状态 ") . task.State}
            }
        } catch as e {
            return {State: "Error", Detail: this._MapError(e).Message}
        }
    }

    _ProbeService(entry) {
        if (entry["Service"] = "")
            return {State: "Error", Detail: Strings.T("Service 为空")}

        manager := DllCall("Advapi32\OpenSCManagerW", "Ptr", 0, "Ptr", 0, "UInt", 0x0001, "Ptr")
        if not manager
            return {State: "Error", Detail: this._MapWin32(A_LastError).Message}

        serviceHandle := 0
        try {
            serviceHandle := DllCall("Advapi32\OpenServiceW", "Ptr", manager, "Str", entry["Service"], "UInt", 0x0004, "Ptr")
            if not serviceHandle
                return {State: "Error", Detail: this._MapWin32(A_LastError).Message}

            status := Buffer(28, 0)
            if not DllCall("Advapi32\QueryServiceStatus", "Ptr", serviceHandle, "Ptr", status)
                return {State: "Error", Detail: this._MapWin32(A_LastError).Message}

            state := NumGet(status, 4, "UInt")
            switch state {
                case 1:
                    return {State: "Stopped", Detail: Strings.T("已停止")}
                case 2:
                    return {State: "StartPending", Detail: Strings.T("正在启动")}
                case 3:
                    return {State: "StopPending", Detail: Strings.T("正在停止")}
                case 4:
                    return {State: "Running", Detail: Strings.T("运行中")}
                case 5:
                    return {State: "StartPending", Detail: Strings.T("继续挂起")}
                case 6:
                    return {State: "StopPending", Detail: Strings.T("暂停挂起")}
                case 7:
                    return {State: "Unknown", Detail: Strings.T("服务已暂停")}
                default:
                    return {State: "Unknown", Detail: Strings.T("服务状态 ") . state}
            }
        } finally {
            if serviceHandle
                DllCall("Advapi32\CloseServiceHandle", "Ptr", serviceHandle)
            DllCall("Advapi32\CloseServiceHandle", "Ptr", manager)
        }
    }

    ; === Actions ===
    _BeginStart(op, entry) {
        switch entry["Kind"] {
            case "process":
                if (entry["StartCommand"] = "") {
                    this._CompleteFailure(op, entry, Failure("bad_config", Strings.T("StartCommand 为空"), entry["Name"]))
                    return
                }
                try this._process.RunHidden(entry["StartCommand"])
                catch as e {
                    mapped := this._MapError(e)
                    this._CompleteFailure(op, entry, Failure(mapped.Code, e.Message, entry["Name"]))
                    return
                }
                this._BeginWait(op, entry, "Running", this._TimeoutFor(entry))
            case "task":
                try this._GetTask(entry["Task"]).Run("")
                catch as e {
                    mapped := this._MapError(e)
                    this._CompleteFailure(op, entry, Failure(mapped.Code, e.Message, entry["Name"]))
                    return
                }
                this._BeginWait(op, entry, "Running", this._TimeoutFor(entry))
            case "service":
                this._BeginServiceCommand(op, entry)
            default:
                this._CompleteFailure(op, entry, Failure("bad_config", Strings.T("Kind 无效"), entry["Name"]))
        }
    }

    _BeginStop(op, entry) {
        switch entry["Kind"] {
            case "process":
                name := entry["Process"]
                if not this._process.Exists(name) {
                    this._BeginWait(op, entry, "Stopped", this._TimeoutFor(entry))
                    return
                }
                if (entry["StopCommand"] != "") {
                    try this._process.RunHidden(entry["StopCommand"])
                    catch as e {
                        mapped := this._MapError(e)
                        this._CompleteFailure(op, entry, Failure(mapped.Code, e.Message, name))
                        return
                    }
                    this._BeginWait(op, entry, "Stopped", 15000, Strings.T("进程 15 秒后仍在运行"))
                    return
                }
                try this._process.Kill(name)
                catch as e {
                    mapped := this._MapError(e)
                    this._CompleteFailure(op, entry, Failure(mapped.Code, e.Message, name))
                    return
                }
                this._BeginWait(op, entry, "Stopped", 3000, Strings.T("进程 3 秒后仍在运行"))
            case "task":
                try this._GetTask(entry["Task"]).Stop(0)
                catch as e {
                    mapped := this._MapError(e)
                    this._CompleteFailure(op, entry, Failure(mapped.Code, e.Message, entry["Name"]))
                    return
                }
                this._BeginWait(op, entry, "Stopped", this._TimeoutFor(entry))
            case "service":
                this._BeginServiceCommand(op, entry)
            default:
                this._CompleteFailure(op, entry, Failure("bad_config", Strings.T("Kind 无效"), entry["Name"]))
        }
    }

    _BeginServiceCommand(op, entry) {
        service := entry["Service"]
        if (service = "") {
            this._CompleteFailure(op, entry, Failure("bad_config", Strings.T("Service 为空"), "managed"))
            return
        }
        ; cmd metacharacters would break (or inject into) the wrapper below.
        if RegExMatch(service, '[&|<>^%!"`r`n]') {
            this._CompleteFailure(op, entry, Failure("bad_config", Strings.T("Service 名称包含不支持的字符"), "managed"))
            return
        }

        rnd := Random(100000, 999999)
        codeFile := Format("{}\capslock2_sc_{}.code", A_Temp, rnd)
        outFile := Format("{}\capslock2_sc_{}.txt", A_Temp, rnd)
        ; ProcessExitCode is not available for an elevated *RunAs launch, so the
        ; elevated cmd writes %ERRORLEVEL% to a file. /v:on makes !ERRORLEVEL!
        ; expand after sc.exe ran instead of while the line is parsed.
        command := 'cmd.exe /v:on /c ""' . A_WinDir . '\System32\sc.exe" ' . op.Action
            . ' "' . service . '" > "' . outFile . '" 2>&1 & echo !ERRORLEVEL! > "' . codeFile . '""'
        try {
            pid := this._process.RunElevated(command)
        } catch as e {
            mapped := this._MapError(e)
            this._CompleteFailure(op, entry, Failure(mapped.Code, e.Message, service))
            return
        }
        op.ServicePid := pid
        op.CodeFile := codeFile
        op.OutFile := outFile
        op.Deadline := A_TickCount + 30000
        op.TimeoutMs := 30000
        this._PollServiceCommand(op)
    }

    _PollServiceCommand(op) {
        if not this._IsCurrent(op) {
            this._OrphanService(op)
            return
        }
        entry := this._Find(op.Name)
        if not IsObject(entry)
            return
        if (op.ServicePid and this._process.Exists(op.ServicePid)) {
            if (A_TickCount >= op.Deadline) {
                killed := false
                try killed := this._process.KillTree(op.ServicePid)
                catch
                    killed := false
                if killed
                    this._DeleteServiceFiles(op)
                this._CompleteFailure(op, entry, Failure("timeout", Strings.T("提权/服务命令超时"), entry["Service"]))
                return
            }
            this._tasks.Once(() => this._PollServiceCommand(op), 150)
            return
        }
        ; The elevated helper exited (or never got a PID). Its temp files are
        ; read and removed only now, after the process is confirmed gone.
        outcome := ""
        try {
            output := FileExist(op.OutFile) ? Trim(FileRead(op.OutFile, "UTF-8"), "`r`n ") : ""
            outcome := ManagedService.ServiceExitResult(this._ReadExitCode(op.CodeFile), output, entry["Service"])
        } catch as e {
            mapped := this._MapError(e)
            outcome := Result.FailWith(mapped.Code, e.Message, entry["Service"])
        }
        this._DeleteServiceFiles(op)
        if not outcome.Ok {
            this._CompleteFailure(op, entry, outcome.Failure)
            return
        }
        this._BeginWait(op, entry, op.Action = "start" ? "Running" : "Stopped", this._TimeoutFor(entry))
    }

    ; A reload may cancel an operation while its elevated helper is still
    ; running. Keep sweeping without writing state so temp files are removed
    ; only after the process exits (or after a confirmed kill).
    _OrphanService(op) {
        if (op.CodeFile = "")
            return
        if (op.ServicePid and this._process.Exists(op.ServicePid)) {
            if (A_TickCount >= op.Deadline) {
                killed := false
                try killed := this._process.KillTree(op.ServicePid)
                catch
                    killed := false
                if killed
                    this._DeleteServiceFiles(op)
                return
            }
            this._tasks.Once(() => this._OrphanService(op), 150)
            return
        }
        this._DeleteServiceFiles(op)
    }

    _DeleteServiceFiles(op) {
        if (op.CodeFile != "") {
            try FileDelete(op.CodeFile)
            op.CodeFile := ""
        }
        if (op.OutFile != "") {
            try FileDelete(op.OutFile)
            op.OutFile := ""
        }
    }

    _ReadExitCode(path) {
        if not FileExist(path)
            return -1
        raw := Trim(FileRead(path, "UTF-8"), "`r`n ")
        return RegExMatch(raw, "^-?\d+$") ? Integer(raw) : -1
    }

    ; Maps the wrapper's exit code to the same failure taxonomy used by the
    ; service probes, so access_denied/not_found/disabled reach the UI.
    static ServiceExitResult(code, output, service) {
        if (code = 0)
            return Result.Success()
        if (code = -1)
            return Result.FailWith("failed", Strings.T("无法读取服务命令的退出码"), service)
        mapped := ManagedService.MapWin32(code)
        detail := Trim(output, "`r`n ")
        message := mapped.Message . (detail != "" ? Strings.T("：") . SubStr(detail, 1, 200) : "")
        return Result.FailWith(mapped.Code, message, service)
    }

    _GetTask(name) {
        scheduler := ComObject("Schedule.Service")
        scheduler.Connect()
        folder := scheduler.GetFolder("\")
        parts := StrSplit(Trim(name, "\"), "\")
        taskName := parts.Pop()
        for part in parts
            folder := folder.GetFolder(part)
        return folder.GetTask(taskName)
    }

    ; === Failure mapping ===
    static MapWin32(code) {
        switch code {
            case 5:
                return Failure("access_denied", Strings.T("拒绝访问"), "managed")
            case 2, 1060:
                return Failure("not_found", Strings.T("未找到"), "managed")
            case 1072:
                return Failure("disabled", Strings.T("服务或任务已禁用"), "managed")
            case 1053:
                return Failure("timeout", Strings.T("服务无响应"), "managed")
            default:
                return Failure("failed", Strings.T("Win32 错误 ") . code, "managed")
        }
    }

    _MapWin32(code) => ManagedService.MapWin32(code)

    _MapError(err) {
        message := err.Message
        lower := StrLower(message)
        if InStr(message, "0x80070002") or InStr(message, "0x80070003")
            return Failure("not_found", message, "managed")
        if InStr(message, "0x80070005") or InStr(message, "Access is denied")
            return Failure("access_denied", message, "managed")
        if InStr(message, "1223") or InStr(message, "0x800704c7") or InStr(lower, "cancelled") or InStr(lower, "canceled")
            return Failure("cancelled", message, "managed")
        return Failure("failed", message, "managed")
    }
}
