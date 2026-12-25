#Requires AutoHotkey v2.0
#SingleInstance Off
#Warn All, StdOut
#Include ..\src\Config.ahk
#Include ..\src\Win32.ahk
#Include ..\src\Badge.ahk
#Include ..\src\Proc.ahk
#Include ..\src\HostEnv.ahk
#Include ..\src\Tools.ahk
#Include ..\src\Settings.ahk
#Include ..\src\ClaudeState.ahk
#Include ..\src\SettingsDialog.ahk
#Include ..\src\Terminals.ahk
#Include ..\src\Layout.ahk
#Include ..\src\ScrollPanel.ahk
#Include ..\src\ClinkHistory.ahk
#Include ..\src\BarCompletion.ahk
#Include ..\src\CommandBar.ahk
#Include ..\src\ToolMenu.ahk
#Include ..\src\Tray.ahk
#Include ..\src\DialogTerminal.ahk
#Include ..\src\DesktopManager.ahk

OnError((err, *) => (FileAppend(err.Message "`n" err.Stack, "*", "UTF-8"), ExitApp(1)))
if A_Args.Length && A_Args[1] = "--peer" {
    peer := Gui(, "Desktop identity test terminal")
    peer.OnEvent("Close", (*) => ExitApp())
    peer.Show("NoActivate w200 h100")
    SetTimer (*) => ExitApp(), -60000
    return
}

class IdentityManager extends DesktopManager {
    ReloadHotkeys(*) {
    }
}

Check(ok, message) {
    if !ok
        throw Error(message)
    FileAppend "PASS " message "`n", "*", "UTF-8"
}

SpawnPeer(*) {
    Run '"' A_AhkPath '" /ErrorStdOut "' A_ScriptFullPath '" --peer', , , &pid
    hwnd := WinWait("ahk_pid " pid, , 3)
    if !hwnd
        throw Error("Test terminal did not start")
    DllCall("ShowWindow", "ptr", hwnd, "int", 0)
    return {hwnd: hwnd, pid: pid, title: "Desktop identity", id: Terminals.NextId()}
}

WaitForClosedFloaters(group) {
    deadline := A_TickCount + 3000
    while group.floaters.Length && A_TickCount < deadline
        Sleep 10
    if group.floaters.Length
        throw Error("Closed terminal windows were not removed")
}

SwitchDesktop(service, desktop, manager) {
    ComCall(9, service.manager, "ptr", desktop.Ptr)
    deadline := A_TickCount + 2000, id := Win32.DesktopId(desktop)
    while Win32.DesktopId(Win32.CurrentDesktop()) != id && A_TickCount < deadline
        Sleep 10
    if Win32.DesktopId(Win32.CurrentDesktop()) != id
        throw Error("Test desktop did not switch")
    manager.RefreshDesktop()
}

