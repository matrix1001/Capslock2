; Every timer in the app goes through here: named, cancellable, error-guarded.
class TaskHost {
    _onError := ""
    _timers := Map()
    _seq := 0

    __New(onError) {
        this._onError := onError
    }

    Every(name, period, fn) {
        this.Cancel(name)
        wrapped := this._Wrap(name, fn, false)
        this._timers[name] := wrapped
        SetTimer(wrapped, period)
    }

    After(name, delay, fn) {
        this.Cancel(name)
        wrapped := this._Wrap(name, fn, true)
        this._timers[name] := wrapped
        SetTimer(wrapped, delay > 0 ? -delay : -1)
    }

    Once(fn, delay := 0) {
        name := "__once__" . (++this._seq)
        this.After(name, delay, fn)
    }

    Cancel(name) {
        if this._timers.Has(name) {
            try SetTimer(this._timers[name], 0)
            this._timers.Delete(name)
        }
    }

    CancelAll() {
        for name, fn in this._timers
            try SetTimer(fn, 0)
        this._timers := Map()
    }

    Has(name) => this._timers.Has(name)
    Count() => this._timers.Count

    _Wrap(name, fn, once) {
        return (*) => this._Run(name, fn, once)
    }

    _Run(name, fn, once) {
        if once
            this._timers.Delete(name)
        try fn.Call()
        catch as e
            try this._onError.Call("Task " . name . " failed: " . e.Message . " (line " . e.Line . ")")
    }
}
