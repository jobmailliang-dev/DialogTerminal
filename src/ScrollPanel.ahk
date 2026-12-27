; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class ScrollPanel {
    __New(onChange) {
        this.onChange := onChange
        this.scrollFn := ObjBindMethod(this, "OnScroll")
        this.gui := 0, this.bar := 0, this.visible := false
        this.left := this.right := this.top := this.bottom := 0
        this.pos := 0, this.displayedPos := 0, this.max := 0, this.step := 0
    }

    Show(workRight, top, viewH, s, max, pos, step, owner) {
        this.width := Round(Config.ScrollbarWidth * s)
        if !Win32.IsWindow(this.bar) {
            this.Destroy()
            this.gui := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08000000 +Owner" owner, Config.Name "Scroll")
            this.gui.BackColor := "202020"
            this.bar := DllCall("CreateWindowEx", "uint", 0, "str", "SCROLLBAR", "ptr", 0, "uint", 0x50000001
                , "int", 0, "int", 0, "int", this.width, "int", viewH, "ptr", this.gui.Hwnd, "ptr", 0, "ptr", 0, "ptr", 0, "ptr")
            OnMessage 0x115, this.scrollFn
        }
        this.max := max, this.pos := pos, this.step := step
        this.displayedPos := pos, this.top := top, this.bottom := top + viewH
        si := Buffer(28, 0)
        NumPut("uint", 28, "uint", 0x7, "int", 0, "int", max + viewH - 1, "uint", viewH, "int", pos, si)
        DllCall("SetScrollInfo", "ptr", this.bar, "int", 2, "ptr", si, "int", 1)
        this.Dock(workRight)
    }

    Dock(right) {
        width := this.width, height := this.bottom - this.top
        this.right := right, this.left := right - width
        if this.visible {
            this.gui.GetPos(&x, &y, &w, &h)
            if x = this.left && y = this.top && w = width && h = height
                return
            this.gui.Move(this.left, this.top, width, height)
        } else
            this.gui.Show("NoActivate x" this.left " y" this.top " w" width " h" height)
        DllCall("MoveWindow", "ptr", this.bar, "int", 0, "int", 0, "int", width, "int", height, "int", 1)
        this.visible := true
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
        p := Win32.CursorPos()
        return p.x >= this.left && p.x < this.right && p.y >= this.top && p.y < this.bottom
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
