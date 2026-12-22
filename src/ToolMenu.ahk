; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class ToolMenu {
    __New(onPick, onChecked, onRestoreFocus, onStatus := 0, onRename := 0) {
        this.onPick := onPick, this.onChecked := onChecked, this.onRestoreFocus := onRestoreFocus, this.onStatus := onStatus, this.onRename := onRename
        this.open := false, this.ready := false, this.gui := 0
        this.items := [], this.tools := [], this.target := 0, this.index := 1
    }

    Show(item, tools, s) {
        pad := Round(4 * s), bw := Round(360 * s), bh := Round(30 * s), gap := Round(2 * s)
        g := Gui("+AlwaysOnTop -Caption +ToolWindow +Border -DPIScale +Owner" item.hwnd, Config.Name "Menu")
        g.SetFont("s" Round(10 * s), "Microsoft YaHei UI")
        buttons := [], y := pad
        checked := this.onChecked, onStatus := this.onStatus
        for i, t in tools {
            status := onStatus ? onStatus(item, t) : ""
            tag := ""
            if status != ""
                tag := checked(item, t) ? "  ✓" status : status
            else
                tag := checked(item, t) ? "  ✓" : ""
            btn := g.AddButton("x" pad " y" y " w" bw " h" bh, i "  " t[1] " (" (t[2] = "" ? "cmd" : t[2]) ")" tag)
            btn.OnEvent("Click", ObjBindMethod(this, "Pick", t))
            buttons.Push(btn), y += bh + gap
        }
        ren := g.AddButton("x" pad " y" y " w" bw " h" bh, "重命名当前浮窗")
        ren.OnEvent("Click", ObjBindMethod(this, "Rename"))
        buttons.Push(ren), y += bh + gap
        g.OnEvent("Escape", ObjBindMethod(this, "Escape"))
        gw := bw + 2 * pad, gh := y - gap + pad
        x := item.x = "" ? 0 : item.x, y0 := item.y = "" ? 0 : item.y
        try
            WinGetPos(&x, &y0, , , "ahk_id " item.hwnd)
        off := Round(12 * s)
        mx := x + off, my := y0 + off
        work := Win32.MonitorAt(mx, my)
        mx := Max(work.left, Min(mx, work.right - gw))
        my := Max(work.top, Min(my, work.bottom - gh))
        this.gui := g, this.items := buttons, this.tools := tools, this.target := item, this.index := 1
        this.ready := false, this.open := true
        g.Show("x" mx "y" my "w" gw "h" gh)
        this.ready := true
        buttons[1].Focus()
    }

    Pick(tool, *) {
        item := this.target
        this.Close(true)
        fn := this.onPick
        fn(tool, item)
    }

    Rename(*) {
        item := this.target
        this.Close(false)
        if fn := this.onRename
            fn(item)
    }

    Escape(*) {
        this.Close(true)
    }

    Nav(step, *) {
        if !this.open || !this.items.Length
            return
        n := this.items.Length
        this.index := Mod(this.index - 1 + step + n, n) + 1
        this.items[this.index].Focus()
    }

    Key(n, *) {
        if this.open && n <= this.tools.Length
            this.Pick(this.tools[n])
    }

    Active() {
        return this.open && this.gui && Win32.Fg() = this.gui.Hwnd
    }

    IsForeground() {
        return this.gui && Win32.Fg() = this.gui.Hwnd
    }

    Close(restoreFocus := false) {
        if !this.open && !this.gui
            return
        this.open := false, this.ready := false
        g := this.gui, item := this.target
        this.gui := 0, this.items := [], this.tools := [], this.target := 0, this.index := 1
        if g
            try g.Destroy()
        if restoreFocus && item && Win32.IsWindow(item.hwnd) {
            fn := this.onRestoreFocus
            fn(item)
        }
    }
}