RunChecks() {
    manager := 0, foreground := Win32.Fg()
    service := Win32.DesktopService(), originalDesktop := Win32.CurrentDesktop()
    settingsPath := Settings.GetOwnPropDesc("Path"), spawn := Terminals.GetOwnPropDesc("Spawn")
    testIni := A_Temp "\DesktopIdentity-" DllCall("GetCurrentProcessId") ".ini"
    Settings.DefineProp("Path", {Call: (*) => testIni})
    Terminals.DefineProp("Spawn", {Call: SpawnPeer})
    try {
        Settings.Load()
        Settings.Save(Map(), , true)
        created := 0
        ComCall(11, service.manager, "ptr*", &created)
        otherDesktop := ComValue(13, created, 1)
        manager := IdentityManager()
        manager.OpenFloater()
        first := manager.CurrentGroup(), a := first.floaters[1]
        first.ApplyRename(a, "中文窗口")
        first.HideFloaters(false)
        SwitchDesktop(service, otherDesktop, manager)
        SwitchDesktop(service, originalDesktop, manager)
        Check(first.floatersHidden, "returning to a desktop preserves manual hiding")
        first.ShowFloaters()
        first.TogglePin()
        fgMethod := Win32.GetOwnPropDesc("Fg"), minimize := Win32.GetOwnPropDesc("MinimizeUnderDesktop")
        try {
            Win32.DefineProp("Fg", {Call: (*) => 0})
            Win32.DefineProp("MinimizeUnderDesktop", {Call: (*) => 0})
            first.WatchFloaters()
            Check(!first.floatersHidden, "pinned floaters remain shown after losing focus")
            first.TogglePin(), first.WatchFloaters()
            Check(first.floatersHidden && !first.autoHidden, "unpinning restores focus loss hiding")
        } finally {
            Win32.DefineProp("Fg", fgMethod)
            Win32.DefineProp("MinimizeUnderDesktop", minimize)
        }
        first.ShowFloaters(), first.TogglePin()
        SwitchDesktop(service, otherDesktop, manager)
        first.WatchFloaters()
        Check(first.floatersHidden && first.autoHidden, "desktop changes hide even pinned floaters automatically")
        SwitchDesktop(service, originalDesktop, manager)
        Check(!first.floatersHidden && !first.autoHidden, "returning restores automatically hidden floaters")
        first.HideFloaters(false, true)
        first.HideFloaters(false)
        Check(!first.autoHidden, "explicit hiding cancels pending automatic restoration")
        first.pinned := false
        SwitchDesktop(service, otherDesktop, manager)
        manager.OpenFloater()
        second := manager.CurrentGroup(), b := second.floaters[1]
        manager.HotkeyAction("AddFloater")
        c := second.floaters[2]
        Check(first != second && a.id = 1 && b.id = 2 && c.id = 3, "separated desktops share continuous badge numbers")
        Check(first.ItemLabel(a) = "中文窗口" && second.ItemLabel(b) = "2" && second.ItemLabel(c) = "3", "global labels survive without badge UI")
        Check(second.ValidateName(b, "中文窗口") != "", "hidden terminals on another desktop reserve Chinese names")
        Check(first.ValidateName(a, "中文窗口") = "", "renaming a terminal to its own name is allowed")
        first.ApplyRename(a, "Worker")
        Check(second.ValidateName(b, "wOrKeR") != "", "cross desktop names are case insensitive")
        Check(second.ValidateName(b, "中文窗口") = "", "renaming releases the old name")
        second.ApplyRename(b, "中文窗口")
        Check(!second.FindFloater("Worker") && first.FindFloater("Worker") = a, "command targets remain local to each desktop")

        manager.HotkeyAction("CloseAll")
        WaitForClosedFloaters(second)
        Check(Win32.IsWindow(a.hwnd) && !second.floaters.Length, "close all only closes the current desktop group")
        manager.OpenFloater()
        d := second.floaters[1]
        Check(d.id = 4, "closing one group does not reset global numbering")
        first.CloseFloater(a)
        WaitForClosedFloaters(first)
        Check(second.ValidateName(d, "worker") = "", "closing a terminal releases its name")
        manager.HotkeyAction("AddFloater")
        e := second.floaters[2]
        Check(e.id = 5, "closing another group still preserves the sequence")

        second.HideFloaters(false)
        SwitchDesktop(service, originalDesktop, manager)
        manager.OpenFloater()
        f := manager.CurrentGroup().floaters[1]
        Check(f.id = 6, "reusing an empty desktop group continues the global sequence")
        second.ApplyRename(d, "External")
        Win32.Close(d.hwnd)
        deadline := A_TickCount + 2000
        while Win32.IsWindow(d.hwnd) && A_TickCount < deadline
            Sleep 10
        Check(!Win32.IsWindow(d.hwnd) && first.ValidateName(f, "external") = "", "externally closed windows release names without pruning")
        manager.HotkeyAction("AddFloater")
        Check(first.floaters[2].id = 7, "stale closed windows do not reset numbering while others survive")

        Settings.Save(Map(), , false)
        manager.ApplySettings()
        manager.HotkeyAction("AddFloater")
        Check(first.floaters[3].id = 8 && first.ValidateName(f, "中文窗口") = "", "mode changes preserve numbering and ignore closed names")
        second.ApplyRename(e, "Hidden")
        Check(first.ValidateName(f, "hidden") != "", "mode changes retain names in inactive desktop groups")
        second.CloseFloaters()
        WaitForClosedFloaters(second)
        manager.HotkeyAction("CloseAll")
        WaitForClosedFloaters(first)
        manager.OpenFloater()
        Check(first.floaters[1].id = 1, "numbering restarts only after every desktop group closes")
        SetTimer first.watchFn, 0
        lastHwnd := first.floaters[1].hwnd
        Win32.Close(lastHwnd)
        deadline := A_TickCount + 2000
        while Win32.IsWindow(lastHwnd) && A_TickCount < deadline
            Sleep 10
        Check(!Win32.IsWindow(lastHwnd), "the last window really closed externally")
        manager.OpenFloater()
        Check(first.floaters.Length = 1 && first.floaters[1].id = 1, "external closure of the last window also resets numbering")
    } finally {
        if IsObject(manager)
            manager.Shutdown()
        ComCall(9, service.manager, "ptr", originalDesktop.Ptr)
        if IsSet(otherDesktop)
            ComCall(13, service.manager, "ptr", otherDesktop.Ptr, "ptr", originalDesktop.Ptr)
        Settings.DefineProp("Path", settingsPath)
        Terminals.DefineProp("Spawn", spawn)
        if FileExist(testIni)
            FileDelete testIni
        if foreground && Win32.IsWindow(foreground)
            try WinActivate "ahk_id " foreground
    }
}

RunChecks()
ExitApp 0
