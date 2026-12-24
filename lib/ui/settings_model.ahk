; Model half of the settings window: reads, validates and applies values.
class SettingsModel {
    _config := ""
    _registry := ""
    _window := ""

    __New(config, registry, window) {
        this._config := config
        this._registry := registry
        this._window := window
    }

    Basic() {
        return Map(
            "Admin", this._config.Get("Basic", "Admin"),
            "StartUp", this._config.Get("Basic", "StartUp"),
            "DisableOnFullScreen", this._config.Get("Basic", "DisableOnFullScreen"),
            "ScriptMonitor", this._config.Get("Basic", "ScriptMonitor"),
            "SettingMonitor", this._config.Get("Basic", "SettingMonitor"),
            "DoubleTapLatch", this._config.Get("Basic", "DoubleTapLatch"),
            "DoubleTapMs", this._config.Get("Basic", "DoubleTapMs"),
            "ShowCapsHud", this._config.Get("Basic", "ShowCapsHud"),
            "Python", this._config.Get("Basic", "Python"),
            "PythonTimeout", this._config.Get("Basic", "PythonTimeout"),
            "Proxy", this._config.Get("Basic", "Proxy"),
            "ShortPress", this._config.Get("Basic", "ShortPress"),
            "PanicHotkey", this._config.Get("Basic", "PanicHotkey"),
            "Language", this._config.Get("Basic", "Language"),
            "Theme", this._config.Get("Basic", "Theme"),
            "MsgLevel", this._config.Get("Notify", "MsgLevel")
        )
    }

    Trans() {
        return Map(
            "SourceLanguage", this._config.Get("Trans", "SourceLanguage"),
            "TargetLanguage", this._config.Get("Trans", "TargetLanguage"),
            "MyMemoryKey", this._config.Get("Trans", "MyMemoryKey"),
            "CacheSize", this._config.Get("Trans", "CacheSize")
        )
    }

    Ocr() {
        return Map(
            "Engine", this._config.Get("OCR", "Engine"),
            "Language", this._config.Get("OCR", "Language")
        )
    }

    Ai() {
        return Map(
            "Enabled", this._config.Get("AI", "Enabled"),
            "BaseUrl", this._config.Get("AI", "BaseUrl"),
            "Model", this._config.Get("AI", "Model"),
            "ApiKey", this._config.Get("AI", "ApiKey"),
            "Timeout", this._config.Get("AI", "Timeout"),
            "Stream", this._config.Get("AI", "Stream"),
            "WebSearch", this._config.Get("AI", "WebSearch"),
            "MaxInputChars", this._config.Get("AI", "MaxInputChars"),
            "MaxTokens", this._config.Get("AI", "MaxTokens"),
            "MaxTurns", this._config.Get("AI", "MaxTurns"),
            "CacheSize", this._config.Get("AI", "CacheSize")
        )
    }

    ; [Id, Label, Enabled, Prompt, Model, MaxTokens, Temperature, Favorite],
    ; in file order.
    AiRows() {
        rows := []
        for entry in this._config.GetAiActions()
            rows.Push([
                entry["Id"], entry["Label"], entry["Enabled"] ? 1 : 0, entry["Prompt"],
                entry.Has("Model") ? entry["Model"] : "",
                entry.Has("MaxTokens") ? entry["MaxTokens"] : "",
                entry.Has("Temperature") ? entry["Temperature"] : "",
                (entry.Has("Favorite") and entry["Favorite"]) ? 1 : 0
            ])
        return rows
    }

    DefaultAiRows() {
        rows := []
        for id in ConfigStore.SeededAiActions
            rows.Push([id, "", 1, "", "", "", "", 0])
        return rows
    }

    ; An empty Prompt is valid only for the seeded ids: the runtime resolves
    ; those from the localized defaults. A custom action without a prompt
    ; would silently never appear in the menu.
    IsDefaultAiAction(id) {
        lower := StrLower(Trim(id))
        for known in ConfigStore.SeededAiActions {
            if (StrLower(known) = lower)
                return true
        }
        return false
    }

