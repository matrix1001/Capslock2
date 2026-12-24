; Single source of defaults, types and validation rules for the core sections.
class ConfigSchema {
    static Version := 2
    static _sections := ""

    static Sections() {
        if !IsObject(ConfigSchema._sections)
            ConfigSchema._sections := ConfigSchema._Build()
        return ConfigSchema._sections
    }

    static _Build() {
        return Map(
            "Basic", Map(
                "Admin", {Type: "bool", Default: 0, Label: "Run as administrator"},
                "DisableOnFullScreen", {Type: "bool", Default: 1, Label: "Disable in fullscreen"},
                "ScriptMonitor", {Type: "bool", Default: 1, Label: "Watch script files"},
                "SettingMonitor", {Type: "bool", Default: 1, Label: "Watch the config file"},
                "StartUp", {Type: "bool", Default: 1, Label: "Run at login"},
                "ShortPress", {Type: "adapter", Default: "ToggleCapsLock", Label: "Caps short press"},
                "DoubleTapLatch", {Type: "bool", Default: 1, Label: "Double-tap to lock the layer"},
                "DoubleTapMs", {Type: "int", Default: 300, Min: 100, Max: 1000, Label: "Double-tap window (ms)"},
                "ShowCapsHud", {Type: "bool", Default: 1, Label: "Show Caps layer HUD"},
                "PanicHotkey", {Type: "string", Default: "^!+Esc", Label: "Emergency exit hotkey"},
                "Python", {Type: "path", Default: "", Label: "Python interpreter"},
                "PythonTimeout", {Type: "int", Default: 10, Min: 1, Max: 300, Label: "Python timeout (s)"},
                "Language", {Type: "enum", Default: "auto", Values: ["auto", "zh", "en"], Label: "UI language"},
                "Theme", {Type: "enum", Default: "dark", Values: ["dark", "light"], Label: "UI theme"},
                "Proxy", {Type: "enum", Default: "", Values: ["", "system", "force"], Label: "Proxy mode"}
            ),
            "Notify", Map(
                "MsgLevel", {Type: "int", Default: 1, Min: 0, Max: 3, Label: "Message level"}
            ),
            "Trans", Map(
                "SourceLanguage", {Type: "string", Default: "en", Label: "Source language"},
                "TargetLanguage", {Type: "string", Default: "zh-CN", Label: "Target language"},
                "MyMemoryKey", {Type: "string", Default: "", Label: "MyMemory key/email"},
                "CacheSize", {Type: "int", Default: 50, Min: 0, Max: 500, Label: "Translation cache entries (0 = off)"}
            ),
            "OCR", Map(
                "Engine", {Type: "enum", Default: "local", Values: ["local", "cloud"], Label: "Screenshot OCR engine"},
                "Language", {Type: "enum", Default: "auto", Values: ["auto", "zh-Hans-CN", "en-US"], Label: "On-device OCR language"}
            ),
            "AI", Map(
                "Enabled", {Type: "bool", Default: 0, Label: "Enable AI actions"},
                "BaseUrl", {Type: "string", Default: "https://api.deepseek.com", Label: "Base URL"},
                "Model", {Type: "string", Default: "deepseek-flash", Label: "Model"},
                "ApiKey", {Type: "string", Default: "", Label: "API key"},
                "Timeout", {Type: "int", Default: 60, Min: 5, Max: 300, Label: "AI timeout (s)"},
                "Stream", {Type: "bool", Default: 1, Label: "Stream AI responses"},
                "WebSearch", {Type: "bool", Default: 1, Label: "Default web search"},
                "MaxInputChars", {Type: "int", Default: 4000, Min: 100, Max: 20000, Label: "Max input characters"},
                "MaxTokens", {Type: "int", Default: 800, Min: 64, Max: 8192, Label: "Max output tokens"},
                "MaxTurns", {Type: "int", Default: 5, Min: 1, Max: 20, Label: "Max conversation turns"},
                "CacheSize", {Type: "int", Default: 20, Min: 0, Max: 200, Label: "AI cache entries (0 = off)"},
                "PromptHistory", {Type: "string", Default: "", Label: "Prompt history (JSON)"}
            ),
            "WebSearch", Map(
                "g", {Type: "string", Default: "https://www.google.com/search?q={}", Label: "Google search URL"},
                "b", {Type: "string", Default: "https://www.bing.com/search?q={}", Label: "Bing search URL"},
                "bd", {Type: "string", Default: "https://www.baidu.com/s?wd={}", Label: "Baidu search URL"},
                "gh", {Type: "string", Default: "https://github.com/search?q={}", Label: "GitHub search URL"}
            ),
            "FileSearch", Map(
                "Enabled", {Type: "bool", Default: 1, Label: "Search file names in selected folders"},
                "Dirs", {Type: "string", Default: "", Label: "Folders to index (semicolon-separated; empty = Desktop, Documents, Downloads)"},
                "Exclude", {Type: "string", Default: "node_modules;target;dist;build;bin;obj;coverage;vendor;__pycache__;.venv;venv;.next;.nuxt;.cache;.git;.svn;.hg", Label: "Directory names or full paths to exclude (semicolon-separated)"}
            ),
            "ClipboardHistory", Map(
                "Enabled", {Type: "bool", Default: 1, Label: "Keep a local clipboard text history"},
                "Limit", {Type: "int", Default: 100, Min: 5, Max: 500, Label: "Clipboard history entries"}
            ),
            "Palette", Map(
                "Pinned", {Type: "string", Default: "", Label: "Launcher pinned item IDs (JSON)"},
                "Recent", {Type: "string", Default: "", Label: "Launcher recent item IDs (JSON)"},
                "Position", {Type: "string", Default: "", Label: "Launcher manual window position (JSON)"},
                "Renderer", {Type: "enum", Default: "auto", Values: ["auto", "canvas", "classic"], Label: "Launcher row renderer"}
            )
        )
    }

