class ConfigError extends Error {
}

; Owns the INI file: load, migrate, validate, atomic save, dynamic sections.
; It never touches the UI; warnings are returned to the App.
class ConfigStore {
    _path := ""
    _explicit := false
    _reporter := ""
    _raw := Map()
    _typed := Map()
    _warnings := []
    _refuseWrite := false
    _readFailed := false
    _lastMtime := ""

    __New(paths, reporter) {
        this._path := paths.Path
        this._explicit := paths.Explicit
        this._reporter := reporter
    }

    Load() {
        SplitPath(this._path, , &dir)
        if (dir != "" and not DirExist(dir))
            try DirCreate(dir)

        this._warnings := []
        this._refuseWrite := false
        this._readFailed := false
        if not FileExist(this._path) {
            this._raw := this._Defaults()
            this._ApplyRaw()
            saved := this.Save()
            if not saved.Ok
                this._Warn("write", "", "", Strings.T("无法创建配置：") . saved.Failure.Message)
            return {Ok: true, Created: true, Warnings: this._warnings, Refused: false, ReadFailed: false}
        }

        ; An existing but empty file is safe to initialize: there is no data to
        ; lose. A non-empty file that cannot be parsed is different and must not
        ; be replaced by defaults (that used to wipe user settings + .bak).
        try
            size := FileGetSize(this._path)
        catch
            size := -1
        if (size = 0) {
            this._raw := this._Defaults()
            this._ApplyRaw()
            saved := this.Save()
            if not saved.Ok
                this._Warn("write", "", "", Strings.T("无法初始化配置：") . saved.Failure.Message)
            return {Ok: true, Created: true, Warnings: this._warnings, Refused: false, ReadFailed: false}
        }

        read := this._ReadIni()
        if not read.Ok {
            this._raw := Map()
            this._ApplyRaw()
            this._refuseWrite := true
            this._readFailed := true
            this._Warn("read_failed", "", "", read.Message)
            return {Ok: false, Created: false, Warnings: this._warnings, Refused: true, ReadFailed: true}
        }
        this._raw := read.Data
        if (this._raw.Count = 0) {
            this._ApplyRaw()
            this._refuseWrite := true
            this._readFailed := true
            this._Warn("read_failed", "", "", Strings.T("配置没有可读段；保存已禁用"))
            return {Ok: false, Created: false, Warnings: this._warnings, Refused: true, ReadFailed: true}
        }

        migrated := ConfigMigrator.Migrate(this._raw)
        for message in migrated.Warnings
            this._Warn("migration", "", "", message)
        this._raw := migrated.Data
        if migrated.Refuse {
            this._refuseWrite := true
            this._Warn("version", "Meta", "Version", Strings.T("配置版本高于当前程序；保存已禁用"))
        }
        this._ApplyRaw()

        if migrated.Changed {
            backup := this.Backup()
            if not backup.Ok {
                ; Without a backup the migration would destroy the only copy of
                ; the user's settings; refuse to write and stay read-only.
                this._refuseWrite := true
                this._Warn("backup_failed", "", "", Strings.T("无法备份配置，迁移已放弃并禁用保存：") . backup.Failure.Message)
            } else {
                saved := this.Save()
                if not saved.Ok
                    this._Warn("write", "", "", Strings.T("无法写入迁移后的配置：") . saved.Failure.Message)
            }
        }

        try this._lastMtime := FileGetTime(this._path)
        return {Ok: true, Created: false, Warnings: this._warnings, Refused: this._refuseWrite, ReadFailed: false}
    }

    Reload() {
        return this.Load()
    }

    ; === Typed access (schema keys only) ===
    Get(section, key) {
        field := ConfigSchema.Field(section, key)
        if not IsObject(field)
            throw ConfigError(Format(Strings.T("未知配置键：[{}] {}"), section, key))
        if this._typed.Has(section) and this._typed[section].Has(key)
            return this._typed[section][key]
        return field.Default
    }

    Set(section, key, value) {
        section := this._CanonicalSection(section)
        field := ConfigSchema.Field(section, key)
        if not IsObject(field)
            throw ConfigError(Format(Strings.T("未知配置键：[{}] {}"), section, key))
        coerced := ConfigSchema.Coerce(field, value)
        if not coerced.Ok
            return Result.FailWith("bad_value", coerced.Warning, section . "." . key)
        if not this._raw.Has(section)
            this._raw[section] := Map()
        this._raw[section][key] := coerced.Value
        if not this._typed.Has(section)
            this._typed[section] := Map()
        this._typed[section][key] := coerced.Value
        return Result.Success(coerced.Value)
    }

