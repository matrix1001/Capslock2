; Read-only comparison between the saved configuration and the shipped example.
; The example is a reference, never an automatic migration source.
class ConfigCompare {
    static ExampleOverride := ""
    static ExcludedKeys := [
        "ai.apikey", "ai.prompthistory", "trans.mymemorykey",
        "palette.pinned", "palette.recent", "palette.position"
    ]

    static ExamplePath() {
        if (ConfigCompare.ExampleOverride != "")
            return ConfigCompare.ExampleOverride
        return RTrim(A_ScriptDir, "\/") . "\Settings.ini.example"
    }

    static LoadExampleFile(path := "") {
        if (path = "")
            path := ConfigCompare.ExamplePath()
        if not FileExist(path)
            return Result.FailWith("example_missing", Strings.T("找不到示例配置：") . path, "config_compare")
        example := ConfigStore({Path: path, Explicit: true}, NullReporter())
        loaded := example.Load()
        if not loaded.Ok
            return Result.FailWith("example_read", Strings.T("无法读取示例配置：") . path, "config_compare")
        return Result.Success(example)
    }

    static Compare(currentConfig, exampleConfig) {
        rows := []
        seen := Map()
        for sectionName in exampleConfig.SectionNames() {
            if (StrLower(sectionName) = "meta")
                continue
            exampleFields := exampleConfig.GetSection(sectionName)
            currentFields := currentConfig.GetSection(sectionName)
            for exampleKey, exampleRaw in exampleFields {
                id := StrLower(sectionName) . "." . StrLower(exampleKey)
                if (seen.Has(id) or ConfigCompare._Ignored(sectionName, exampleKey))
                    continue
                seen[id] := true
                match := ConfigCompare._FindField(currentFields, exampleKey)
                field := ConfigSchema.Field(sectionName, exampleKey)
                if match.Found {
                    if ConfigCompare._Equivalent(sectionName, exampleKey, match.Value, exampleRaw)
                        continue
                    rows.Push(ConfigCompare._MakeRow(sectionName, exampleKey, "different",
                        true, match.Value, true, exampleRaw))
                } else {
                    if IsObject(field)
                        and ConfigCompare._MissingMatchesExample(field, exampleRaw)
                        continue
                    currentValue := IsObject(field) ? field.Default : ""
                    rows.Push(ConfigCompare._MakeRow(sectionName, exampleKey, "added",
                        false, currentValue, true, exampleRaw))
                }
            }
        }

        for sectionName in currentConfig.SectionNames() {
            if (StrLower(sectionName) = "meta")
                continue
            currentFields := currentConfig.GetSection(sectionName)
            for currentKey, currentRaw in currentFields {
                id := StrLower(sectionName) . "." . StrLower(currentKey)
                if (seen.Has(id) or ConfigCompare._Ignored(sectionName, currentKey))
                    continue
                seen[id] := true
                field := ConfigSchema.Field(sectionName, currentKey)
                if not IsObject(field) {
                    rows.Push(ConfigCompare._MakeRow(sectionName, currentKey, "custom",
                        true, currentRaw, false, ""))
                    continue
                }
                if ConfigCompare._Equivalent(sectionName, currentKey, currentRaw, field.Default)
                    continue
                ; The example omits this key, but its schema default is the
                ; example's effective value. Offer restoring that default.
                rows.Push(ConfigCompare._MakeRow(sectionName, currentKey, "different",
                    true, currentRaw, false, field.Default))
            }
        }
        ConfigCompare._SortRows(rows)
        return rows
    }

    static Restore(currentConfig, diffRow) {
        if not IsObject(diffRow) or not diffRow.Has("CanRestore") or not diffRow["CanRestore"]
            return Result.FailWith("not_restorable", Strings.T("这一项没有可恢复的示例值"), "config_compare")
        sectionName := diffRow["Section"]
        keyName := diffRow["Key"]
        exampleRaw := "" . diffRow["ExampleRaw"]
        field := ConfigSchema.Field(sectionName, keyName)
        if IsObject(field)
            return currentConfig.Set(sectionName, keyName, exampleRaw)
        fields := currentConfig.GetSection(sectionName)
        match := ConfigCompare._FindField(fields, keyName)
        targetKey := match.Found ? match.Key : keyName
        fields[targetKey] := exampleRaw
        currentConfig.Replace(sectionName, fields)
        return Result.Success(exampleRaw)
    }

    static _Ignored(sectionName, keyName) {
        id := StrLower(sectionName) . "." . StrLower(keyName)
        for ignored in ConfigCompare.ExcludedKeys {
            if (id = ignored)
                return true
        }
        return false
    }

    static _FindField(fields, keyName) {
        if fields.Has(keyName)
            return {Found: true, Key: keyName, Value: fields[keyName]}
        for existing, value in fields {
            if (StrLower(existing) = StrLower(keyName))
                return {Found: true, Key: existing, Value: value}
        }
        return {Found: false, Key: "", Value: ""}
    }

    static _Equivalent(sectionName, keyName, currentValue, exampleValue) {
        field := ConfigSchema.Field(sectionName, keyName)
        if IsObject(field) {
            currentCoerced := ConfigSchema.Coerce(field, "" . currentValue)
            exampleCoerced := ConfigSchema.Coerce(field, "" . exampleValue)
            if (currentCoerced.Ok and exampleCoerced.Ok)
                return currentCoerced.Value = exampleCoerced.Value
        }
        return Trim("" . currentValue) = Trim("" . exampleValue)
    }

    static _MissingMatchesExample(field, exampleRaw) {
        coerced := ConfigSchema.Coerce(field, "" . exampleRaw)
        return coerced.Ok and coerced.Value = field.Default
    }

    static _MakeRow(sectionName, keyName, kind, currentPresent, currentValue,
        examplePresent, exampleValue) {
        row := Map(
            "Id", StrLower(sectionName) . "." . StrLower(keyName),
            "Section", sectionName,
            "Key", keyName,
            "Kind", kind,
            "CurrentPresent", currentPresent,
            "CurrentValue", currentValue,
            "ExamplePresent", examplePresent,
            "ExampleValue", exampleValue,
            "CanRestore", kind != "custom",
            "ExampleRaw", kind != "custom" ? exampleValue : ""
        )
        return row
    }

    static _SortRows(rows) {
        loop rows.Length - 1 {
            index := A_Index + 1
            value := rows[index]
            previous := index - 1
            while (previous >= 1 and ConfigCompare._CompareRows(value, rows[previous]) < 0) {
                rows[previous + 1] := rows[previous]
                previous -= 1
            }
            rows[previous + 1] := value
        }
    }

    static _CompareRows(left, right) {
        leftRank := ConfigCompare._KindRank(left["Kind"])
        rightRank := ConfigCompare._KindRank(right["Kind"])
        if (leftRank != rightRank)
            return leftRank - rightRank
        leftName := StrLower(left["Section"]) . "`0" . StrLower(left["Key"])
        rightName := StrLower(right["Section"]) . "`0" . StrLower(right["Key"])
        return StrCompare(leftName, rightName)
    }

    static _KindRank(kind) {
        if (kind = "added")
            return 1
        if (kind = "different")
            return 2
        return 3
    }
}
