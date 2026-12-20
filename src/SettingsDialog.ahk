; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class SettingsDialog {
    __New() {
        this.gui := 0, this.inputs := ""
    }

    Show(*) {
        if IsObject(this.gui) && Win32.IsWindow(this.gui.Hwnd) {
            try WinActivate "ahk_id " this.gui.Hwnd
            return
        }
        this.Build()
    }

    Build() {
        g := Gui("-MaximizeBox -MinimizeBox", Config.Name " 设置")
        g.SetFont("s10", "Microsoft YaHei UI")
        g.AddText("x16 y14 w568", "为 Ctrl+P 中的终端工具追加启动命令/参数（留空使用默认命令）：")
        g.SetFont("s9", "Microsoft YaHei UI")
        inputs := Map(), y := 44
        for t in Tools.Catalog {
            g.AddText("x16 y" (y + 4) " w190", t[1] " (" t[2] ")")
            inputs[t[2]] := g.AddEdit("x214 y" y " w370 h24", Settings.Get(t[2]))
            y += 30
        }
        g.AddText("x16 y" (y + 8) " w360", "保存后对新启动的终端生效")
        save := g.AddButton("x396 y" (y + 4) " w90 h30 Default", "保存")
        cancel := g.AddButton("x494 y" (y + 4) " w90 h30", "取消")
        save.OnEvent("Click", ObjBindMethod(this, "Save"))
        cancel.OnEvent("Click", ObjBindMethod(this, "Close"))
        g.OnEvent("Escape", ObjBindMethod(this, "Close"))
        g.OnEvent("Close", ObjBindMethod(this, "OnClose"))
        this.gui := g, this.inputs := inputs
        g.Show("Center AutoSize")
    }

    Save(*) {
        vals := Map()
        for cmd, ed in this.inputs
            vals[cmd] := Trim(ed.Value)
        try Settings.Save(vals)
        catch as e {
            MsgBox "保存设置失败：" e.Message, Config.Name, "Icon!"
            return
        }
        this.Close()
    }

    OnClose(*) {
        this.gui := 0, this.inputs := ""
    }

    Close(*) {
        g := this.gui
        this.gui := 0, this.inputs := ""
        if IsObject(g)
            try g.Destroy()
    }
}
