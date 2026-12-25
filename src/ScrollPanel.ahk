; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class ScrollPanel {
    __New(onChange) {
        this.onChange := onChange
        this.scrollFn := ObjBindMethod(this, "OnScroll")
        this.gui := 0, this.bar := 0, this.visible := false
        this.rect := [0, 0, 0, 0], this.top := 0, this.bottom := 0
        this.pos := 0, this.displayedPos := 0, this.max := 0, this.step := 0
    }

    Show(x, workRight, top, viewH, s, max, pos, step, owner) {
        sbW := Round(Config.ScrollbarWidth * s)
        if !Win32.IsWindow(this.bar) {
            this.Destroy()
            this.gui := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08000000 +Owner" owner, Config.Name "Scroll")
            this.gui.BackColor := "202020"
            this.bar := DllCall("CreateWindowEx", "uint", 0, "str", "SCROLLBAR", "ptr", 0, "uint", 0x50000001
                , "int", 0, "int", 0, "int", sbW, "int", viewH, "ptr", this.gui.Hwnd, "ptr", 0, "ptr", 0, "ptr", 0, "ptr")
            OnMessage 0x115, this.scrollFn
        }
        this.max := max, this.pos := pos, this.step := step
        this.displayedPos := pos
        x := Min(workRight - sbW - 2, x)
        r := [x, top, sbW, viewH], changed := !this.visible || r[1] != this.rect[1] || r[2] != this.rect[2]
            || r[3] != this.rect[3] || r[4] != this.rect[4]
        this.rect := r, this.top := top, this.bottom := top + viewH
        if changed {
            if this.visible
                this.gui.Move(x, top, sbW, viewH)
            DllCall("MoveWindow", "ptr", this.bar, "int", 0, "int", 0, "int", sbW, "int", viewH, "int", 1)
        }
        si := Buffer(28, 0)
        NumPut("uint", 28, "uint", 0x7, "int", 0, "int", max + viewH - 1, "uint", viewH, "int", pos, si)
        DllCall("SetScrollInfo", "ptr", this.bar, "int", 2, "ptr", si, "int", 1)
        if !this.visible
            this.gui.Show("NoActivate x" x " y" top " w" sbW " h" viewH)
        this.visible := true
        if changed
            Win32.TopMost(this.gui.Hwnd)
    }

    Hide() {
        if this.visible && Win32.IsWindow(this.bar)
            this.gui.Hide()
        this.visible := false
    }

    Reset() {
        this.pos := 0, this.displayedPos := 0, this.max := 0, this.step := 0
    }

    ScrollBy(delta) {
        if this.max <= 0
            return
        this.pos := Max(0, Min(this.pos + delta * this.step, this.max))
        fn := this.onChange
        fn()
    }

    Hover() {
        if !this.visible || !Win32.IsWindow(this.bar)
            return false
        p := Win32.CursorPos(), r := this.rect
        return p.x >= r[1] && p.x < r[1] + r[3] && p.y >= r[2] && p.y < r[2] + r[4]
    }

    OnScroll(wParam, lParam, msg, hwnd) {
        if !this.bar || lParam != this.bar
            return
        code := wParam & 0xFFFF
        switch code {
            case 0: this.pos -= this.step
            case 1: this.pos += this.step
            case 2: this.pos -= this.bottom - this.top
            case 3: this.pos += this.bottom - this.top
            case 4, 5:
                si := Buffer(28, 0)
                NumPut("uint", 28, "uint", 0x10, si)
                if !DllCall("GetScrollInfo", "ptr", this.bar, "int", 2, "ptr", si)
                    return
                this.pos := NumGet(si, 24, "int")
            case 6: this.pos := 0
            case 7: this.pos := this.max
            default: return
        }
        this.pos := Max(0, Min(this.pos, this.max))
        fn := this.onChange
        fn()
        return 0
    }

    Destroy() {
        OnMessage 0x115, this.scrollFn, 0
        if this.gui
            try this.gui.Destroy()
        this.gui := 0, this.bar := 0, this.visible := false
    }
}
