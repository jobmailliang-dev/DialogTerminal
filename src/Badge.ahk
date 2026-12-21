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

    MoveTo(x, y) {
        this.x := x, this.y := y
        this.gui.Move(x, y, this.w, this.h)
    }

    Show() {
        this.gui.Show("NoActivate x" this.x " y" this.y " W" this.w " H" this.h)
        WinSetTransparent(215, "ahk_id " this.gui.Hwnd)
    }

    Hide() => this.gui.Hide()

    Destroy() {
        if IsObject(this.gui)
            try this.gui.Destroy()
    }
}
