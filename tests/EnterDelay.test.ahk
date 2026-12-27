#Requires AutoHotkey v2.0
#Include ..\src\Config.ahk
#Include ..\src\Win32.ahk
#Include ..\src\HostEnv.ahk
#Include ..\src\Tools.ahk
#Include ..\src\Settings.ahk
#Include ..\src\SettingsDialog.ahk

OnError((err, *) => (FileAppend(err.Message " " err.Stack, "*"), ExitApp(1)))
path := A_Temp "\DT-delay-" DllCall("GetCurrentProcessId") ".ini"
Settings.DefineProp("Path", {Call: (*) => path})
SettingsDialog.DefineProp("AssetDir", {Call: (*) => A_ScriptDir "\..\assets\settings"})
dialog := SettingsDialog()
try {
    Settings.Load()
    dialog.Show(), dialog.SelectPage(4)
    if dialog.delayEdit.Value != "200"
        throw Error("Missing default delay")
    dialog.delayEdit.Value := "-1"
    dialog.Save()
    if FileExist(path) || dialog.page != 4
        throw Error("Invalid delay accepted")
    dialog.delayEdit.Value := "350"
    dialog.Save()
    if Settings.enterDelayMs != 350
        throw Error("Delay did not apply immediately")
    Settings.Load()
    if Settings.enterDelayMs != 350
        throw Error("Delay did not persist")
    IniWrite("invalid", path, "Window", "EnterDelayMs")
    Settings.Load()
    if Settings.enterDelayMs != 200
        throw Error("Invalid configuration should use default")
    FileAppend("Enter delay checks passed", "*")
} finally {
    dialog.Close()
    if FileExist(path)
        FileDelete path
}
ExitApp 0
