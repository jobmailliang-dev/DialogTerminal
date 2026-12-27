#Requires AutoHotkey v2.0
#Include ..\src\Config.ahk
#Include ..\src\Win32.ahk
#Include ..\src\HostEnv.ahk
#Include ..\src\Tools.ahk
#Include ..\src\Settings.ahk
#Include ..\src\SettingsDialog.ahk

OnError((err, *) => (FileAppend(err.Message " " err.Stack, "*"), ExitApp(1)))
path := A_Temp "\DT-navigation-" DllCall("GetCurrentProcessId") ".ini"
Settings.DefineProp("Path", {Call: (*) => path})
SettingsDialog.DefineProp("AssetDir", {Call: (*) => A_ScriptDir "\..\assets\settings"})

; 记录实际绘制的按钮，避免用机器相关的耗时判断是否整窗重绘。
class NavigationDialog extends SettingsDialog {
    drawn := Map()

    DrawButton(wParam, lParam, msg, hwnd) {
        if hwnd = this.gui.Hwnd
            this.drawn[NumGet(lParam, A_PtrSize = 8 ? 24 : 20, "ptr")] := true
        return super.DrawButton(wParam, lParam, msg, hwnd)
    }

    Flush() => DllCall("RedrawWindow", "ptr", this.gui.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x180)
}

Win32.EnableDpiAwareness()
dialog := NavigationDialog()
try {
    dialog.Show()
    draft := dialog.toolEdits[Tools.Catalog[1][2]]
    draft.Value := "--test"
    dialog.OnChange()
    status := dialog.status.Value
    dialog.Flush()
    for idx in [1, 2, 2, 3, 4, 1] {
        prev := dialog.page
        dialog.drawn.Clear()
        dialog.SelectPage(idx)
        dialog.Flush()
        for i, page in dialog.pages {
            for c in page
                if c.Visible != (i = idx)
                    throw Error("Unexpected control visibility on page " idx)
            changed := prev != idx && (i = prev || i = idx)
            if dialog.drawn.Has(dialog.navButtons[i].Hwnd) != changed
                throw Error("Unexpected nav redraw " i " during " prev " -> " idx)
        }
        if dialog.drawn.Has(dialog.saveButton.Hwnd) || dialog.drawn.Has(dialog.cancel.Hwnd)
            throw Error("Footer repainted during navigation")
    }
    if draft.Value != "--test" || dialog.status.Value != status
        throw Error("Lost draft or change count")
    field := dialog.hkEdits[Config.Hotkeys[1].id]
    field.Value := ""
    dialog.Save()
    if dialog.page != 2 || !field.Focused || FileExist(path)
        throw Error("Invalid shortcut should focus its field without saving")
    FileAppend("Settings navigation checks passed", "*")
} finally {
    dialog.Close()
    if FileExist(path)
        FileDelete path
}
ExitApp 0
