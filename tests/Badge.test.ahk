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
#Include ..\src\Badge.ahk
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
    peer := Gui("+ToolWindow", "Badge test terminal")
    peer.BackColor := "000000"
    peers.Push(peer)
    return {hwnd: peer.Hwnd, pid: 0, title: "Badge test", id: Terminals.NextId()}
}
CheckBadge(item) {
    overlay := item.badge, hwnd := overlay.Alive()
    Check(Win32.IsVisible(hwnd), "badge visible for " item.id)
    Check(overlay.label.Value = (item.name != "" ? item.name : String(item.id)), "badge text for " item.id)
    rc := Buffer(16), pt := Buffer(8, 0)
    DllCall("GetClientRect", "ptr", item.hwnd, "ptr", rc)
    DllCall("ClientToScreen", "ptr", item.hwnd, "ptr", pt)
    actual := Buffer(16)
    DllCall("GetWindowRect", "ptr", hwnd, "ptr", actual)
    Check(NumGet(actual, 0, "int") = NumGet(pt, 0, "int") + NumGet(rc, 8, "int") - overlay.w
        && NumGet(actual, 4, "int") = NumGet(pt, 4, "int") + NumGet(rc, 12, "int") - overlay.h, "badge follows client corner for " item.id)
    first := 0
    for win in WinGetList() {
        if win = hwnd || win = item.hwnd {
            first := win
            break
        }
    }
    Check(first = hwnd, "badge above terminal for " item.id)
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
        Loop 3 {
            item := group.NewFloater()
            SetTimer group.watchFn, 0
            WinMove 100, 100, 260, 240, "ahk_id " item.hwnd
            group.SyncBadge(item)
            Sleep 150
            CheckBadge(item)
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
        Sleep 100
        CheckBadge(item)
        group.pinned := true
        WinMove 200, 150, 400, 300, "ahk_id " item.hwnd
        group.bar.Focus()
        group.WatchFloaters()
        Sleep 100
        CheckBadge(item)
        group.HideFloaters(false)
        group.ShowFloaters()
        SetTimer group.watchFn, 0
        for item in group.floaters {
            WinMove 100, 100, 260, 240, "ahk_id " item.hwnd
            group.FocusFloater(item)
            group.SyncBadge(item)
            Sleep 100
            CheckBadge(item)
        }
    } finally {
        if group
            group.Shutdown()
        Terminals.DefineProp("Spawn", spawn)
        for peer in peers
            try peer.Destroy()
        if foreground && Win32.IsWindow(foreground)
            try WinActivate "ahk_id " foreground
    }
}
RunChecks()
ExitApp 0
