; Keymap entry dialog: key capture, adapter hints, inline validation.
class KeymapDialog {
    static Open(model, input, layer, key, value, onSave, ownerHwnd := 0) {
        dialog := KeymapDialog(model, input, layer, key, value, onSave, ownerHwnd)
        dialog.Show()
    }

    __New(model, input, layer, key, value, onSave, ownerHwnd := 0) {
        this._model := model
        this._input := input
        this._layer := layer
        this._key := key
        this._value := value
        this._onSave := onSave
        this._ownerHwnd := ownerHwnd
        this._dialog := ""
    }

    Show() {
        dialog := Gui(this._ownerHwnd ? "+Owner" . this._ownerHwnd : "", Strings.T("编辑键位"))
        dialog.BackColor := "c" . UiTheme.Bg
        dialog.SetFont("s10 c" . UiTheme.TextPrimary, "Segoe UI")
        dialog.Add("Text", "x10 y12 w60", Strings.T("按键："))
        keyEdit := dialog.Add("Edit", "x70 y10 w240", this._key)
        capture := dialog.Add("Button", "x320 y8 w100", Strings.T("按键捕获"))
        capture.OnEvent("Click", (*) => this._CaptureKey(capture, keyEdit))
        dialog.Add("Text", "x10 y44 w60", Strings.T("功能："))
        valueEdit := dialog.Add("Edit", "x70 y42 w350", this._value)
        dialog.Add("Text", "x10 y76 w60", Strings.T("适配器："))
        adapterDDL := dialog.Add("DropDownList", "x70 y74 w230", this._model.AdapterNames())
        adapterDDL.Choose(1)
        helpText := dialog.Add("Text", "x10 y106 w430 h34 c" . UiTheme.TextMuted, "")
        insert := dialog.Add("Button", "x310 y72 w110", Strings.T("插入"))
        insert.OnEvent("Click", (*) => this._InsertAdapter(adapterDDL, valueEdit, helpText))
        adapterDDL.OnEvent("Change", (*) => this._ShowAdapterHelp(adapterDDL, helpText))
        status := dialog.Add("Edit", "x10 y146 w430 h34 ReadOnly VScroll c" . UiTheme.TextError, "")
        dialog.Add("Button", "x140 y188 w70 Default", Strings.T("确定")).OnEvent("Click", (*) => this._AcceptKeymap(keyEdit, valueEdit, status))
        dialog.Add("Button", "x220 y188 w70", Strings.T("取消")).OnEvent("Click", (*) => (this._CancelCapture(), dialog.Destroy()))
        dialog.OnEvent("Escape", (*) => (this._CancelCapture(), dialog.Destroy()))
        dialog.OnEvent("Close", (*) => this._CancelCapture())
        this._ShowAdapterHelp(adapterDDL, helpText)
        this._dialog := dialog
        UiDark.Apply(dialog)
        if (this._ownerHwnd) {
            placed := UiPlacement.OwnerCenter(this._ownerHwnd, 450, 226)
            dialog.Show("x" . placed.X . " y" . placed.Y . " w450 h226")
        } else {
            dialog.Show("w450 h226")
        }
        UiDark.AfterShow(dialog)
        keyEdit.Focus()
    }

    _CaptureKey(button, edit) {
        if not IsObject(this._input) {
            button.Text := Strings.T("不可用")
            return
        }
        button.Text := Strings.T("请按键...")
        this._input.CaptureNext(this._OnCapturedKey.Bind(this, edit, button))
    }

    _OnCapturedKey(edit, button, key) {
        edit.Value := key
        button.Text := Strings.T("按键捕获")
    }

    _CancelCapture() {
        if IsObject(this._input)
            try this._input.CancelCapture()
    }

    _ShowAdapterHelp(ddl, help) {
        info := this._model.AdapterInfo(ddl.Text)
        if not IsObject(info) {
            help.Value := ""
            return
        }
        arity := (info.Min = info.Max) ? Format(Strings.T("{} 个参数"), info.Min) : Format(Strings.T("{} 个参数"), info.Min . "-" . info.Max)
        help.Value := Format(Strings.T("{}  （{}）"), info.Help, arity)
    }

    _InsertAdapter(ddl, edit, help) {
        name := ddl.Text
        if (name = "")
            return
        edit.Value := name . "()"
        this._ShowAdapterHelp(ddl, help)
    }

    _AcceptKeymap(keyEdit, valueEdit, status) {
        key := Trim(keyEdit.Value)
        value := Trim(valueEdit.Value)
        if (key = "") {
            status.Value := Strings.T("按键不能为空")
            return
        }
        if (value != "") {
            errors := this._model.ValidateKeymap(Map(this._layer, [[key, value]]))
            if (errors.Length > 0) {
                status.Value := errors[1]
                return
            }
        }
        this._CancelCapture()
        this._onSave.Call(key, value)
        this._dialog.Destroy()
    }
}
