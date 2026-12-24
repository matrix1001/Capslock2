; Pure checks for recommended keymap migrations. The 3.4 change moves the old
; Caps+Space topmost binding to Caps+Alt+Space and opens the old slot for the
; launcher; later versions also recommend adding Caps+/ (slash=KeyHelp) when
; that slot is still free. Customized bindings are never touched.
class UpgradeAdvice {
    static OldSpace := "WindowToggleOnTop"
    static NewSpace := "Palette"
    static AltKey := "alt_space"
    static KeyHelpKey := "slash"
    static KeyHelpAdapter := "KeyHelp"

    ; Returns {Available, Conflict, Changes, AltValue, SpaceConflict,
    ; KeyHelpConflict, KeyHelpValue}. Changes are ordered key/value additions
    ; or replacements suitable for both a preview and ApplyKeymap(). The two
    ; recommendations are independent: a conflict in one does not block the
    ; other, and custom bindings are never overwritten.
    static KeymapRecommendation(config) {
        entries := config.GetSection("Keymap")
        spaceKey := UpgradeAdvice._ActualKey(entries, "space")
        altKey := UpgradeAdvice._ActualKey(entries, UpgradeAdvice.AltKey)
        altValue := altKey = "" ? "" : Trim("" . entries[altKey])
        advice := {Available: false, Conflict: false, Changes: [], AltValue: altValue,
            SpaceConflict: false, KeyHelpConflict: false, KeyHelpValue: ""}
        if (spaceKey != ""
            and StrLower(Trim("" . entries[spaceKey])) = StrLower(UpgradeAdvice.OldSpace)) {
            if (altValue != "" and StrLower(altValue) != StrLower(UpgradeAdvice.OldSpace)) {
                advice.SpaceConflict := true
            } else {
                if (altValue = "")
                    advice.Changes.Push({Key: UpgradeAdvice.AltKey, Old: "", New: UpgradeAdvice.OldSpace})
                advice.Changes.Push({Key: "space", Old: Trim("" . entries[spaceKey]), New: UpgradeAdvice.NewSpace})
            }
        }

        slashKey := UpgradeAdvice._ActualNormalizedKey(entries, "slash")
        keyHelpValue := slashKey = "" ? "" : Trim("" . entries[slashKey])
        if (slashKey = "") {
            advice.Changes.Push({Key: UpgradeAdvice.KeyHelpKey, Old: "", New: UpgradeAdvice.KeyHelpAdapter})
        } else if (StrLower(keyHelpValue) != StrLower(UpgradeAdvice.KeyHelpAdapter)) {
            advice.KeyHelpConflict := true
            advice.KeyHelpValue := keyHelpValue
        }

        advice.Available := advice.Changes.Length > 0
        advice.Conflict := advice.SpaceConflict or advice.KeyHelpConflict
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

    static _ActualNormalizedKey(entries, normalizedName) {
        wanted := StrLower(normalizedName)
        for existing, _ in entries {
            key := StrLower(existing)
            if (key = wanted or (wanted = "slash" and key = "/"))
                return existing
        }
        return ""
    }
}
