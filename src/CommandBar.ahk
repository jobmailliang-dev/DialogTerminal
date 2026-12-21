; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class CommandBar {
    __New(s) {
        this.scale := s, this.handlers := [], this.hwnd := 0, this.x := "", this.y := ""
        this.w := Round(Config.BarWidth * s), this.h := Round(Config.BarHeight * s)
        g := Gui("+AlwaysOnTop -Caption +ToolWindow +Border -DPIScale", Config.Name "Bar")
        g.BackColor := Config.BarColor
        g.SetFont("s" Round(10 * s), "Microsoft YaHei UI")
        pad := Round(5 * s)
        this.edit := g.AddEdit("x" pad " y" pad " w" (this.w - 2 * pad) " h" (this.h - 2 * pad) " -E0x200", "")
        DllCall("SendMessageW", "ptr", this.edit.Hwnd, "uint", 0x1501, "ptr", 1, "wstr", "输入窗口序号后回车，Ctrl+I 回到这里")
        go := g.AddButton("Hidden Default", "执行")
        go.OnEvent("Click", ObjBindMethod(this, "Submit"))
        this.gui := g, this.hwnd := g.Hwnd
        this.placeFn := ObjBindMethod(this, "Place")
        this.Place()
        SetTimer this.placeFn, 1500
    }

    Show() {
        if !this.hwnd || !Win32.IsWindow(this.hwnd)
            return
        this.x := "", this.y := ""
        this.Place()
        this.gui.Show("NoActivate x" this.x " y" this.y " w" this.w " h" this.h)
    }

    Hide() {
        if IsObject(this.gui) && this.hwnd
            try this.gui.Hide()
    }

    Register(pattern, handler) {
        this.handlers.Push({pattern: pattern, handler: handler})
    }

    Submit(*) {
        text := Trim(this.edit.Value)
        if text = ""
            return
        this.edit.Value := ""
        for item in this.handlers
            if RegExMatch(text, item.pattern, &m) {
                item.handler.Call(text, m)
                return
            }
    }

    Place() {
        if !this.hwnd || !Win32.IsWindow(this.hwnd)
            return
        work := Win32.WorkArea()
        x := work.left + (work.right - work.left - this.w) // 2
        y := work.bottom - this.h - Round(Config.BarGap * this.scale)
        if x = this.x && y = this.y
            return
        this.x := x, this.y := y
        this.gui.Move(x, y, this.w, this.h)
    }

    Focus() {
        if !this.hwnd
            return
        this.Place()
        try WinActivate "ahk_id " this.hwnd
        if WinWaitActive("ahk_id " this.hwnd, , 0.3) {
            this.edit.Focus()
            DllCall("SendMessageW", "ptr", this.edit.Hwnd, "uint", 0x00B1, "ptr", 0, "ptr", -1)
        }
    }

    IsForeground(hwnd := 0) {
        return this.hwnd && (hwnd ? hwnd = this.hwnd : Win32.Fg() = this.hwnd)
    }

    Raise() {
        if this.hwnd && Win32.IsVisible(this.hwnd)
            Win32.TopMost(this.hwnd)
    }

    Destroy() {
        try SetTimer this.placeFn, 0
        if IsObject(this.gui)
            try this.gui.Destroy()
        this.hwnd := 0
    }
}
