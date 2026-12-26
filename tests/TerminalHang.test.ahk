#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
#Include Completion.test.ahk

OnError((err, *) => (TestLog("FAIL " err.Message Chr(10) err.Stack), ExitApp(1)))
if A_Args.Length {
    peer := Gui("+AlwaysOnTop", "Test terminal")
    peer.OnEvent("Close", (*) => ExitApp())
    OnMessage(0x8001, (*) => (DllCall("ReplyMessage", "ptr", 1), DllCall("Sleep", "uint", 2500), 0))
    peer.Show("NA x50 y50 w240 h180")
    SetTimer (*) => ExitApp(), -8000
    return
}

RunHangTest() {
    ToolState.Root := A_Temp "\DT-hang-" DllCall("GetCurrentProcessId")
    fg := Win32.Fg(), group := DialogTerminal(0)
    group.Start()
    try {
        Run '"' A_AhkPath '" /ErrorStdOut "' A_ScriptFullPath '" --peer', , , &pid
        hwnd := WinWait("ahk_pid " pid, , 3)
        Assert(hwnd, "independent test terminal started")
        item := {hwnd: hwnd, x: 50, y: 50, w: 240, h: 180, id: 1, name: "", baseTitle: "Test", tabs: [], preview: 0}
        DetectHiddenWindows true
        group.floaters := [item], item.badge := TerminalBadge(hwnd, "1", 1)
        DetectHiddenWindows false
        group.bar.Show(), group.menu.Show(item, [["cmd", ""]], 1)
        for win in [group.bar.hwnd, item.badge.hwnd, group.menu.gui.Hwnd]
            Assert(!DllCall("GetWindow", "ptr", win, "uint", 4, "ptr"), "no terminal HWND owner")
        group.menu.Close(false)
        Assert(SendMessage(0x8001, 0, 0, , "ahk_id " hwnd, , , , 500), "peer stopped pumping messages")
        blockedAt := A_TickCount
        group.SyncWindowTitle(item), group.RaiseFloater(item), group.PlaceFloater(item)
        query := TabQuery(hwnd)
        group.bar.SetText("draft"), group.HideFloaters(false)
        Assert(group.bar.GetText() = "draft" && A_TickCount - blockedAt < 500, "title sync, editing and hide stay responsive")
        while query.Pending()
            Sleep 15
        Assert(query.Result() = "" && A_TickCount - blockedAt < 1300, "blocked tab lookup returns without waiting for peer recovery")
        Assert(Win32.IsVisible(hwnd) && !Win32.IsVisible(item.badge.hwnd), "local UI hides before terminal recovery")
    } finally {
        group.Shutdown()
        if IsSet(pid)
            ProcessWaitClose pid, 4
        if fg && Win32.IsWindow(fg)
            try WinActivate "ahk_id " fg
    }
}
RunHangTest()
ExitApp 0
