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
#Include ..\src\ToolState.ahk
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
    peer := Gui(peers.Length ? "+ToolWindow" : "+ToolWindow -Caption", "Terminal")
    peer.BackColor := "000000"
    peers.Push(peer)
    return {hwnd: peer.Hwnd, pid: 0, title: "Badge test", id: Terminals.NextId()}
}
WaitFor(condition, message) {
    deadline := A_TickCount + 3000
    while !condition.Call() && A_TickCount < deadline
        Sleep 10
    Check(condition.Call(), message)
}
BadgeAtCorner(item, shown := true) {
    if Win32.IsVisible(item.badge.hwnd) != shown || (shown && Win32.Iconic(item.badge.hwnd))
        return false
    if !shown
        return true
    WinGetClientPos &x, &y, &w, &h, "ahk_id " item.hwnd
    WinGetPos &bx, &by, &bw, &bh, "ahk_id " item.badge.hwnd
    WinGetPos &tx, &ty, &tw, &th, "ahk_id " item.badge.control.Hwnd
    above := item.hwnd
    while above && above != item.badge.hwnd
        above := DllCall("GetWindow", "ptr", above, "uint", 3, "ptr")
    return Abs(bx + bw - (x + w - item.badge.gap)) <= 1
        && Abs(by + bh - (y + h - item.badge.gap)) <= 1
        && bw = Min(item.badge.width, w - item.badge.gap * 2)
        && bh = Min(item.badge.height, h - item.badge.gap * 2)
        && tx = bx && ty = by && tw = bw && th = bh && above = item.badge.hwnd
}
CheckBadge(item, expected := "", shown := true) {
    Check(item.HasOwnProp("badge") && Win32.IsWindow(item.badge.hwnd), "terminal owns a live corner badge for " item.id)
    WaitFor(() => BadgeAtCorner(item, shown), "badge follows geometry and visibility without manual refresh")
    if expected != ""
        Check(item.badge.text = expected, "badge displays " expected)
    if shown {
        style := DllCall("GetWindowLongPtrW", "ptr", item.badge.hwnd, "int", -20, "ptr")
        Check((style & 0x08000020) = 0x08000020, "badge is click-through and does not activate")
        Check(!DllCall("GetWindow", "ptr", item.badge.hwnd, "uint", 4, "ptr"), "badge tracks the terminal without an HWND owner")
    }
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
        Check(group.titleHook && group.visibilityHook, "window geometry, title and visibility hooks are installed")
        Loop 3 {
            item := group.NewFloater()
            SetTimer group.watchFn, 0
            CheckBadge(item, String(item.id))
            WinMove 100, 100, 260, 240, "ahk_id " item.hwnd
            Sleep 150
            CheckBadge(item, String(item.id))
            Check(item.badge.width <= Round(32 * group.scale) && item.badge.height <= Round(24 * group.scale), "short badge text uses compact dimensions")
            Check(WinGetTitle("ahk_id " item.hwnd) = "Terminal(" item.id ")", "default number is appended to the application title")
        }
        active := Win32.Fg()
        for item in group.floaters
            DllCall("ShowWindow", "ptr", item.badge.hwnd, "int", 7) ; SW_SHOWMINNOACTIVE
        for item in group.floaters
            CheckBadge(item, String(item.id))
        Check(Win32.Fg() = active, "minimized badges recover without taking focus")
        DllCall("ShowWindow", "ptr", item.badge.hwnd, "int", 7)
        group.PlaceFloater(item)
        Check(!Win32.Iconic(item.badge.hwnd), "placement restores a minimized badge immediately")
        for item in group.floaters {
            group.FocusFloater(item)
            Sleep 100
            CheckBadge(item, String(item.id))
        }
        item := group.floaters[2]
        WinMove 180, 130, 340, 260, "ahk_id " item.hwnd
        CheckBadge(item, String(item.id))
        WinSetStyle "-0xC00000", "ahk_id " item.hwnd
        DllCall("SetWindowPos", "ptr", item.hwnd, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x37)
        CheckBadge(item, String(item.id))
        Win32.Move(item.hwnd, 230, 170)
        CheckBadge(item, String(item.id))
        WinSetStyle "+0xC00000", "ahk_id " item.hwnd
        DllCall("SetWindowPos", "ptr", item.hwnd, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x37)
        CheckBadge(item, String(item.id))
        WinHide "ahk_id " item.hwnd
        CheckBadge(item, String(item.id), false)
        WinShow "ahk_id " item.hwnd
        CheckBadge(item, String(item.id))
        group.PreviewFloater(item)
        CheckBadge(item, String(item.id))
        group.EndPreview()
        group.ApplyRename(item, "workstationaaaaaaaa")
        CheckBadge(item, "workstationaaaaaaaa")
        WinMove , , 150, 240, "ahk_id " item.hwnd
        CheckBadge(item, "workstationaaaaaaaa")
        Check(item.badge.currentW < item.badge.width, "long name fits within a narrow terminal")
        WinMove , , 340, 260, "ahk_id " item.hwnd
        CheckBadge(item, "workstationaaaaaaaa")
        group.ApplyRename(item, "中文Terminal")
        Check(WinGetTitle("ahk_id " item.hwnd) = "中文Terminal", "rename replaces the application title")
        Check(group.ItemLabel(item) = "中文Terminal" && group.FindFloater("中文Terminal") = item, "rename and named targeting stay in sync")
        Check(item.badge.width > Round(32 * group.scale), "badge width expands to fit a longer name")
        CheckBadge(item, "中文Terminal")
        group.PreviewFloater(item)
        group.bar.SetText("@中文Terminal echo hello")
        group.ApplyRename(item, "Worker")
        Check(WinGetTitle("ahk_id " item.hwnd) = "Worker" && item.tabs[1].title = "Badge test", "renaming again updates the window without changing tab identity")
        CheckBadge(item, "Worker")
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
        CheckBadge(item, "Worker")
        group.pinned := true
        WinMove 200, 150, 400, 300, "ahk_id " item.hwnd
        group.bar.Focus()
        group.WatchFloaters()
        Sleep 100
        CheckBadge(item)
        group.HideFloaters(false)
        CheckBadge(item, "Worker", false)
        group.ApplyRename(item, "日志")
        group.ShowFloaters()
        Check(WinGetTitle("ahk_id " item.hwnd) = "日志", "renaming a hidden terminal survives showing it again")
        CheckBadge(item, "日志")
        SetTimer group.watchFn, 0
        for item in group.floaters {
            WinMove 100, 100, 260, 240, "ahk_id " item.hwnd
            group.FocusFloater(item)
            Sleep 100
            CheckBadge(item, group.ItemLabel(item))
        }
    } finally {
        badgeWindows := []
        if group
            for item in group.floaters
                if item.HasOwnProp("badge")
                    badgeWindows.Push(item.badge.hwnd)
        if group
            group.Shutdown()
        for hwnd in badgeWindows
            Check(!Win32.IsWindow(hwnd), "shutdown destroys the badge window")
        if group
            Check(!group.titleHook && !group.visibilityHook && !group.titleCallback, "shutdown releases every window event hook")
        Terminals.DefineProp("Spawn", spawn)
        for peer in peers
            try peer.Destroy()
        if foreground && Win32.IsWindow(foreground)
            try WinActivate "ahk_id " foreground
    }
}
FileOpen(A_ScriptDir "\Badge.test.log", "w", "UTF-8").Close()
RunChecks()
TestLog("All badge checks passed.")
ExitApp 0

