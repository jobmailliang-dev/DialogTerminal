; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class TerminalBadge {
    __New(owner, text, scale) {
        this.owner := owner, this.scale := scale, this.text := text, this.gap := Max(3, Round(6 * scale))
        this.padX := Max(5, Round(7 * scale)), this.padY := Max(3, Round(3 * scale))
        this.currentW := 0, this.currentH := 0, this.x := "", this.y := ""
        ; GDI measurements and SetWindowPos already use physical pixels.
        this.gui := Gui("+AlwaysOnTop -Caption -SysMenu -MinimizeBox +ToolWindow -DPIScale +E0x08080020")
        this.gui.MarginX := 0, this.gui.MarginY := 0, this.gui.BackColor := "26313A"
        this.control := this.gui.AddText("x0 y0 Center 0x200 0x4000 0x80 cFFFFFF Background26313A", text)
        this.control.SetFont("s9 w600", "Segoe UI")
        this.Measure(text)
        this.hwnd := this.gui.Hwnd
        ; A cross-process HWND owner would couple our input queue to Terminal's.
        WinSetTransparent(236, "ahk_id " this.hwnd)
        this.gui.OnEvent("Size", ObjBindMethod(this, "OnSize"))
        this.Update()
    }

    OnSize(gui, state, *) {
        if state = -1 && Win32.IsVisible(this.hwnd) && Win32.Iconic(this.hwnd)
            this.Update()
    }

    Measure(text) {
        units := 0
        for char in StrSplit(text)
            units += Ord(char) > 0xFF ? 1.8 : 1
        w := Round((units * 7 + 4) * this.scale), h := Round(14 * this.scale)
        hdc := DllCall("GetDC", "ptr", this.control.Hwnd, "ptr")
        if hdc {
            font := DllCall("SendMessageW", "ptr", this.control.Hwnd, "uint", 0x31, "ptr", 0, "ptr", 0, "ptr")
            oldFont := font ? DllCall("SelectObject", "ptr", hdc, "ptr", font, "ptr") : 0
            size := Buffer(8, 0)
            if DllCall("GetTextExtentPoint32W", "ptr", hdc, "wstr", text, "int", StrLen(text), "ptr", size.Ptr)
                w := NumGet(size, 0, "int"), h := NumGet(size, 4, "int")
            if oldFont
                DllCall("SelectObject", "ptr", hdc, "ptr", oldFont, "ptr")
            DllCall("ReleaseDC", "ptr", this.control.Hwnd, "ptr", hdc, "int")
        }
        this.width := Max(1, w + this.padX * 2), this.height := Max(1, h + this.padY * 2)
    }

    SetText(text) {
        this.text := text, this.control.Text := text
        this.Measure(text)
        this.Update()
    }

    Update(force := false) {
        if !Win32.IsWindow(this.owner) || !Win32.IsVisible(this.owner) || Win32.Iconic(this.owner)
            return this.Hide()
        client := Buffer(16), origin := Buffer(8, 0)
        if !DllCall("GetClientRect", "ptr", this.owner, "ptr", client)
            || !DllCall("ClientToScreen", "ptr", this.owner, "ptr", origin)
            return this.Hide()
        x := NumGet(origin, 0, "int"), y := NumGet(origin, 4, "int")
        cw := NumGet(client, 8, "int"), ch := NumGet(client, 12, "int")
        if cw <= 0 || ch <= 0
            return this.Hide()
        ; SetWindowPos alone leaves a minimized badge as an icon title.
        if Win32.Iconic(this.hwnd) {
            DllCall("ShowWindow", "ptr", this.hwnd, "int", 4) ; SW_SHOWNOACTIVATE
            force := true
        }
        w := Min(this.width, Max(1, cw - this.gap * 2))
        h := Min(this.height, Max(1, ch - this.gap * 2))
        bx := x + Max(0, cw - w - this.gap), by := y + Max(0, ch - h - this.gap)
        resized := w != this.currentW || h != this.currentH
        if resized {
            this.control.Move(0, 0, w, h)
            this.currentW := w, this.currentH := h
        }
        if !force && !resized && Win32.IsVisible(this.hwnd) && bx = this.x && by = this.y
            return true
        this.x := bx, this.y := by
        after := DllCall("GetWindow", "ptr", this.owner, "uint", 3, "ptr")
        flags := after = this.hwnd ? 0x254 : 0x250
        if !after
            after := -1
        DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", after, "int", bx, "int", by, "int", w, "int", h, "uint", flags)
        return true
    }

    Hide() {
        if Win32.IsWindow(this.hwnd)
            DllCall("ShowWindow", "ptr", this.hwnd, "int", 0)
        return false
    }

    Destroy() {
        if Win32.IsWindow(this.hwnd)
            this.gui.Destroy()
        this.owner := 0, this.hwnd := 0
    }
}
