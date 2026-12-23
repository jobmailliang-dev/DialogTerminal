; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class CommandBar {
    __New(s) {
        this.scale := s, this.handlers := [], this.hwnd := 0, this.x := "", this.y := ""
        this.focused := false, this.updating := false, this.suggestOpen := false, this.suggestLabels := [], this.suggestIdx := 0, this.suggestKind := ""
        this.changeFn := "", this.suggestChangeFn := "", this.suggestPickFn := "", this.suggestGui := "", this.suggestLb := "", this.suggestLbHwnd := 0, this.oldProc := 0, this.parentCb := 0, this.editOldProc := 0, this.editCb := 0, this.swallowBack := false, this.hadAt := false, this.lastText := "", this.resizeFn := ""
        this.w := Round(Config.BarWidth * s), this.lines := 1
        this.padTop := Round(10 * s), this.padBottom := Round(8 * s), this.footGap := Round(4 * s), this.footerH := Round(16 * s)
        this.lineH := Round(22 * s), this.padL := Round(14 * s), this.padR := Round(14 * s), this.iconSize := Round(22 * s), this.iconGap := Round(10 * s)
        this.ex := this.padL + this.iconSize + this.iconGap, this.ew := this.w - this.ex - this.padR
        this.h := this.HeightFor(1)
        this.cBg := CommandBar.Ref(Config.BarColor), this.cText := CommandBar.Ref(Config.BarText)
        this.cAccent := CommandBar.Ref(Config.BarAccent), this.cMuted := CommandBar.Ref(Config.BarMuted)
        this.bgBrush := DllCall("CreateSolidBrush", "uint", this.cBg, "ptr")
        this.iconBrush := DllCall("CreateSolidBrush", "uint", this.cAccent, "ptr")
        this.iconFont := DllCall("CreateFontW", "int", -Round(13 * s), "int", 0, "int", 0, "int", 0, "int", 700, "int", 0, "int", 0, "int", 0, "uint", 1, "uint", 0, "uint", 0, "uint", 5, "uint", 0, "wstr", "Segoe UI Symbol", "ptr")
        this.footFont := DllCall("CreateFontW", "int", -Round(8.5 * s), "int", 0, "int", 0, "int", 0, "int", 400, "int", 0, "int", 0, "int", 0, "uint", 1, "uint", 0, "uint", 0, "uint", 5, "uint", 0, "wstr", "Microsoft YaHei UI", "ptr")
        g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale", Config.Name "Bar")
        g.BackColor := Config.BarColor
        g.MarginX := 0, g.MarginY := 0
        this.gui := g, this.hwnd := g.Hwnd
        corner := Buffer(4), NumPut("int", 2, corner)
        DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.hwnd, "uint", 33, "ptr", corner, "uint", 4)
        this.editHwnd := this.CreateRichEdit(g.Hwnd, this.ex, this.padTop, this.ew, this.lineH)
        ole := Buffer(A_PtrSize, 0)
        this.textDoc := 0
        if CommandBar.SM(this.editHwnd, 0x043C, 0, ole.Ptr) {
            try this.textDoc := ComObjQuery(NumGet(ole, "ptr"), "{8CC497C0-A1DF-11CE-8098-00AA0047BE5D}")
            ObjRelease(NumGet(ole, "ptr"))
        }
        g.SetFont("s" Round(10.5 * s), "Microsoft YaHei UI")
        this.placeholder := g.AddText("x" this.ex " y" this.padTop " w" this.ew " h" this.lineH " 0x200 0x100 c" Config.BarMuted, "向浮窗发送消息或命令，输入 @ 选择浮窗…")
        this.placeholder.OnEvent("Click", (*) => this.Focus())
        this.onPaint := ObjBindMethod(this, "Paint")
        this.onColor := ObjBindMethod(this, "CtlColor")
        this.onCmd := ObjBindMethod(this, "Command")
        OnMessage(0x000F, this.onPaint)
        OnMessage(0x0133, this.onColor)
        OnMessage(0x0138, this.onColor)
        this.parentCb := CallbackCreate(this.onCmd, "Fast", 4)
        this.oldProc := DllCall("SetWindowLongPtrW", "ptr", this.hwnd, "int", -4, "ptr", this.parentCb, "ptr")
        this.onEdit := ObjBindMethod(this, "EditMessage")
        this.editCb := CallbackCreate(this.onEdit, "Fast", 4)
        this.editOldProc := DllCall("SetWindowLongPtrW", "ptr", this.editHwnd, "int", -4, "ptr", this.editCb, "ptr")
        this.EnsureSuggest()
        this.Highlight()
        this.SyncPlaceholder()
        this.completion := BarCompletion(this)
        this.placeFn := ObjBindMethod(this, "Place")
        this.Place()
        SetTimer this.placeFn, 1500
    }

    static Ref(hex) {
        return (Integer("0x" SubStr(hex, 5, 2)) << 16) | (Integer("0x" SubStr(hex, 3, 2)) << 8) | Integer("0x" SubStr(hex, 1, 2))
    }

    static SM(h, msg, wp := 0, lp := 0) => DllCall("SendMessageW", "ptr", h, "uint", msg, "ptr", wp, "ptr", lp, "ptr")

    HeightFor(lines) {
        return Max(Round(Config.BarHeight * this.scale), this.padTop + lines * this.lineH + this.footGap + this.footerH + this.padBottom)
    }

    CreateRichEdit(parent, x, y, w, h) {
        hMod := DllCall("LoadLibraryW", "wstr", "msftedit.dll", "ptr")
        style := 0x50000000 | 0x00010000 | 0x00000004 | 0x00000040 | 0x00001000
        hwnd := DllCall("CreateWindowExW", "uint", 0, "wstr", "RICHEDIT50W", "wstr", "", "uint", style
            , "int", x, "int", y, "int", w, "int", h, "ptr", parent, "ptr", 0, "ptr", hMod, "ptr", 0, "ptr")
        CommandBar.SM(hwnd, 0x045A, 1, 0)
        CommandBar.SM(hwnd, 0x0445, 0, 0x00000001)
        CommandBar.SM(hwnd, 0x0443, 0, this.cBg)
        CommandBar.SM(hwnd, 0x00C5, 2000, 0)
        CommandBar.SM(hwnd, 0x00D3, 3, 0)
        return hwnd
    }

    EditMessage(hwnd, msg, wParam, lParam) {
        if this.HasOwnProp("completion") && this.completion.Message(msg, wParam)
            return 0
        if msg = 0x0100 {
            this.swallowBack := false
            if wParam = 0x08 && (DllCall("GetAsyncKeyState", "int", 0x11, "short") & 0x8000) {
                this.SmartDeleteBack()
                this.swallowBack := true
                return 0
            }
        } else if msg = 0x0102 && this.swallowBack && (wParam = 0x08 || wParam = 0x7F) {
            this.swallowBack := false
            return 0
        }
        result := DllCall("CallWindowProcW", "ptr", this.editOldProc, "ptr", hwnd, "uint", msg, "ptr", wParam, "ptr", lParam, "ptr")
        if this.HasOwnProp("completion") {
            if msg = 0x0087 && wParam = 9 && this.completion.WantsTab()
                result |= 2
            else if msg = 0x000F
                this.completion.Draw()
            else if msg = 0x010E
                this.OnChange()
            else if msg = 0x0101 || msg = 0x0202
                this.completion.Schedule()
        }
        return result
    }

    static CharKind(text, pos) {
        c := Ord(SubStr(text, pos, 1))
        if c = 0x20 || c = 0x09 || c = 0x0A || c = 0x0D || c = 0x3000
            return "space"
        if (c >= 0x3400 && c <= 0x4DBF) || (c >= 0x4E00 && c <= 0x9FFF) || (c >= 0xF900 && c <= 0xFAFF)
            || (c >= 0x3040 && c <= 0x30FF) || (c >= 0xAC00 && c <= 0xD7AF)
            return "cjk"
        if (c >= 0x30 && c <= 0x39) || (c >= 0x41 && c <= 0x5A) || (c >= 0x61 && c <= 0x7A) || c = 0x5F
            || (c >= 0xFF10 && c <= 0xFF19) || (c >= 0xFF21 && c <= 0xFF3A) || (c >= 0xFF41 && c <= 0xFF5A)
            return "word"
        return "other"
    }

    static PrevUnitStart(text, pos) {
        if RegExMatch(SubStr(text, 1, pos), "@[^\s@]*$", &m)
            return m.Pos - 1
        kind := CommandBar.CharKind(text, pos)
        while pos > 1 && CommandBar.CharKind(text, pos - 1) = kind
            pos--
        return pos - 1
    }

    GetRangeText(cpMin, cpMax) {
        n := cpMax - cpMin
        if n <= 0 || !this.editHwnd || !Win32.IsWindow(this.editHwnd)
            return ""
        buf := Buffer((n + 2) * 2, 0), tr := Buffer(16, 0)
        NumPut("int", cpMin, tr, 0), NumPut("int", cpMax, tr, 4), NumPut("ptr", buf.Ptr, tr, 8)
        CommandBar.SM(this.editHwnd, 0x044B, 0, tr.Ptr)
        return StrGet(buf)
    }

    SmartDeleteBack() {
        hwnd := this.editHwnd
        if !hwnd || !Win32.IsWindow(hwnd)
            return
        sel := Buffer(8, 0)
        CommandBar.SM(hwnd, 0x0434, 0, sel.Ptr)
        start := NumGet(sel, 0, "int"), end := NumGet(sel, 4, "int")
        if start = end {
            if !start
                return
            text := this.GetRangeText(0, start)
            i := StrLen(text)
            while i > 0 && CommandBar.CharKind(text, i) = "space"
                i--
            start := i ? CommandBar.PrevUnitStart(text, i) : 0
        }
        this.SelectRange(start, end)
        buf := Buffer(2, 0)
        this.updating := true
        CommandBar.SM(hwnd, 0x00C2, 1, buf.Ptr)
        this.updating := false
        this.OnChange()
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
        if this.HasOwnProp("completion")
            this.completion.Schedule(true)
    }

    OnLoseFocus(*) {
        this.focused := false
        this.completion.Hide()
        this.HideSuggest()
        this.SyncPlaceholder()
        this.Invalidate()
    }

    OnChange() {
        if this.HasOwnProp("completion") && this.completion.composing
            return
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
        this.AdjustHeight()
        this.SyncPlaceholder()
        if this.changeFn
            this.changeFn.Call(text)
        this.completion.Schedule(true)
    }

    AdjustHeight() {
        if !this.editHwnd || !Win32.IsWindow(this.editHwnd)
            return
        lines := Max(1, Min(CommandBar.SM(this.editHwnd, 0x00BA, 0, 0), Max(1, Config.BarMaxLines)))
        if lines = this.lines
            return
        this.lines := lines
        this.h := this.HeightFor(lines)
        eh := lines * this.lineH
        this.placeholder.Move(this.ex, this.padTop, this.ew, eh)
        DllCall("MoveWindow", "ptr", this.editHwnd, "int", this.ex, "int", this.padTop, "int", this.ew, "int", eh, "int", 1)
        this.Place()
        this.Invalidate()
        if this.suggestOpen
            this.ShowSuggest(this.suggestLabels, this.suggestIdx, this.suggestKind)
        if this.resizeFn
            this.resizeFn.Call()
    }

    NewLine() {
        if !this.editHwnd || !Win32.IsWindow(this.editHwnd)
            return
        DllCall("SetFocus", "ptr", this.editHwnd)
        nl := "`r`n", buf := Buffer((StrLen(nl) + 1) * 2, 0)
        StrPut(nl, buf, "UTF-16")
        this.updating := true
        CommandBar.SM(this.editHwnd, 0x00C2, 1, buf.Ptr)
        this.updating := false
        this.OnChange()
    }

    ReplaceSelection(text) {
        buf := Buffer((StrLen(text) + 1) * 2, 0)
        StrPut(text, buf)
        CommandBar.SM(this.editHwnd, 0x00C2, 1, buf.Ptr)
    }

    OnResize(fn) {
        this.resizeFn := fn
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
        if this.textDoc
            ComCall(22, this.textDoc, "int", -9999995, "ptr", 0)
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
        if this.textDoc
            ComCall(22, this.textDoc, "int", -9999994, "ptr", 0)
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
        bw := Max(1, Round((this.focused ? 2 : 1) * this.scale)), inset := bw // 2
        pen := DllCall("CreatePen", "int", 0, "int", bw, "uint", CommandBar.Ref(this.focused ? Config.BarFocusColor : Config.BarBorder), "ptr")
        oldPen := DllCall("SelectObject", "ptr", hdc, "ptr", pen, "ptr")
        oldBr := DllCall("SelectObject", "ptr", hdc, "ptr", DllCall("GetStockObject", "int", 5, "ptr"), "ptr")
        r := Round(14 * this.scale)
        DllCall("RoundRect", "ptr", hdc, "int", inset, "int", inset, "int", rw - inset, "int", rh - inset, "int", r * 2, "int", r * 2)
        DllCall("SelectObject", "ptr", hdc, "ptr", oldBr, "ptr")
        DllCall("SelectObject", "ptr", hdc, "ptr", oldPen, "ptr")
        DllCall("DeleteObject", "ptr", pen)
        ix := this.padL, iz := this.iconSize, iy := this.padTop + (this.lineH - iz) // 2
        oldBr := DllCall("SelectObject", "ptr", hdc, "ptr", this.iconBrush, "ptr")
        oldPen := DllCall("SelectObject", "ptr", hdc, "ptr", DllCall("GetStockObject", "int", 8, "ptr"), "ptr")
        DllCall("Ellipse", "ptr", hdc, "int", ix, "int", iy, "int", ix + iz, "int", iy + iz)
        DllCall("SelectObject", "ptr", hdc, "ptr", oldPen, "ptr")
        DllCall("SelectObject", "ptr", hdc, "ptr", oldBr, "ptr")
        DllCall("SetBkMode", "ptr", hdc, "int", 1)
        DllCall("SetTextColor", "ptr", hdc, "uint", 0xFFFFFF)
        oldFont := DllCall("SelectObject", "ptr", hdc, "ptr", this.iconFont, "ptr")
        ir := Buffer(16, 0)
        NumPut("int", ix - 1, "int", iy, "int", ix + iz + 1, "int", iy + iz, ir)
        DllCall("DrawTextW", "ptr", hdc, "wstr", "✦", "int", -1, "ptr", ir.Ptr, "uint", 0x25)
        DllCall("SelectObject", "ptr", hdc, "ptr", this.footFont, "ptr")
        fy := rh - this.padBottom - this.footerH, rx := rw - this.padR
        rr := Buffer(16, 0)
        NumPut("int", rx - Round(100 * this.scale), "int", fy, "int", rx, "int", fy + this.footerH, rr)
        DllCall("SetTextColor", "ptr", hdc, "uint", this.cMuted)
        DllCall("DrawTextW", "ptr", hdc, "wstr", "Ctrl+Q 切换", "int", -1, "ptr", rr.Ptr, "uint", 0x26)
        lr := Buffer(16, 0)
        NumPut("int", this.ex, "int", fy, "int", NumGet(rr, 0, "int") - Round(8 * this.scale), "int", fy + this.footerH, lr)
        DllCall("SetTextColor", "ptr", hdc, "uint", this.suggestOpen ? this.cAccent : this.cMuted)
        left := this.suggestOpen ? (this.suggestKind = "history" ? "↑↓ 选择   Enter/Tab 回填   Esc 取消" : "↑↓ 选择   Enter 确认   Esc 取消")
            : (this.completion.ghost != "" ? "→ 接受提示   Tab 候选   Enter 发送" : "Enter 发送   Shift+Enter 换行")
        DllCall("DrawTextW", "ptr", hdc, "wstr", left, "int", -1, "ptr", lr.Ptr, "uint", 0x24)
        DllCall("SelectObject", "ptr", hdc, "ptr", oldFont, "ptr")
        DllCall("EndPaint", "ptr", hwnd, "ptr", ps)
        return 0
    }

    CtlColor(wParam, lParam, msg, hwnd) {
        if hwnd != this.hwnd
            return
        if lParam != this.placeholder.Hwnd
            return
        DllCall("SetTextColor", "ptr", wParam, "uint", this.cMuted)
        DllCall("SetBkColor", "ptr", wParam, "uint", this.cBg)
        return this.bgBrush
    }

    EnsureSuggest() {
        if IsObject(this.suggestGui)
            return
        g := Gui("+AlwaysOnTop -Caption +ToolWindow +Border -DPIScale +E0x08000000 +Owner" this.hwnd, Config.Name "Suggest")
        g.BackColor := Config.BarColor
        g.MarginX := 0, g.MarginY := 0
        g.SetFont("s" Round(9 * this.scale) " norm", "Microsoft YaHei UI")
        lb := g.AddListBox("x0 y0 w100 h100", [])
        lb.OnEvent("Change", ObjBindMethod(this, "SuggestChanged"))
        lb.OnEvent("DoubleClick", ObjBindMethod(this, "SuggestDoubleClick"))
        this.suggestGui := g, this.suggestLb := lb, this.suggestLbHwnd := lb.Hwnd
    }

    ShowSuggest(labels, idx, kind := "floater") {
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
        this.suggestLabels := labels, this.suggestIdx := idx, this.suggestKind := kind
        ih := CommandBar.SM(this.suggestLbHwnd, 0x01A1, 0, 0)
        if !ih
            ih := Round(22 * this.scale)
        rows := Min(labels.Length, kind = "history" ? 12 : 8)
        sw := this.w, sh := rows * ih + 4
        bar := this.Rect()
        work := Win32.MonitorAt(bar.x + bar.w // 2, bar.y + bar.h // 2)
        y := Max(work.top, bar.y - sh - Round(4 * this.scale))
        this.suggestGui.Show("NoActivate x" bar.x " y" y " w" sw " h" sh)
        lb.Move(0, 0, sw, sh)
        this.updating := false
        this.suggestOpen := true
        this.Invalidate()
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
        if this.suggestOpen
            this.Invalidate()
        this.suggestOpen := false, this.suggestLabels := [], this.suggestIdx := 0, this.suggestKind := ""
    }

    SetDesktopOwner(hwnd := 0) {
        if DllCall("GetWindow", "ptr", this.hwnd, "uint", 4, "ptr") != hwnd
            this.gui.Opt(hwnd ? "+Owner" hwnd : "-Owner")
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
        this.completion.Hide()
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
        r := Round(14 * this.scale)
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
        this.completion.Destroy()
        this.HideSuggest()
        this.textDoc := 0
        for m in [0x000F, 0x0133, 0x0138]
            OnMessage(m, m = 0x000F ? this.onPaint : this.onColor, 0)
        if this.editOldProc {
            DllCall("SetWindowLongPtrW", "ptr", this.editHwnd, "int", -4, "ptr", this.editOldProc, "ptr")
            this.editOldProc := 0
        }
        if this.editCb {
            CallbackFree(this.editCb)
            this.editCb := 0
        }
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
        for res in [this.bgBrush, this.iconBrush, this.iconFont, this.footFont]
            if res
                DllCall("DeleteObject", "ptr", res)
        this.bgBrush := 0, this.iconBrush := 0, this.iconFont := 0, this.footFont := 0
        this.hwnd := 0, this.editHwnd := 0
    }
}
