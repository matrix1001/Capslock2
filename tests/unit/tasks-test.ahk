#Requires AutoHotkey v2.0.33+
#Warn All, StdOut
#Include ..\lib\harness.ahk
#Include ..\..\lib\app\tasks.ahk
#Include ..\lib\assert.ahk

class Counter {
    Value := 0
    Hit(*) {
        this.Value += 1
    }
}

class Boom {
    Throw(*) {
        throw Error("boom")
    }
}

class Errors {
    Count := 0
    Last := ""
    Hit(msg) {
        this.Count += 1
        this.Last := msg
    }
}

TestMain()
TestMain() {
    Assert.Begin()

    errorSink := Errors()
    tasks := TaskHost(ObjBindMethod(errorSink, "Hit"))
    hits := Counter()

    tasks.Every("tick", 20, ObjBindMethod(hits, "Hit"))
    Sleep(300)
    tasks.Cancel("tick")
    Assert.True(hits.Value >= 2, "periodic task ran")
    hits.Value := 0
    Assert.False(tasks.Has("tick"), "periodic task cancelled")

    tasks.After("once", 20, ObjBindMethod(hits, "Hit"))
    Sleep(80)
    Assert.Equal(hits.Value, 1, "one-shot ran exactly once")
    Assert.False(tasks.Has("once"), "one-shot removed")

    tasks.Once(ObjBindMethod(hits, "Hit"))
    Sleep(80)
    Assert.Equal(hits.Value, 2, "Once ran once")

    thrower := Boom()
    tasks.Every("bad", 10, ObjBindMethod(thrower, "Throw"))
    Sleep(60)
    tasks.Cancel("bad")
    Assert.True(errorSink.Count > 0, "task error caught")
    Assert.Contains(errorSink.Last, "Task bad failed", "task name in error")

    tasks.Every("a", 1000, () => 0)
    tasks.Every("b", 1000, () => 0)
    tasks.CancelAll()
    Assert.Equal(tasks.Count(), 0, "cancel all")

    Assert.Done()
}