; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class SettingsDialog {
    __New(onSaved := 0) {
        this.gui := 0, this.onSaved := onSaved
    }

    Show(*) {
        if IsObject(this.gui) && Win32.IsWindow(this.gui.Hwnd) {
            try WinActivate "ahk_id " this.gui.Hwnd
            return
        }
        this.Build()
    }

    ScopeLabel(scope) => scope = "global" ? "全局" : scope = "floater" ? "浮窗显示时" : "浮窗激活时"

    Build() {
        g := Gui("-MaximizeBox -MinimizeBox", Config.Name " 设置")
        g.SetFont("s10", "Microsoft YaHei UI")
        nav := g.AddListBox("x12 y12 w130 h422 Choose1", ["终端命令", "快捷键", "Dock运行方式"])
        p1 := [], p2 := [], p3 := []
        g.SetFont("s9", "Microsoft YaHei UI")
        p1.Push(g.AddText("x160 y14 w490", "为 Ctrl+P 中的终端工具追加启动命令/参数（留空使用默认命令）："))
        toolEdits := Map(), y := 48
        for t in Tools.Catalog {
            p1.Push(g.AddText("x160 y" (y + 4) " w210", t[1] " (" t[2] ")"))
            ed := g.AddEdit("x376 y" y " w258 h24", Settings.Get(t[2]))
            p1.Push(ed), toolEdits[t[2]] := ed
            y += 30
        }
        p1.Push(g.AddText("x160 y" (y + 10) " w490", "保存后对新启动的终端生效"))
        p2.Push(g.AddText("x160 y14 w490", "编辑后点击保存立即生效；需包含 Ctrl/Alt/Shift/Win，例如 Ctrl+Alt+A："))
        hkEdits := Map(), hkDefaults := Map(), y := 46
        for h in Config.Hotkeys {
            hkDefaults[h.id] := h.key
            p2.Push(g.AddText("x160 y" (y + 3) " w244", h.name "（" this.ScopeLabel(h.scope) "）"))
            ed := g.AddEdit("x410 y" y " w164 h24", Settings.HotkeyDisplay(Settings.GetKey(h.id)))
            p2.Push(ed), hkEdits[h.id] := ed
            btn := g.AddButton("x582 y" (y - 1) " w68 h26", "默认")
            btn.OnEvent("Click", ObjBindMethod(this, "ResetHotkey", h.id))
            p2.Push(btn)
            y += 28
        }
        p2.Push(g.AddText("x160 y" (y + 8) " w490", "格式支持 Ctrl、Alt、Shift、Win 组合，不同功能不可使用相同快捷键"))
        p3.Push(g.AddText("x160 y18 w490", "Dock运行方式："))
        barDesktop := g.AddDropDownList("x160 y50 w220 Choose" (Settings.BarAllDesktops() ? 2 : 1), ["集成模式", "分离模式"])
        p3.Push(barDesktop, g.AddText("x160 y92 w490 h90", "集成模式（默认）：终端与总控作为一个整体，按快捷键时整组跟随到当前桌面。`n分离模式：各桌面独立管理终端，总控只操作当前桌面的终端。`n保存后立即生效，已有终端保留。"))
        for page in [p2, p3]
            for c in page
                c.Visible := false
        save := g.AddButton("x466 y440 w90 h30 Default", "保存")
        cancel := g.AddButton("x564 y440 w90 h30", "取消")
        save.OnEvent("Click", ObjBindMethod(this, "Save"))
        cancel.OnEvent("Click", ObjBindMethod(this, "Close"))
        nav.OnEvent("Change", ObjBindMethod(this, "OnNavChange"))
        g.OnEvent("Escape", ObjBindMethod(this, "Close"))
        g.OnEvent("Close", ObjBindMethod(this, "OnClose"))
        this.gui := g, this.nav := nav, this.pages := [p1, p2, p3], this.toolEdits := toolEdits, this.hkEdits := hkEdits, this.hkDefaults := hkDefaults, this.barDesktop := barDesktop
        g.Show("Center w668 h480")
    }

    OnNavChange(*) {
        if !IsObject(this.gui)
            return
        idx := this.nav.Value
        for i, page in this.pages
            for c in page
                c.Visible := (i = idx)
    }

    SelectPage(idx) {
        if !IsObject(this.gui)
            return
        this.nav.Value := idx
        this.OnNavChange()
    }

    ResetHotkey(id, *) {
        if this.hkDefaults.Has(id) && this.hkEdits.Has(id)
            this.hkEdits[id].Value := Settings.HotkeyDisplay(this.hkDefaults[id])
    }

    Reject(msg, id := "") {
        this.SelectPage(2)
        if id != "" && this.hkEdits.Has(id)
            try this.hkEdits[id].Focus()
        MsgBox msg, Config.Name, "Icon!"
    }

    Save(*) {
        vals := Map()
        for cmd, ed in this.toolEdits
            vals[cmd] := Trim(ed.Value)
        keys := Map(), used := Map()
        for h in Config.Hotkeys {
            ed := this.hkEdits[h.id]
            raw := Trim(ed.Value)
            if raw = ""
                return this.Reject("快捷键「" h.name "」不能为空", h.id)
            key := Settings.ParseHotkey(raw)
            if key = ""
                return this.Reject("快捷键「" h.name "」格式无效，请输入如 Ctrl+Alt+A 的组合键", h.id)
            if used.Has(key)
                return this.Reject("快捷键「" h.name "」与「" used[key] "」冲突：" Settings.HotkeyDisplay(key), h.id)
            used[key] := h.name, keys[h.id] := key
        }
        try Settings.Save(vals, keys, this.barDesktop.Value = 2)
        catch as e {
            MsgBox "保存设置失败：" e.Message, Config.Name, "Icon!"
            return
        }
        if this.onSaved
            try this.onSaved.Call()
        this.Close()
    }

    OnClose(*) {
        this.gui := 0, this.nav := 0, this.pages := "", this.toolEdits := "", this.hkEdits := "", this.hkDefaults := "", this.barDesktop := ""
    }

    Close(*) {
        g := this.gui
        this.OnClose()
        if IsObject(g)
            try g.Destroy()
    }
}
