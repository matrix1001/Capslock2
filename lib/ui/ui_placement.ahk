; Screen cursor position, monitor selection and placement rules shared by the
; overlay windows. Coordinates in this class are physical screen pixels; the
; dialogues that keep Gui DPIScale convert their logical sizes themselves.
class UiPlacement {
    static Cursor(&x, &y) {
        x := 0
        y := 0
        pt := Buffer(8, 0)
        if DllCall("GetCursorPos", "Ptr", pt) {
            x := NumGet(pt, 0, "Int")
            y := NumGet(pt, 4, "Int")
        }
    }

    static MonitorAt(x, y) {
        Loop MonitorGetCount() {
            MonitorGet(A_Index, &monLeft, &monTop, &monRight, &monBottom)
            if (x >= monLeft and x < monRight and y >= monTop and y < monBottom)
                return A_Index
        }
        return MonitorGetPrimary()
    }

    ; Popup near the cursor: horizontally centred, above the cursor by gapAbove
    ; unless that would leave the work area, in which case below it by gapBelow.
    ; Returns {X, Y, Above}; all dimensions are physical pixels.
    static NearCursor(width, height, gapAbove, gapBelow, margin) {
        this.Cursor(&cursorX, &cursorY)
        mon := this.MonitorAt(cursorX, cursorY)
        MonitorGetWorkArea(mon, &left, &top, &right, &bottom)
        x := cursorX - width // 2
        x := Max(left + margin, Min(x, right - width - margin))
        y := cursorY - height - gapAbove
        above := true
        if (y < top + margin) {
            above := false
            y := cursorY + gapBelow
        }
        if (y + height > bottom - margin)
            y := bottom - height - margin
        y := Max(top + margin, y)
        return {X: x, Y: y, Above: above}
    }

    ; Centre a dialog on its owner. Sizes are logical (96 DPI) units because the
    ; settings dialogs keep Gui's automatic DPIScale; Gui.Show's x/y are physical
    ; screen coordinates. Clamped to the owner's monitor work area.
    static OwnerCenter(ownerHwnd, logicalW, logicalH) {
        WinGetPos(&ownerX, &ownerY, &ownerW, &ownerH, "ahk_id " . ownerHwnd)
        scale := A_ScreenDPI / 96
        physicalW := Round(logicalW * scale)
        physicalH := Round(logicalH * scale)
        mon := this.MonitorAt(ownerX + ownerW // 2, ownerY + ownerH // 2)
        MonitorGetWorkArea(mon, &left, &top, &right, &bottom)
        x := ownerX + (ownerW - physicalW) // 2
        y := ownerY + (ownerH - physicalH) // 2
        x := Max(left, Min(x, right - physicalW))
        y := Max(top, Min(y, bottom - physicalH))
        return {X: x, Y: y}
    }
}

; Borderless overlays use their own headers. The system posts WM_LBUTTONDOWN
; for a Static text control to its parent, but buttons or labels may still be
; the direct target. Look up the top-level window and test the cursor against
; its registered title rectangle, then let the system start the native caption
; move loop instead of reimplementing dragging.
global UiDragRects := Map()
global UiDragHooked := false

UiDragSet(hwnd, x, y, w, h) {
    global UiDragRects, UiDragHooked
    if not UiDragHooked {
        OnMessage(0x0201, UiDragMouseDown)
        UiDragHooked := true
    }
    UiDragRects[hwnd] := {X: x, Y: y, W: w, H: h}
}

UiDragRemove(hwnd) {
    global UiDragRects
    if UiDragRects.Has(hwnd)
        UiDragRects.Delete(hwnd)
}

UiDragMouseDown(wParam, lParam, msg, hwnd) {
    global UiDragRects
    target := DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr")
    if not target or not UiDragRects.Has(target)
        return
    rect := UiDragRects[target]
    ; lParam is client-relative to the window that received the message, which
    ; can be a child control. Use the live cursor and convert to the top-level
    ; client rectangle that was registered for this window.
    pt := Buffer(8, 0)
    if not DllCall("GetCursorPos", "Ptr", pt.Ptr)
        return
    DllCall("ScreenToClient", "Ptr", target, "Ptr", pt.Ptr)
    x := NumGet(pt, 0, "Int")
    y := NumGet(pt, 4, "Int")
    if (x < rect.X or y < rect.Y or x >= rect.X + rect.W or y >= rect.Y + rect.H)
        return
    DllCall("PostMessageW", "Ptr", target, "UInt", 0x00A1, "UPtr", 2, "Ptr", 0)
    return 0
}
