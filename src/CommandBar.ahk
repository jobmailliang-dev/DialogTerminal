; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class CommandBar {
    __New(s) {
        this.scale := s, this.handlers := [], this.hwnd := 0, this.x := "", this.y := ""
        this.w := Round(Config.BarWidth * s), this.h := Round(Config.BarHeight * s)
        this.focused := false
        this.cBg := CommandBar.Ref(Config.BarColor), this.cText := CommandBar.Ref(Config.BarText)
        this.bgBrush := DllCall("CreateSolidBrush", "uint", this.cBg, "ptr")
        g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale", Config.Name "Bar")
        g.BackColor := Config.BarColor
        g.MarginX := 0, g.MarginY := 0
        this.gui := g, this.hwnd := g.Hwnd
        corner := Buffer(4), NumPut("int", 2, corner)
        DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.hwnd, "uint", 33, "ptr", corner, "uint", 4)
        pad := Round(6 * s)
        g.SetFont("s" Round(11 * s) " Bold", "Segoe UI Symbol")
        this.prompt := g.AddText("x" pad " y0 w" Round(18 * s) " h" this.h " 0x200 c" Config.BarAccent, "❯")
        g.SetFont("s" Round(10.5 * s), "Microsoft YaHei UI")
        ex := Round(32 * s), ew := this.w - ex - Round(58 * s), eh := Round(24 * s)
        this.edit := g.AddEdit("x" ex " y" ((this.h - eh) // 2) " w" ew " h" eh " -E0x200 -VScroll", "")
        g.SetFont("s" Round(8.5 * s), "Microsoft YaHei UI")
        this.hint := g.AddText("x" (this.w - Round(54 * s)) " y0 w" Round(46 * s) " h" this.h " 0x200 c" Config.BarMuted, "Ctrl+I")
        this.placeholder := g.AddText("x" ex " y" ((this.h - eh) // 2) " w" ew " h" eh " 0x200 0x100 c" Config.BarMuted, "输入浮窗名称后回车")
        this.placeholder.OnEvent("Click", (*) => this.Focus())
        this.edit.OnEvent("Focus", ObjBindMethod(this, "OnFocus"))
        this.edit.OnEvent("LoseFocus", ObjBindMethod(this, "OnLoseFocus"))
        this.edit.OnEvent("Change", ObjBindMethod(this, "OnChange"))
        go := g.AddButton("Hidden Default", "执行")
        go.OnEvent("Click", ObjBindMethod(this, "Submit"))
        this.onPaint := ObjBindMethod(this, "Paint")
        this.onColor := ObjBindMethod(this, "CtlColor")
        for m in [0x000F, 0x0133, 0x0138]
            OnMessage(m, m = 0x000F ? this.onPaint : this.onColor)
        this.SyncPlaceholder()
        this.placeFn := ObjBindMethod(this, "Place")
        this.Place()
        SetTimer this.placeFn, 1500
    }

    static Ref(hex) {
        return (Integer("0x" SubStr(hex, 5, 2)) << 16) | (Integer("0x" SubStr(hex, 3, 2)) << 8) | Integer("0x" SubStr(hex, 1, 2))
    }

    OnFocus(*) {
        this.focused := true
        this.SyncPlaceholder()
        this.Invalidate()
    }

    OnLoseFocus(*) {
        this.focused := false
        this.SyncPlaceholder()
        this.Invalidate()
    }

    OnChange(*) {
        this.SyncPlaceholder()
        if this.changeFn
            this.changeFn.Call(this.edit.Value)
    }

    OnTextChange(fn) {
        this.changeFn := fn
    }

    SyncPlaceholder(*) {
        this.placeholder.Visible := !this.focused && this.edit.Value = ""
    }

    Invalidate() {
        if this.hwnd && Win32.IsWindow(this.hwnd)
            DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", 0, "int", 1)
    }

    Paint(wParam, lParam, msg, hwnd) {
        if hwnd != this.hwnd
            return
        ps := Buffer(72, 0)
        hdc := DllCall("BeginPaint", "ptr", hwnd, "ptr", ps, "ptr")
        rect := Buffer(16, 0)
        DllCall("GetClientRect", "ptr", hwnd, "ptr", rect)
        rw := NumGet(rect, 8, "int"), rh := NumGet(rect, 12, "int")
        DllCall("FillRect", "ptr", hdc, "ptr", rect, "ptr", this.bgBrush)
        bw := Max(1, Round((this.focused ? 2 : 1) * this.scale))
        pen := DllCall("CreatePen", "int", 0, "int", bw, "uint", CommandBar.Ref(this.focused ? Config.BarFocusColor : Config.BarBorder), "ptr")
        oldPen := DllCall("SelectObject", "ptr", hdc, "ptr", pen, "ptr")
        oldBr := DllCall("SelectObject", "ptr", hdc, "ptr", DllCall("GetStockObject", "int", 5, "ptr"), "ptr")
        r := Round(10 * this.scale)
        DllCall("RoundRect", "ptr", hdc, "int", 0, "int", 0, "int", rw, "int", rh, "int", r * 2, "int", r * 2)
        DllCall("SelectObject", "ptr", hdc, "ptr", oldBr, "ptr")
        DllCall("SelectObject", "ptr", hdc, "ptr", oldPen, "ptr")
        DllCall("DeleteObject", "ptr", pen)
        DllCall("EndPaint", "ptr", hwnd, "ptr", ps)
        return 0
    }

    CtlColor(wParam, lParam, msg, hwnd) {
        if hwnd != this.hwnd
            return
        if lParam = this.edit.Hwnd {
            DllCall("SetTextColor", "ptr", wParam, "uint", this.cText)
            DllCall("SetBkColor", "ptr", wParam, "uint", this.cBg)
            return this.bgBrush
        }
        if lParam = this.prompt.Hwnd
            DllCall("SetTextColor", "ptr", wParam, "uint", CommandBar.Ref(Config.BarAccent))
        else
            DllCall("SetTextColor", "ptr", wParam, "uint", CommandBar.Ref(Config.BarMuted))
        DllCall("SetBkColor", "ptr", wParam, "uint", this.cBg)
        return this.bgBrush
    }

    Show() {
        if !this.hwnd || !Win32.IsWindow(this.hwnd)
            return
        this.x := "", this.y := ""
        this.Place()
        this.focused := false
        this.SyncPlaceholder()
        this.Invalidate()
        this.gui.Show("NoActivate x" this.x " y" this.y " w" this.w " h" this.h)
    }

    Hide() {
        this.focused := false
        this.SyncPlaceholder()
        if IsObject(this.gui) && this.hwnd
            try this.gui.Hide()
    }

    SetText(text) {
        if !IsObject(this.edit) || this.edit.Value = text
            return
        this.edit.Value := text
        this.SyncPlaceholder()
        if this.changeFn
            this.changeFn.Call(text)
    }

    Clear() {
        this.SetText("")
    }

    Register(pattern, handler) {
        this.handlers.Push({pattern: pattern, handler: handler})
    }

    Submit(*) {
        text := Trim(this.edit.Value)
        if text = ""
            return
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
        r := Round(10 * this.scale)
        rgn := DllCall("CreateRoundRectRgn", "int", 0, "int", 0, "int", this.w + 1, "int", this.h + 1, "int", r * 2, "int", r * 2, "ptr")
        DllCall("SetWindowRgn", "ptr", this.hwnd, "ptr", rgn, "int", 1)
    }

    Rect() {
        this.Place()
        return {x: this.x, y: this.y, w: this.w, h: this.h}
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
        for m in [0x000F, 0x0133, 0x0138]
            OnMessage(m, m = 0x000F ? this.onPaint : this.onColor, 0)
        if IsObject(this.gui)
            try this.gui.Destroy()
        if this.bgBrush
            DllCall("DeleteObject", "ptr", this.bgBrush)
            this.bgBrush := 0
        this.hwnd := 0
    }
}
