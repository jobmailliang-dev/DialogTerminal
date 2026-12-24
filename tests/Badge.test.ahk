#Requires AutoHotkey v2.0
#SingleInstance Off
#Warn All, StdOut
#Include ..\src\Config.ahk
#Include ..\src\Win32.ahk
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
#Include ..\src\DialogTerminal.ahk

OnError((err, *) => (TestLog(err.Message Chr(10) err.Stack), ExitApp(1)))
class BadgeTestManager {
    nextId := 0
    NextBadgeId() => ++this.nextId
    NameInUse(*) => false
}
TestLog(text) {
    FileAppend(text Chr(10), A_ScriptDir "\Badge.test.log", "UTF-8")
}
Check(ok, message) {
    if !ok
        throw Error(message)
    TestLog "PASS " message
}
SpawnBadgePeer(peers, *) {
    peer := Gui("+ToolWindow", "Terminal")
    peer.BackColor := "000000"
    peers.Push(peer)
    return {hwnd: peer.Hwnd, pid: 0, title: "Badge test", id: Terminals.NextId()}
}
CheckBadge(item) {
    Check(!item.HasOwnProp("badge"), "terminal has no badge component for " item.id)
    DetectHiddenWindows true
    Check(!WinExist(Config.Name "Badge ahk_pid " DllCall("GetCurrentProcessId")), "no visible or hidden badge window exists")
    DetectHiddenWindows false
}
RunChecks() {
    peers := [], group := 0, foreground := Win32.Fg()
    spawn := Terminals.GetOwnPropDesc("Spawn")
    Terminals.DefineProp("Spawn", {Call: SpawnBadgePeer.Bind(peers)})
    try {
        Settings.Load()
        Config.DefaultSize := 200
        group := DialogTerminal(BadgeTestManager())
        group.Start()
        Check(group.titleHook != 0, "window title change hook is installed")
        Loop 3 {
            item := group.NewFloater()
            SetTimer group.watchFn, 0
            WinMove 100, 100, 260, 240, "ahk_id " item.hwnd
            Sleep 150
            CheckBadge(item)
            Check(WinGetTitle("ahk_id " item.hwnd) = "Terminal(" item.id ")", "default number is appended to the application title")
        }
        for item in group.floaters {
            group.FocusFloater(item)
            Sleep 100
            CheckBadge(item)
        }
        item := group.floaters[2]
        group.PreviewFloater(item)
        CheckBadge(item)
        group.EndPreview()
        group.ApplyRename(item, "中文Terminal")
        Check(WinGetTitle("ahk_id " item.hwnd) = "中文Terminal", "rename replaces the application title")
        Check(group.ItemLabel(item) = "中文Terminal" && group.FindFloater("中文Terminal") = item, "rename and named targeting work without badges")
        group.PreviewFloater(item)
        group.bar.SetText("@中文Terminal echo hello")
        group.ApplyRename(item, "Worker")
        Check(WinGetTitle("ahk_id " item.hwnd) = "Worker" && item.tabs[1].title = "Badge test", "renaming again updates the window without changing tab identity")
        WinSetTitle "Overwritten by terminal", "ahk_id " item.hwnd
        deadline := A_TickCount + 1500
        while WinGetTitle("ahk_id " item.hwnd) != "Worker" && A_TickCount < deadline
            Sleep 20
        Check(WinGetTitle("ahk_id " item.hwnd) = "Worker", "title change events restore the custom window name")
        WinSetTitle "Unrelated window", "ahk_id " group.bar.hwnd
        Sleep 100
        Check(WinGetTitle("ahk_id " group.bar.hwnd) = "Unrelated window", "unmanaged window titles are untouched")
        Check(group.bar.GetText() = "@Worker echo hello" && group.ParseTokenCommand(group.bar.GetText()).item = item, "renaming updates the current command target")
        group.EndPreview()
        Sleep 100
        CheckBadge(item)
        group.pinned := true
        WinMove 200, 150, 400, 300, "ahk_id " item.hwnd
        group.bar.Focus()
        group.WatchFloaters()
        Sleep 100
        CheckBadge(item)
        group.HideFloaters(false)
        group.ApplyRename(item, "日志")
        group.ShowFloaters()
        Check(WinGetTitle("ahk_id " item.hwnd) = "日志", "renaming a hidden terminal survives showing it again")
        SetTimer group.watchFn, 0
        for item in group.floaters {
            WinMove 100, 100, 260, 240, "ahk_id " item.hwnd
            group.FocusFloater(item)
            Sleep 100
            CheckBadge(item)
        }
    } finally {
        if group
            group.Shutdown()
        if group
            Check(!group.titleHook && !group.titleCallback, "shutdown releases the window title hook")
        Terminals.DefineProp("Spawn", spawn)
        for peer in peers
            try peer.Destroy()
        if foreground && Win32.IsWindow(foreground)
            try WinActivate "ahk_id " foreground
    }
}
RunChecks()
ExitApp 0

