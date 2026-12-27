#Requires AutoHotkey v2.0
#SingleInstance Off
#Include Completion.test.ahk
#Include ..\src\SettingsDialog.ahk
#Include ..\src\Tray.ahk
#Include ..\src\DesktopManager.ahk

WaitIcon(name) {
    deadline := A_TickCount + 2000
    while !InStr(A_IconFile, "\" name) && A_TickCount < deadline
        Sleep 20
    Assert(InStr(A_IconFile, "\" name), "expected " name ", got " A_IconFile)
}

ClickTray(group, shown) {
    ; Send one left click to this test's tray callback.
    for event in [0x201, 0x202]
        PostMessage 0x404, 0, event, , A_ScriptHwnd
    deadline := A_TickCount + 2000
    while group.FloaterShown() != shown && A_TickCount < deadline
        Sleep 20
    Assert(group.FloaterShown() = shown, "single click " (shown ? "shows" : "hides") " the floater")
}

RunTrayTest() {
    ToolState.Root := A_Temp "\DT-tray-" DllCall("GetCurrentProcessId")
    DirCreate ToolState.StateDir()
    manager := DesktopManager(), peer := Gui(), group := manager.CurrentGroup(true)
    try {
        SplitPath A_ScriptDir, , &root
        manager.tray.InitIcons(root)
        WaitIcon("tray.ico")
        first := {id: 1, pid: 0, launched: true, cmd: "claude", bound: "claude"}
        second := {id: 2, pid: 0, launched: true, cmd: "codex", bound: "codex"}
        group.floaters := [{hwnd: peer.Hwnd, tabs: [first, second]}], group.floatersHidden := true
        Write(ToolState.StateDir() "\1.state", "error")
        group.bar.RefreshStatusLight()
        Assert(!manager.tray.blinkFn, "errors alone do not blink")
        Write(ToolState.StateDir() "\2.state", "done")
        WaitIcon("tray-done.ico")
        Assert(group.bar.statusState = "error", "hidden bar keeps the higher priority status")
        manager.tray.Build()
        WaitIcon("tray.ico")
        WaitIcon("tray-done.ico")
        Write(ToolState.StateDir() "\1.state", "done")
        ToolState.ClearDone(second)
        group.bar.RefreshStatusLight()
        Assert(manager.tray.blinkFn, "another unread task keeps blinking")
        manager.groups.Push({hasDone: true})
        ToolState.ClearDone(first)
        group.bar.RefreshStatusLight()
        manager.groups.Pop()
        Assert(manager.tray.blinkFn, "unread tasks on another desktop keep blinking")
        manager.tray.RefreshBadge()
        Assert(!manager.tray.blinkFn && InStr(A_IconFile, "\tray.ico"), "last acknowledgement restores the original icon")
        Write(ToolState.StateDir() "\2.state", "done")
        WaitIcon("tray-done.ico")
        peer.Destroy()
        WaitIcon("tray.ico")
        Assert(!manager.tray.blinkFn, "closing the last window stops the timer")
        group.floaters := [], peer := Gui("+ToolWindow", "Tray click test")
        Terminals.DefineProp("Spawn", {Call: (*) => {hwnd: peer.Hwnd, pid: 0, title: "Tray click test", id: 3}})
        ClickTray(group, true)
        ClickTray(group, false)
        ClickTray(group, true)
        Assert(group.floaters.Length = 1 && Win32.IsVisible(peer.Hwnd), "the same window is restored")
    } finally {
        group.floaters := []
        manager.Shutdown()
        DirDelete ToolState.Root, true
    }
}

OnError((err, *) => (TestLog("FAIL " err.Message " " err.Stack), ExitApp(1)))
RunTrayTest()
ExitApp 0
