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

    static AssetDir() {
        if !A_IsCompiled
            return A_ScriptDir "\assets\settings"
        dir := A_AppData "\" Config.Name "\settings-ui"
        DirCreate dir
        FileInstall "assets\settings\commands.png", dir "\commands.png", true
        FileInstall "assets\settings\hotkeys.png", dir "\hotkeys.png", true
        FileInstall "assets\settings\dock.png", dir "\dock.png", true
        FileInstall "assets\settings\settings.png", dir "\settings.png", true
        return dir
    }

    Text(x, y, w, h, value, size := 10, color := "242429", bold := false, bg := "") {
        this.gui.SetFont("s" size " c" color (bold ? " bold" : " norm"), "Microsoft YaHei UI")
        return this.gui.AddText("x" x " y" y " w" w " h" h " Background" (bg = "" ? "Trans" : bg), value)
    }

    Button(x, y, w, h, label, kind, action, value := 0) {
        this.gui.SetFont("s9 norm c242429", "Microsoft YaHei UI")
        btn := this.gui.AddCustom("ClassButton x" x " y" y " w" w " h" h " +0x1000B -Theme", label)
        btn.OnCommand(0, action)
        this.buttons[btn.Hwnd] := {ctrl: btn, kind: kind, value: value, label: label, height: h}
        return btn
    }

    Edit(x, y, w, h, value, cue := "") {
        this.gui.SetFont("s10 c34343B norm", "Microsoft YaHei UI")
        ed := this.gui.AddEdit("x" x " y" y " w" w " h" h " -E0x200 -Border BackgroundF7F7F9", value)
        if cue != ""
            SendMessage 0x1501, 1, StrPtr(cue), ed
        ed.OnEvent("Change", ObjBindMethod(this, "OnChange"))
        return ed
    }

    Build() {
        this.gdipModule := DllCall("LoadLibrary", "str", "gdiplus", "ptr")
        startup := Buffer(A_PtrSize = 8 ? 24 : 16, 0), token := 0
        NumPut "uint", 1, startup
        DllCall "gdiplus\GdiplusStartup", "ptr*", &token, "ptr", startup, "ptr", 0
        this.gdipToken := token
        ; WS_EX_COMPOSITED 让背景和叠加的原生控件一起呈现。
        this.gui := g := Gui("-MaximizeBox -MinimizeBox +E0x02000000", Config.Name " 设置")
        g.BackColor := "F4F4F6"
        g.MarginX := 0, g.MarginY := 0
        this.page := 1, this.buttons := Map(), this.pages := [], this.navButtons := []
        this.toolEdits := Map(), this.hkEdits := Map(), this.hkDefaults := Map(), this.previews := Map()
        this.originalTools := Map(), this.originalKeys := Map(), this.originalMode := Settings.BarAllDesktops()
        this.mode := this.originalMode, this.originalCmd := Settings.UseWindowsCmd(), this.useCmd := this.originalCmd
        this.originalWt := Settings.WtPath(), this.ready := false
        this.Text(52, 24, 130, 25, "DialogTerminal", 10, "242429", true)
        this.Text(20, 76, 148, 20, "配置管理", 9, "777780")
        items := [
            {file: "commands", name: "终端命令", hint: "追加启动参数，留空使用默认命令。"},
            {file: "hotkeys", name: "快捷键", hint: "支持 Ctrl / Alt / Shift / Win 组合；滚轮写「滚轮」，方向键写「方向键」。"},
            {file: "dock", name: "Dock 运行方式", hint: "设置终端与总控台在 Windows 虚拟桌面中的运行方式。"},
            {file: "settings", name: "设置", hint: "设置终端启动方式和粘贴后的回车延迟。"}
        ]
        for i, item in items {
            this.navButtons.Push(this.Button(12, 108 + (i - 1) * 46, 166, 38, item.name, "nav", ObjBindMethod(this, "SelectPage", i), i))
            this.pages.Push([this.Text(218, 24, 618, 32, item.name, 18, "242429", true),
                this.Text(218, 68, 618, 26, item.hint, 9, "696974")])
        }
        this.Text(20, 562, 150, 23, "Esc 关闭", 9, "777780")
        this.BuildCommands()
        this.BuildHotkeys()
        this.BuildDock()
        this.BuildSettings()
        this.status := this.Text(218, 563, 408, 23, "无未保存的修改", 9, "777780")
        this.cancel := this.Button(642, 558, 82, 30, "取消", "secondary", ObjBindMethod(this, "Close"))
        this.saveButton := this.Button(736, 558, 100, 30, "保存", "primary", ObjBindMethod(this, "Save"))
        ; 合成窗口按 Z 序从底往上绘制，最后创建的背景位于控件下方。
        assets := SettingsDialog.AssetDir()
        for i, page in this.pages {
            page.Push(g.AddPicture("x0 y0 w860 h600", assets "\" items[i].file ".png"))
            if i != this.page
                this.SetPageVisible(i, false)
        }
        g.OnEvent("Escape", ObjBindMethod(this, "Close"))
        g.OnEvent("Close", ObjBindMethod(this, "Close"))
        this.drawFn := ObjBindMethod(this, "DrawButton")
        OnMessage(0x2B, this.drawFn)
        this.ready := true
        g.Show("Center w860 h600")
        SendMessage 0x127, 0x10001, 0, g
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", g.Hwnd, "uint", 33, "int*", 2, "uint", 4)
        this.navButtons[1].Focus()
    }

    BuildCommands() {
        p := this.pages[1]
        for i, t in Tools.Catalog {
            y := 116 + (i - 1) * 80
            p.Push(this.Text(242, y + 12, 190, 24, t[1], 10, "242429", true))
            p.Push(this.Text(242, y + 43, 190, 21, t[2], 9, "777780"))
            value := Settings.Get(t[2])
            ed := this.Edit(454, y + 15, 354, 23, value, "追加参数（可选）")
            this.toolEdits[t[2]] := ed, this.originalTools[t[2]] := value
            preview := this.Text(446, y + 47, 366, 23, "", 9, "777780")
            this.previews[t[2]] := preview
            p.Push(ed, preview)
        }
        p.Push(this.Text(220, 454, 610, 25, "参数仅对新启动的终端标签页生效。", 9, "696974"))
        this.UpdatePreviews()
    }

    BuildHotkeys() {
        p := this.pages[2]
        p.Push(this.Text(238, 123, 240, 23, "功能", 9, "696974"))
        p.Push(this.Text(486, 123, 100, 23, "作用范围", 9, "696974"))
        p.Push(this.Text(594, 123, 156, 23, "快捷键", 9, "696974"))
        for i, h in Config.Hotkeys {
            y := 152 + (i - 1) * 20
            p.Push(this.Text(238, y + 1, 238, 18, h.name, 9))
            p.Push(this.Text(486, y + 1, 100, 18, this.ScopeLabel(h.scope), 9, "777780"))
            value := Settings.HotkeyDisplay(Settings.GetKey(h.id))
            ed := this.Edit(592, y + 1, 160, 18, value)
            this.hkEdits[h.id] := ed, this.hkDefaults[h.id] := h.key, this.originalKeys[h.id] := value
            btn := this.Button(772, y, 48, 19, "默认", "reset", ObjBindMethod(this, "ResetHotkey", h.id))
            p.Push(ed, btn)
        }
    }

    BuildDock() {
        p := this.pages[3]
        this.modeControls := []
        this.gui.SetFont("s10 norm c242429", "Microsoft YaHei UI")
        for i, name in ["集成模式（默认）", "分离模式"] {
            y := 134 + (i - 1) * 94
            radio := this.gui.AddRadio("x242 y" y " w552 h25 BackgroundFFFFFF" (i = 1 ? " Group" : ""), name)
            radio.Value := (this.mode = (i = 2))
            radio.OnEvent("Click", ObjBindMethod(this, "SelectMode", i = 2))
            this.modeControls.Push(radio), p.Push(radio)
            detail := i = 1 ? "终端与总控台作为一个整体，按快捷键时整组跟随到当前桌面。" : "各桌面独立管理终端，总控台只操作当前桌面的终端。"
            p.Push(this.Text(264, y + 34, 548, 38, detail, 9, "696974"))
        }
        p.Push(this.Text(220, 326, 610, 25, "保存后立即生效，已有终端保留。", 9, "696974"))
    }

    BuildSettings() {
        p := this.pages[4]
        p.Push(this.Text(242, 132, 190, 24, "启动方式", 10, "242429", true))
        p.Push(this.Text(242, 163, 190, 21, "新浮窗使用的终端窗口", 9, "777780"))
        this.gui.SetFont("s10 norm c242429", "Microsoft YaHei UI")
        cmdCheck := this.gui.AddCheckBox("x444 y146 w230 h24 BackgroundFFFFFF", "使用 Windows 命令行")
        cmdCheck.Value := this.useCmd
        cmdCheck.OnEvent("Click", ObjBindMethod(this, "ToggleUseCmd"))
        p.Push(cmdCheck)
        p.Push(this.Text(242, 212, 190, 24, "Windows Terminal 路径", 10, "242429", true))
        p.Push(this.Text(242, 243, 190, 21, "留空自动检测", 9, "777780"))
        this.wtEdit := this.Edit(454, 211, 354, 23, this.originalWt, "目录或 wt.exe 路径")
        p.Push(this.wtEdit)
        p.Push(this.Text(242, 292, 190, 24, "终端回车聊天延迟时间", 10, "242429", true))
        p.Push(this.Text(242, 323, 190, 21, "默认 200 ms", 9, "777780"))
        this.delayEdit := this.Edit(454, 291, 354, 23, Settings.enterDelayMs)
        p.Push(this.delayEdit, this.Text(446, 323, 370, 21, "粘贴后等待再发送回车（0–10000 毫秒）", 9, "777780"))
        p.Push(this.Text(220, 396, 610, 25, "回车延迟保存后立即生效，启动方式和路径仅影响新浮窗。", 9, "696974"))
    }

    SetPageVisible(idx, visible) {
        for c in this.pages[idx]
            c.Visible := visible
    }

    SelectPage(idx, *) {
        if !IsObject(this.gui) || idx = this.page || !this.pages.Has(idx)
            return
        prev := this.page
        SendMessage 0xB, 0, 0, this.gui ; WM_SETREDRAW
        try {
            this.SetPageVisible(prev, false)
            this.SetPageVisible(idx, true)
            this.page := idx
        } finally SendMessage 0xB, 1, 0, this.gui
        ; 四张背景共用侧栏与页脚，只刷新内容区和选中状态变化的菜单项。
        rect := Buffer(16), scale := A_ScreenDPI / 96
        NumPut("int", Round(191 * scale), "int", 0, "int", Round(860 * scale), "int", Round(547 * scale), rect)
        DllCall("RedrawWindow", "ptr", this.gui.Hwnd, "ptr", rect, "ptr", 0, "uint", 0x81) ; RDW_INVALIDATE | RDW_ALLCHILDREN
        this.navButtons[prev].Redraw()
        this.navButtons[idx].Redraw()
    }

    SelectMode(mode, *) {
        this.mode := mode
        for i, radio in this.modeControls
            radio.Value := (mode = (i = 2))
        this.OnChange()
    }

    ToggleUseCmd(ctrl, *) {
        this.useCmd := ctrl.Value
        this.OnChange()
    }

    ResetHotkey(id, *) {
        this.hkEdits[id].Value := Settings.HotkeyDisplay(this.hkDefaults[id])
        this.OnChange()
    }

    UpdatePreviews() {
        for cmd, ed in this.toolEdits {
            value := Trim(ed.Value)
            this.previews[cmd].Value := "预览  " cmd (value = "" ? "" : " " value)
        }
    }

    OnChange(*) {
        if !this.ready
            return
        this.UpdatePreviews()
        count := this.mode != this.originalMode ? 1 : 0
        count += this.useCmd != this.originalCmd
        count += Trim(this.delayEdit.Value) != Settings.enterDelayMs
        count += Trim(this.wtEdit.Value, ' "') != this.originalWt
        for cmd, ed in this.toolEdits
            count += Trim(ed.Value) != this.originalTools[cmd]
        for id, ed in this.hkEdits
            count += Trim(ed.Value) != this.originalKeys[id]
        this.status.SetFont("c" (count ? "6757D5" : "777780"))
        this.status.Value := count ? count " 项修改尚未保存" : "无未保存的修改"
    }

    Reject(msg, id := "") {
        this.SelectPage(2)
        if id != "" && this.hkEdits.Has(id)
            this.hkEdits[id].Focus()
        this.status.SetFont("cB74242")
        this.status.Value := msg
    }

    Save(*) {
        vals := Map()
        for cmd, ed in this.toolEdits
            vals[cmd] := Trim(ed.Value)
        keys := Map(), used := Map()
        for h in Config.Hotkeys {
            raw := Trim(this.hkEdits[h.id].Value)
            if raw = ""
                return this.Reject("「" h.name "」的快捷键不能为空", h.id)
            key := Settings.ParseHotkey(raw)
            if key = ""
                return this.Reject("快捷键格式无效，请输入如 Ctrl+Alt+A、Ctrl+滚轮 或 Alt+Shift+方向键 的组合键", h.id)
            if used.Has(key)
                return this.Reject("「" h.name "」与「" used[key] "」快捷键重复", h.id)
            used[key] := h.name, keys[h.id] := key
        }
        delay := Trim(this.delayEdit.Value)
        if !Settings.ValidEnterDelay(delay) {
            this.SelectPage(4)
            this.delayEdit.Focus()
            this.status.SetFont("cB74242")
            this.status.Value := "请输入 0 到 10000 之间的整数（毫秒）"
            return
        }
        try Settings.Save(vals, keys, this.mode, this.useCmd, Trim(this.wtEdit.Value, ' "'), Integer(delay))
        catch as e {
            this.status.SetFont("cB74242")
            this.status.Value := "保存失败：" e.Message
            return
        }
        if this.onSaved
            try this.onSaved.Call()
        this.Close()
    }

    DrawButton(wParam, lParam, msg, hwnd) {
        if !IsObject(this.gui) || hwnd != this.gui.Hwnd
            return
        handle := NumGet(lParam, A_PtrSize = 8 ? 24 : 20, "ptr")
        if !this.buttons.Has(handle)
            return
        data := this.buttons[handle], offset := A_PtrSize = 8 ? 40 : 28
        dc := NumGet(lParam, A_PtrSize = 8 ? 32 : 24, "ptr")
        w := NumGet(lParam, offset + 8, "int"), h := NumGet(lParam, offset + 12, "int")
        state := NumGet(lParam, 16, "uint"), scale := h / data.height
        saved := DllCall("gdi32\SaveDC", "ptr", dc, "int")
        graphics := 0
        DllCall "gdiplus\GdipCreateFromHDC", "ptr", dc, "ptr*", &graphics
        DllCall "gdiplus\GdipSetSmoothingMode", "ptr", graphics, "int", 4
        this.graphics := graphics
        DllCall("gdi32\SetBkMode", "ptr", dc, "int", 1)
        font := SendMessage(0x31, 0, 0, data.ctrl)
        DllCall("gdi32\SelectObject", "ptr", dc, "ptr", font)
        if data.kind = "nav" {
            selected := this.page = data.value
            this.Box(dc, 0, 0, w, h, "F4F4F6", 0)
            this.Box(dc, 0, 0, w, h, selected ? "E6E6EB" : (state & 0x11 ? "ECECF0" : "F4F4F6"), 7 * scale)
            icons := [">_", "⌨", "▣", "⚙"]
            this.DrawText(dc, icons[data.value], 10 * scale, 0, 26 * scale, h, "696974", 0x25)
            this.DrawText(dc, data.label, 42 * scale, 0, w - 44 * scale, h, "242429")
        } else {
            primary := data.kind = "primary", reset := data.kind = "reset"
            fill := primary ? (state & 1 ? "5343B8" : "6757D5") : (state & 0x11 ? "E9E9EF" : (reset ? "FFFFFF" : "E6E6EB"))
            this.Box(dc, 0, 0, w, h, reset ? "FFFFFF" : "F4F4F6", 0)
            this.Box(dc, 0, 0, w, h, fill, 6 * scale)
            this.DrawText(dc, data.label, 0, 0, w, h, primary ? "FFFFFF" : (reset ? "777780" : "34343B"), 0x25)
        }
        if (state & 0x10) && !(state & 0x200) {
            this.Box(dc, 12 * scale, h - 4 * scale, w - 24 * scale, scale, data.kind = "primary" ? "D9D2FF" : "A9A2C9", scale)
        }
        DllCall "gdiplus\GdipDeleteGraphics", "ptr", graphics
        DllCall("gdi32\RestoreDC", "ptr", dc, "int", saved)
        return true
    }

    Box(dc, x, y, w, h, color, radius) {
        brush := 0
        DllCall "gdiplus\GdipCreateSolidFill", "uint", 0xFF000000 | Integer("0x" color), "ptr*", &brush
        if radius {
            path := 0, d := Min(radius * 2, w, h)
            DllCall "gdiplus\GdipCreatePath", "int", 0, "ptr*", &path
            for arc in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
                DllCall "gdiplus\GdipAddPathArc", "ptr", path, "float", arc[1], "float", arc[2], "float", d, "float", d, "float", arc[3], "float", 90
            DllCall "gdiplus\GdipClosePathFigure", "ptr", path
            DllCall "gdiplus\GdipFillPath", "ptr", this.graphics, "ptr", brush, "ptr", path
            DllCall "gdiplus\GdipDeletePath", "ptr", path
        } else {
            rect := Buffer(16)
            NumPut "int", Round(x), "int", Round(y), "int", Round(x + w), "int", Round(y + h), rect
            solid := DllCall("gdi32\CreateSolidBrush", "uint", this.Color(color), "ptr")
            DllCall "user32\FillRect", "ptr", dc, "ptr", rect, "ptr", solid
            DllCall "gdi32\DeleteObject", "ptr", solid
        }
        DllCall "gdiplus\GdipDeleteBrush", "ptr", brush
    }

    DrawText(dc, value, x, y, w, h, color, flags := 0x24) {
        rect := Buffer(16)
        NumPut("int", Round(x), "int", Round(y), "int", Round(x + w), "int", Round(y + h), rect)
        DllCall("gdi32\SetTextColor", "ptr", dc, "uint", this.Color(color))
        DllCall("user32\DrawTextW", "ptr", dc, "str", value, "int", -1, "ptr", rect, "uint", flags | 0x800)
    }

    Color(hex) {
        rgb := Integer("0x" hex)
        return ((rgb & 255) << 16) | (rgb & 0xFF00) | (rgb >> 16)
    }

    Close(*) {
        if !IsObject(this.gui)
            return
        g := this.gui
        this.ready := false
        OnMessage(0x2B, this.drawFn, 0)
        g.Destroy()
        DllCall "gdiplus\GdiplusShutdown", "ptr", this.gdipToken
        DllCall "FreeLibrary", "ptr", this.gdipModule
        this.gui := 0, this.buttons := Map(), this.pages := [], this.navButtons := []
        this.toolEdits := Map(), this.hkEdits := Map(), this.previews := Map()
    }
}