    ValidateAi(rows) {
        errors := []
        seen := Map()
        for row in rows {
            id := Trim(row[1])
            if (id = "") {
                errors.Push(Strings.T("AI 动作名称不能为空"))
                continue
            }
            if not RegExMatch(id, "^[A-Za-z0-9_-]{1,32}$") {
                errors.Push(Format(Strings.T("AI 动作名称只能用字母、数字、_ 或 -（最多 32 个）：{}"), id))
                continue
            }
            lower := StrLower(id)
            if seen.Has(lower)
                errors.Push(Format(Strings.T("重复的 AI 动作名称：{}"), id))
            seen[lower] := true
            if (lower = "__prompt__")
                errors.Push(Format(Strings.T("这个动作 ID 是保留的：{}"), id))
            if (Trim(row[4]) = "" and not this.IsDefaultAiAction(id))
                errors.Push(Format(Strings.T("AI 动作“{}”缺少提示词"), id))
            if InStr(row[2], "`r") or InStr(row[2], "`n")
                errors.Push(Format(Strings.T("AI 动作“{}”的标签不能换行"), id))
            model := Trim(this._AiCell(row, 5) . "")
            if InStr(model, "`r") or InStr(model, "`n")
                errors.Push(Format(Strings.T("AI 动作“{}”的模型名不能换行"), id))
            maxTokens := Trim(this._AiCell(row, 6) . "")
            if (maxTokens != "") {
                if not RegExMatch(maxTokens, "^\d+$")
                    errors.Push(Strings.T("AI 最大输出必须是 64-8192 tokens"))
                else if (Integer(maxTokens) < 64 or Integer(maxTokens) > 8192)
                    errors.Push(Strings.T("AI 最大输出必须是 64-8192 tokens"))
            }
            temperature := Trim(this._AiCell(row, 7) . "")
            if (temperature != "") {
                if not RegExMatch(temperature, "^\d+(\.\d+)?$")
                    errors.Push(Strings.T("AI 温度必须是 0-2"))
                else if (temperature + 0 > 2)
                    errors.Push(Strings.T("AI 温度必须是 0-2"))
            }
        }
        return errors
    }

    _AiCell(row, index) {
        if not IsObject(row) or row.Length < index
            return ""
        return row[index]
    }

    ApplyAi(values, rows) {
        for key in ["Enabled", "BaseUrl", "Model", "ApiKey", "Timeout", "Stream", "WebSearch", "MaxInputChars", "MaxTokens", "MaxTurns", "CacheSize"]
            this._config.Set("AI", key, values[key])
        ; Remove then re-add: Map assignment keeps the old slot, so the menu
        ; order would not follow the list otherwise.
        for entry in this._config.GetAiActions()
            this._config.RemoveSection("AI.Action." . entry["Id"])
        for row in rows {
            id := Trim(row[1])
            if (id = "")
                continue
            fields := Map("Enabled", row[3] ? "1" : "0")
            if (Trim(row[2]) != "")
                fields["Label"] := Trim(row[2])
            if (Trim(row[4]) != "")
                fields["Prompt"] := Trim(row[4])
            model := Trim(this._AiCell(row, 5) . "")
            if (model != "")
                fields["Model"] := model
            maxTokens := Trim(this._AiCell(row, 6) . "")
            if (maxTokens != "")
                fields["MaxTokens"] := maxTokens
            temperature := Trim(this._AiCell(row, 7) . "")
            if (temperature != "")
                fields["Temperature"] := temperature
            favoriteRaw := StrLower(Trim(this._AiCell(row, 8) . ""))
            if (favoriteRaw = "1" or favoriteRaw = "true" or favoriteRaw = "yes" or favoriteRaw = "on")
                fields["Favorite"] := "1"
            this._config.Replace("AI.Action." . id, fields)
        }
    }

