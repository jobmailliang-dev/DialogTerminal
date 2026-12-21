; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Tray {
    static ItemToggle := "显示/隐藏测试浮窗（Ctrl+Alt+A）"
    static ItemFollow := "跟随鼠标（Ctrl+Alt+M）"

    __New(app) {
        this.app := app
        this.settings := SettingsDialog()
    }

    Build() {
        A_TrayMenu.Delete()
        A_TrayMenu.Add Tray.ItemToggle, ObjBindMethod(this.app, "OpenFloater")
        A_TrayMenu.Add Tray.ItemFollow, ObjBindMethod(this.app, "ToggleFollow")
        if this.app.followMouse
            A_TrayMenu.Check Tray.ItemFollow
        A_TrayMenu.Add "设置", ObjBindMethod(this.settings, "Show")
        A_TrayMenu.Add "开机启动", ObjBindMethod(this, "ToggleStartup")
        if this.IsStartup()
            A_TrayMenu.Check "开机启动"
        A_TrayMenu.Add "使用说明", ObjBindMethod(this, "ShowHelp")
        A_TrayMenu.Add "重启", (*) => Reload()
        A_TrayMenu.Add "退出", (*) => ExitApp()
        A_TrayMenu.Default := Tray.ItemToggle
        Tray.ApplyIcon()
        A_IconTip := Config.TrayTip
    }

    static ApplyIcon() {
        icon := A_ScriptDir "\assets\icons\tray.ico"
        if A_IsCompiled {
            dir := A_AppData "\" Config.Name
            DirCreate dir
            icon := dir "\tray.ico"
            try FileInstall "assets\icons\tray.ico", icon, true
            if !FileExist(icon)
                return TraySetIcon(A_ScriptFullPath, 1, true)
        }
        TraySetIcon icon, 1, true
    }

    SetFollow(on) {
        try {
            if on
                A_TrayMenu.Check(Tray.ItemFollow)
            else
                A_TrayMenu.Uncheck(Tray.ItemFollow)
        }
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

    ShowHelp(*) {
        MsgBox "Ctrl+Alt+A：显示/隐藏测试浮窗（不存在时默认创建一个；失去焦点自动隐藏）`n"
            . "Ctrl+Alt+M：切换测试浮窗是否跟随鼠标（默认关闭）`n"
            . "Ctrl+N：新增测试浮窗；Ctrl+W：关闭当前测试浮窗`n"
            . "Ctrl+方向键：按位置切换到相邻测试浮窗`n"
            . "Ctrl+Shift+= / Ctrl+Shift+-：缩放全部测试浮窗`n"
            . "Ctrl+P：在当前浮窗内选择/切换终端工具（标签页一对一绑定；再次按下关闭列表；数字键直达）`n"
            . "Ctrl+I：在总控台与测试浮窗之间切换焦点；输入浮窗角标序号后回车聚焦对应浮窗`n"
            . "浮窗高度超出屏幕时右侧出现滚动条，鼠标悬停滚动条时滚轮上下滚动`n"
            . "优先使用 Windows Terminal，检测到 Clink 时自动启用`n"
            . "托盘菜单：开机启动；设置可为 Ctrl+P 终端追加启动命令参数。", Config.Name " 使用说明", "Iconi"
    }
}
