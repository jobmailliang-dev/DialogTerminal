; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Tray {
    blinkFn := 0

    __New(app) {
        this.app := app
        this.settings := SettingsDialog(ObjBindMethod(this, "OnSettingsSaved"))
    }

    ToggleLabel() => "显示/隐藏测试浮窗（" Settings.HotkeyDisplay(Settings.GetKey("Toggle")) "）"

    Build() {
        A_TrayMenu.Delete()
        label := this.ToggleLabel()
        A_TrayMenu.Add label, ObjBindMethod(this.app, "OpenFloater")
        A_TrayMenu.Add "设置", ObjBindMethod(this.settings, "Show")
        A_TrayMenu.Add "开机启动", ObjBindMethod(this, "ToggleStartup")
        if this.IsStartup()
            A_TrayMenu.Check "开机启动"
        A_TrayMenu.Add "使用说明", ObjBindMethod(this, "ShowHelp")
        A_TrayMenu.Add "重启", (*) => Reload()
        A_TrayMenu.Add "退出", (*) => ExitApp()
        A_TrayMenu.Default := label
        A_TrayMenu.ClickCount := 1
        A_IconTip := Config.TrayTip
    }

    OnSettingsSaved(*) {
        this.app.ApplySettings()
        this.Build()
    }

    InitIcons(root := A_ScriptDir) {
        dir := A_IsCompiled ? A_AppData "\" Config.Name : root "\assets\icons"
        this.icon := dir "\tray.ico", this.badgeIcon := dir "\tray-done.ico"
        if A_IsCompiled {
            DirCreate dir
            FileInstall "assets\icons\tray.ico", this.icon, true
            FileInstall "assets\icons\tray-done.ico", this.badgeIcon, true
            if !FileExist(this.icon) || !FileGetSize(this.icon)
                this.icon := A_ScriptFullPath
        }
        TraySetIcon this.icon, 1, true
    }

    RefreshBadge() {
        for group in this.app.groups {
            if !group.hasDone
                continue
            if !this.blinkFn {
                this.blinkFn := ObjBindMethod(this, "Blink")
                SetTimer this.blinkFn, 600
            }
            return
        }
        this.StopBlink()
    }

    StopBlink() {
        if !this.blinkFn
            return
        SetTimer this.blinkFn, 0
        this.blinkFn := 0
        TraySetIcon this.icon, 1, true
    }

    Blink() {
        TraySetIcon A_IconFile = this.badgeIcon ? this.icon : this.badgeIcon, 1, true
    }

    IsStartup() {
        try return RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Run", Config.StartupKey) != ""
        return false
    }

    ToggleStartup(*) {
        path := "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
        if this.IsStartup() {
            RegDelete path, Config.StartupKey
            A_TrayMenu.Uncheck "开机启动"
        } else {
            command := A_IsCompiled ? '"' A_ScriptFullPath '"' : '"' A_AhkPath '" "' A_ScriptFullPath '"'
            RegWrite command, "REG_SZ", path, Config.StartupKey
            A_TrayMenu.Check "开机启动"
        }
    }

    H(id) => Settings.HotkeyDisplay(Settings.GetKey(id))

    ShowHelp(*) {
        MsgBox this.H("Toggle") "：显示/隐藏测试浮窗（不存在时默认创建一个；失去焦点自动隐藏）`n"
            . this.H("AddFloater") "：新增测试浮窗；" this.H("CloseFloater") "：关闭当前测试浮窗`n"
            . this.H("ResetLayout") "：单按保留尺寸并尽量减少移动，连按两次可选「恢复大小和位置」（恢复默认大小并重排）或「调整布局」（保留大小并紧凑排布）`n"
            . this.H("Pin") "：固定浮窗/恢复自动隐藏；固定时点击外部不会隐藏浮窗`n"
            . this.H("MoveUp") " / " this.H("MoveDown") " / " this.H("MoveLeft") " / " this.H("MoveRight") "：按位置切换到相邻测试浮窗`n"
            . this.H("ZoomIn") " / " this.H("ZoomOut") "：缩放全部测试浮窗；" this.H("ResizeUp") " / " this.H("ResizeDown") "：缩放当前选中的浮窗，其余浮窗自动避让排布；" this.H("MoveEdge") "：移动当前浮窗对应边缘调整长宽；" this.H("ExpandEdge") "：向对应方向外扩当前浮窗（对边不动）`n"
            . this.H("PickFloater") "：在当前浮窗内选择/切换终端工具（标签页一对一绑定；再次按下关闭列表；数字键直达），列表底部可重命名当前浮窗`n"
            . this.H("FocusBar") "：在总控台与测试浮窗之间切换焦点（仅浮窗显示时生效；支持多行输入，Shift+Enter 换行，输入框随行数自动增高）；输入 @ 弹出浮窗列表，方向键选择后回车确认，输入框仅剩 @名称 时再次回车聚焦，@名称 后跟命令（如 @1 ls）时回车发送到该浮窗执行（不含 @名称），删除 @名称 后浮窗回到原位`n"
            . "浮窗高度超出屏幕时右侧出现滚动条，鼠标悬停滚动条、焦点在总控台或按住 " this.H("ScrollFloaters") " 时可用滚轮上下滚动浮窗`n"
            . "优先使用 Windows Terminal，检测到 Clink 时自动启用`n"
            . "托盘菜单：开机启动；设置中可管理终端工具启动参数与上述快捷键。", Config.Name " 使用说明", "Iconi"
    }
}
