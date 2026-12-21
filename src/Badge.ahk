; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Badge {
    __New(num, owner, s) {
        w := Round(Config.BadgeSize * s)
        this.w := w, this.h := w, this.x := 0, this.y := 0
        this.gui := Gui("+AlwaysOnTop -Caption -Resize +ToolWindow -DPIScale +E0x20 +Owner" owner, Config.Name "Badge")
        this.gui.BackColor := Config.BadgeColor
        this.gui.SetFont("s" Round(9 * s) " Bold", "Microsoft YaHei UI")
        this.gui.AddText("x0 y0 w" w " h" w " Center 0x200 cFFFFFF", num)
    }

    Alive() {
        try return this.gui.Hwnd && DllCall("IsWindow", "ptr", this.gui.Hwnd) ? this.gui.Hwnd : 0
        return 0
    }

    MoveTo(x, y) {
        this.x := x, this.y := y
        try this.gui.Move(x, y, this.w, this.h)
    }

    Show() {
        hwnd := this.Alive()
        if !hwnd
            return
        try this.gui.Show("NoActivate x" this.x " y" this.y " W" this.w " H" this.h)
        if hwnd && DllCall("IsWindow", "ptr", hwnd)
            try WinSetTransparent(215, "ahk_id " hwnd)
    }

    Hide() {
        if this.Alive()
            try this.gui.Hide()
    }

    Destroy() {
        if IsObject(this.gui)
            try this.gui.Destroy()
    }
}