    ; === Launcher extensions ===
    LauncherSettings() {
        return Map(
            "FileEnabled", this._config.Get("FileSearch", "Enabled"),
            "FileDirs", this._config.Get("FileSearch", "Dirs"),
            "FileExclude", this._config.Get("FileSearch", "Exclude"),
            "ClipEnabled", this._config.Get("ClipboardHistory", "Enabled"),
            "ClipLimit", this._config.Get("ClipboardHistory", "Limit")
        )
    }

    ; [Id, Label, Alias, Text (decoded multiline), Enabled].
    SnippetRows() {
        rows := []
        for entry in this._config.GetSnippets()
            rows.Push([entry["Id"], entry["Label"], entry["Alias"],
                LauncherSnippets.Decode(entry["Text"]), entry["Enabled"] ? 1 : 0])
        return rows
    }

    ; [Id, Label, Alias, Program, Arguments, WorkingDir, RunAsAdmin, Enabled].
    CustomCommandRows() {
        rows := []
        for entry in this._config.GetCustomCommands()
            rows.Push([entry["Id"], entry["Label"], entry["Alias"], entry["Program"],
                entry["Arguments"], entry["WorkingDir"], entry["RunAsAdmin"] ? 1 : 0,
                entry["Enabled"] ? 1 : 0])
        return rows
    }

    ValidateSnippets(rows) {
        errors := []
        seen := Map()
        for row in rows {
            id := Trim(row[1])
            if (id = "") {
                errors.Push(Strings.T("文本片段 ID 不能为空"))
                continue
            }
            if not RegExMatch(id, "^[^\[\]\r\n=]{1,64}$") {
                errors.Push(Format(Strings.T("文本片段 ID 不能包含 [ ] = 或换行（最多 64 个字符）：{}"), id))
                continue
            }
            lower := StrLower(id)
            if seen.Has(lower)
                errors.Push(Format(Strings.T("重复的文本片段 ID：{}"), id))
            seen[lower] := true
            if (Trim(row[4]) = "")
                errors.Push(Format(Strings.T("文本片段“{}”缺少正文"), id))
        }
        return errors
    }

    ValidateCustomCommands(rows) {
        errors := []
        seen := Map()
        for row in rows {
            id := Trim(row[1])
            if (id = "") {
                errors.Push(Strings.T("自定义命令 ID 不能为空"))
                continue
            }
            if not RegExMatch(id, "^[^\[\]\r\n=]{1,64}$") {
                errors.Push(Format(Strings.T("自定义命令 ID 不能包含 [ ] = 或换行（最多 64 个字符）：{}"), id))
                continue
            }
            lower := StrLower(id)
            if seen.Has(lower)
                errors.Push(Format(Strings.T("重复的自定义命令 ID：{}"), id))
            seen[lower] := true
            if (Trim(row[4]) = "")
                errors.Push(Format(Strings.T("自定义命令“{}”缺少 Program"), id))
        }
        return errors
    }

    ApplySnippets(rows) {
        for section in this._config.SectionNames() {
            if RegExMatch(section, "i)^Snippet\.")
                this._config.RemoveSection(section)
        }
        for row in rows {
            id := Trim(row[1])
            fields := Map("Text", LauncherSnippets.Encode(row[4]), "Enabled", row[5] ? "1" : "0")
            label := Trim(row[2])
            alias := Trim(row[3])
            if (label != "")
                fields["Label"] := label
            if (alias != "")
                fields["Alias"] := alias
            this._config.Replace("Snippet." . id, fields)
        }
    }

    ApplyCustomCommands(rows) {
        for section in this._config.SectionNames() {
            if RegExMatch(section, "i)^LauncherCommand\.")
                this._config.RemoveSection(section)
        }
        for row in rows {
            fields := Map(
                "Program", Trim(row[4]),
                "RunAsAdmin", row[7] ? "1" : "0",
                "Enabled", row[8] ? "1" : "0"
            )
            label := Trim(row[2])
            alias := Trim(row[3])
            arguments := Trim(row[5])
            workingDir := Trim(row[6])
            if (label != "")
                fields["Label"] := label
            if (alias != "")
                fields["Alias"] := alias
            if (arguments != "")
                fields["Arguments"] := arguments
            if (workingDir != "")
                fields["WorkingDir"] := workingDir
            this._config.Replace("LauncherCommand." . Trim(row[1]), fields)
        }
    }

