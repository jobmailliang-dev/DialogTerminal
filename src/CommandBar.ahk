; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class CommandBar {
    __New(s) {
        this.scale := s, this.handlers := [], this.hwnd := 0, this.x := "", this.y := ""
        this.focused := false, this.updating := false, this.suggestOpen := false, this.suggestLabels := [], this.suggestIdx := 0
        this.changeFn := "", this.suggestChangeFn := "", this.suggestPickFn := "", this.suggestGui := "", this.suggestLb := "", this.suggestLbHwnd := 0, this.oldProc := 0, this.parentCb := 0, this.hadAt := false, this.lastText := ""
        this.w := Round(Config.BarWidth * s), this.h := Round(Config.BarHeight * s)
        this.cBg := CommandBar.Ref(Config.BarColor), this.cText := CommandBar.Ref(Config.BarText)
        this.cAccent := CommandBar.Ref(Config.BarAccent)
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
        ex := Round(32 * s), ew := this.w - ex - Round(58 * s), eh := Round(22 * s)
        this.editHwnd := this.CreateRichEdit(g.Hwnd, ex, (this.h - eh) // 2, ew, eh)
        g.SetFont("s" Round(8.5 * s), "Microsoft YaHei UI")
        this.hint := g.AddText("x" (this.w - Round(54 * s)) " y0 w" Round(46 * s) " h" this.h " 0x200 c" Config.BarMuted, "Ctrl+I")
        g.SetFont("s" Round(10.5 * s), "Microsoft YaHei UI")
        this.placeholder := g.AddText("x" ex " y" ((this.h - eh) // 2) " w" ew " h" eh " 0x200 0x100 c" Config.BarMuted, "输入 @ 选择浮窗后回车")
        this.placeholder.OnEvent("Click", (*) => this.Focus())
        this.onPaint := ObjBindMethod(this, "Paint")
        this.onColor := ObjBindMethod(this, "CtlColor")
        this.onCmd := ObjBindMethod(this, "Command")
        OnMessage(0x000F, this.onPaint)
        OnMessage(0x0133, this.onColor)
        OnMessage(0x0138, this.onColor)
        this.parentCb := CallbackCreate(this.onCmd, "Fast", 4)
        this.oldProc := DllCall("SetWindowLongPtrW", "ptr", this.hwnd, "int", -4, "ptr", this.parentCb, "ptr")
        this.EnsureSuggest()
        this.Highlight()
        this.SyncPlaceholder()
        this.placeFn := ObjBindMethod(this, "Place")
        this.Place()
        SetTimer this.placeFn, 1500
    }

    static Ref(hex) {
        return (Integer("0x" SubStr(hex, 5, 2)) << 16) | (Integer("0x" SubStr(hex, 3, 2)) << 8) | Integer("0x" SubStr(hex, 1, 2))
    }

    static SM(h, msg, wp := 0, lp := 0) => DllCall("SendMessageW", "ptr", h, "uint", msg, "ptr", wp, "ptr", lp, "ptr")

    CreateRichEdit(parent, x, y, w, h) {
        hMod := DllCall("LoadLibraryW", "wstr", "msftedit.dll", "ptr")
        style := 0x50000000 | 0x00010000 | 0x00000080
        hwnd := DllCall("CreateWindowExW", "uint", 0, "wstr", "RICHEDIT50W", "wstr", "", "uint", style
            , "int", x, "int", y, "int", w, "int", h, "ptr", parent, "ptr", 0, "ptr", hMod, "ptr", 0, "ptr")
        CommandBar.SM(hwnd, 0x045A, 1, 0)
        CommandBar.SM(hwnd, 0x0443, 0, this.cBg)
        CommandBar.SM(hwnd, 0x00C5, 100, 0)
        CommandBar.SM(hwnd, 0x00D3, 3, 0)
        return hwnd
    }

    Command(hwnd, msg, wParam, lParam) {
        if msg = 0x0111 && hwnd = this.hwnd && lParam = this.editHwnd {
            code := (wParam >> 16) & 0xFFFF
            if code = 0x0300 || code = 0x0400 {
                if !this.updating
                    this.OnChange()
            } else if code = 0x0100
                this.OnFocus()
            else if code = 0x0200
                this.OnLoseFocus()
        }
        return DllCall("CallWindowProcW", "ptr", this.oldProc, "ptr", hwnd, "uint", msg, "ptr", wParam, "ptr", lParam, "ptr")
    }

    OnFocus(*) {
        this.focused := true
        this.SyncPlaceholder()
        this.Invalidate()
    }

    OnLoseFocus(*) {
        this.focused := false
        this.HideSuggest()
        this.SyncPlaceholder()
        this.Invalidate()
    }

    OnChange() {
        text := this.GetText()
        if text = this.lastText
            return
        this.lastText := text
        hasAt := InStr(text, "@") > 0
        this.updating := true
        if hasAt || this.hadAt
            this.Highlight()
        this.updating := false
        this.hadAt := hasAt
        this.SyncPlaceholder()
        if this.changeFn
            this.changeFn.Call(text)
    }

    OnTextChange(fn) {
        this.changeFn := fn
    }

    OnSuggestChange(fn) {
        this.suggestChangeFn := fn
    }

    OnSuggestPick(fn) {
        this.suggestPickFn := fn
    }

    GetText() {
        if !this.editHwnd || !Win32.IsWindow(this.editHwnd)
            return ""
        len := CommandBar.SM(this.editHwnd, 0x000E, 0, 0)
        buf := Buffer((len + 1) * 2, 0)
        CommandBar.SM(this.editHwnd, 0x000D, len + 1, buf.Ptr)
        return StrGet(buf)
    }

    SetText(text) {
        if !this.editHwnd || this.GetText() = text
            return
        this.updating := true
        buf := Buffer((StrLen(text) + 1) * 2, 0)
        StrPut(text, buf)
        CommandBar.SM(this.editHwnd, 0x000C, 0, buf.Ptr)
        this.SelectRange(StrLen(text), StrLen(text))
        this.updating := false
        this.OnChange()
    }

    Clear() {
        this.SetText("")
    }

    SelectRange(min, max) {
        cr := Buffer(8, 0)
        NumPut("int", min, cr, 0), NumPut("int", max, cr, 4)
        CommandBar.SM(this.editHwnd, 0x0437, 0, cr.Ptr)
    }

    Highlight() {
        hwnd := this.editHwnd
        if !hwnd || !Win32.IsWindow(hwnd)
            return
        text := this.GetText()
        CommandBar.SM(hwnd, 0x000B, 0, 0)
        sel := Buffer(8, 0)
        CommandBar.SM(hwnd, 0x0434, 0, sel.Ptr)
        cf := Buffer(116, 0)
        NumPut("uint", 116, cf, 0)
        NumPut("uint", 0x20000000 | 0x40000000 | 0x80000000 | 0x00400000, cf, 4)
        NumPut("uint", 0, cf, 8)
        NumPut("int", 210, cf, 12)
        NumPut("uint", this.cText, cf, 20)
        StrPut("Microsoft YaHei UI", cf.Ptr + 26, 20, "UTF-16")
        NumPut("ushort", 400, cf, 90)
        CommandBar.SM(hwnd, 0x0444, 4, cf.Ptr)
        pos := 1
        while pos <= StrLen(text) && (p := RegExMatch(text, "@[^\s@]*", &m, pos)) {
            this.SelectRange(m.Pos - 1, m.Pos - 1 + m.Len)
            f := Buffer(116, 0)
            NumPut("uint", 116, f, 0)
            NumPut("uint", 0x40000000 | 0x1 | 0x00400000, f, 4)
            NumPut("uint", 1, f, 8)
            NumPut("uint", this.cAccent, f, 20)
            NumPut("ushort", 700, f, 90)
            CommandBar.SM(hwnd, 0x0444, 1, f.Ptr)
            pos := m.Pos + m.Len
        }
        CommandBar.SM(hwnd, 0x0437, 0, sel.Ptr)
        CommandBar.SM(hwnd, 0x000B, 1, 0)
        DllCall("InvalidateRect", "ptr", hwnd, "ptr", 0, "int", 1)
    }

    SyncPlaceholder(*) {
        this.placeholder.Visible := !this.focused && this.GetText() = ""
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
        if lParam = this.prompt.Hwnd
            DllCall("SetTextColor", "ptr", wParam, "uint", this.cAccent)
        else
            DllCall("SetTextColor", "ptr", wParam, "uint", CommandBar.Ref(Config.BarMuted))
        DllCall("SetBkColor", "ptr", wParam, "uint", this.cBg)
        return this.bgBrush
    }

    EnsureSuggest() {
        if IsObject(this.suggestGui)
            return
        g := Gui("+AlwaysOnTop -Caption +ToolWindow +Border -DPIScale +E0x08000000", Config.Name "Suggest")
        g.BackColor := Config.BarColor
        g.MarginX := 0, g.MarginY := 0
        g.SetFont("s" Round(10 * this.scale), "Microsoft YaHei UI")
        lb := g.AddListBox("x0 y0 w100 h100", [])
        lb.OnEvent("Change", ObjBindMethod(this, "SuggestChanged"))
        lb.OnEvent("DoubleClick", ObjBindMethod(this, "SuggestDoubleClick"))
        this.suggestGui := g, this.suggestLb := lb, this.suggestLbHwnd := lb.Hwnd
    }

    ShowSuggest(labels, idx) {
        if !labels.Length {
            this.HideSuggest()
            return
        }
        this.EnsureSuggest()
        this.updating := true
        lb := this.suggestLb
        lb.Delete()
        lb.Add(labels)
        idx := Max(1, Min(idx, labels.Length))
        lb.Value := idx
        this.suggestLabels := labels, this.suggestIdx := idx
        ih := CommandBar.SM(this.suggestLbHwnd, 0x01A1, 0, 0)
        if !ih
            ih := Round(22 * this.scale)
        rows := Min(labels.Length, 8)
        sw := this.w, sh := rows * ih + 4
        bar := this.Rect()
        y := Max(0, bar.y - sh - Round(4 * this.scale))
        this.suggestGui.Show("NoActivate x" bar.x " y" y " w" sw " h" sh)
        lb.Move(0, 0, sw, sh)
        this.updating := false
        this.suggestOpen := true
        this.RaiseSuggest()
    }

    RaiseSuggest() {
        if this.suggestOpen && IsObject(this.suggestGui)
            Win32.TopMost(this.suggestGui.Hwnd)
    }

    UpdateSuggest(idx) {
        if !this.suggestOpen || !this.suggestLabels.Length
            return
        idx := Max(1, Min(idx, this.suggestLabels.Length))
        this.updating := true
        this.suggestLb.Value := idx
        this.updating := false
        this.suggestIdx := idx
    }

    SuggestChanged(*) {
        if this.updating || !this.suggestOpen
            return
        idx := this.suggestLb.Value
        if idx && idx != this.suggestIdx {
            this.suggestIdx := idx
            if this.suggestChangeFn
                this.suggestChangeFn.Call(idx)
        }
    }

    SuggestDoubleClick(*) {
        if this.suggestOpen && this.suggestPickFn
            this.suggestPickFn.Call(this.suggestLb.Value)
    }

    MoveSuggest(step) {
        n := this.suggestLabels.Length
        if !this.suggestOpen || !n
            return 0
        idx := Mod(this.suggestIdx - 1 + step + n, n) + 1
        this.UpdateSuggest(idx)
        return idx
    }

    SuggestActive() {
        return this.suggestOpen && this.suggestLabels.Length > 0
    }

    SuggestLabel() {
        return this.SuggestActive() && this.suggestIdx ? this.suggestLabels[this.suggestIdx] : ""
    }

    SuggestIndex() {
        return this.suggestIdx
    }

    HideSuggest() {
        if IsObject(this.suggestGui)
            try this.suggestGui.Hide()
        this.suggestOpen := false, this.suggestLabels := [], this.suggestIdx := 0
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
        this.HideSuggest()
        this.SyncPlaceholder()
        if IsObject(this.gui) && this.hwnd
            try this.gui.Hide()
    }

    Register(pattern, handler) {
        this.handlers.Push({pattern: pattern, handler: handler})
    }

    Submit(*) {
        text := Trim(this.GetText())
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

    Refocus() {
        if !this.hwnd
            return
        try WinActivate "ahk_id " this.hwnd
        if WinWaitActive("ahk_id " this.hwnd, , 0.3)
            DllCall("SetFocus", "ptr", this.editHwnd)
    }

    Focus() {
        if !this.hwnd
            return
        this.Place()
        this.Refocus()
        if this.IsForeground()
            this.SelectRange(0, -1)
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
        this.HideSuggest()
        for m in [0x000F, 0x0133, 0x0138]
            OnMessage(m, m = 0x000F ? this.onPaint : this.onColor, 0)
        if this.oldProc {
            DllCall("SetWindowLongPtrW", "ptr", this.hwnd, "int", -4, "ptr", this.oldProc, "ptr")
            this.oldProc := 0
        }
        if this.parentCb {
            CallbackFree(this.parentCb)
            this.parentCb := 0
        }
        if IsObject(this.suggestGui)
            try this.suggestGui.Destroy()
        if IsObject(this.gui)
            try this.gui.Destroy()
        if this.bgBrush
            DllCall("DeleteObject", "ptr", this.bgBrush)
            this.bgBrush := 0
        this.hwnd := 0, this.editHwnd := 0
    }
}