    GetRaw(section, key, default := "") {
        section := this._CanonicalSection(section)
        if this._raw.Has(section) {
            fields := this._raw[section]
            if fields.Has(key)
                return fields[key]
            for name, value in fields
                if (StrLower(name) = StrLower(key))
                    return value
        }
        return default
    }

    HasSection(section) => this._raw.Has(this._CanonicalSection(section))
    SectionNames() => this._SectionNames()
    Path() => this._path
    Explicit() => this._explicit
    Warnings() => this._warnings
    RefuseWrite() => this._refuseWrite
    ReadFailed() => this._readFailed
    LastMtime() => this._lastMtime

    Touch() {
        try this._lastMtime := FileGetTime(this._path)
    }

    ; === Dynamic sections ===
    GetKeymapSections() {
        out := Map()
        for section, fields in this._raw {
            if RegExMatch(section, "i)^Keymap(_|$)")
                out[section] := this._Clone(fields)
        }
        return out
    }

    GetKeymapLayers() {
        out := []
        for section, _ in this._raw
            if RegExMatch(section, "i)^Keymap_")
                out.Push(StrLower(SubStr(section, 8)))
        return out
    }

    GetSection(section) {
        section := this._CanonicalSection(section)
        return this._raw.Has(section) ? this._Clone(this._raw[section]) : Map()
    }

    SetRaw(section, key, value) {
        section := this._CanonicalSection(section)
        if not this._raw.Has(section)
            this._raw[section] := Map()
        this._raw[section][key] := value
    }

    DeleteSection(section) {
        section := this._CanonicalSection(section)
        if this._raw.Has(section)
            this._raw.Delete(section)
    }

    GetSwitchEntries() {
        return this._raw.Has("Switch") ? this._Clone(this._raw["Switch"]) : Map()
    }

    GetManagedEntries() {
        entries := []
        for section, fields in this._raw {
            if not RegExMatch(section, "i)^Managed\.")
                continue
            name := SubStr(section, 9)
            kind := StrLower(Trim(this._Field(fields, "Kind")))
            entry := Map(
                "Name", name,
                "Kind", kind,
                "Process", Trim(this._Field(fields, "Process")),
                "Task", Trim(this._Field(fields, "Task")),
                "Service", Trim(this._Field(fields, "Service")),
                "StartCommand", Trim(this._Field(fields, "StartCommand")),
                "StopCommand", Trim(this._Field(fields, "StopCommand")),
                "OpenUI", Trim(this._Field(fields, "OpenUI")),
                "State", "Unknown",
                "Detail", "not probed"
            )
            if (kind != "process" and kind != "task" and kind != "service")
                this._Warn("bad_config", section, "Kind", Strings.T("Kind 必须是 process、task 或 service"))
            entries.Push(entry)
        }
        return entries
    }

    Replace(section, fields) {
        section := this._CanonicalSection(section)
        copy := Map()
        for key, value in fields
            copy[key] := value
        this._raw[section] := copy
        this._ApplyRaw()
    }

    RemoveSection(section) {
        section := this._CanonicalSection(section)
        if not this._raw.Has(section)
            return false
        this._raw.Delete(section)
        this._ApplyRaw()
        return true
    }

    ; Copies the current file to `<path>.bak`, rotating an existing .bak to a
    ; timestamped copy. Returns Result: callers must not overwrite the config
    ; when the safety net cannot be written.
    Backup() {
        if not FileExist(this._path)
            return Result.Success("")
        bak := this._path . ".bak"
        try {
            ; Keep the previous good backup instead of overwriting it with a
            ; freshly-migrated (possibly empty) file.
            if FileExist(bak)
                FileCopy(bak, bak . "." . FormatTime(, "yyyyMMdd-HHmmss"), 1)
            FileCopy(this._path, bak, 1)
        } catch as e {
            return Result.FailWith("backup_failed", e.Message, this._path)
        }
        return Result.Success(bak)
    }

