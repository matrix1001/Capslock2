; Pure management of the base-layer shortcut entries that point at a snippet
; or custom command. Every mutation works on a copied row list so the settings
; window can keep its edits pending until the normal Save.
class LauncherShortcuts {
    static Keys(rows, adapter, id) {
        keys := []
        for row in rows {
            if LauncherShortcuts.Matches(row[2], adapter, id)
                keys.Push(row[1])
        }
        return keys
    }

    static Set(rows, adapter, id, key) {
        key := Trim("" . key, " `t`r`n")
        if (key = "")
            return {Ok: false, Message: Strings.T("按键不能为空"), Rows: rows}
        expression := LauncherShortcuts.Expression(adapter, id)
        if (expression = "")
            return {Ok: false, Message: Strings.T("该 ID 含有无法用于快捷键的字符，请改用其他 ID"), Rows: rows}
        normalized := Keymap.NormalizeKey(key)
        copy := []
        for row in rows {
            if LauncherShortcuts.Matches(row[2], adapter, id)
                continue
            if (Keymap.NormalizeKey(Trim(row[1])) = normalized)
                return {Ok: false, Message: Format(Strings.T("该按键已绑定到：{}"), row[2]), Rows: rows}
            copy.Push([row[1], row[2]])
        }
        copy.Push([key, expression])
        return {Ok: true, Message: "", Rows: copy}
    }

    static Clear(rows, adapter, id) {
        copy := []
        removed := 0
        for row in rows {
            if LauncherShortcuts.Matches(row[2], adapter, id) {
                removed += 1
                continue
            }
            copy.Push([row[1], row[2]])
        }
        return {Ok: true, Message: "", Rows: copy, Removed: removed}
    }

    static Expression(adapter, id) {
        text := Keymap.Format(KeymapExpr(adapter, [id], ""))
        parsed := Keymap.Parse(text)
        if (not parsed.Ok or parsed.Expr.Name != adapter or parsed.Expr.Args.Length != 1
            or parsed.Expr.Args[1] != id)
            return ""
        return text
    }

    static Matches(raw, adapter, id) {
        parsed := Keymap.Parse(raw)
        if (not parsed.Ok or parsed.Expr.Args.Length != 1)
            return false
        return StrLower(parsed.Expr.Name) = StrLower(adapter)
            and StrLower(Trim(parsed.Expr.Args[1])) = StrLower(Trim(id))
    }
}
