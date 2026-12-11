#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\keymap.ahk
#Include ..\..\lib\core\registry.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

registry := AdapterRegistry()
registry.Register("Send", (args) => args[1], 1, 1, "Send keys", "Built-in")
registry.Register("QWindow", (args) => args[1], 1, 1, "Quick window", "Window")

expr := Keymap.Parse("Send(^{Space})")
r := registry.Validate(expr.Expr)
Assert.True(r.Ok, "known adapter validates")
Assert.Equal(r.Descriptor.Name, "Send", "descriptor name")

expr := Keymap.Parse("Sendd(^{Space})")
r := registry.Validate(expr.Expr)
Assert.False(r.Ok, "unknown adapter rejected")
Assert.Equal(r.Failure.Code, "unknown", "unknown code")
Assert.Contains(r.Failure.Message, "是不是", "suggestion included")

expr := Keymap.Parse("Send()")
r := registry.Validate(expr.Expr)
Assert.False(r.Ok, "arity rejected")
Assert.Equal(r.Failure.Code, "arity", "arity code")

duplicated := false
try {
    registry.Register("send", (args) => args[1], 1, 1)
} catch {
    duplicated := true
}
Assert.True(duplicated, "duplicate name rejected case-insensitively")

names := registry.Names()
Assert.Equal(names.Length, 2, "name count")
Assert.Equal(names[1], "QWindow", "names sorted")

    Assert.Done()
}