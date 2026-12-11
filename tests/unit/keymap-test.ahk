#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\core\result.ahk
#Include ..\..\lib\core\keymap.ahk
#Include ..\lib\assert.ahk

TestMain()
TestMain() {
    Assert.Begin()

expr := Keymap.Parse("QWindow(1)")
Assert.True(expr.Ok, "QWindow(1) parses")
Assert.Equal(expr.Expr.Name, "QWindow", "name")
Assert.Equal(expr.Expr.Args.Length, 1, "arg count")
Assert.Equal(expr.Expr.Args[1], "1", "arg value")

expr := Keymap.Parse("Send({Blind}{Left})")
Assert.True(expr.Ok, "Send({Blind}{Left}) parses")
Assert.Equal(expr.Expr.Args[1], "{Blind}{Left}", "braces stay in the arg")

expr := Keymap.Parse('Fn("a, b", c)')
Assert.True(expr.Ok, "quoted comma parses")
Assert.Equal(expr.Expr.Args.Length, 2, "quoted comma arg count")
Assert.Equal(expr.Expr.Args[1], "a, b", "quoted comma content")
Assert.Equal(expr.Expr.Args[2], "c", "second arg")

expr := Keymap.Parse("Fn(a(), b)")
Assert.True(expr.Ok, "nested parens parse")
Assert.Equal(expr.Expr.Args.Length, 2, "nested parens arg count")
Assert.Equal(expr.Expr.Args[1], "a()", "nested parens arg")

expr := Keymap.Parse("Fn")
Assert.True(expr.Ok, "bare name parses")
Assert.Equal(expr.Expr.Args.Length, 0, "bare name has no args")

expr := Keymap.Parse("")
Assert.False(expr.Ok, "empty binding fails")
Assert.Equal(expr.Failure.Code, "empty", "empty code")

expr := Keymap.Parse("9bad()")
Assert.False(expr.Ok, "invalid name fails")

expr := Keymap.Parse("Fn(a")
Assert.False(expr.Ok, "missing close paren fails")

expr := Keymap.Parse("Fn((a), b)")
Assert.True(expr.Ok, "nested group parses")
Assert.Equal(expr.Expr.Args.Length, 2, "nested group args")

expr := Keymap.Parse("Fn('a, b')")
Assert.True(expr.Ok, "single quotes parse")
Assert.Equal(expr.Expr.Args[1], "a, b", "single quotes content")

Assert.Equal(Keymap.NormalizeKey("Escape"), "esc", "escape alias")
Assert.Equal(Keymap.NormalizeKey("-"), "minus", "minus alias")
Assert.Equal(Keymap.NormalizeKey("A"), "a", "lowercase")

    Assert.Done()
}