class Binding {
    Raw := ""
    Section := ""
    Key := ""
    Adapter := ""
    Args := []

    __New(raw, section, key, adapter, args) {
        this.Raw := raw
        this.Section := section
        this.Key := key
        this.Adapter := adapter
        this.Args := args
    }

    Call() {
        return this.Adapter.Call(this.Args)
    }
}

; Parses and validates every [Keymap*] section once per reload, then answers
; per-press lookups from pre-merged maps.
class KeymapService {
    _registry := ""
    _config := ""
    _reporter := ""
    _base := Map()
    _layers := Map()
    _blocked := Map()
    _warnings := []
    _advisories := []
    _advisorySeen := Map()
    _shortPress := ""

    __New(registry, config, reporter) {
        this._registry := registry
        this._config := config
        this._reporter := reporter
        this.Reload()
    }

    Reload() {
        this._base := Map()
        this._layers := Map()
        this._blocked := Map()
        this._warnings := []
        this._advisories := []
        this._advisorySeen := Map()

        sections := this._config.GetKeymapSections()
        for section, rows in sections {
            lower := StrLower(section)
            if (lower = "keymap")
                this._base := this._BuildMap(section, rows)
        }
        for section, rows in sections {
            lower := StrLower(section)
            if (lower = "keymap" or not RegExMatch(lower, "^keymap_"))
                continue
            layer := SubStr(lower, 8)
            merged := this._Clone(this._base)
            blocked := Map()
            overrides := this._BuildMap(section, rows, blocked)
            ; A key written in an app layer but invalid must not silently inherit
            ; the base-layer action. Delete it from the merged view so pressing
            ; it is a reported unbound key, not a different (possibly dangerous)
            ; action the user never intended in this app.
            for key in blocked {
                merged.Delete(key)
                if overrides.Has(key)
                    overrides.Delete(key)
            }
            for key, entry in overrides
                merged[key] := entry
            this._layers[layer] := merged
            if (blocked.Count > 0)
                this._blocked[layer] := blocked
        }

        this._shortPress := this._BuildShortPress()
    }

    _BuildMap(section, rows, blocked := "") {
        out := Map()
        for key, raw in rows {
            if (Trim(raw) = "")
                continue
            normalizedKey := KeymapService.NormalizeBindingKey(key)
            parsed := Keymap.Parse(raw)
            if not parsed.Ok {
                this._Warn(section, key, raw, parsed.Failure)
                if IsObject(blocked)
                    blocked[normalizedKey] := true
                continue
            }
            valid := this._registry.Validate(parsed.Expr)
            if not valid.Ok {
                this._Warn(section, key, raw, valid.Failure)
                if IsObject(blocked)
                    blocked[normalizedKey] := true
                continue
            }
            out[normalizedKey] := Binding(raw, section, key, valid.Descriptor, parsed.Expr.Args)
            base := LayerResolver.BaseKey(normalizedKey)
            if (base != "" and not Keymap.IsWheelKey(base) and Keymap.SendKeyName(base) = "" and not this._advisorySeen.Has(base)) {
                this._advisorySeen[base] := true
                this._advisories.Push({Section: section, Key: key, Raw: raw, Failure: Failure("unsuppressible", Strings.T("按键 '") . base . Strings.T("' 无法被输入钩子抑制；原键可能仍会传给应用"), "keymap")})
            }
        }
        return out
    }

    _BuildShortPress() {
        raw := this._config.Get("Basic", "ShortPress")
        if (raw = "")
            return ""
        parsed := Keymap.Parse(raw)
        if not parsed.Ok {
            this._Warn("Basic", "ShortPress", raw, parsed.Failure)
            return ""
        }
        valid := this._registry.Validate(parsed.Expr)
        if not valid.Ok {
            this._Warn("Basic", "ShortPress", raw, valid.Failure)
            return ""
        }
        return Binding(raw, "Basic", "ShortPress", valid.Descriptor, parsed.Expr.Args)
    }

    _Warn(section, key, raw, failure) {
        this._warnings.Push({Section: section, Key: key, Raw: raw, Failure: failure})
    }

    _Clone(source) {
        copy := Map()
        for key, value in source
            copy[key] := value
        return copy
    }

    Resolve(exe, key, altHeld, winHeld) {
        layer := LayerResolver.ForExe(exe)
    lookup := (layer != "" and this._layers.Has(layer)) ? this._layers[layer] : this._base
        full := LayerResolver.Prefix(altHeld, winHeld) . StrLower(key)
        return lookup.Has(full) ? lookup[full] : ""
    }

    ; Config keys accept AHK's own spellings ("Escape", "-", "="), while the
    ; hook reports normalized names ("esc", "minus", "equal"). Normalize both
    ; sides so either spelling resolves; keep any alt_/win_ prefix intact.
    static NormalizeBindingKey(key) {
        key := StrLower(key)
        if RegExMatch(key, "^(?:alt_|win_)+", &m)
            return m[0] . Keymap.NormalizeKey(SubStr(key, StrLen(m[0]) + 1))
        return Keymap.NormalizeKey(key)
    }

    SuppressedKeys(exe) {
        layer := LayerResolver.ForExe(exe)
    lookup := (layer != "" and this._layers.Has(layer)) ? this._layers[layer] : this._base
        seen := Map()
        keys := []
        for key, _ in lookup {
            base := LayerResolver.BaseKey(key)
            if (base = "" or seen.Has(base))
                continue
            seen[base] := true
            keys.Push(base)
        }
        return keys
    }

    ShortPress() => this._shortPress
    Warnings() => this._warnings
    Advisories() => this._advisories
    Count() => this._base.Count

    ; Effective bindings for the foreground application, after app-layer
    ; overrides. The launcher exposes these as searchable actions while leaving
    ; the maps themselves private.
    EffectiveBindings(exe) {
        layer := LayerResolver.ForExe(exe)
        lookup := (layer != "" and this._layers.Has(layer)) ? this._layers[layer] : this._base
        out := []
        for key, item in lookup
            out.Push({Key: key, Binding: item})
        loop out.Length - 1 {
            i := A_Index + 1
            current := out[i]
            j := i - 1
            while j >= 1 and StrCompare(out[j].Key, current.Key) > 0 {
                out[j + 1] := out[j]
                j -= 1
            }
            out[j + 1] := current
        }
        return out
    }
}
