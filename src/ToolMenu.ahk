; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class ToolMenu {
    static StatusColors := Map("执行中", "7095C5", "等待确认", "BE9960", "已完成", "76A084", "失败", "C77D82")
    __New(onPick, onChecked, onRestoreFocus, onStatus := 0, onRename := 0) {
        this.onPick := onPick, this.onChecked := onChecked, this.onRestoreFocus := onRestoreFocus
        this.onStatus := onStatus, this.onRename := onRename
        this.open := false, this.ready := false, this.gui := 0
        this.items := [], this.tools := [], this.target := 0, this.index := 1, this.hover := 0, this.pressed := 0
        this.handlers := Map(), this.refreshFn := ObjBindMethod(this, "Refresh")
    }

    Show(item, tools, s) {
        this.Close()
        this.scale := s, this.w := Round(360 * s), this.row := Round(42 * s), this.pad := Round(8 * s)
        this.h := this.pad * 2 + (tools.Length + 1) * this.row + Round(34 * s)
        this.tools := tools.Clone(), this.items := tools.Clone(), this.items.Push(["重命名当前浮窗", ""])
        this.target := item, this.index := 1, this.hover := 0, this.pressed := 0, this.states := []
        g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +Owner" item.hwnd, Config.Name "Menu")
        g.BackColor := "F4F4F6", g.MarginX := 0, g.MarginY := 0
        this.gui := g
        fn := ObjBindMethod(this, "Message")
        for msg in [0x000F, 0x0014, 0x0200, 0x02A3, 0x0201, 0x0202, 0x0100] {
            this.handlers[msg] := fn
            OnMessage(msg, fn)
        }
        g.OnEvent("Escape", ObjBindMethod(this, "Escape"))
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 2, "int*", 1, "uint", 4)
        x := item.x = "" ? 0 : item.x, y := item.y = "" ? 0 : item.y
        try WinGetPos(&x, &y, , , "ahk_id " item.hwnd)
        work := Win32.MonitorAt(x, y)
        x := Max(work.left, Min(x + Round(12 * s), work.right - this.w))
        y := Max(work.top, Min(y + Round(12 * s), work.bottom - this.h))
        this.open := true, this.ready := false
        this.Refresh()
        g.Show("x" x " y" y " w" this.w " h" this.h)
        r := Round(20 * s)
        region := DllCall("CreateRoundRectRgn", "int", 0, "int", 0, "int", this.w + 1, "int", this.h + 1, "int", r, "int", r, "ptr")
        if !DllCall("SetWindowRgn", "ptr", g.Hwnd, "ptr", region, "int", true)
            DllCall("DeleteObject", "ptr", region)
        this.ready := true
        SetTimer this.refreshFn, 300
    }

    Refresh() {
        if !this.open
            return
        states := [], changed := this.states.Length != this.tools.Length
        for i, tool in this.tools {
            state := {bound: !!this.onChecked.Call(this.target, tool), text: "", color: "85858F"}
            tag := this.onStatus ? this.onStatus.Call(this.target, tool) : ""
            for label, color in ToolMenu.StatusColors
                if InStr(tag, label)
                    state.text := label, state.color := color
            states.Push(state)
            if !changed && (state.bound != this.states[i].bound || state.text != this.states[i].text)
                changed := true
        }
        this.states := states
        if changed
            this.Invalidate()
    }

    Invalidate() {
        if this.gui
            DllCall("InvalidateRect", "ptr", this.gui.Hwnd, "ptr", 0, "int", false)
    }

    Hit(x, y) {
        if x < this.pad || x >= this.w - this.pad || y < this.pad
            return 0
        n := Floor((y - this.pad) / this.row) + 1
        if n <= this.tools.Length
            return n
        top := this.pad + this.tools.Length * this.row + Round(8 * this.scale)
        return y >= top && y < top + this.row ? this.items.Length : 0
    }

    Message(wp, lp, msg, hwnd) {
        if !this.gui || hwnd != this.gui.Hwnd
            return
        switch msg {
            case 0x000F: this.Paint()
                return 0
            case 0x0014: return 1
            case 0x0200:
                hit := this.Hit(lp & 0xFFFF, (lp >> 16) & 0xFFFF)
                if hit != this.hover
                    this.hover := hit, this.Invalidate()
                track := Buffer(A_PtrSize = 8 ? 24 : 16, 0)
                NumPut("uint", track.Size, "uint", 2, "ptr", hwnd, track)
                DllCall("TrackMouseEvent", "ptr", track)
            case 0x02A3:
                this.hover := 0, this.Invalidate()
            case 0x0201:
                this.pressed := this.Hit(lp & 0xFFFF, (lp >> 16) & 0xFFFF)
                DllCall("SetCapture", "ptr", hwnd)
            case 0x0202:
                hit := this.Hit(lp & 0xFFFF, (lp >> 16) & 0xFFFF), pressed := this.pressed
                this.pressed := 0
                DllCall("ReleaseCapture")
                if hit && hit = pressed
                    this.Confirm(hit)
            case 0x0100:
                switch wp {
                    case 13, 32: this.Confirm(this.index)
                    case 27: this.Escape()
                    case 38: this.Nav(-1)
                    case 40: this.Nav(1)
                    default:
                        if wp >= 49 && wp <= 57
                            this.Key(wp - 48)
                        else if wp >= 97 && wp <= 105
                            this.Key(wp - 96)
                        else
                            return
                }
                return 0
        }
    }

    ; Render at 3x resolution, then downsample once to avoid jagged icons and rounded edges.
    Render(dc) {
        this.unit := this.scale * 3
        this.Fill(dc, "F4F4F6", 0, 0, 360, this.h / this.scale)
        for i, tool in this.items {
            rename := i > this.tools.Length
            y := 8 + (i - 1) * 42 + (rename ? 8 : 0)
            if i = this.index || i = this.hover
                this.Fill(dc, i = this.index ? "E6E6EB" : "ECECF0", 8, y, 344, 42, 6)
            this.Icon(dc, rename ? "edit" : (tool[2] = "" ? "cmd" : tool[2]), 20, y + 12)
            this.Text(dc, tool[1], 49, y + 4, rename ? 280 : 149, 21, 13, "34343B")
            if rename
                continue
            this.Text(dc, tool[2] = "" ? "cmd" : tool[2], 49, y + 23, 149, 15, 10, "85858F")
            state := this.states[i]
            if state.bound
                this.Text(dc, "✓", 202, y + 12, 16, 18, 11, "85858F")
            if state.text != "" {
                this.Fill(dc, state.color, 224, y + 18, 5, 5, 2.5)
                this.Text(dc, state.text, 235, y + 11, 71, 20, 11, "85858F")
            }
            this.Fill(dc, "EBEBEF", 319, y + 12, 21, 19, 4)
            this.Text(dc, String(i), 319, y + 12, 21, 19, 10, "85858F", 0x25)
        }
        lineY := 8 + this.tools.Length * 42 + 4
        this.Fill(dc, "DFDFE5", 16, lineY, 328, 0.5)
        this.Text(dc, "↑↓ 选择 · Enter 确认 · 数字直达 · Esc 返回", 16, lineY + 55, 328, 18, 10, "85858F")
    }

    Fill(dc, color, x, y, w, h, radius := 0) {
        u := this.unit
        brush := DllCall("CreateSolidBrush", "uint", CommandBar.Ref(color), "ptr")
        old := DllCall("SelectObject", "ptr", dc, "ptr", brush, "ptr")
        pen := DllCall("SelectObject", "ptr", dc, "ptr", DllCall("GetStockObject", "int", 8, "ptr"), "ptr")
        DllCall("RoundRect", "ptr", dc, "int", Round(x*u), "int", Round(y*u), "int", Round((x+w)*u), "int", Round((y+h)*u), "int", Round(radius*2*u), "int", Round(radius*2*u))
        DllCall("SelectObject", "ptr", dc, "ptr", old)
        DllCall("SelectObject", "ptr", dc, "ptr", pen)
        DllCall("DeleteObject", "ptr", brush)
    }

    Text(dc, text, x, y, w, h, size, color, flags := 0x8024) {
        u := this.unit
        font := DllCall("CreateFontW", "int", -Round(size*u), "int", 0, "int", 0, "int", 0, "int", 400, "uint", 0, "uint", 0, "uint", 0, "uint", 1, "uint", 0, "uint", 0, "uint", 4, "uint", 0, "wstr", "Microsoft YaHei UI", "ptr")
        old := DllCall("SelectObject", "ptr", dc, "ptr", font, "ptr")
        DllCall("SetBkMode", "ptr", dc, "int", 1)
        DllCall("SetTextColor", "ptr", dc, "uint", CommandBar.Ref(color))
        rect := Buffer(16)
        NumPut("int", Round(x*u), "int", Round(y*u), "int", Round((x+w)*u), "int", Round((y+h)*u), rect)
        DllCall("DrawTextW", "ptr", dc, "wstr", text, "int", -1, "ptr", rect, "uint", flags | 0x800)
        DllCall("SelectObject", "ptr", dc, "ptr", old)
        DllCall("DeleteObject", "ptr", font)
    }

    Icon(dc, kind, x, y) {
        u := this.unit
        pen := DllCall("CreatePen", "int", 0, "int", Max(1, Round(u*1.2)), "uint", CommandBar.Ref("85858F"), "ptr")
        old := DllCall("SelectObject", "ptr", dc, "ptr", pen, "ptr")
        paths := kind = "edit" ? [[[2,13],[2,16],[5,16],[15,6],[12,3],[2,13]],[[10,5],[13,8]]]
            : kind = "cmd" ? [[[2,4],[7,9],[2,14]],[[9,14],[16,14]]]
            : kind = "claude" ? [[[9,0],[9,18]],[[0,9],[18,9]],[[3,3],[15,15]],[[3,15],[15,3]]]
            : kind = "codex" ? [[[6,3],[1,9],[6,15]],[[12,3],[17,9],[12,15]]]
            : kind = "opencode" ? [[[2,3],[16,3],[16,15],[2,15],[2,3]],[[6,12],[6,7],[12,7]]]
            : [[[2,4],[16,4]],[[5,4],[5,15]],[[13,4],[13,15]]]
        for path in paths {
            DllCall("MoveToEx", "ptr", dc, "int", Round((x+path[1][1])*u), "int", Round((y+path[1][2])*u), "ptr", 0)
            for i, point in path
                if i > 1
                    DllCall("LineTo", "ptr", dc, "int", Round((x+point[1])*u), "int", Round((y+point[2])*u))
        }
        DllCall("SelectObject", "ptr", dc, "ptr", old)
        DllCall("DeleteObject", "ptr", pen)
    }

    Paint() {
        ps := Buffer(72, 0), hwnd := this.gui.Hwnd
        dc := DllCall("BeginPaint", "ptr", hwnd, "ptr", ps, "ptr")
        mem := DllCall("CreateCompatibleDC", "ptr", dc, "ptr")
        bmp := DllCall("CreateCompatibleBitmap", "ptr", dc, "int", this.w*3, "int", this.h*3, "ptr")
        old := DllCall("SelectObject", "ptr", mem, "ptr", bmp, "ptr")
        try {
            this.Render(mem)
            DllCall("SetStretchBltMode", "ptr", dc, "int", 4)
            DllCall("SetBrushOrgEx", "ptr", dc, "int", 0, "int", 0, "ptr", 0)
            DllCall("StretchBlt", "ptr", dc, "int", 0, "int", 0, "int", this.w, "int", this.h, "ptr", mem, "int", 0, "int", 0, "int", this.w*3, "int", this.h*3, "uint", 0xCC0020)
        } finally {
            DllCall("SelectObject", "ptr", mem, "ptr", old)
            DllCall("DeleteObject", "ptr", bmp)
            DllCall("DeleteDC", "ptr", mem)
            DllCall("EndPaint", "ptr", hwnd, "ptr", ps)
        }
    }

    Confirm(i) {
        if i = this.items.Length
            this.Rename()
        else if i > 0 && i <= this.tools.Length
            this.Pick(this.tools[i])
    }

    Pick(tool, *) {
        item := this.target
        ; The previous tab and intermediate Ctrl+Tab pages must stay unread.
        item.switching := true
        try {
            this.Close(true)
            this.onPick.Call(tool, item)
        } finally item.switching := false
    }

    Rename(*) {
        item := this.target
        this.Close(false)
        if this.onRename
            this.onRename.Call(item)
    }

    Escape(*) => this.Close(true)

    Nav(step, *) {
        if this.open && this.items.Length {
            this.index := Mod(this.index - 1 + step + this.items.Length, this.items.Length) + 1
            this.hover := 0
            this.Invalidate()
        }
    }

    Key(n, *) {
        if this.open && n > 0 && n <= this.tools.Length
            this.Pick(this.tools[n])
    }

    Active() => this.open && this.IsForeground()
    IsForeground() => this.gui && Win32.Fg() = this.gui.Hwnd

    Close(restoreFocus := false) {
        SetTimer this.refreshFn, 0
        this.open := false, this.ready := false
        g := this.gui, item := this.target
        for msg, fn in this.handlers
            OnMessage(msg, fn, 0)
        this.handlers.Clear()
        this.gui := 0, this.items := [], this.tools := [], this.target := 0, this.index := 1
        if g
            try g.Destroy()
        if restoreFocus && item && Win32.IsWindow(item.hwnd)
            this.onRestoreFocus.Call(item)
    }
}
