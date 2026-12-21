; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Tray {
    static ItemToggle := "显示/隐藏测试浮窗（Ctrl+Alt+A）"

    __New(app) {
        this.app := app
        this.settings := SettingsDialog()
    }

    Build() {
        A_TrayMenu.Delete()
        A_TrayMenu.Add Tray.ItemToggle, ObjBindMethod(this.app, "OpenFloater")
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
            . "Ctrl+N：新增测试浮窗；Ctrl+W：关闭当前测试浮窗`n"
            . "Ctrl+Alt+M：还原布局，所有浮窗恢复默认尺寸并重新排列在总控台上方`n"
            . "Ctrl+方向键：按位置切换到相邻测试浮窗`n"
            . "Ctrl+Shift+= / Ctrl+Shift+-：缩放全部测试浮窗`n"
            . "Ctrl+P：在当前浮窗内选择/切换终端工具（标签页一对一绑定；再次按下关闭列表；数字键直达），列表底部可重命名当前浮窗`n"
            . "Ctrl+I：在总控台与测试浮窗之间切换焦点；输入 @ 弹出浮窗列表，方向键选择后回车确认，再次回车聚焦，删除 @名称 后浮窗回到原位`n"
            . "浮窗高度超出屏幕时右侧出现滚动条，鼠标悬停滚动条时滚轮上下滚动`n"
            . "优先使用 Windows Terminal，检测到 Clink 时自动启用`n"
            . "托盘菜单：开机启动；设置可为 Ctrl+P 终端追加启动命令参数。", Config.Name " 使用说明", "Iconi"
    }
}
