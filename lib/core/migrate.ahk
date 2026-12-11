; One-time data migration; never keeps a compatibility code path afterwards.
class ConfigMigrator {
    static Current := 2

    static DetectVersion(data) {
        meta := ConfigMigrator.FindSection(data, "Meta")
        if (meta != "" and data[meta].Has("Version")) {
            try return Integer(data[meta]["Version"])
            catch
                return 1
        }
        return 1
    }

    static FindSection(data, name) {
        if data.Has(name)
            return name
        for section, _ in data
            if (StrLower(section) = StrLower(name))
                return section
        return ""
    }

    static Migrate(data) {
        fromVersion := ConfigMigrator.DetectVersion(data)
        warnings := []
        changed := fromVersion < ConfigMigrator.Current

        if (fromVersion > ConfigMigrator.Current)
            return {Data: data, From: fromVersion, Warnings: [Strings.T("配置版本 ") . fromVersion . Strings.T(" 高于当前程序 ") . ConfigMigrator.Current . Strings.T("；拒绝写入")], Changed: false, Refuse: true}

        if (fromVersion < 2) {
            for section, fields in data {
                if not RegExMatch(section, "i)^Keymap")
                    continue
                doomed := []
                for key, _ in fields
                    if RegExMatch(key, "i)^win_alt_")
                        doomed.Push(key)
                for key in doomed {
                    fields.Delete(key)
                    warnings.Push(Strings.T("已从 [") . section . Strings.T("] 删除旧版第四修饰层按键 '") . key . "'")
                }
            }
        }

        ; The pre-refactor Settings GUI once saved the DropDownList index
        ; ("ShortPress=1/2/3") instead of the adapter string. Repair it during
        ; load so existing configs stop producing an invalid-adapter warning.
        basicSection := ConfigMigrator.FindSection(data, "Basic")
        if (basicSection != "" and data[basicSection].Has("ShortPress")) {
            shortValue := Trim(data[basicSection]["ShortPress"])
            legacyShortPress := Map("1", "ToggleCapsLock", "2", "Send(^{Space})", "3", "Send({Esc})")
            if legacyShortPress.Has(shortValue) {
                replacement := legacyShortPress[shortValue]
                data[basicSection]["ShortPress"] := replacement
                changed := true
            }
        }

        meta := ConfigMigrator.FindSection(data, "Meta")
        if (meta = "") {
            data["Meta"] := Map()
        } else if (meta != "Meta") {
            data["Meta"] := data[meta]
            data.Delete(meta)
        }
        data["Meta"]["Version"] := ConfigMigrator.Current

        return {Data: data, From: fromVersion, Warnings: warnings, Changed: changed, Refuse: false}
    }
}
