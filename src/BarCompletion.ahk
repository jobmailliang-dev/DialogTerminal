; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class BarCompletion {
    __New(bar) {
        this.bar := bar, this.history := ClinkHistory(), this.matches := [], this.ghost := "", this.raw := ""
        this.composing := false, this.dismissed := false, this.swallowTab := false
        this.updateFn := ObjBindMethod(this, "Update"), this.refreshFn := ObjBindMethod(this, "Refresh"), this.font := 0
        if this.history.enabled {
            this.font := DllCall("CreateFontW", "int", -Round(14 * bar.scale), "int", 0, "int", 0, "int", 0, "int", 400, "int", 0, "int", 0, "int", 0, "uint", 1, "uint", 0, "uint", 0, "uint", 5, "uint", 0, "wstr", "Microsoft YaHei UI", "ptr")
            SetTimer this.refreshFn, 1500
        }
    }

    Refresh() {
        this.history.Refresh()
        if this.bar.focused
            this.Schedule()
    }

    Schedule(changed := false) {
        if !this.history.enabled
            return
        if changed {
            this.dismissed := false
            if !this.IsList()
                this.Hide()
        }
        SetTimer this.updateFn, -80
    }

    Context() {
        raw := this.bar.GetText()
        if !this.bar.focused || this.composing || InStr(raw, "`r") || InStr(raw, "`n")
            return 0
        sel := Buffer(8, 0)
        CommandBar.SM(this.bar.editHwnd, 0x0434, 0, sel.Ptr)
        if NumGet(sel, 0, "int") != StrLen(raw) || NumGet(sel, 4, "int") != StrLen(raw)
            return 0
        head := "", query := raw
        if RegExMatch(raw, "^(\s*@[^\s@]+[ `t]+)(.*)$", &m)
            head := m[1], query := m[2]
        else if RegExMatch(raw, "^\s*@")
            return 0
        return {raw: raw, head: head, query: query}
    }

    Update() {
        if !this.history.enabled || this.dismissed || !(ctx := this.Context()) || (this.bar.SuggestActive() && !this.IsList()) {
            this.Hide()
            return
        }
        if this.IsList() {
            if ctx.raw = this.raw
                return
            this.raw := ctx.raw, this.head := ctx.head, this.matches := this.history.Match(ctx.query, 80, true)
            this.SetGhost("")
            if this.matches.Length
                this.bar.ShowSuggest(this.matches, 1, "history")
            else
                this.Hide()
            return
        }
        this.raw := ctx.raw, this.head := ctx.head, this.matches := this.history.Match(ctx.query, 80, true)
        suffix := ""
        if ctx.query != "" && this.matches.Length && InStr(this.matches[1], ctx.query, false) = 1
            suffix := SubStr(this.matches[1], StrLen(ctx.query) + 1)
        this.SetGhost(suffix)
    }

    SetGhost(text) {
        if text = this.ghost
            return
        this.ghost := text
        DllCall("InvalidateRect", "ptr", this.bar.editHwnd, "ptr", 0, "int", 1)
        this.bar.Invalidate()
    }

    IsList() => this.bar.suggestOpen && this.bar.suggestKind = "history"

    WantsTab() {
        if !this.history.enabled || this.composing || !(ctx := this.Context())
            return false
        if this.bar.SuggestActive()
            return this.IsList()
        return this.history.Match(ctx.query, 1, true).Length > 0
    }

    Open() {
        if !this.history.enabled || !(ctx := this.Context())
            return false
        if this.bar.SuggestActive() && !this.IsList()
            return false
        this.dismissed := false
        this.Update()
        if !this.matches.Length
            this.matches := this.history.Match(ctx.query, 80, true)
        if !this.matches.Length
            return false
        this.raw := ctx.raw, this.head := ctx.head
        this.bar.ShowSuggest(this.matches, 1, "history")
        return true
    }

    Accept(idx := 0, word := false) {
        if !(ctx := this.Context()) || ctx.raw != this.raw || !this.matches.Length
            return false
        if idx {
            if idx > this.matches.Length
                return false
            text := this.head this.matches[idx]
        } else {
            if this.ghost = ""
                return false
            suffix := this.ghost
            if word && RegExMatch(suffix, "^\s*\S+\s*", &m)
                suffix := m[0]
            text := ctx.raw suffix
        }
        this.Hide()
        this.bar.SelectRange(0, StrLen(ctx.raw))
        this.bar.ReplaceSelection(text)
        return true
    }

    Hide(dismiss := false) {
        if dismiss
            this.dismissed := true
        this.SetGhost("")
        if this.IsList()
            this.bar.HideSuggest()
    }

    Message(msg, wp) {
        if msg = 0x010D {
            this.composing := true
            this.Hide()
        } else if msg = 0x010E {
            this.composing := false
            this.Schedule(true)
        } else if msg = 0x0102 && wp = 9 && this.swallowTab {
            this.swallowTab := false
            return true
        } else if msg = 0x0100 && !this.composing {
            this.swallowTab := false
            shift := GetKeyState("Shift", "P"), ctrl := GetKeyState("Ctrl", "P"), alt := GetKeyState("Alt", "P")
            if wp = 9 && !shift && !ctrl && !alt {
                handled := this.IsList() ? this.Accept(this.bar.SuggestIndex()) : this.Open()
                this.swallowTab := handled
                return handled
            }
            if (wp = 0x27 || wp = 0x23) && !shift && !alt && (!ctrl || wp = 0x27)
                if this.Accept(0, ctrl)
                    return true
            if wp = 0x1B && (this.ghost != "" || this.IsList()) {
                this.Hide(true)
                return true
            }
            if ((wp >= 0x21 && wp <= 0x28) || wp = 0x08 || wp = 0x2E) && !this.IsList()
                this.Hide()
        } else if msg = 0x0201 || msg = 0x020A
            this.Hide()
        return false
    }

    Draw() {
        if this.ghost = "" || !this.Context()
            return
        pos := Buffer(8, 0), rect := Buffer(16, 0)
        if !DllCall("GetCaretPos", "ptr", pos)
            return
        hwnd := this.bar.editHwnd
        DllCall("GetClientRect", "ptr", hwnd, "ptr", rect)
        NumPut("int", NumGet(pos, 0, "int"), rect, 0), NumPut("int", NumGet(pos, 4, "int"), rect, 4)
        dc := DllCall("GetDC", "ptr", hwnd, "ptr")
        old := DllCall("SelectObject", "ptr", dc, "ptr", this.font, "ptr")
        DllCall("SetBkMode", "ptr", dc, "int", 1)
        DllCall("SetTextColor", "ptr", dc, "uint", this.bar.cMuted)
        DllCall("DrawTextW", "ptr", dc, "wstr", this.ghost, "int", -1, "ptr", rect, "uint", 0x8820)
        DllCall("SelectObject", "ptr", dc, "ptr", old)
        DllCall("ReleaseDC", "ptr", hwnd, "ptr", dc)
    }

    Destroy() {
        this.bar.focused := false, this.history.enabled := false
        SetTimer this.updateFn, 0
        SetTimer this.refreshFn, 0
        if this.font
            DllCall("DeleteObject", "ptr", this.font)
    }
}
