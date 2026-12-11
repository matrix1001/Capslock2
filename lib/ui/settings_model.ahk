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
            "Python", this._config.Get("Basic", "Python"),
            "PythonTimeout", this._config.Get("Basic", "PythonTimeout"),
            "Proxy", this._config.Get("Basic", "Proxy"),
            "ShortPress", this._config.Get("Basic", "ShortPress"),
            "PanicHotkey", this._config.Get("Basic", "PanicHotkey"),
            "Language", this._config.Get("Basic", "Language"),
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
                key := StrLower(Trim(row[1]))
                if (key = "")
                    continue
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
        for key in ["Admin", "StartUp", "DisableOnFullScreen", "ScriptMonitor", "SettingMonitor", "DoubleTapLatch", "DoubleTapMs", "Python", "PythonTimeout", "Proxy", "ShortPress", "PanicHotkey", "Language"]
            this._config.Set("Basic", key, values[key])
        this._config.Set("Notify", "MsgLevel", values["MsgLevel"])
    }

    ApplyTrans(values) {
        for key in ["SourceLanguage", "TargetLanguage", "MyMemoryKey", "CacheSize"]
            this._config.Set("Trans", key, values[key])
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
