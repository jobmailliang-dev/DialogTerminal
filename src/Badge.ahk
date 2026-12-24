; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Badge {
    __New(text, owner, s) {
        this.s := s, this.text := "", this.x := 0, this.y := 0, this.w := 0, this.h := Round(Config.BadgeSize * s)
        this.gui := Gui("+AlwaysOnTop -Caption -Resize +ToolWindow -DPIScale +E0x20 +Owner" owner, Config.Name "Badge")
        this.gui.BackColor := Config.BadgeColor
        this.gui.SetFont("s" Round(9 * s) " Bold", "Microsoft YaHei UI")
        this.label := this.gui.AddText("x0 y0 w" this.w " h" this.h " Center 0x200 cFFFFFF", "")
        this.SetText(text)
    }

    SetText(text) {
        this.text := text
        dc := DllCall("GetDC", "ptr", this.label.Hwnd, "ptr")
        font := SendMessage(0x31, 0, 0, this.label.Hwnd)
        oldFont := DllCall("SelectObject", "ptr", dc, "ptr", font, "ptr")
        try {
            size := Buffer(8)
            DllCall("GetTextExtentPoint32W", "ptr", dc, "str", text, "int", StrLen(text), "ptr", size)
            this.w := Max(this.h, NumGet(size, 0, "int") + Round(8 * this.s))
        } finally {
            DllCall("SelectObject", "ptr", dc, "ptr", oldFont)
            DllCall("ReleaseDC", "ptr", this.label.Hwnd, "ptr", dc)
        }
        this.label.Move(0, 0, this.w, this.h)
        this.label.Value := text
        if this.Alive() {
            this.gui.Move(this.x, this.y, this.w, this.h)
            this.label.Redraw()
        }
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
        this.Raise()
    }

    Hide() {
        if this.Alive()
            try this.gui.Hide()
    }

    Raise() {
        if this.Alive()
            Win32.TopMost(this.gui.Hwnd)
    }

    Destroy() {
        if IsObject(this.gui)
            try this.gui.Destroy()
    }
}