    ApplyFileSearch(values) {
        this._config.Set("FileSearch", "Enabled", values["FileEnabled"])
        this._config.Set("FileSearch", "Dirs", Trim(values["FileDirs"]))
        this._config.Set("FileSearch", "Exclude", Trim(values["FileExclude"]))
    }

    ApplyClipboardHistory(values) {
        this._config.Set("ClipboardHistory", "Enabled", values["ClipEnabled"])
        this._config.Set("ClipboardHistory", "Limit", values["ClipLimit"])
    }

    AdapterNames() => this._registry.Names()

    AdapterInfo(name) {
        descriptor := this._registry.Get(name)
        if not IsObject(descriptor)
            return ""
        return {Help: descriptor.Help, Min: descriptor.MinArgs, Max: descriptor.MaxArgs}
    }

    KeymapLayers() {
        layers := ["Keymap"]
        for section in this._config.SectionNames() {
            if (section != "Keymap" and RegExMatch(section, "i)^Keymap_"))
                layers.Push(section)
        }
        return layers
    }

    KeymapRows(section) {
        rows := []
        for key, value in this._config.GetSection(section)
            rows.Push([key, value])
        return rows
    }

    SwitchRows() {
        rows := []
        for key, value in this._config.GetSection("Switch")
            rows.Push([key, value])
        return rows
    }

    ManagedRows() {
        rows := []
        for entry in this._config.GetManagedEntries()
            rows.Push([
                entry["Name"], entry["Kind"], entry["Process"], entry["Task"],
                entry["Service"], entry["StartCommand"], entry["StopCommand"], entry["OpenUI"]
            ])
        return rows
    }

    ValidateManaged(rows) {
        errors := []
        seen := Map()
        for row in rows {
            name := Trim(row[1])
            if (name = "") {
                errors.Push(Strings.T("后台托管条目名称不能为空"))
                continue
            }
            if not RegExMatch(name, "^[^\[\]\r\n=]+$") {
                errors.Push(Strings.T("后台托管条目名称不能包含 [ ] = 或换行"))
                continue
            }
            lower := StrLower(name)
            if seen.Has(lower)
                errors.Push(Format(Strings.T("重复的后台托管条目：{}"), name))
            seen[lower] := true

            kind := StrLower(Trim(row[2]))
            if (kind != "process" and kind != "task" and kind != "service") {
                errors.Push(Format(Strings.T("{}：类型必须是进程、计划任务或服务"), name))
                continue
            }
            if (kind = "process") {
                if (Trim(row[3]) = "")
                    errors.Push(Format(Strings.T("{}：进程不能为空"), name))
            } else if (kind = "task") {
                if (Trim(row[4]) = "")
                    errors.Push(Format(Strings.T("{}：计划任务不能为空"), name))
            } else if (kind = "service") {
                if (Trim(row[5]) = "")
                    errors.Push(Format(Strings.T("{}：服务名不能为空"), name))
            }
        }
        return errors
    }

    ApplyManaged(rows) {
        keep := Map()
        for row in rows {
            name := Trim(row[1])
            if (name = "")
                continue
            keep[StrLower(name)] := true
            kind := StrLower(Trim(row[2]))
            fields := Map("Kind", kind)
            if (Trim(row[3]) != "")
                fields["Process"] := Trim(row[3])
            if (Trim(row[4]) != "")
                fields["Task"] := Trim(row[4])
            if (Trim(row[5]) != "")
                fields["Service"] := Trim(row[5])
            if (Trim(row[6]) != "")
                fields["StartCommand"] := Trim(row[6])
            if (Trim(row[7]) != "")
                fields["StopCommand"] := Trim(row[7])
            if (Trim(row[8]) != "")
                fields["OpenUI"] := Trim(row[8])
            this._config.Replace("Managed." . name, fields)
        }
        for section in this._config.SectionNames() {
            if not RegExMatch(section, "i)^Managed\.")
                continue
            if not keep.Has(StrLower(SubStr(section, 9)))
                this._config.RemoveSection(section)
        }
    }

