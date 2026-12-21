; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Badge {
    __New(num, owner, s) {
        w := Round(Config.BadgeSize * s)
        this.gui := Gui("+AlwaysOnTop -Caption -Resize +ToolWindow -DPIScale +E0x20 +Owner" owner, Config.Name "Badge")
        this.gui.BackColor := Config.BadgeColor
        this.gui.SetFont("s" Round(9 * s) " Bold", "Microsoft YaHei UI")
        this.gui.AddText("x0 y0 w" w " h" w " Center 0x200 cFFFFFF", num)
        this.gui.Show("NoActivate W" w " H" w)
        WinSetTransparent(215, "ahk_id " this.gui.Hwnd)
        WinGetPos(, , &w2, &h2, "ahk_id " this.gui.Hwnd)
        this.w := w2, this.h := h2
    }

    MoveTo(x, y) => this.gui.Move(x, y)

    Show() => this.gui.Show("NoActivate")

    Hide() => this.gui.Hide()

    Destroy() {
        if IsObject(this.gui)
            try this.gui.Destroy()
    }
}
