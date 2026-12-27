; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0
#Include %A_LineFile%\..\BarImages.ahk

class CommandBar {
    __New(s) {
        this.scale := s, this.handlers := [], this.hwnd := 0, this.x := "", this.y := ""
        this.inputHistory := [], this.historyChoices := [], this.swallowHistoryEnter := false
        this.images := BarImages(), this.swallowPaste := false
        this.focused := false, this.updating := false, this.suggestOpen := false, this.suggestLabels := [], this.suggestIdx := 0, this.suggestKind := ""
        this.suggestStatuses := [], this.suggestStatusFn := 0
        this.statusRefreshFn := ObjBindMethod(this, "RefreshSuggestStatus")
        this.changeFn := "", this.suggestChangeFn := "", this.suggestPickFn := "", this.suggestGui := "", this.suggestLb := "", this.suggestLbHwnd := 0, this.oldProc := 0, this.parentCb := 0, this.editOldProc := 0, this.editCb := 0, this.swallowBack := false, this.hadAt := false, this.lastText := "", this.resizeFn := ""
        this.w := Round(Config.BarWidth * s), this.lines := 1, this.scrollState := "", this.drag := false, this.dragOff := 0
        this.suggestRows := 0, this.suggestIh := 0, this.suggestPad := 0, this.suggestW := 0, this.suggestScrollState := "", this.suggestDrag := false, this.suggestDragOff := 0
        this.suggestSbW := Max(1, Round(6 * s))
        this.suggestOldProc := 0, this.suggestLbOldProc := 0, this.suggestCb := 0, this.suggestLbCb := 0
        this.scrollFn := ObjBindMethod(this, "RestoreScroll")
        this.padTop := Round(8 * s), this.padBottom := Round(12 * s), this.footGap := Round(4 * s), this.footerH := Round(14 * s)
        this.lineH := Round(22 * s), this.padL := Round(16 * s), this.padR := Round(16 * s), this.iconSize := Round(18 * s), this.iconGap := Round(10 * s)
        this.ex := this.padL + this.iconSize + this.iconGap, this.ew := this.w - this.ex - Round(40 * s)
        this.sbW := Round(4 * s), this.sbX := this.w - Round(40 * s)
        this.statusSummaryFn := 0, this.statusClickFn := 0
        this.statusState := "idle", this.statusText := "暂无任务状态"
        this.statusColor := CommandBar.StatusColor("idle"), this.statusFrom := this.statusColor, this.statusTo := this.statusColor
        this.statusAnimStart := 0, this.statusAnimating := false, this.statusAnimFn := ObjBindMethod(this, "StepStatusColor")
        this.statusHover := false, this.tipGui := "", this.tipText := ""
        this.gdipModule := DllCall("LoadLibraryW", "wstr", "gdiplus.dll", "ptr")
        this.gdipToken := 0
        if this.gdipModule {
            startup := Buffer(A_PtrSize = 8 ? 24 : 16, 0), token := 0
            NumPut("uint", 1, startup)
            DllCall("gdiplus\GdiplusStartup", "ptr*", &token, "ptr", startup, "ptr", 0)
            this.gdipToken := token
        }
        this.h := this.HeightFor(1)
        this.cBg := CommandBar.Ref(Config.BarColor), this.cText := CommandBar.Ref(Config.BarText)
        this.cAccent := CommandBar.Ref(Config.BarAccent), this.cMuted := CommandBar.Ref(Config.BarMuted)
        this.bgBrush := DllCall("CreateSolidBrush", "uint", this.cBg, "ptr")
        this.inputBrush := DllCall("CreateSolidBrush", "uint", CommandBar.Ref(Config.BarInputColor), "ptr")
        this.selectionBrush := DllCall("CreateSolidBrush", "uint", CommandBar.Ref(Config.BarSelection), "ptr")
        this.thumbBrush := DllCall("CreateSolidBrush", "uint", this.cMuted, "ptr")
        this.footFont := DllCall("CreateFontW", "int", -Round(10.5 * s), "int", 0, "int", 0, "int", 0, "int", 400, "int", 0, "int", 0, "int", 0, "uint", 1, "uint", 0, "uint", 0, "uint", 5, "uint", 0, "wstr", "Microsoft YaHei UI", "ptr")
        g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale", Config.Name "Bar")
        g.BackColor := Config.BarColor
        g.MarginX := 0, g.MarginY := 0
        this.gui := g, this.hwnd := g.Hwnd
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.hwnd, "uint", 2, "int*", 1, "uint", 4)
        this.editHwnd := this.CreateRichEdit(g.Hwnd, this.ex, this.padTop, this.ew, this.lineH)
        ole := Buffer(A_PtrSize, 0)
        this.textDoc := 0
        if CommandBar.SM(this.editHwnd, 0x043C, 0, ole.Ptr) {
            try this.textDoc := ComObjQuery(NumGet(ole, "ptr"), "{8CC497C0-A1DF-11CE-8098-00AA0047BE5D}")
            ObjRelease(NumGet(ole, "ptr"))
        }
        g.SetFont("s10.5", "Microsoft YaHei UI")
        this.placeholder := g.AddText("x" this.ex " y" this.padTop " w" this.ew " h" this.lineH " 0x200 0x100 c" Config.BarMuted, "输入命令或消息，@ 选择浮窗")
        this.placeholder.OnEvent("Click", (*) => this.Focus())
        this.onPaint := ObjBindMethod(this, "Paint")
        this.onColor := ObjBindMethod(this, "CtlColor")
        this.onCmd := ObjBindMethod(this, "Command")
        OnMessage(0x000F, this.onPaint)
        OnMessage(0x0133, this.onColor)
        OnMessage(0x0138, this.onColor)
        this.onDrawSuggest := ObjBindMethod(this, "DrawSuggest")
        OnMessage(0x002B, this.onDrawSuggest)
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
        SetTimer this.statusRefreshFn, 300
    }

    static StatusPalette(state) {
        switch state {
            case "error": return "DC2626"
            case "waiting": return "D97706"
            case "running": return "2563EB"
            case "done": return "16A34A"
        }
        return "B8BBC4"
    }

    static StatusColor(state) => Integer("0x" CommandBar.StatusPalette(state))

    static AnimationsEnabled() {
        enabled := 1
        if !DllCall("SystemParametersInfoW", "uint", 0x1042, "uint", 0, "int*", &enabled, "uint", 0)
            return true
        return enabled != 0
    }

    static Ref(hex) {
        return (Integer("0x" SubStr(hex, 5, 2)) << 16) | (Integer("0x" SubStr(hex, 3, 2)) << 8) | Integer("0x" SubStr(hex, 1, 2))
    }

    static Signed(v) => v > 0x7FFF ? v - 0x10000 : v

    static SM(h, msg, wp := 0, lp := 0) => DllCall("SendMessageW", "ptr", h, "uint", msg, "ptr", wp, "ptr", lp, "ptr")

    HeightFor(lines) {
        return Max(Round(Config.BarHeight * this.scale), this.padTop + lines * this.lineH + this.footGap + this.footerH + this.padBottom)
    }

    CreateRichEdit(parent, x, y, w, h) {
        hMod := DllCall("LoadLibraryW", "wstr", "msftedit.dll", "ptr")
        style := 0x50000000 | 0x00010000 | 0x00000004 | 0x00000040 | 0x00001000
        hwnd := DllCall("CreateWindowExW", "uint", 0, "wstr", "RICHEDIT50W", "wstr", "", "uint", style
            , "int", x, "int", y, "int", w, "int", h, "ptr", parent, "ptr", 0, "ptr", hMod, "ptr", 0, "ptr")
        CommandBar.SM(hwnd, 0x0459, 2, 0)
        CommandBar.SM(hwnd, 0x0445, 0, 0x80001) ; ENM_CHANGE | ENM_SELCHANGE
        CommandBar.SM(hwnd, 0x0443, 0, CommandBar.Ref(Config.BarInputColor))
        CommandBar.SM(hwnd, 0x0435, 0, 1 << 20) ; EM_EXLIMITTEXT, Codex MAX_USER_INPUT_TEXT_CHARS
        CommandBar.SM(hwnd, 0x00D3, 3, 0)
        return hwnd
    }

    EditMessage(hwnd, msg, wParam, lParam) {
        if msg = 0x0302 && this.images.Paste(this)
            return 0
        if msg = 0x0102 && wParam = 22 && (this.swallowPaste || this.images.Paste(this)) {
            this.swallowPaste := false
            return 0
        }
        if this.HasOwnProp("completion") && this.InputHistoryMessage(msg, wParam)
            return 0
        if this.HasOwnProp("completion") && this.completion.Message(msg, wParam)
            return 0
        if msg = 0x0100 {
            this.swallowPaste := wParam = 0x56 && GetKeyState("Ctrl") && !GetKeyState("Alt")
            if (this.swallowPaste || (wParam = 0x2D && GetKeyState("Shift"))) && this.images.Paste(this)
                return 0
            this.swallowPaste := false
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
        if msg = 0x0115 || msg = 0x020A || msg = 0x0201 || (msg = 0x0100 && wParam >= 0x21 && wParam <= 0x28)
            this.UpdateScrollbar()
        if this.HasOwnProp("completion") {
            if msg = 0x0087 && wParam = 9 && this.completion.WantsTab()
                result |= 2
            else if msg = 0x000F
                this.completion.Draw()
            else if msg = 0x010E
                this.OnChange(true)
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
        ; EN_SELCHANGE covers keyboard and mouse moves without a text edit.
        if msg = 0x004E && this.IsInputHistoryList() && !this.updating && !this.completion.composing
            && NumGet(lParam, "ptr") = this.editHwnd && NumGet(lParam, 2 * A_PtrSize, "uint") = 0x702 {
            if NumGet(lParam, 3 * A_PtrSize, "int") < this.historyStart && this.lastText !== this.historyDraft
                this.FilterInputHistory(this.lastText, true)
        }
        if msg = 0x0201 {
            if this.StatusHit(lParam) {
                this.ClickStatus()
                return 0
            }
            if this.ScrollPress(lParam)
                return 0
        }
        if (msg = 0x0200 || msg = 0x0202) && this.drag {
            if msg = 0x0200
                this.ScrollTo(CommandBar.Signed((lParam >> 16) & 0xFFFF) - this.dragOff)
            else
                this.drag := false, DllCall("ReleaseCapture")
            return 0
        }
        if msg = 0x0200 && !this.drag
            this.UpdateStatusHover(this.StatusHit(lParam))
        else if msg = 0x02A3
            this.UpdateStatusHover(false)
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
        this.UpdateStatusHover(false)
        this.completion.Hide()
        this.HideSuggest()
        this.SyncPlaceholder()
        this.Invalidate()
    }

    OnChange(imeEnd := false) {
        if this.HasOwnProp("completion") && this.completion.composing
            return
        text := this.GetText()
        if text == this.lastText
            return
        this.lastText := text
        hasAt := InStr(text, "@") > 0
        this.updating := true
        if hasAt || this.hadAt
            this.Highlight()
        this.updating := false
        this.hadAt := hasAt
        this.AdjustHeight()
        this.UpdateScrollbar()
        this.SyncPlaceholder()
        if this.IsInputHistoryList() {
            atEnd := imeEnd ? this.historyImeAtEnd : this.AtTextEnd(text)
            return this.FilterInputHistory(text, !atEnd)
        }
        if this.changeFn
            this.changeFn.Call(text)
        this.completion.Schedule(true)
    }

    AdjustHeight() {
        if !this.editHwnd || !Win32.IsWindow(this.editHwnd)
            return
        lines := CommandBar.SM(this.editHwnd, 0x00BA)
        if InStr(this.lastText, Chr(0xFFFC)) {
            for paragraph in StrSplit(this.lastText, Chr(10))
                if InStr(paragraph, Chr(0xFFFC))
                    lines += 2
        }
        lines := Max(1, Min(lines, Config.BarMaxLines))
        SetTimer this.scrollFn, -1
        if lines = this.lines
            return
        this.lines := lines
        this.h := this.HeightFor(lines)
        eh := lines * this.lineH
        this.placeholder.Move(this.ex, this.padTop, this.ew, eh)
        DllCall("MoveWindow", "ptr", this.editHwnd, "int", this.ex, "int", this.padTop, "int", this.ew, "int", eh, "int", 1)
        editRect := Buffer(16, 0)
        NumPut("int", this.ew, editRect, 8), NumPut("int", eh, editRect, 12)
        CommandBar.SM(this.editHwnd, 0x00B3, 0, editRect.Ptr)
        this.Place()
        this.Invalidate()
        if this.suggestOpen
            this.ShowSuggest(this.suggestLabels, this.suggestIdx, this.suggestKind)
        if this.resizeFn
            this.resizeFn.Call()
    }

    RestoreScroll() {
        if this.editHwnd && Win32.IsWindow(this.editHwnd) && CommandBar.SM(this.editHwnd, 0x00BA) <= Config.BarMaxLines {
            origin := Buffer(8, 0)
            CommandBar.SM(this.editHwnd, 0x04DE, 0, origin.Ptr)
            this.UpdateScrollbar()
        }
    }

    ScrollInfo() {
        if !this.editHwnd || !Win32.IsWindow(this.editHwnd)
            return 0
        total := CommandBar.SM(this.editHwnd, 0x00BA)
        if total <= this.lines
            return 0
        first := Min(Max(CommandBar.SM(this.editHwnd, 0x00CE), 0), total - this.lines)
        return {first: first, total: total}
    }

    ScrollThumb(info) {
        h := this.lines * this.lineH
        th := Max(Round(16 * this.scale), Round(h * this.lines / info.total))
        ty := this.padTop + Round((h - th) * info.first / (info.total - this.lines))
        return {h: h, th: th, ty: ty}
    }

    UpdateScrollbar() {
        info := this.ScrollInfo()
        state := info ? info.first "|" info.total : ""
        if state = this.scrollState
            return
        this.scrollState := state
        this.Invalidate()
    }

    ScrollTo(y) {
        info := this.ScrollInfo()
        if !info
            return
        g := this.ScrollThumb(info)
        pos := Max(0, Min(y - this.padTop, g.h - g.th))
        target := Round(pos / (g.h - g.th) * (info.total - this.lines))
        if target != info.first
            CommandBar.SM(this.editHwnd, 0x00B6, 0, target - info.first)
        this.UpdateScrollbar()
    }

    ScrollPress(lParam) {
        info := this.ScrollInfo()
        if !info
            return false
        x := lParam & 0xFFFF, y := (lParam >> 16) & 0xFFFF, slop := Round(2 * this.scale)
        if x < this.sbX - slop || x > this.sbX + this.sbW + slop
            return false
        g := this.ScrollThumb(info)
        if y < this.padTop || y > this.padTop + g.h
            return false
        if y >= g.ty && y <= g.ty + g.th
            this.dragOff := y - g.ty
        else
            this.dragOff := Min(g.th // 2, y - this.padTop), this.ScrollTo(y - this.dragOff)
        this.drag := true
        DllCall("SetCapture", "ptr", this.hwnd)
        return true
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

    OnSuggestStatus(fn) {
        this.suggestStatusFn := fn
    }

    OnStatusSummary(fn) {
        this.statusSummaryFn := fn
    }

    OnStatusClick(fn) {
        this.statusClickFn := fn
    }

    RefreshStatusLight() {
        if this.statusSummaryFn && this.hwnd && Win32.IsWindow(this.hwnd)
            this.ApplySummary(this.statusSummaryFn.Call())
    }

    ApplySummary(summary) {
        state := IsObject(summary) && summary.HasOwnProp("state") ? summary.state : "idle"
        text := IsObject(summary) && summary.HasOwnProp("text") ? summary.text : "暂无任务状态"
        changed := text != this.statusText
        this.statusText := text
        if state != this.statusState {
            this.statusState := state
            this.StartStatusColor(CommandBar.StatusColor(state))
        }
        if changed && this.statusHover
            this.ShowStatusTip()
    }

    StartStatusColor(to) {
        from := this.statusColor
        if to = from {
            if this.statusAnimating {
                SetTimer this.statusAnimFn, 0
                this.statusAnimating := false
                this.InvalidateStatusArea()
            }
            return
        }
        if !CommandBar.AnimationsEnabled() {
            SetTimer this.statusAnimFn, 0
            this.statusAnimating := false, this.statusColor := to
            this.InvalidateStatusArea()
            return
        }
        this.statusFrom := from, this.statusTo := to, this.statusAnimStart := A_TickCount
        if !this.statusAnimating {
            this.statusAnimating := true
            SetTimer this.statusAnimFn, 15
        }
    }

    StepStatusColor() {
        t := (A_TickCount - this.statusAnimStart) / 150
        if t >= 1 {
            this.statusColor := this.statusTo, this.statusAnimating := false
            SetTimer this.statusAnimFn, 0
        } else {
            k := t * t * (3 - 2 * t)
            r := ((this.statusFrom >> 16) & 255) + (((this.statusTo >> 16) & 255) - ((this.statusFrom >> 16) & 255)) * k
            g := ((this.statusFrom >> 8) & 255) + (((this.statusTo >> 8) & 255) - ((this.statusFrom >> 8) & 255)) * k
            b := (this.statusFrom & 255) + ((this.statusTo & 255) - (this.statusFrom & 255)) * k
            this.statusColor := (Round(r) << 16) | (Round(g) << 8) | Round(b)
        }
        this.InvalidateStatusArea()
    }

    StatusCenter() {
        return {x: this.w - Round(20 * this.scale), y: this.padTop + this.lineH // 2}
    }

    StatusHit(lParam) {
        x := lParam & 0xFFFF, y := (lParam >> 16) & 0xFFFF
        c := this.StatusCenter(), half := Round(12 * this.scale)
        return Abs(x - c.x) <= half && Abs(y - c.y) <= half
    }

    ClickStatus() {
        this.UpdateStatusHover(false)
        if this.statusClickFn
            this.statusClickFn.Call()
        if Win32.IsWindow(this.editHwnd) && Win32.Fg() = this.hwnd
            DllCall("SetFocus", "ptr", this.editHwnd)
    }

    UpdateStatusHover(hover) {
        if hover = this.statusHover
            return
        this.statusHover := hover
        if hover {
            this.ShowStatusTip()
            track := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
            NumPut("uint", track.Size, "uint", 2, "ptr", this.hwnd, track)
            DllCall("TrackMouseEvent", "ptr", track)
        } else if IsObject(this.tipGui)
            try this.tipGui.Hide()
    }

    ShowStatusTip() {
        text := this.statusText != "" ? this.statusText : "暂无任务状态"
        if !IsObject(this.tipGui) {
            g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08000000 +Owner" this.hwnd, Config.Name "StatusTip")
            g.BackColor := "34343B"
            g.MarginX := 0, g.MarginY := 0
            g.SetFont("s9.5", "Microsoft YaHei UI")
            this.tipText := g.AddText("x0 y0 cF4F4F6", text)
            this.tipGui := g
        } else
            this.tipText.Value := text
        font := SendMessage(0x0031, 0, 0, this.tipText.Hwnd)
        hdc := DllCall("GetDC", "ptr", this.tipText.Hwnd, "ptr")
        old := DllCall("SelectObject", "ptr", hdc, "ptr", font, "ptr")
        ext := Buffer(8, 0)
        DllCall("GetTextExtentPoint32W", "ptr", hdc, "wstr", text, "int", StrLen(text), "ptr", ext)
        DllCall("SelectObject", "ptr", hdc, "ptr", old, "ptr")
        DllCall("ReleaseDC", "ptr", this.tipText.Hwnd, "ptr", hdc)
        s := this.scale, tw := NumGet(ext, 0, "int") + Round(20 * s), th := Round(28 * s)
        bar := this.Rect(), c := this.StatusCenter()
        cx := bar.x + c.x
        work := Win32.MonitorAt(cx, bar.y + bar.h // 2)
        x := Max(work.left + Round(4 * s), Min(cx - tw // 2, work.right - tw - Round(4 * s)))
        y := Max(work.top + Round(4 * s), bar.y - th - Round(8 * s))
        this.tipGui.Show("NoActivate x" x " y" y " w" tw " h" th)
        thText := NumGet(ext, 4, "int")
        this.tipText.Move(Round(10 * s), (th - thText) // 2, tw - Round(20 * s), thText)
        d := Round(12 * s)
        rgn := DllCall("CreateRoundRectRgn", "int", 0, "int", 0, "int", tw + 1, "int", th + 1, "int", d, "int", d, "ptr")
        if !DllCall("SetWindowRgn", "ptr", this.tipGui.Hwnd, "ptr", rgn, "int", 1)
            DllCall("DeleteObject", "ptr", rgn)
    }

    InvalidateStatusArea() {
        if !this.hwnd || !Win32.IsWindow(this.hwnd)
            return
        c := this.StatusCenter(), half := Round(12 * this.scale)
        rect := Buffer(16)
        NumPut("int", c.x - half, "int", c.y - half, "int", c.x + half, "int", c.y + half, rect)
        DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", rect.Ptr, "int", 0)
    }

    DrawStatusDot(dc, x, y, size) {
        if !this.gdipToken
            return
        graphics := 0, brush := 0
        if DllCall("gdiplus\GdipCreateFromHDC", "ptr", dc, "ptr*", &graphics) != 0
            return
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", graphics, "int", 4)
        if DllCall("gdiplus\GdipCreateSolidFill", "uint", 0xFF000000 | this.statusColor, "ptr*", &brush) = 0 {
            DllCall("gdiplus\GdipFillEllipse", "ptr", graphics, "ptr", brush, "float", x, "float", y, "float", size, "float", size)
            DllCall("gdiplus\GdipDeleteBrush", "ptr", brush)
        }
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", graphics)
    }

    static SameBadges(a, b) {
        if a.Length != b.Length
            return false
        for i, badge in a
            if badge.name != b[i].name || badge.state != b[i].state
                return false
        return true
    }

    RefreshSuggestStatus() {
        if this.statusSummaryFn && this.hwnd && Win32.IsWindow(this.hwnd) && Win32.IsVisible(this.hwnd)
            this.ApplySummary(this.statusSummaryFn.Call())
        if !this.suggestOpen || this.suggestKind != "floater" || !this.suggestStatusFn
            return
        for idx, label in this.suggestLabels {
            status := this.suggestStatusFn.Call(idx)
            if idx <= this.suggestStatuses.Length && CommandBar.SameBadges(status, this.suggestStatuses[idx])
                continue
            if idx > this.suggestStatuses.Length
                this.suggestStatuses.Push(status)
            else
                this.suggestStatuses[idx] := status
            rect := Buffer(16, 0)
            if CommandBar.SM(this.suggestLbHwnd, 0x0198, idx - 1, rect.Ptr) != -1
                DllCall("InvalidateRect", "ptr", this.suggestLbHwnd, "ptr", rect, "int", 0)
        }
    }

    OnSuggestPick(fn) {
        this.suggestPickFn := fn
    }

    GetText() {
        if !this.editHwnd || !Win32.IsWindow(this.editHwnd)
            return ""
        len := CommandBar.SM(this.editHwnd, 0x000E, 0, 0)
        buf := Buffer((len + 1) * 2, 0)
        options := Buffer(16 + 2 * A_PtrSize, 0)
        NumPut("uint", buf.Size, "uint", 4, "uint", 1200, options)
        CommandBar.SM(this.editHwnd, 0x045E, options.Ptr, buf.Ptr)
        return StrReplace(StrGet(buf), Chr(13), Chr(13) Chr(10))
    }

    SetText(text) {
        if !this.editHwnd || (current := this.GetText()) == text
            return
        this.updating := true
        try {
            if InStr(text, Chr(0xFFFC))
                this.images.ReplaceText(this, current, text)
            else {
                CommandBar.SM(this.editHwnd, 0x000C, 0, StrPtr(text))
                this.images.entries.Clear()
            }
            this.SelectRange(-1, -1)
        } finally this.updating := false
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
        inputBottom := this.padTop + this.lines * this.lineH + this.footGap
        oldPen := DllCall("SelectObject", "ptr", hdc, "ptr", DllCall("GetStockObject", "int", 8, "ptr"), "ptr")
        oldBr := DllCall("SelectObject", "ptr", hdc, "ptr", this.inputBrush, "ptr")
        r := Round(10 * this.scale)
        DllCall("RoundRect", "ptr", hdc, "int", 0, "int", 0, "int", rw, "int", inputBottom, "int", r * 2, "int", r * 2)
        DllCall("SelectObject", "ptr", hdc, "ptr", oldBr, "ptr")
        DllCall("SelectObject", "ptr", hdc, "ptr", oldPen, "ptr")
        if this.focused {
            focusPen := DllCall("CreatePen", "int", 0, "int", 1, "uint", CommandBar.Ref(Config.BarFocusColor), "ptr")
            oldPen := DllCall("SelectObject", "ptr", hdc, "ptr", focusPen, "ptr")
            DllCall("MoveToEx", "ptr", hdc, "int", this.padL, "int", inputBottom - 1, "ptr", 0)
            DllCall("LineTo", "ptr", hdc, "int", rw - this.padR, "int", inputBottom - 1)
            DllCall("SelectObject", "ptr", hdc, "ptr", oldPen, "ptr")
            DllCall("DeleteObject", "ptr", focusPen)
        }
        c := this.StatusCenter(), dot := Round(8 * this.scale)
        this.DrawStatusDot(hdc, c.x - dot / 2, c.y - dot / 2, dot)
        ix := this.padL, iz := this.iconSize, iy := this.padTop + (this.lineH - iz) // 2
        pen := DllCall("CreatePen", "int", 0, "int", Max(1, Round(this.scale)), "uint", this.cMuted, "ptr")
        oldPen := DllCall("SelectObject", "ptr", hdc, "ptr", pen, "ptr")
        for points in [[3, 5, 7, 9], [7, 9, 3, 13], [10, 13, 15, 13]] {
            DllCall("MoveToEx", "ptr", hdc, "int", ix + Round(points[1] * this.scale), "int", iy + Round(points[2] * this.scale), "ptr", 0)
            DllCall("LineTo", "ptr", hdc, "int", ix + Round(points[3] * this.scale), "int", iy + Round(points[4] * this.scale))
        }
        DllCall("SelectObject", "ptr", hdc, "ptr", oldPen, "ptr")
        DllCall("DeleteObject", "ptr", pen)
        if info := this.ScrollInfo() {
            g := this.ScrollThumb(info)
            oldBr := DllCall("SelectObject", "ptr", hdc, "ptr", this.selectionBrush, "ptr")
            oldPen := DllCall("SelectObject", "ptr", hdc, "ptr", DllCall("GetStockObject", "int", 8, "ptr"), "ptr")
            DllCall("RoundRect", "ptr", hdc, "int", this.sbX, "int", this.padTop, "int", this.sbX + this.sbW, "int", this.padTop + g.h, "int", this.sbW, "int", this.sbW)
            DllCall("SelectObject", "ptr", hdc, "ptr", this.thumbBrush, "ptr")
            DllCall("RoundRect", "ptr", hdc, "int", this.sbX, "int", g.ty, "int", this.sbX + this.sbW, "int", g.ty + g.th, "int", this.sbW, "int", this.sbW)
            DllCall("SelectObject", "ptr", hdc, "ptr", oldBr, "ptr")
            DllCall("SelectObject", "ptr", hdc, "ptr", oldPen, "ptr")
        }
        DllCall("SetBkMode", "ptr", hdc, "int", 1)
        oldFont := DllCall("SelectObject", "ptr", hdc, "ptr", this.footFont, "ptr")
        fy := rh - this.padBottom - this.footerH, rx := rw - this.padR
        rr := Buffer(16, 0)
        hint := Settings.HotkeyDisplay(Settings.GetKey("FocusBar")) " 切换"
        extent := Buffer(8, 0)
        DllCall("GetTextExtentPoint32W", "ptr", hdc, "wstr", hint, "int", StrLen(hint), "ptr", extent)
        NumPut("int", rx - NumGet(extent, 0, "int"), "int", fy, "int", rx, "int", fy + this.footerH, rr)
        DllCall("SetTextColor", "ptr", hdc, "uint", this.cMuted)
        DllCall("DrawTextW", "ptr", hdc, "wstr", hint, "int", -1, "ptr", rr.Ptr, "uint", 0x826)
        lr := Buffer(16, 0)
        NumPut("int", this.padL, "int", fy, "int", NumGet(rr, 0, "int") - Round(12 * this.scale), "int", fy + this.footerH, lr)
        left := this.suggestOpen ? (this.suggestKind = "history" ? "↑↓ 选择   Enter/Tab 回填   Esc 取消"
            : this.IsInputHistoryList() ? "末尾输入筛选   ↑↓ 选择   Enter 应用   Esc 取消" : "↑↓ 选择   Enter 确认   Esc 取消")
            : (this.completion.ghost != "" ? "→ 接受提示 · Tab 候选 · Enter 发送" : "Enter 发送 · ↑ 历史 · Shift+Enter 换行")
        DllCall("DrawTextW", "ptr", hdc, "wstr", left, "int", -1, "ptr", lr.Ptr, "uint", 0x8824)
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
        DllCall("SetBkColor", "ptr", wParam, "uint", CommandBar.Ref(Config.BarInputColor))
        return this.inputBrush
    }

    EnsureSuggest() {
        if IsObject(this.suggestGui)
            return
        g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08000000 +Owner" this.hwnd, Config.Name "Suggest")
        g.BackColor := Config.BarColor
        g.MarginX := 0, g.MarginY := 0
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 2, "int*", 1, "uint", 4)
        g.SetFont("s9 norm", "Microsoft YaHei UI")
        lb := g.AddListBox("x0 y0 w100 h100 +0x50 -0x300000 -0x1000 -Border -E0x200 -Theme", [])
        CommandBar.SM(lb.Hwnd, 0x01A0, 0, Round(26 * this.scale))
        this.StripNativeScrollbar(lb.Hwnd)
        lb.OnEvent("Change", ObjBindMethod(this, "SuggestChanged"))
        lb.OnEvent("DoubleClick", ObjBindMethod(this, "SuggestDoubleClick"))
        this.suggestGui := g, this.suggestLb := lb, this.suggestLbHwnd := lb.Hwnd
        this.suggestCb := CallbackCreate(ObjBindMethod(this, "SuggestCommand"), "Fast", 4)
        this.suggestLbCb := CallbackCreate(ObjBindMethod(this, "SuggestListCommand"), "Fast", 4)
        this.suggestOldProc := DllCall("SetWindowLongPtrW", "ptr", g.Hwnd, "int", -4, "ptr", this.suggestCb, "ptr")
        this.suggestLbOldProc := DllCall("SetWindowLongPtrW", "ptr", lb.Hwnd, "int", -4, "ptr", this.suggestLbCb, "ptr")
    }

    StripNativeScrollbar(hwnd) {
        style := DllCall("GetWindowLongW", "ptr", hwnd, "int", -16, "int")
        if style & 0x200000 {
            DllCall("SetWindowLongW", "ptr", hwnd, "int", -16, "int", style & ~0x200000, "int")
            DllCall("SetWindowPos", "ptr", hwnd, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x37, "int")
        }
    }

    SuggestScrollInfo() {
        total := this.suggestLabels.Length, rows := this.suggestRows
        if !IsObject(this.suggestGui) || !rows || total <= rows
            return 0
        first := Min(Max(CommandBar.SM(this.suggestLbHwnd, 0x018E), 0), total - rows)
        return {first: first, total: total, rows: rows}
    }

    SuggestThumb(info) {
        h := info.rows * this.suggestIh
        th := Max(Round(16 * this.scale), Round(h * info.rows / info.total))
        ty := this.suggestPad + Round((h - th) * info.first / (info.total - info.rows))
        return {h: h, th: th, ty: ty}
    }

    UpdateSuggestScroll() {
        info := this.SuggestScrollInfo()
        state := info ? info.first "|" info.total : ""
        if state = this.suggestScrollState
            return
        this.suggestScrollState := state
        if IsObject(this.suggestGui) && Win32.IsWindow(this.suggestGui.Hwnd) {
            x := this.suggestW - this.suggestPad - this.suggestSbW
            rect := Buffer(16)
            NumPut("int", x - Round(2 * this.scale), "int", 0, "int", this.suggestW
                , "int", this.suggestPad * 2 + this.suggestRows * this.suggestIh + 1, rect)
            DllCall("InvalidateRect", "ptr", this.suggestGui.Hwnd, "ptr", rect.Ptr, "int", 0)
        }
    }

    SuggestScrollTo(y) {
        info := this.SuggestScrollInfo()
        if !info
            return
        g := this.SuggestThumb(info)
        span := g.h - g.th
        if span <= 0
            return
        pos := Max(0, Min(y - this.suggestPad, span))
        target := Round(pos / span * (info.total - info.rows))
        if target != info.first
            CommandBar.SM(this.suggestLbHwnd, 0x0197, target)
        this.UpdateSuggestScroll()
    }

    SuggestWheel(wp) {
        info := this.SuggestScrollInfo()
        if !info
            return false
        delta := (wp >> 16) & 0xFFFF
        delta := delta > 0x7FFF ? delta - 0x10000 : delta
        if !delta
            return false
        lines := Round(delta / 120) * 3
        if !lines
            lines := delta > 0 ? 1 : -1
        target := Min(Max(info.first - lines, 0), info.total - info.rows)
        if target != info.first
            CommandBar.SM(this.suggestLbHwnd, 0x0197, target)
        this.UpdateSuggestScroll()
        return true
    }

    SuggestPress(lParam) {
        info := this.SuggestScrollInfo()
        if !info
            return false
        x := lParam & 0xFFFF, y := (lParam >> 16) & 0xFFFF, slop := Round(6 * this.scale)
        sbX := this.suggestW - this.suggestPad - this.suggestSbW
        if x < sbX - slop || x > sbX + this.suggestSbW + slop
            return false
        g := this.SuggestThumb(info)
        if y < this.suggestPad || y > this.suggestPad + g.h
            return false
        if y >= g.ty && y <= g.ty + g.th
            this.suggestDragOff := y - g.ty
        else
            this.suggestDragOff := Min(g.th // 2, y - this.suggestPad), this.SuggestScrollTo(y - this.suggestDragOff)
        this.suggestDrag := true
        DllCall("SetCapture", "ptr", this.suggestGui.Hwnd)
        return true
    }

    PaintSuggest(hwnd) {
        ps := Buffer(72, 0)
        dc := DllCall("BeginPaint", "ptr", hwnd, "ptr", ps, "ptr")
        rect := Buffer(16, 0)
        DllCall("GetClientRect", "ptr", hwnd, "ptr", rect)
        DllCall("FillRect", "ptr", dc, "ptr", rect, "ptr", this.bgBrush)
        if info := this.SuggestScrollInfo() {
            g := this.SuggestThumb(info)
            sbX := this.suggestW - this.suggestPad - this.suggestSbW
            oldBr := DllCall("SelectObject", "ptr", dc, "ptr", this.selectionBrush, "ptr")
            oldPen := DllCall("SelectObject", "ptr", dc, "ptr", DllCall("GetStockObject", "int", 8, "ptr"), "ptr")
            DllCall("RoundRect", "ptr", dc, "int", sbX, "int", this.suggestPad, "int", sbX + this.suggestSbW, "int", this.suggestPad + g.h, "int", this.suggestSbW, "int", this.suggestSbW)
            DllCall("SelectObject", "ptr", dc, "ptr", this.thumbBrush, "ptr")
            DllCall("RoundRect", "ptr", dc, "int", sbX, "int", g.ty, "int", sbX + this.suggestSbW, "int", g.ty + g.th, "int", this.suggestSbW, "int", this.suggestSbW)
            DllCall("SelectObject", "ptr", dc, "ptr", oldBr, "ptr")
            DllCall("SelectObject", "ptr", dc, "ptr", oldPen, "ptr")
        }
        DllCall("EndPaint", "ptr", hwnd, "ptr", ps)
    }

    SuggestCommand(hwnd, msg, wp, lp) {
        if msg = 0x000F {
            this.PaintSuggest(hwnd)
            return 0
        }
        if msg = 0x0014
            return 1
        if msg = 0x0201 && this.SuggestPress(lp)
            return 0
        if (msg = 0x0200 || msg = 0x0202 || msg = 0x0215) && this.suggestDrag {
            if msg = 0x0200
                this.SuggestScrollTo(CommandBar.Signed((lp >> 16) & 0xFFFF) - this.suggestDragOff)
            else {
                this.suggestDrag := false
                if msg = 0x0202
                    DllCall("ReleaseCapture")
            }
            return 0
        }
        if msg = 0x020A && this.SuggestWheel(wp)
            return 0
        return DllCall("CallWindowProcW", "ptr", this.suggestOldProc, "ptr", hwnd, "uint", msg, "ptr", wp, "ptr", lp, "ptr")
    }

    SuggestListCommand(hwnd, msg, wp, lp) {
        ; ListBox can restore WS_VSCROLL after adding, resizing or selecting rows.
        if msg = 0x007C && (wp & 0xFFFFFFFF) = 0xFFFFFFF0
            NumPut("uint", NumGet(lp, 4, "uint") & ~0x300000, lp, 4)
        if msg = 0x020A && this.SuggestWheel(wp)
            return 0
        return DllCall("CallWindowProcW", "ptr", this.suggestLbOldProc, "ptr", hwnd, "uint", msg, "ptr", wp, "ptr", lp, "ptr")
    }

    static StatusMeta(state) {
        switch state {
            case "running": return {key: "running", text: "执行中", fg: "2563EB", bg: "E8F0FD"}
            case "waiting": return {key: "waiting", text: "等待确认", fg: "D97706", bg: "FBF1DC"}
            case "done": return {key: "done", text: "已完成", fg: "16A34A", bg: "E4F3EC"}
            case "error": return {key: "error", text: "失败", fg: "DC2626", bg: "FBE7E8"}
        }
        return 0
    }

    DrawStatusIcon(dc, meta, x, y, size) {
        s := this.scale, fg := CommandBar.Ref(meta.fg)
        cx := x + size // 2, cy := y + size // 2
        if meta.key = "running" {
            brush := DllCall("CreateSolidBrush", "uint", fg, "ptr")
            oldBr := DllCall("SelectObject", "ptr", dc, "ptr", brush, "ptr")
            oldPen := DllCall("SelectObject", "ptr", dc, "ptr", DllCall("GetStockObject", "int", 8, "ptr"), "ptr")
            r := Round(size * 0.3)
            DllCall("Ellipse", "ptr", dc, "int", cx - r, "int", cy - r, "int", cx + r, "int", cy + r)
            DllCall("SelectObject", "ptr", dc, "ptr", oldPen, "ptr")
            DllCall("SelectObject", "ptr", dc, "ptr", oldBr, "ptr")
            DllCall("DeleteObject", "ptr", brush)
            return
        }
        pen := DllCall("CreatePen", "int", 0, "int", Max(1, Round(1.5 * s)), "uint", fg, "ptr")
        oldPen := DllCall("SelectObject", "ptr", dc, "ptr", pen, "ptr")
        oldBr := DllCall("SelectObject", "ptr", dc, "ptr", DllCall("GetStockObject", "int", 5, "ptr"), "ptr")
        if meta.key = "waiting" {
            pad := Round(size * 0.08)
            pts := Buffer(32, 0)
            NumPut("int", cx, "int", y + pad, "int", x + size - pad, "int", cy
                , "int", cx, "int", y + size - pad, "int", x + pad, "int", cy, pts)
            DllCall("Polygon", "ptr", dc, "ptr", pts.Ptr, "int", 4)
        } else if meta.key = "done" {
            DllCall("MoveToEx", "ptr", dc, "int", x + Round(size * 0.16), "int", cy, "ptr", 0)
            DllCall("LineTo", "ptr", dc, "int", x + Round(size * 0.42), "int", y + Round(size * 0.75))
            DllCall("LineTo", "ptr", dc, "int", x + Round(size * 0.86), "int", y + Round(size * 0.24))
        } else {
            pad := Round(size * 0.08)
            DllCall("Ellipse", "ptr", dc, "int", x + pad, "int", y + pad, "int", x + size - pad, "int", y + size - pad)
            a := Round(size * 0.3), b := Round(size * 0.7)
            DllCall("MoveToEx", "ptr", dc, "int", x + a, "int", y + a, "ptr", 0)
            DllCall("LineTo", "ptr", dc, "int", x + b, "int", y + b)
            DllCall("MoveToEx", "ptr", dc, "int", x + b, "int", y + a, "ptr", 0)
            DllCall("LineTo", "ptr", dc, "int", x + a, "int", y + b)
        }
        DllCall("SelectObject", "ptr", dc, "ptr", oldBr, "ptr")
        DllCall("SelectObject", "ptr", dc, "ptr", oldPen, "ptr")
        DllCall("DeleteObject", "ptr", pen)
    }

    DrawStatusBadge(dc, meta, right, y, h) {
        s := this.scale, radius := Round(5 * s)
        font := DllCall("CreateFontW", "int", -Round(11.5 * s), "int", 0, "int", 0, "int", 0, "int", 400, "uint", 0, "uint", 0, "uint", 0, "uint", 1, "uint", 0, "uint", 0, "uint", 4, "uint", 0, "wstr", "Microsoft YaHei UI", "ptr")
        oldFont := DllCall("SelectObject", "ptr", dc, "ptr", font, "ptr")
        extent := Buffer(8, 0)
        DllCall("GetTextExtentPoint32W", "ptr", dc, "wstr", meta.text, "int", StrLen(meta.text), "ptr", extent)
        icon := Round(12 * s), gap := Round(5 * s), textW := NumGet(extent, 0, "int")
        pad := Round(8 * s), left := right - textW - icon - gap - pad * 2
        brush := DllCall("CreateSolidBrush", "uint", CommandBar.Ref(meta.bg), "ptr")
        oldBr := DllCall("SelectObject", "ptr", dc, "ptr", brush, "ptr")
        oldPen := DllCall("SelectObject", "ptr", dc, "ptr", DllCall("GetStockObject", "int", 8, "ptr"), "ptr")
        DllCall("RoundRect", "ptr", dc, "int", left, "int", y, "int", right, "int", y + h, "int", radius * 2, "int", radius * 2)
        DllCall("SelectObject", "ptr", dc, "ptr", oldBr, "ptr")
        DllCall("SelectObject", "ptr", dc, "ptr", oldPen, "ptr")
        DllCall("DeleteObject", "ptr", brush)
        ix := left + pad, iy := y + (h - icon) // 2
        this.DrawStatusIcon(dc, meta, ix, iy, icon)
        DllCall("SetBkMode", "ptr", dc, "int", 1)
        DllCall("SetTextColor", "ptr", dc, "uint", CommandBar.Ref(meta.fg))
        tr := Buffer(16, 0)
        NumPut("int", ix + icon + gap, "int", y, "int", right - Round(4 * s), "int", y + h, tr)
        DllCall("DrawTextW", "ptr", dc, "wstr", meta.text, "int", -1, "ptr", tr.Ptr, "uint", 0x824)
        DllCall("SelectObject", "ptr", dc, "ptr", oldFont, "ptr")
        DllCall("DeleteObject", "ptr", font)
        return left
    }

    DrawSuggest(wParam, lParam, msg, hwnd) {
        if !IsObject(this.suggestGui) || hwnd != this.suggestGui.Hwnd
            return
        handle := NumGet(lParam, A_PtrSize = 8 ? 24 : 20, "ptr")
        if handle != this.suggestLbHwnd
            return
        idx := NumGet(lParam, 8, "uint")
        dc := NumGet(lParam, A_PtrSize = 8 ? 32 : 24, "ptr")
        rect := lParam + (A_PtrSize = 8 ? 40 : 28)
        saved := DllCall("SaveDC", "ptr", dc, "int")
        DllCall("FillRect", "ptr", dc, "ptr", rect, "ptr", NumGet(lParam, 16, "uint") & 1 ? this.selectionBrush : this.bgBrush)
        if idx != 0xFFFFFFFF {
            length := CommandBar.SM(handle, 0x018A, idx)
            label := Buffer((length + 1) * 2, 0)
            CommandBar.SM(handle, 0x0189, idx, label.Ptr)
            DllCall("SelectObject", "ptr", dc, "ptr", CommandBar.SM(handle, 0x0031))
            DllCall("SetBkMode", "ptr", dc, "int", 1)
            s := this.scale, inset := Round(10 * s)
            textRect := Buffer(16, 0)
            DllCall("CopyRect", "ptr", textRect, "ptr", rect)
            top := NumGet(rect, 4, "int")
            NumPut("int", NumGet(textRect, 0, "int") + inset, textRect, 0)
            NumPut("int", NumGet(textRect, 8, "int") - inset, textRect, 8)
            if this.suggestKind = "floater" && idx < this.suggestStatuses.Length {
                badges := this.suggestStatuses[idx + 1]
                badgeH := Round(22 * s), gap := Round(6 * s)
                right := NumGet(rect, 8, "int") - Round(12 * s)
                by1 := top + (NumGet(rect, 12, "int") - top - badgeH) // 2
                Loop badges.Length {
                    badge := badges[badges.Length + 1 - A_Index]
                    if !(meta := CommandBar.StatusMeta(badge.state))
                        continue
                    static short := {running: "执行", waiting: "等待", done: "完成", error: "失败"}
                    meta.text := badge.name " " (badges.Length >= 4 ? short.%badge.state% : meta.text)
                    right := this.DrawStatusBadge(dc, meta, right, by1, badgeH) - gap
                    NumPut("int", right - gap, textRect, 8)
                }
            }
            DllCall("SetTextColor", "ptr", dc, "uint", this.cText)
            DllCall("DrawTextW", "ptr", dc, "ptr", label, "int", -1, "ptr", textRect, "uint", 0x8824)
        }
        DllCall("RestoreDC", "ptr", dc, "int", saved)
        return true
    }

    ShowSuggest(labels, idx, kind := "floater") {
        if !labels.Length {
            this.HideSuggest()
            return
        }
        this.EnsureSuggest()
        changed := labels.Length != this.suggestLabels.Length
        if !changed
            for i, label in labels
                if StrCompare(label, this.suggestLabels[i], true) != 0 {
                    changed := true
                    break
                }
        idx := Max(1, Min(idx, labels.Length))
        ih := CommandBar.SM(this.suggestLbHwnd, 0x01A1, 0, 0)
        if !ih
            ih := Round(22 * this.scale)
        rows := Min(labels.Length, (kind = "history" || kind = "inputHistory") ? 12 : 8)
        pad := Round(6 * this.scale), sw := this.w, sh := rows * ih + pad * 2
        this.suggestRows := rows, this.suggestIh := ih, this.suggestPad := pad, this.suggestW := sw
        bar := this.Rect()
        work := Win32.MonitorAt(bar.x + bar.w // 2, bar.y + bar.h // 2)
        y := Max(work.top, bar.y - sh - Round(4 * this.scale))
        this.suggestGui.GetPos(&oldX, &oldY, &oldW, &oldH)
        this.suggestGui.GetClientPos(, , &clientW, &clientH)
        if this.suggestOpen && !changed && idx = this.suggestIdx && kind = this.suggestKind
            && oldX = bar.x && oldY = y && clientW = sw && clientH = sh {
            this.RefreshSuggestStatus()
            this.UpdateSuggestScroll()
            return
        }
        this.suggestStatuses := []
        this.suggestScrollState := ""
        this.updating := true
        lb := this.suggestLb
        if changed
            CommandBar.SM(this.suggestLbHwnd, 0x000B, 0)
        try {
            if changed {
                lb.Delete()
                lb.Add(labels)
                this.StripNativeScrollbar(this.suggestLbHwnd)
            }
            if changed || idx != this.suggestIdx
                lb.Value := idx
            this.suggestLabels := labels.Clone(), this.suggestIdx := idx, this.suggestKind := kind
            if !this.suggestOpen || clientW != sw || clientH != sh
                lb.Move(pad, pad, sw - pad * 2 - this.suggestSbW - Round(4 * this.scale), rows * ih)
            if !this.suggestOpen
                this.suggestGui.Show("NoActivate x" bar.x " y" y " w" sw " h" sh)
            else if oldX != bar.x || oldY != y || clientW != sw || clientH != sh
                this.suggestGui.Move(bar.x, y, sw + oldW - clientW, sh + oldH - clientH)
            this.RoundWindow(this.suggestGui.Hwnd, sw, sh)
        } finally {
            if changed {
                CommandBar.SM(this.suggestLbHwnd, 0x000B, 1)
                DllCall("RedrawWindow", "ptr", this.suggestLbHwnd, "ptr", 0, "ptr", 0, "uint", 0x85)
                this.StripNativeScrollbar(this.suggestLbHwnd)
            }
            this.updating := false
        }
        this.suggestOpen := true
        this.RefreshSuggestStatus()
        this.UpdateSuggestScroll()
        DllCall("InvalidateRect", "ptr", this.suggestLbHwnd, "ptr", 0, "int", 0)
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
        this.UpdateSuggestScroll()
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
        this.UpdateSuggestScroll()
    }

    SuggestDoubleClick(*) {
        if this.suggestOpen && this.suggestPickFn
            this.suggestPickFn.Call(this.suggestLb.Value)
    }

    MoveSuggest(step) {
        n := this.suggestLabels.Length
        if !this.suggestOpen || !n
            return 0
        idx := this.IsInputHistoryList() ? Max(1, Min(this.suggestIdx + step, n))
            : Mod(this.suggestIdx - 1 + step + n, n) + 1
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
        this.historyChoices := [], this.historyDraft := ""
        this.suggestStatuses := [], this.suggestScrollState := ""
        if this.suggestDrag {
            this.suggestDrag := false
            DllCall("ReleaseCapture")
        }
        if IsObject(this.suggestGui)
            try this.suggestGui.Hide()
        if this.suggestOpen
            this.Invalidate()
        this.suggestOpen := false, this.suggestLabels := [], this.suggestIdx := 0, this.suggestKind := ""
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
        if this.statusSummaryFn
            this.RefreshStatusLight()
    }

    Hide() {
        this.focused := false
        this.UpdateStatusHover(false)
        this.completion.Hide()
        this.HideSuggest()
        this.SyncPlaceholder()
        if IsObject(this.gui) && this.hwnd
            try this.gui.Hide()
    }

    Register(pattern, handler) {
        this.handlers.Push({pattern: pattern, handler: handler})
    }

    RememberInput(text) {
        if Trim(text, " `t`r`n") = ""
            return
        if !this.inputHistory.Length || !(this.inputHistory[1] == text)
            this.inputHistory.InsertAt(1, text)
        if this.inputHistory.Length > 200
            this.inputHistory.Pop()
    }

    IsInputHistoryList() => this.suggestOpen && this.suggestKind = "inputHistory"

    static HistoryModifiers() => GetKeyState("Shift", "P") || GetKeyState("Ctrl", "P")
        || GetKeyState("Alt", "P") || GetKeyState("LWin", "P") || GetKeyState("RWin", "P")

    InputHistoryMessage(msg, key) {
        if msg = 0x0102 && key = 13 && this.swallowHistoryEnter {
            this.swallowHistoryEnter := false
            return true
        }
        if msg = 0x0100
            this.swallowHistoryEnter := false
        if this.IsInputHistoryList() {
            if msg = 0x010D
                this.historyImeAtEnd := this.AtTextEnd(this.lastText)
            else if msg = 0x020A
                this.HideSuggest()
            else if msg = 0x0100 && !this.completion.composing && !CommandBar.HistoryModifiers() {
                if key = 0x26 || key = 0x28 {
                    this.MoveSuggest(key = 0x26 ? -1 : 1)
                    return true
                }
                if key = 13 {
                    this.AcceptInputHistory(this.SuggestIndex())
                    this.swallowHistoryEnter := true
                    return true
                }
                if key = 0x1B {
                    this.HideSuggest()
                    this.completion.Hide(true)
                    return true
                }
            }
        }
        return msg = 0x0100 && key = 0x26 && this.OpenInputHistory()
    }

    OpenInputHistory() {
        if !this.focused || this.completion.composing || this.SuggestActive()
            || CommandBar.HistoryModifiers() || !this.inputHistory.Length
            return false
        sel := Buffer(8, 0)
        CommandBar.SM(this.editHwnd, 0x0434, 0, sel.Ptr)
        caret := NumGet(sel, 0, "int")
        if caret != NumGet(sel, 4, "int") || CommandBar.SM(this.editHwnd, 0x0436, 0, caret) != 0
            return false
        this.completion.Hide(true)
        this.historyImeAtEnd := false
        this.FilterInputHistory(this.GetText(), true)
        return true
    }

    AtTextEnd(raw) {
        sel := Buffer(8, 0)
        CommandBar.SM(this.editHwnd, 0x0434, 0, sel.Ptr)
        return NumGet(sel, 0, "int") = StrLen(StrReplace(raw, Chr(10)))
    }

    FilterInputHistory(raw, reset := false) {
        if reset || SubStr(raw, 1, StrLen(this.historyDraft)) !== this.historyDraft {
            this.historyDraft := raw
            this.historyStart := StrLen(StrReplace(raw, Chr(10)))
        }
        query := SubStr(raw, StrLen(this.historyDraft) + 1)
        labels := [], choices := []
        Loop this.inputHistory.Length {
            text := this.inputHistory[this.inputHistory.Length - A_Index + 1]
            if query != "" && !InStr(text, query, false)
                continue
            choices.Push(text)
            labels.Push(StrReplace(RegExReplace(text, "\r\n|\r|\n", " ↵ "), "`t", "    "))
        }
        this.historyChoices := choices
        if !labels.Length
            labels.Push("无匹配记录")
        this.ShowSuggest(labels, labels.Length, "inputHistory")
    }

    AcceptInputHistory(idx) {
        if !this.IsInputHistoryList() || idx < 1 || idx > this.historyChoices.Length
            return false
        text := this.historyChoices[idx]
        if RegExMatch(this.historyDraft, "^\s*@[^\s@]+", &m)
            text := m[0] " " LTrim(RegExReplace(text, "^[ `t]*@[^\s@]+[ `t]*", ""), " `t`r`n")
        this.HideSuggest()
        this.completion.Hide(true)
        ; EM_STOPGROUPTYPING isolates the replacement from surrounding edits.
        CommandBar.SM(this.editHwnd, 0x0458)
        this.SelectRange(0, -1)
        this.ReplaceSelection(text)
        CommandBar.SM(this.editHwnd, 0x0458)
        this.completion.Hide(true)
        return true
    }

    Submit(*) {
        if !this.handlers.Length
            return
        text := Trim(this.SubmissionText(this.GetText()))
        if text = ""
            return
        for item in this.handlers
            if RegExMatch(text, item.pattern, &m) {
                item.handler.Call(text, m)
                this.RememberInput(text)
                return
            }
    }

    SubmissionText(raw) {
        try return this.images.Resolve(raw, this.textDoc)
        catch as err {
            this.images.Notify("图片保存失败，未发送", err)
            return ""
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
        this.RoundWindow(this.hwnd, this.w, this.h)
    }

    RoundWindow(hwnd, w, h) {
        d := Round(20 * this.scale)
        rgn := DllCall("CreateRoundRectRgn", "int", 0, "int", 0, "int", w + 1, "int", h + 1, "int", d, "int", d, "ptr")
        if !DllCall("SetWindowRgn", "ptr", hwnd, "ptr", rgn, "int", 1)
            DllCall("DeleteObject", "ptr", rgn)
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
        SetTimer this.scrollFn, 0
        SetTimer this.statusRefreshFn, 0
        SetTimer this.statusAnimFn, 0
        this.UpdateStatusHover(false)
        try SetTimer this.placeFn, 0
        this.completion.Destroy()
        this.images.entries.Clear()
        this.HideSuggest()
        this.textDoc := 0
        for m in [0x000F, 0x0133, 0x0138]
            OnMessage(m, m = 0x000F ? this.onPaint : this.onColor, 0)
        OnMessage(0x002B, this.onDrawSuggest, 0)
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
        if IsObject(this.suggestGui) {
            if this.suggestOldProc
                try DllCall("SetWindowLongPtrW", "ptr", this.suggestGui.Hwnd, "int", -4, "ptr", this.suggestOldProc, "ptr")
            if this.suggestLbOldProc
                DllCall("SetWindowLongPtrW", "ptr", this.suggestLbHwnd, "int", -4, "ptr", this.suggestLbOldProc, "ptr")
            try this.suggestGui.Destroy()
        }
        this.suggestOldProc := 0, this.suggestLbOldProc := 0
        for cb in [this.suggestCb, this.suggestLbCb]
            if cb
                CallbackFree(cb)
        this.suggestCb := 0, this.suggestLbCb := 0
        if IsObject(this.tipGui)
            try this.tipGui.Destroy()
        this.tipGui := "", this.tipText := ""
        if IsObject(this.gui)
            try this.gui.Destroy()
        if this.drag
            DllCall("ReleaseCapture")
        for res in [this.bgBrush, this.inputBrush, this.selectionBrush, this.thumbBrush, this.footFont]
            if res
                DllCall("DeleteObject", "ptr", res)
        this.bgBrush := 0, this.inputBrush := 0, this.selectionBrush := 0, this.thumbBrush := 0, this.footFont := 0
        if this.gdipToken {
            DllCall("gdiplus\GdiplusShutdown", "ptr", this.gdipToken)
            this.gdipToken := 0
        }
        if this.gdipModule {
            DllCall("FreeLibrary", "ptr", this.gdipModule)
            this.gdipModule := 0
        }
        this.hwnd := 0, this.editHwnd := 0
    }
}
