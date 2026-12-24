class ConfigError extends Error {
}

; Owns the INI file: load, validate, atomic save, dynamic sections.
; It never touches the UI; warnings are returned to the App.
class ConfigStore {
    ; Kept in step with the [AI.Action.*] sections seeded for a new config.
    ; Order here is the default menu order for non-pinned actions.
    static SeededAiActions := ["Translate", "TranslateEn", "Explain", "Summarize", "Polish", "Reply", "Review"]

    _path := ""
    _explicit := false
    _reporter := ""
    _raw := Map()
    ; Map enumeration is hash order, not insertion order, so keep the section
    ; order separately. The default AI menu order and a stable save both depend on it.
    _sectionOrder := []
    _typed := Map()
    _warnings := []
    _refuseWrite := false
    _readFailed := false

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
            defaults := this._Defaults()
            this._raw := defaults.Data
            this._sectionOrder := defaults.Order
            this._ApplyRaw()
            saved := this.Save()
            if not saved.Ok
                this._Warn("write", "", "", Strings.T("无法创建配置：") . saved.Failure.Message)
            return {Ok: true, Created: true, Warnings: this._warnings, Refused: false, ReadFailed: false}
        }

        ; An existing but empty file may be the transient middle of an external
        ; truncate-and-write. Treat it like any other unreadable config instead
        ; of writing defaults over it: only a missing file is a safe new config.
        ; The user can delete an intentionally emptied file to reset it.
        try
            size := FileGetSize(this._path)
        catch
            size := -1
        if (size = 0) {
            this._raw := Map()
            this._ApplyRaw()
            this._refuseWrite := true
            this._readFailed := true
            this._Warn("read_failed", "", "", Strings.T("配置文件为空或正在被外部写入；保存已禁用。若并非有意清空，请用 .bak 备份恢复，或删除此文件后重启以生成默认配置。"))
            return {Ok: false, Created: false, Warnings: this._warnings, Refused: true, ReadFailed: true}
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
        this._sectionOrder := read.Order
        if (this._raw.Count = 0) {
            this._ApplyRaw()
            this._refuseWrite := true
            this._readFailed := true
            this._Warn("read_failed", "", "", Strings.T("配置没有可读段；保存已禁用"))
            return {Ok: false, Created: false, Warnings: this._warnings, Refused: true, ReadFailed: true}
        }

        this._ApplyRaw()
        if this._MetaVersion() > ConfigSchema.Version {
            this._refuseWrite := true
            this._Warn("version", "Meta", "Version", Strings.T("配置版本高于当前程序；保存已禁用"))
        }
        return {Ok: true, Created: false, Warnings: this._warnings, Refused: this._refuseWrite, ReadFailed: false}
    }

    Reload() {
        return this.Load()
    }

    ; Independent editable copy for a settings-window save draft. Path/flags
    ; stay the same, but edits and warnings in the copy never touch this store.
    Clone() {
        copy := ConfigStore({Path: this._path, Explicit: this._explicit}, this._reporter)
        raw := Map()
        for section, fields in this._raw {
            copiedFields := Map()
            for key, value in fields
                copiedFields[key] := value
            raw[section] := copiedFields
        }
        copy._raw := raw
        copy._sectionOrder := this._sectionOrder.Clone()
        copy._refuseWrite := this._refuseWrite
        copy._readFailed := this._readFailed
        copy._ApplyRaw()
        copy._warnings := []
        return copy
    }

    ; Adopt a draft that has already been validated and saved to this path.
    ; The caller still owns the on-disk commit; this only keeps the live
    ; in-memory view in step without re-reading the file.
    AdoptFrom(other) {
        this._raw := other._raw
        this._sectionOrder := other._sectionOrder.Clone()
        this._refuseWrite := other._refuseWrite
        this._readFailed := other._readFailed
        this._warnings := other._warnings.Clone()
        this._typed := Map()
        for section, fields in other._typed {
            copiedFields := Map()
            for key, value in fields
                copiedFields[key] := value
            this._typed[section] := copiedFields
        }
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

    SectionNames() => this._SectionNames()
    Path() => this._path
    Explicit() => this._explicit
    Warnings() => this._warnings
    RefuseWrite() => this._refuseWrite
    ReadFailed() => this._readFailed

    ; === Dynamic sections ===
    GetKeymapSections() {
        out := Map()
        for section, fields in this._raw {
            if RegExMatch(section, "i)^Keymap(_|$)")
                out[section] := this._Clone(fields)
        }
        return out
    }

    GetSection(section) {
        section := this._CanonicalSection(section)
        return this._raw.Has(section) ? this._Clone(this._raw[section]) : Map()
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

    ; Ordered by section order in the file; the Caps+S menu shows pinned
    ; actions first and the rest in this order, so the file stays the single
    ; source of truth for the menu layout.
    GetAiActions() {
        entries := []
        seen := Map()
        for section in this._OrderedSections() {
            if not RegExMatch(section, "i)^AI\.Action\.")
                continue
            fields := this._raw[section]
            id := Trim(SubStr(section, 11))
            if (id = "")
                continue
            lower := StrLower(id)
            if seen.Has(lower) {
                this._Warn("duplicate", section, "", Strings.T("重复的 AI 动作已忽略：") . id)
                continue
            }
            seen[lower] := true
            enabledRaw := StrLower(Trim(this._Field(fields, "Enabled")))
            enabled := not (enabledRaw = "0" or enabledRaw = "false" or enabledRaw = "no" or enabledRaw = "off")
            favoriteRaw := StrLower(Trim(this._Field(fields, "Favorite")))
            favorite := (favoriteRaw = "1" or favoriteRaw = "true" or favoriteRaw = "yes" or favoriteRaw = "on")
            entries.Push(Map(
                "Id", id,
                "Label", Trim(this._Field(fields, "Label")),
                "Prompt", Trim(this._Field(fields, "Prompt")),
                "Enabled", enabled,
                "Model", Trim(this._Field(fields, "Model")),
                "MaxTokens", Trim(this._Field(fields, "MaxTokens")),
                "Temperature", Trim(this._Field(fields, "Temperature")),
                "Favorite", favorite
            ))
        }
        return entries
    }

    GetSnippets() {
        entries := []
        seen := Map()
        for section in this._OrderedSections() {
            if not RegExMatch(section, "i)^Snippet\.(.+)$", &m)
                continue
            id := Trim(m[1])
            if (id = "")
                continue
            lower := StrLower(id)
            if seen.Has(lower) {
                this._Warn("duplicate", section, "", Strings.T("重复的文本片段已忽略：") . id)
                continue
            }
            seen[lower] := true
            fields := this._raw[section]
            enabledRaw := StrLower(Trim(this._Field(fields, "Enabled")))
            enabled := not (enabledRaw = "0" or enabledRaw = "false" or enabledRaw = "no" or enabledRaw = "off")
            label := Trim(this._Field(fields, "Label"))
            if (label = "")
                label := id
            text := this._Field(fields, "Text")
            if (Trim(text) = "")
                continue
            entries.Push(Map(
                "Id", id,
                "Label", label,
                "Alias", Trim(this._Field(fields, "Alias")),
                "Text", text,
                "Enabled", enabled
            ))
        }
        return entries
    }

    GetCustomCommands() {
        entries := []
        seen := Map()
        for section in this._OrderedSections() {
            if not RegExMatch(section, "i)^LauncherCommand\.(.+)$", &m)
                continue
            id := Trim(m[1])
            if (id = "")
                continue
            lower := StrLower(id)
            if seen.Has(lower) {
                this._Warn("duplicate", section, "", Strings.T("重复的自定义命令已忽略：") . id)
                continue
            }
            seen[lower] := true
            fields := this._raw[section]
            enabledRaw := StrLower(Trim(this._Field(fields, "Enabled")))
            enabled := not (enabledRaw = "0" or enabledRaw = "false" or enabledRaw = "no" or enabledRaw = "off")
            runAsRaw := StrLower(Trim(this._Field(fields, "RunAsAdmin")))
            runAsAdmin := (runAsRaw = "1" or runAsRaw = "true" or runAsRaw = "yes" or runAsRaw = "on")
            program := Trim(this._Field(fields, "Program"))
            if (program = "")
                continue
            label := Trim(this._Field(fields, "Label"))
            if (label = "")
                label := id
            entries.Push(Map(
                "Id", id,
                "Label", label,
                "Alias", Trim(this._Field(fields, "Alias")),
                "Program", program,
                "Arguments", Trim(this._Field(fields, "Arguments")),
                "WorkingDir", Trim(this._Field(fields, "WorkingDir")),
                "RunAsAdmin", runAsAdmin,
                "Enabled", enabled
            ))
        }
        return entries
    }

    Replace(section, fields) {
        section := this._CanonicalSection(section)
        if not this._raw.Has(section)
            this._sectionOrder.Push(section)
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
        for index, existing in this._sectionOrder {
            if (existing = section) {
                this._sectionOrder.RemoveAt(index)
                break
            }
        }
        this._ApplyRaw()
        return true
    }

    ; Copies the current file to `<path>.bak`, rotating an existing .bak to a
    ; timestamped copy. Returns Result: callers must not overwrite the config
    ; when the safety net cannot be written.
    Backup(rotate := true) {
        if not FileExist(this._path)
            return Result.Success("")
        bak := this._path . ".bak"
        try {
            ; Keep the previous good backup instead of overwriting it with a
            ; freshly-initialized (possibly empty) file.
            if rotate and FileExist(bak)
                FileCopy(bak, bak . "." . FormatTime(, "yyyyMMdd-HHmmss"), 1)
            FileCopy(this._path, bak, 1)
        } catch as e {
            return Result.FailWith("backup_failed", e.Message, this._path)
        }
        return Result.Success(bak)
    }

    ; Restores the previous saved file. The current config is moved aside
    ; rather than silently lost; callers reload the store afterwards.
    RestoreBackup() {
        bak := this._path . ".bak"
        if not FileExist(bak)
            return Result.FailWith("no_backup", Strings.T("没有可恢复的配置备份"), this._path)
        try {
            if FileExist(this._path) {
                stamp := FormatTime(, "yyyyMMdd-HHmmss")
                saved := this._path . ".before-restore-" . stamp
                index := 1
                while FileExist(saved) {
                    index += 1
                    saved := this._path . ".before-restore-" . stamp . "-" . index
                }
                FileCopy(this._path, saved, 1)
            }
            FileCopy(bak, this._path, 1)
        } catch as e {
            return Result.FailWith("restore_backup_failed", e.Message, this._path)
        }
        return Result.Success(this._path)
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
        for section in ["Basic", "Notify", "Trans", "OCR", "AI", "WebSearch", "FileSearch", "ClipboardHistory", "Palette"]
            this._WriteSchemaSection(lines, section)
        this._WriteAiActions(lines)

        for section in this._OrderedSections() {
            fields := this._raw[section]
            lower := StrLower(section)
            if (lower = "meta" or lower = "basic" or lower = "notify" or lower = "trans"
                or lower = "ocr" or lower = "ai" or lower = "websearch" or lower = "filesearch"
                or lower = "clipboardhistory" or lower = "palette")
                continue
            if RegExMatch(section, "i)^Keymap(_|$)") or RegExMatch(section, "i)^Managed\.") or RegExMatch(section, "i)^AI\.Action\.") or (lower = "switch")
                continue
            this._WriteSection(lines, section, fields)
        }
        if this._raw.Has("Switch")
            this._WriteSection(lines, "Switch", this._raw["Switch"])
        this._WriteMatching(lines, "Keymap", true, "_")
        this._WriteMatching(lines, "Managed.")
        return lines
    }

    ; Action sections are written in Map order instead of the alphabetical order
    ; _WriteMatching uses: sorting them would silently reshuffle the menu.
    _WriteAiActions(lines) {
        for section in this._OrderedSections() {
            if RegExMatch(section, "i)^AI\.Action\.")
                this._WriteSection(lines, section, this._raw[section])
        }
    }

    Save(backupPrevious := true) {
        if this._refuseWrite
            return Result.FailWith("config_readonly", Strings.T("配置只读（版本更新或读取失败），未保存"), this._path)
        if (backupPrevious and FileExist(this._path)) {
            try fileSize := FileGetSize(this._path)
            catch
                fileSize := 0
            if (fileSize > 0) {
                backup := this.Backup(false)
                if not backup.Ok
                    return Result.FailWith("backup_failed", Strings.T("保存前备份失败：") . backup.Failure.Message, this._path)
            }
        }
        return this._WriteLines(this.Serialize(), this._path)
    }

    ; Writes the current in-memory config to an arbitrary path. Used for export
    ; and import preview; it does not change the active config path.
    ExportTo(path) {
        if (Trim(path) = "")
            return Result.FailWith("bad_path", Strings.T("没有导出路径"), this._path)
        return this._WriteLines(this.Serialize(), path)
    }

    _WriteLines(lines, target) {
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

    ; `suffix` bounds a prefix family: Keymap owns only "Keymap" and
    ; "Keymap_*", so an unknown [KeymapX] stays with the other unknown sections
    ; (the generic loop already wrote it) instead of being emitted twice.
    _WriteMatching(lines, prefix, includeExact := false, suffix := "") {
        names := []
        lowerPrefix := StrLower(prefix)
        lowerSuffix := StrLower(suffix)
        for section, _ in this._raw {
            lower := StrLower(section)
            exact := includeExact and lower = lowerPrefix
            prefixed := StrLen(lower) > StrLen(lowerPrefix)
                and SubStr(lower, 1, StrLen(lowerPrefix)) = lowerPrefix
            if (prefixed and lowerSuffix != "")
                prefixed := SubStr(lower, StrLen(lowerPrefix) + 1, StrLen(lowerSuffix)) = lowerSuffix
            if (exact or prefixed)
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
    ;
    ; The file is written as UTF-8 without a BOM. IniRead decodes with the ANSI
    ; code page (Chinese prompts and paths become mojibake) and returns section
    ; names sorted (which would reshuffle the AI menu), so parse the file we
    ; wrote ourselves: UTF-8, file order preserved.
    _ReadIni() {
        data := Map()
        order := []
        try content := FileRead(this._path, "UTF-8")
        catch as e
            return {Ok: false, Data: data, Order: order, Message: Strings.T("无法读取配置：") . e.Message}

        content := StrReplace(content, Chr(0xFEFF), "")
        current := ""
        seen := Map()
        for line in StrSplit(content, "`n") {
            line := Trim(line, " `r`t")
            if (line = "" or SubStr(line, 1, 1) = ";")
                continue
            if (SubStr(line, 1, 1) = "[") {
                ; Windows' profile parser accepts a missing "]"; so do we, so a
                ; typo marks the file as readable instead of read-only.
                close := InStr(line, "]")
                if (close >= 2)
                    rawSection := Trim(SubStr(line, 2, close - 2), " `t")
                else
                    rawSection := Trim(SubStr(line, 2), " `t")
                current := this._CanonicalSection(rawSection)
                if not data.Has(current) {
                    data[current] := Map()
                    order.Push(current)
                }
                seen := Map()
                continue
            }
            if (current = "")
                continue
            eq := InStr(line, "=")
            if (eq < 2)
                continue
            key := this._CanonicalKey(current, Trim(SubStr(line, 1, eq - 1), " `t"))
            value := Trim(SubStr(line, eq + 1), " `t")
            if seen.Has(StrLower(key))
                this._Warn("duplicate", current, key, Strings.T("重复键；后一个值生效"))
            seen[StrLower(key)] := true
            data[current][key] := value
        }
        return {Ok: true, Data: data, Order: order, Message: ""}
    }

    ; Sections in file order, skipping anything removed since the load.
    _OrderedSections() {
        names := []
        for section in this._sectionOrder {
            if this._raw.Has(section)
                names.Push(section)
        }
        return names
    }

    _MetaVersion() {
        meta := this._CanonicalSection("Meta")
        if not this._raw.Has(meta)
            return 0
        try return Integer(this._Field(this._raw[meta], "Version"))
        catch
            return 0
    }

    _ApplyRaw() {
        this._typed := Map()
        for section, fields in ConfigSchema.Sections()
            this._typed[section] := ConfigSchema.Defaults(section)

        for section, fields in this._raw {
            if not ConfigSchema.Sections().Has(section) {
                if not this._IsDynamicSection(section)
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

    ; Sections the program owns but the schema does not enumerate. Unknown keys
    ; inside them are preserved, and they are not reported as unknown sections.
    _IsDynamicSection(section) {
        lower := StrLower(section)
        return (lower = "meta" or lower = "switch"
            or RegExMatch(section, "i)^Keymap(_|$)")
            or RegExMatch(section, "i)^Managed\.")
            or RegExMatch(section, "i)^AI\.Action\.")
            or RegExMatch(section, "i)^Snippet\.")
            or RegExMatch(section, "i)^LauncherCommand\."))
    }

    _Defaults() {
        data := Map()
        data["Basic"] := ConfigSchema.Defaults("Basic")
        data["Notify"] := ConfigSchema.Defaults("Notify")
        data["Trans"] := ConfigSchema.Defaults("Trans")
        data["OCR"] := ConfigSchema.Defaults("OCR")
        data["AI"] := ConfigSchema.Defaults("AI")
        data["WebSearch"] := ConfigSchema.Defaults("WebSearch")
        data["FileSearch"] := ConfigSchema.Defaults("FileSearch")
        data["ClipboardHistory"] := ConfigSchema.Defaults("ClipboardHistory")
        for id in ConfigStore.SeededAiActions
            data["AI.Action." . id] := Map("Enabled", "1")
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
            "space", "Palette", "alt_space", "WindowToggleOnTop",
            "slash", "KeyHelp",
            "t", "TranslateSelected", "s", "AiMenu", "tab", "SameWindowSwitch",
            "u", "Send({Blind}{PgUp})", "p", "Send({Blind}{PgDn})",
            "c", "Send({Blind}^{Insert})", "v", "Send({Blind}+{Insert})",
            "up", "Send({Blind}{Volume_Up})", "down", "Send({Blind}{Volume_Down})",
            "wheelup", "Send({Blind}{Volume_Up})", "wheeldown", "Send({Blind}{Volume_Down})",
            "x", "Screenshot",
            "alt_r", "ReloadScript", "alt_p", "ToggleProxy", "alt_s", "TestPython",
            "esc", "ToggleSuspend"
        )
        data["Meta"] := Map("Version", ConfigSchema.Version)
        order := []
        data["Palette"] := ConfigSchema.Defaults("Palette")
        for name in ["Basic", "Notify", "Trans", "OCR", "AI", "WebSearch", "FileSearch", "ClipboardHistory", "Palette"]
            order.Push(name)
        for id in ConfigStore.SeededAiActions
            order.Push("AI.Action." . id)
        for name in ["Switch", "Keymap", "Meta"]
            order.Push(name)
        return {Data: data, Order: order}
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
        if RegExMatch(section, "i)^ai\.action\.")
            return "AI.Action." . SubStr(section, 11)
        if RegExMatch(section, "i)^snippet\.")
            return "Snippet." . SubStr(section, 9)
        if RegExMatch(section, "i)^launchercommand\.")
            return "LauncherCommand." . SubStr(section, 17)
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
