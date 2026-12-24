; View model shared by the Caps HUD and the shortcut reference window. It keeps
; the keymap service (the source of truth) independent from either UI and gives
; both the same readable action names and grouping.
class KeyHelpModel {
    static LayerOrder() => ["base", "alt", "win"]

    static Build(keymapSvc, exe := "", windowTitle := "") {
        layers := Map("base", [], "alt", [], "win", [])
        overrides := 0
        for effective in keymapSvc.EffectiveBindings(exe) {
            key := "" . effective.Key
            layer := "base"
            bare := key
            if RegExMatch(key, "i)^alt_(.+)$", &altMatch) {
                layer := "alt"
                bare := altMatch[1]
            } else if RegExMatch(key, "i)^win_(.+)$", &winMatch) {
                layer := "win"
                bare := winMatch[1]
            }
            boundAction := effective.Binding
            isOverride := StrLower(boundAction.Section) != "keymap"
            if isOverride
                overrides += 1
            layers[layer].Push(Map(
                "Layer", layer,
                "Key", bare,
                "FullKey", key,
                "KeyText", KeyHelpModel.KeyText(bare),
                "KeyLabel", LauncherSearch.KeyLabel(key),
                "Title", KeyHelpModel.Describe(boundAction),
                "ShortTitle", KeyHelpModel.ShortTitle(boundAction),
                "Raw", boundAction.Raw,
                "Section", boundAction.Section,
                "Override", isOverride,
                "Adapter", boundAction.Adapter.Name
            ))
        }
        for layer in KeyHelpModel.LayerOrder()
            KeyHelpModel._SortItems(layers[layer])
        return Map(
            "Exe", exe,
            "Title", windowTitle,
            "Layers", layers,
            "OverrideCount", overrides,
            "Warnings", KeyHelpModel.RelevantWarnings(keymapSvc, exe)
        )
    }

    ; Compact key text without the Caps prefix, for the HUD chips. Punctuation
    ; aliases stay readable ("Caps+/" rather than "Caps+Slash").
    static KeyText(key) {
        label := LauncherSearch.KeyLabel(key)
        return SubStr(label, 1, 5) = "Caps+" ? SubStr(label, 6) : label
    }

    static Describe(boundAction) {
        name := boundAction.Adapter.Name
        args := boundAction.Args
        if (name = "Send") {
            label := KeyHelpModel._SendLabel(args.Length ? args[1] : "")
            if (label != "")
                return label
        } else {
            arg := args.Length ? "" . args[1] : ""
            switch name {
                case "Window":
                    if arg != ""
                        return Format(Strings.T("激活或启动窗口条目 {}"), arg)
                case "QWindow":
                    if arg != ""
                        return Format(Strings.T("切换到快速窗口 {}"), arg)
                case "QWindowBind":
                    if arg != ""
                        return Format(Strings.T("把当前窗口绑定到快速窗口 {}"), arg)
                case "Snippet":
                    if arg != ""
                        return Format(Strings.T("粘贴文本片段 {}"), arg)
                case "LauncherCommand":
                    if arg != ""
                        return Format(Strings.T("运行自定义命令 {}"), arg)
                case "AiAction":
                    if arg != ""
                        return Format(Strings.T("执行 AI 动作 {}"), arg)
                case "ToggleManaged":
                    if arg != ""
                        return Format(Strings.T("切换后台托管 {}"), arg)
                case "ManagedStatus":
                    if arg != ""
                        return Format(Strings.T("查看后台托管状态 {}"), arg)
            }
        }
        help := Trim(boundAction.Adapter.Help)
        return help != "" ? help : name
    }

    static _SendLabel(arg) {
        cleaned := StrLower(StrReplace(Trim("" . arg), "{Blind}", ""))
        switch cleaned {
            case "{left}": return Strings.T("光标左移")
            case "{right}": return Strings.T("光标右移")
            case "{up}": return Strings.T("光标上移")
            case "{down}": return Strings.T("光标下移")
            case "{home}": return Strings.T("行首")
            case "{end}": return Strings.T("行尾")
            case "{pgup}": return Strings.T("上翻页")
            case "{pgdn}": return Strings.T("下翻页")
            case "#^{left}": return Strings.T("上一个虚拟桌面")
            case "#^{right}": return Strings.T("下一个虚拟桌面")
            case "{volume_up}": return Strings.T("增大音量")
            case "{volume_down}": return Strings.T("减小音量")
            case "^{insert}": return Strings.T("复制")
            case "+{insert}": return Strings.T("粘贴")
        }
        return ""
    }