    ; === Save ===
    ; Serializes the in-memory config exactly as Save would write it. Used by
    ; Save and by the settings editor's "Export" (which must include unsaved
    ; edits, not the stale file on disk).
    Serialize() {
        lines := []
        lines.Push("; Capslock2 settings (schema v2)")
        lines.Push("")
        this._WriteSection(lines, "Meta", Map("Version", ConfigSchema.Version))
        for section in ["Basic", "Notify", "Trans"]
            this._WriteSchemaSection(lines, section)

        for section, fields in this._raw {
            lower := StrLower(section)
            if (lower = "meta" or lower = "basic" or lower = "notify" or lower = "trans")
                continue
            if RegExMatch(section, "i)^Keymap(_|$)") or RegExMatch(section, "i)^Managed\.") or (lower = "switch")
                continue
            this._WriteSection(lines, section, fields)
        }
        if this._raw.Has("Switch")
            this._WriteSection(lines, "Switch", this._raw["Switch"])
        this._WriteMatching(lines, "Keymap", true)
        this._WriteMatching(lines, "Managed.")
        return lines
    }

    Save() {
        if this._refuseWrite
            return Result.FailWith("config_readonly", Strings.T("配置只读（版本更新或读取失败），未保存"), this._path)
        return this._WriteLines(this.Serialize(), this._path, true)
    }

    ; Writes the current in-memory config to an arbitrary path. Used for export
    ; and import preview; it does not change the active config path.
    ExportTo(path) {
        if (Trim(path) = "")
            return Result.FailWith("bad_path", Strings.T("没有导出路径"), this._path)
        return this._WriteLines(this.Serialize(), path, false)
    }

    _WriteLines(lines, target, touch) {
        temp := target . ".tmp"
        try {
            handle := FileOpen(temp, "w", "UTF-8-RAW")
            if not IsObject(handle)
                throw Error(Strings.T("无法打开 ") . temp)
            for line in lines
                handle.Write(line . "`n")
            handle.Close()
            FileMove(temp, target, 1)
        } catch as e {
            try FileDelete(temp)
            return Result.FailWith("config_write", e.Message, target)
        }
        if touch
            this.Touch()
        return Result.Success(target)
    }

    _WriteSchemaSection(lines, section) {
        fields := Map()
        for key, field in ConfigSchema.Sections()[section]
            fields[key] := this.Get(section, key)
        if this._raw.Has(section) {
            for key, value in this._raw[section] {
                if not IsObject(ConfigSchema.Field(section, key))
                    fields[key] := value
            }
        }
        this._WriteSection(lines, section, fields)
    }

    _WriteMatching(lines, prefix, includeExact := false) {
        names := []
        for section, _ in this._raw {
            if (includeExact and section = prefix) or (SubStr(section, 1, StrLen(prefix)) = prefix and section != prefix)
                names.Push(section)
        }
        names := this._Sort(names)
        for section in names
            this._WriteSection(lines, section, this._raw[section])
    }

    _WriteSection(lines, section, fields) {
        lines.Push("[" . section . "]")
        names := []
        for itemKey, _ in fields
            names.Push(itemKey)
        names := this._Sort(names)
        for itemKey in names {
            value := fields[itemKey]
            lines.Push(itemKey . "=" . this._StringValue(value))
        }
        lines.Push("")
    }

    _StringValue(value) {
        if IsObject(value)
            return ""
        text := "" . value
        return StrReplace(StrReplace(text, "`r", ""), "`n", " ")
    }

    ; === Load helpers ===
    ; Returns {Ok, Data, Message}. A failed read must not be confused with an
    ; empty/new config, otherwise defaults can overwrite the user's file.
    _ReadIni() {
        data := Map()
        try sectionNames := IniRead(this._path)
        catch as e
            return {Ok: false, Data: data, Message: Strings.T("无法读取配置：") . e.Message}
        for rawSection in StrSplit(sectionNames, "`n") {
            rawSection := Trim(StrReplace(rawSection, Chr(0xFEFF), ""), "`r`t ")
            if (rawSection = "")
                continue
            section := this._CanonicalSection(rawSection)
            if not data.Has(section)
                data[section] := Map()
            try content := IniRead(this._path, rawSection)
            catch as e
                return {Ok: false, Data: data, Message: Format(Strings.T("无法读取 [{}]：{}"), rawSection, e.Message)}
            seen := Map()
            for line in StrSplit(content, "`n") {
                line := Trim(line, "`r`t ")
                if (line = "")
                    continue
                eq := InStr(line, "=")
                if (eq < 2)
                    continue
                key := this._CanonicalKey(section, SubStr(line, 1, eq - 1))
                value := SubStr(line, eq + 1)
                if seen.Has(StrLower(key))
                    this._Warn("duplicate", section, key, Strings.T("重复键；后一个值生效"))
                seen[StrLower(key)] := true
                data[section][key] := value
            }
        }
        return {Ok: true, Data: data, Message: ""}
    }

    _ApplyRaw() {
        this._typed := Map()
        for section, fields in ConfigSchema.Sections()
            this._typed[section] := ConfigSchema.Defaults(section)

        for section, fields in this._raw {
            if not ConfigSchema.Sections().Has(section) {
                lower := StrLower(section)
                isDynamic := (lower = "meta" or lower = "switch"
                    or RegExMatch(section, "i)^Keymap(_|$)") or RegExMatch(section, "i)^Managed\."))
                if not isDynamic
                    this._Warn("unknown_section", section, "", Strings.T("未知段已保留但不会使用"))
                continue
            }
            schemaFields := ConfigSchema.Sections()[section]
            for key, rawValue in fields {
                if not IsObject(schemaFields) or not schemaFields.Has(key) {
                    if IsObject(schemaFields)
                        this._Warn("unknown_key", section, key, Strings.T("未知键已保留但不会使用"))
                    continue
                }
                field := schemaFields[key]
                coerced := ConfigSchema.Coerce(field, rawValue)
                this._typed[section][key] := coerced.Value
                if not coerced.Ok
                    this._Warn("bad_value", section, key, coerced.Warning)
            }
        }
    }

    _Defaults() {
        data := Map()
        data["Basic"] := ConfigSchema.Defaults("Basic")
        data["Notify"] := ConfigSchema.Defaults("Notify")
        data["Trans"] := ConfigSchema.Defaults("Trans")
        data["Switch"] := Map("NotePad", "notepad.exe")
        data["Keymap"] := Map(
            "1", "QWindow(1)", "2", "QWindow(2)", "3", "QWindow(3)",
            "4", "QWindow(4)", "5", "QWindow(5)",
            "alt_1", "QWindowBind(1)", "alt_2", "QWindowBind(2)", "alt_3", "QWindowBind(3)",
            "alt_4", "QWindowBind(4)", "alt_5", "QWindowBind(5)",
            "g", "WindowKill",
            "i", "Send({Blind}{Home})", "o", "Send({Blind}{End})",
            "h", "Send({Blind}{Left})", "j", "Send({Blind}{Down})",
            "k", "Send({Blind}{Up})", "l", "Send({Blind}{Right})",
            "left", "Send({Blind}#^{Left})", "right", "Send({Blind}#^{Right})",
            "space", "WindowToggleOnTop",
            "t", "TranslateSelected", "tab", "SameWindowSwitch",
            "u", "Send({Blind}{PgUp})", "p", "Send({Blind}{PgDn})",
            "c", "Send({Blind}^{Insert})", "v", "Send({Blind}+{Insert})",
            "up", "Send({Blind}{Volume_Up})", "down", "Send({Blind}{Volume_Down})",
            "wheelup", "Send({Blind}{Volume_Up})", "wheeldown", "Send({Blind}{Volume_Down})",
            "alt_r", "ReloadScript", "alt_p", "ToggleProxy", "alt_s", "TestPython",
            "esc", "ToggleSuspend"
        )
        data["Meta"] := Map("Version", ConfigSchema.Version)
        return data
    }

    _CanonicalSection(section) {
        for known, _ in ConfigSchema.Sections()
            if (StrLower(known) = StrLower(section))
                return known
        lower := StrLower(section)
        if (lower = "meta")
            return "Meta"
        if (lower = "switch")
            return "Switch"
        if (lower = "keymap")
            return "Keymap"
        if RegExMatch(section, "i)^keymap_")
            return "Keymap_" . SubStr(section, 8)
        if RegExMatch(section, "i)^managed\.")
            return "Managed." . SubStr(section, 9)
        return section
    }

    _CanonicalKey(section, key) {
        fields := ConfigSchema.Sections().Has(section) ? ConfigSchema.Sections()[section] : ""
        if not IsObject(fields)
            return key
        for known, _ in fields
            if (StrLower(known) = StrLower(key))
                return known
        return key
    }

    _Field(fields, key) {
        if fields.Has(key)
            return fields[key]
        for name, value in fields
            if (StrLower(name) = StrLower(key))
                return value
        return ""
    }

    _Clone(source) {
        copy := Map()
        for key, value in source
            copy[key] := value
        return copy
    }

    _SectionNames() {
        names := []
        for section, _ in this._raw
            names.Push(section)
        return this._Sort(names)
    }

    _Sort(names) {
        if (names.Length <= 1)
            return names
        loop names.Length - 1 {
            i := A_Index + 1
            value := names[i]
            j := i - 1
            while j >= 1 and StrCompare(StrLower(names[j]), StrLower(value)) > 0 {
                names[j + 1] := names[j]
                j -= 1
            }
            names[j + 1] := value
        }
        return names
    }


    _Warn(code, section, key, message) {
        this._warnings.Push({Code: code, Section: section, Key: key, Message: message})
    }
}