    ValidateKeymap(pending) {
        errors := []
        for layer, rows in pending {
            seen := Map()
            for row in rows {
                rawKey := Trim(row[1])
                if (rawKey = "")
                    continue
                ; Runtime dispatch normalizes aliases (Escape/esc, -/minus)
                ; before the lookup. Detect collisions on that same identity
                ; rather than only on lowercased spelling.
                key := KeymapService.NormalizeBindingKey(rawKey)
                if seen.Has(key)
                    errors.Push(Format(Strings.T("[{}] 重复按键：{}"), layer, row[1]))
                seen[key] := true
                raw := Trim(row[2])
                if (raw = "")
                    continue
                parsed := Keymap.Parse(raw)
                if not parsed.Ok {
                    errors.Push("[" . layer . "] " . row[1] . ": " . parsed.Failure.Message)
                    continue
                }
                valid := this._registry.Validate(parsed.Expr)
                if not valid.Ok
                    errors.Push("[" . layer . "] " . row[1] . ": " . valid.Failure.Message)
            }
        }
        return errors
    }

    ApplyBasic(values) {
        for key in ["Admin", "StartUp", "DisableOnFullScreen", "ScriptMonitor", "SettingMonitor", "DoubleTapLatch", "DoubleTapMs", "ShowCapsHud", "Python", "PythonTimeout", "Proxy", "ShortPress", "PanicHotkey", "Language", "Theme"]
            this._config.Set("Basic", key, values[key])
        this._config.Set("Notify", "MsgLevel", values["MsgLevel"])
    }

    ApplyTrans(values) {
        for key in ["SourceLanguage", "TargetLanguage", "MyMemoryKey", "CacheSize"]
            this._config.Set("Trans", key, values[key])
    }

    ApplyOcr(values) {
        for key in ["Engine", "Language"]
            this._config.Set("OCR", key, values[key])
    }

    ApplyKeymap(layer, rows) {
        fields := Map()
        for row in rows {
            if (Trim(row[1]) != "")
                fields[row[1]] := row[2]
        }
        this._config.Replace(layer, fields)
    }

    ApplySwitch(rows) {
        fields := Map()
        for row in rows {
            if (Trim(row[1]) != "")
                fields[row[1]] := row[2]
        }
        this._config.Replace("Switch", fields)
    }

    ; The Switch table is keyed by name, so two rows with the same name would
    ; silently collapse into one on save. Names are also the left side of an
    ; INI entry, so '=' and line breaks cannot be stored.
    ValidateSwitch(rows) {
        errors := []
        seen := Map()
        for row in rows {
            name := Trim(row[1])
            if (name = "")
                continue
            key := StrLower(name)
            if seen.Has(key)
                errors.Push(Format(Strings.T("[窗口] 重复名称：{}"), name))
            seen[key] := true
            if InStr(name, "=") or InStr(name, "`r") or InStr(name, "`n")
                errors.Push(Format(Strings.T("[窗口] 名称包含不支持的字符：{}"), name))
            if (Trim(row[2]) = "")
                errors.Push(Format(Strings.T("窗口匹配不能为空：{}"), name))
        }
        return errors
    }

    RemoveSection(section) => this._config.RemoveSection(section)

    Save() => this._config.Save()
    Config() => this._config
    CloneWith(config) => SettingsModel(config, this._registry, this._window)

    TestSwitch(match) {
        this._window.ActivateOrLaunch(match)
    }
}