    ; HUD chips stay concise; the full wording lives in the reference window.
    ; Entry-based actions collapse to their target name (for example Window(Edge)
    ; becomes "Edge") so a complete HUD does not turn into a paragraph.
    static ShortTitle(boundAction) {
        name := boundAction.Adapter.Name
        args := boundAction.Args
        arg := args.Length ? "" . args[1] : ""
        if (arg != "" and (name = "Window" or name = "Snippet" or name = "LauncherCommand"
            or name = "AiAction" or name = "ToggleManaged" or name = "ManagedStatus"))
            return arg
        if (name = "QWindow" and arg != "")
            return Format(Strings.T("快速窗口 {}"), arg)
        if (name = "QWindowBind" and arg != "")
            return Format(Strings.T("绑定窗口 {}"), arg)
        title := KeyHelpModel.Describe(boundAction)
        switch title {
            case Strings.T("光标左移"): return Strings.T("左移")
            case Strings.T("光标右移"): return Strings.T("右移")
            case Strings.T("光标上移"): return Strings.T("上移")
            case Strings.T("光标下移"): return Strings.T("下移")
            case Strings.T("打开 Caps 启动器"): return Strings.T("启动器")
            case Strings.T("翻译选中的文本"): return Strings.T("翻译")
            case Strings.T("切换窗口置顶"): return Strings.T("置顶")
            case Strings.T("关闭当前窗口"): return Strings.T("关闭窗口")
            case Strings.T("在同应用窗口间循环"): return Strings.T("同应用切换")
            case Strings.T("打开 AI 动作菜单"): return Strings.T("AI 菜单")
            case Strings.T("暂停或恢复 Capslock2"): return Strings.T("暂停/恢复")
            case Strings.T("打开键位速查"): return Strings.T("速查")
            case Strings.T("框选屏幕并复制图片"): return Strings.T("截图")
            case Strings.T("打开 AI 小助手"): return Strings.T("AI 小助手")
            case Strings.T("开关系统代理"): return Strings.T("系统代理")
            case Strings.T("重载脚本和配置"): return Strings.T("重载脚本")
            case Strings.T("运行 Python 冒烟测试"): return Strings.T("测试 Python")
            case Strings.T("上一个虚拟桌面"): return Strings.T("上一桌面")
            case Strings.T("下一个虚拟桌面"): return Strings.T("下一桌面")
        }
        if (Strings._lang = "en") {
            switch title {
                case Strings.T("行首"): return "Home"
                case Strings.T("行尾"): return "End"
                case Strings.T("上翻页"): return "PgUp"
                case Strings.T("下翻页"): return "PgDn"
                case Strings.T("增大音量"): return "Vol+"
                case Strings.T("减小音量"): return "Vol-"
            }
        }
        return TextUtil.Truncate(title, 8)
    }

    ; HUD shows every effective binding in the active layer in the same stable
    ; order as the reference. The reference window adds switching, search and
    ; editing; it is not needed to hide bindings from the HUD.
    static HudItems(view, layer) {
        layers := view["Layers"]
        if not layers.Has(layer)
            return []
        return layers[layer]
    }

    static HintJoiner(items, count) {
        text := ""
        loop Min(count, items.Length) {
            item := items[A_Index]
            part := item["KeyText"] . " " . item["ShortTitle"]
            text .= (text = "" ? "" : "  ") . part
        }
        return text
    }

    static RelevantWarnings(keymapSvc, exe) {
        appSection := StrLower("Keymap_" . LayerResolver.ForExe(exe))
        out := []
        for warning in keymapSvc.Warnings() {
            section := StrLower("" . warning.Section)
            if (section = "keymap" or (appSection != "keymap_" and section = appSection))
                out.Push(warning)
        }
        return out
    }

    static _KeyRank() {
        static rank := ""
        if IsObject(rank)
            return rank
        rank := Map()
        order := ["h", "j", "k", "l", "i", "o", "u", "p", "space", "t", "s", "c", "v",
            "tab", "g", "1", "2", "3", "4", "5", "left", "right", "up", "down",
            "wheelup", "wheeldown", "esc", "alt_r", "alt_p", "alt_s", "alt_space"]
        loop order.Length
            rank[order[A_Index]] := A_Index
        return rank
    }

    static _SortItems(items) {
        if (items.Length <= 1)
            return
        rank := KeyHelpModel._KeyRank()
        loop items.Length - 1 {
            index := A_Index + 1
            current := items[index]
            cursor := index - 1
            while (cursor >= 1 and KeyHelpModel._Before(current, items[cursor], rank)) {
                items[cursor + 1] := items[cursor]
                cursor -= 1
            }
            items[cursor + 1] := current
        }
    }

    static _Before(a, b, rank) {
        rankA := rank.Has(a["Key"]) ? rank[a["Key"]] : 999
        rankB := rank.Has(b["Key"]) ? rank[b["Key"]] : 999
        if (rankA != rankB)
            return rankA < rankB
        return StrCompare(StrLower(a["KeyLabel"]), StrLower(b["KeyLabel"])) < 0
    }
}
