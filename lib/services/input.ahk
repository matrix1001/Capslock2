; Thin facade used by the hotkey binder. The safety timer lives on
; CapsController (StartSafety/StopSafety) so it starts and stops with the state
; machine instead of with this constructor.
class InputService {
    _caps := ""

    __New(caps) {
        this._caps := caps
    }

    OnCapsDown() => this._caps.OnCapsDown()
    OnCapsUp() => this._caps.OnCapsUp()
    OnKeyDown(info) => this._caps.OnKeyDown(info)
    OnKeyUp(info) => this._caps.OnKeyUp(info)
    OnWheel(direction) => this._caps.OnWheel(direction)

    Suspend() => this._caps.Suspend()
    Resume() => this._caps.Resume()
    IsSuspended() => this._caps.IsSuspended()
    IsLatched() => this._caps.IsLatched()
    HookRestarts() => this._caps.HookRestarts()
    HookStatus() => this._caps.HookStatus()
    ToggleCapsLock() => this._caps.ToggleCapsLock()
    CaptureNext(callback) => this._caps.CaptureNext(callback)
    CancelCapture() => this._caps.CancelCapture()
    ReleaseForInput() => this._caps.ReleaseForInput()
    CurrentLayer() => this._caps.CurrentLayer()
    ShouldUseNativeCaps() => this._caps.ShouldUseNativeCaps()

    IsCapturing {
        get {
            return this._caps.IsCapturing
        }
    }

    BlockWinKeys {
        get {
            return this._caps.BlockWinKeys
        }
    }
}