    static MsgLevelNames() {
        return [Strings.T("调试（全部）"), Strings.T("普通"), Strings.T("仅警告"), Strings.T("禁用")]
    }

    static Field(section, key) {
        sections := ConfigSchema.Sections()
        if not sections.Has(section)
            return ""
        fields := sections[section]
        return fields.Has(key) ? fields[key] : ""
    }

    static Keys(section) {
        sections := ConfigSchema.Sections()
        out := []
        if sections.Has(section)
            for key, _ in sections[section]
                out.Push(key)
        return out
    }

    static Defaults(section) {
        out := Map()
        sections := ConfigSchema.Sections()
        if sections.Has(section)
            for key, field in sections[section]
                out[key] := field.Default
        return out
    }

    ; Returns {Ok, Value, Warning}. Ok=false means the raw value was invalid
    ; and the default was substituted.
    static Coerce(field, raw) {
        kind := field.Type
        if (kind = "bool") {
            value := Trim(StrLower(raw))
            if (value = "" or value = "0" or value = "false" or value = "no" or value = "off")
                return {Ok: true, Value: 0, Warning: ""}
            if (value = "1" or value = "true" or value = "yes" or value = "on")
                return {Ok: true, Value: 1, Warning: ""}
            return {Ok: false, Value: field.Default, Warning: Strings.T("应为布尔值，实际为 '") . raw . "'"}
        }
        if (kind = "int") {
            try value := Integer(raw)
            catch
                return {Ok: false, Value: field.Default, Warning: Strings.T("应为整数，实际为 '") . raw . "'"}
            if (field.HasProp("Min") and value < field.Min)
                return {Ok: false, Value: field.Min, Warning: Strings.T("低于最小值 ") . field.Min}
            if (field.HasProp("Max") and value > field.Max)
                return {Ok: false, Value: field.Max, Warning: Strings.T("高于最大值 ") . field.Max}
            return {Ok: true, Value: value, Warning: ""}
        }
        if (kind = "enum") {
            for allowed in field.Values
                if (raw = allowed)
                    return {Ok: true, Value: raw, Warning: ""}
            return {Ok: false, Value: field.Default, Warning: Strings.T("值不在允许范围：'") . raw . "'"}
        }
        if (kind = "adapter") {
            value := Trim(raw)
            if (value = "" or RegExMatch(value, "^[A-Za-z_]\w*\s*(\(.*\))?$"))
                return {Ok: true, Value: value, Warning: ""}
            return {Ok: false, Value: field.Default, Warning: Strings.T("应为适配器，实际为 '") . raw . "'"}
        }
        if (kind = "path" or kind = "string")
            return {Ok: true, Value: raw, Warning: ""}
        return {Ok: false, Value: field.Default, Warning: Strings.T("未知的字段类型 '") . kind . "'"}
    }
}
