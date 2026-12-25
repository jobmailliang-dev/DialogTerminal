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
#Include ..\src\DialogTerminal.ahk

OnError((err, *) => (TestLog(err.Message "`n" err.Stack), ExitApp(1)))

class CloseTestManager {
    nextId := 0
    NextBadgeId() => ++this.nextId
}

Check(ok, message) {
    if !ok
        throw Error(message)
    TestLog "PASS " message
}

TestLog(text) {
    try FileAppend(text "`n", A_ScriptDir "\CloseFloaters.test.log", "UTF-8")
    try FileAppend(text "`n", "*", "UTF-8")
}

WaitFor(condition) {
    deadline := A_TickCount + 3000
    while !condition.Call() && A_TickCount < deadline
        Sleep 10
    if !condition.Call()
        throw Error("Timed out waiting for window closure processing")
}

ClosePeer(state, *) {
    state.requests++
    if state.accept
        state.gui.Destroy()
    return true
}

SpawnPeer(peers, *) {
    peer := Gui("+ToolWindow", "Close lifecycle test terminal")
    state := {gui: peer, requests: 0, accept: false}
    peers[peer.Hwnd] := state
    peer.OnEvent("Close", ClosePeer.Bind(state))
    return {hwnd: peer.Hwnd, pid: 0, title: "Close lifecycle test", id: Terminals.NextId()}
}

RunChecks() {
    foreground := Win32.Fg(), peers := Map(), group := 0
    spawn := Terminals.GetOwnPropDesc("Spawn")
    Terminals.DefineProp("Spawn", {Call: SpawnPeer.Bind(peers)})
    try {
        Settings.Load()
        group := DialogTerminal(CloseTestManager())
        group.Start()
        control := group.NewFloater(), target := group.NewFloater()
        SetTimer group.watchFn, 0
        group.previewId := target.id, target.preview := 1
        group.CloseFloater(target)
        WaitFor(() => peers[target.hwnd].requests = 1)
        Check(group.floaters.Length = 2 && group.IsFloater(target.hwnd), "cancelled single closure keeps the terminal managed")
        Check(group.lastFloater = target && group.previewId = target.id, "cancelled closure preserves focus and preview state")
        group.CloseFloater(target)
        WaitFor(() => peers[target.hwnd].requests = 2)
        Check(group.floaters.Length = 2, "a cancelled terminal can receive another close request")

        group.HideFloaters(false)
        Check(!Win32.IsVisible(target.hwnd) && !Win32.IsVisible(control.hwnd), "cancelled terminals still hide with their group")
        group.ShowFloaters()
        SetTimer group.watchFn, 0
        Check(Win32.IsVisible(target.hwnd), "cancelled terminals show again")
        WinMove -5000, -5000, , , "ahk_id " target.hwnd
        group.SmartLayout()
        WinGetPos &x, &y, , , "ahk_id " target.hwnd
        Check(x = target.x && y = target.y && x > -5000, "cancelled terminals still participate in layout")

        peers[target.hwnd].accept := true
        group.previewId := target.id, target.preview := 1
        group.CloseFloater(target)
        WaitFor(() => group.floaters.Length = 1)
        Check(!Win32.IsWindow(target.hwnd) && !group.previewId, "confirmed closure removes the destroyed terminal and clears its state")
        Check(group.floaters[1] = control, "single closure retains the other terminal")

        survivor := group.NewFloater()
        SetTimer group.watchFn, 0
        windowHook := group.titleHook, visibilityHook := group.visibilityHook, windowCallback := group.titleCallback
        peers[control.hwnd].accept := true
        group.CloseFloaters()
        WaitFor(() => group.floaters.Length = 1 && peers[survivor.hwnd].requests = 1)
        Check(group.floaters[1] = survivor, "mixed batch closure retains the cancelled terminal")
        Check(!Win32.IsWindow(control.hwnd), "mixed batch closure cleans the accepted terminal")
        Check(group.titleHook = windowHook && group.visibilityHook = visibilityHook && group.titleCallback = windowCallback, "recreating group UI preserves its window event hooks")

        group.HideFloaters(false)
        peers[survivor.hwnd].accept := true
        group.CloseFloater(survivor)
        WaitFor(() => !group.floaters.Length)
        Check(!Win32.IsWindow(survivor.hwnd), "closure is detected while the group is hidden")
        Check(!Win32.IsVisible(group.bar.hwnd) && group.scroll.pos = 0, "closing the last terminal clears the group UI")

        first := group.NewFloater(), second := group.NewFloater()
        SetTimer group.watchFn, 0
        peers[first.hwnd].accept := true, peers[second.hwnd].accept := true
        group.CloseFloaters()
        WaitFor(() => !group.floaters.Length)
        Check(!Win32.IsWindow(first.hwnd) && !Win32.IsWindow(second.hwnd), "accepted batch closure removes every terminal")

        remaining := group.NewFloater()
        SetTimer group.watchFn, 0
        group.CloseFloaters()
        WaitFor(() => peers[remaining.hwnd].requests = 1)
        barHwnd := group.bar.hwnd
        group.Shutdown()
        Sleep Config.WatchInterval * 3
        Check(Win32.IsWindow(remaining.hwnd) && !Win32.IsWindow(barHwnd), "shutdown releases controller UI while a terminal declines closure")
        group := 0
    } finally {
        if group
            group.Shutdown()
        Terminals.DefineProp("Spawn", spawn)
        for hwnd, state in peers
            try state.gui.Destroy()
        if foreground && Win32.IsWindow(foreground)
            try WinActivate "ahk_id " foreground
    }
}

RunChecks()
ExitApp 0
