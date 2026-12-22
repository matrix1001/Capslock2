; Pure checks for the one recommended keymap change introduced after 3.3.0:
; the old default bound Caps+Space to WindowToggleOnTop. Move that binding to
; Caps+Alt+Space and use the old slot for the launcher, but only while both
; slots still have their old defaults. Customized bindings are never touched.
class UpgradeAdvice {
    static OldSpace := "WindowToggleOnTop"
    static NewSpace := "Palette"
    static AltKey := "alt_space"

    ; Returns {Available, Conflict, Changes, AltValue}. Changes are ordered
    ; key/value replacements suitable for both a preview and ApplyKeymap().
    static KeymapRecommendation(config) {
        entries := config.GetSection("Keymap")
        spaceKey := UpgradeAdvice._ActualKey(entries, "space")
        altKey := UpgradeAdvice._ActualKey(entries, UpgradeAdvice.AltKey)
        altValue := altKey = "" ? "" : Trim("" . entries[altKey])
        advice := {Available: false, Conflict: false, Changes: [], AltValue: altValue}
        if (spaceKey = "")
            return advice
        if (StrLower(Trim("" . entries[spaceKey])) != StrLower(UpgradeAdvice.OldSpace))
            return advice
        if (altValue != "" and StrLower(altValue) != StrLower(UpgradeAdvice.OldSpace)) {
            advice.Conflict := true
            return advice
        }
        if (altValue = "")
            advice.Changes.Push({Key: UpgradeAdvice.AltKey, Old: "", New: UpgradeAdvice.OldSpace})
        advice.Changes.Push({Key: "space", Old: Trim("" . entries[spaceKey]), New: UpgradeAdvice.NewSpace})
        advice.Available := true
        return advice
    }

    ; Re-checks the current bindings immediately before saving. Returns the
    ; ConfigStore save Result (Value is the applied change list on success).
    static ApplyKeymap(config) {
        advice := UpgradeAdvice.KeymapRecommendation(config)
        if not advice.Available
            return Result.FailWith(advice.Conflict ? "conflict" : "not_applicable",
                "recommended keymap change no longer applies", "keymap")
        if config.RefuseWrite()
            return Result.FailWith("config_readonly", "configuration is read-only", "keymap")
        entries := config.GetSection("Keymap")
        for change in advice.Changes {
            actualKey := UpgradeAdvice._ActualKey(entries, change.Key)
            if (actualKey != "")
                entries[actualKey] := change.New
            else
                entries[change.Key] := change.New
        }
        config.Replace("Keymap", entries)
        saved := config.Save()
        if not saved.Ok {
            config.Load()
            return saved
        }
        return Result.Success(advice.Changes)
    }

    static _ActualKey(entries, name) {
        if entries.Has(name)
            return name
        for existing, _ in entries {
            if (StrLower(existing) = StrLower(name))
                return existing
        }
        return ""
    }
}
