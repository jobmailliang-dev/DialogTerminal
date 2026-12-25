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

class ResetTestManager {
    nextId := 0
    NextBadgeId() => ++this.nextId
}

class ResetTestGroup extends DialogTerminal {
    answer := "No"
    ConfirmRestoreLayout() => this.answer
}

Check(ok, message) {
    if !ok
        throw Error(message)
    TestLog "PASS " message
}

TestLog(text) {
    try FileAppend(text "`n", A_ScriptDir "\ResetLayout.test.log", "UTF-8")
    try FileAppend(text "`n", "*", "UTF-8")
}

SpawnPeer(peers, *) {
    peer := Gui("+ToolWindow", "Reset layout test terminal")
    peers[peer.Hwnd] := peer
    peer.Show()
    return {hwnd: peer.Hwnd, pid: 0, title: "Reset layout test", id: Terminals.NextId()}
}

FocusBar(group) {
    deadline := A_TickCount + 3000
    while A_TickCount < deadline {
        group.bar.Show(), group.bar.Focus()
        if group.BarActive()
            return true
        Sleep 100
    }
    return false
}

RunChecks() {
    foreground := Win32.Fg(), peers := Map(), group := 0
    spawn := Terminals.GetOwnPropDesc("Spawn")
    Terminals.DefineProp("Spawn", {Call: SpawnPeer.Bind(peers)})
    try {
        Settings.Load()
        group := ResetTestGroup(ResetTestManager())
        group.Start()
        item := group.NewFloater()
        SetTimer group.watchFn, 0
        Check(group.floaters.Length = 1 && group.IsFloater(item.hwnd), "the test terminal is managed")

        group.bar.SetText("@1 echo draft")
        Sleep 100
        Check(group.previewId = item.id, "the draft previews its target terminal")
        Check(FocusBar(group), "the command bar holds the focus while a draft is typed")

        group.ResetLayout()
        Sleep 100
        Check(group.bar.GetText() = "@1 echo draft", "a single layout press keeps the command bar draft")
        Check(!item.preview && !group.previewId, "the layout releases the preview pin")

        group.ResetLayout()
        Check(group.bar.GetText() = "@1 echo draft", "cancelling the reset prompt keeps the command bar draft")
        Check(group.BarActive(), "cancelling the reset prompt returns the focus to the command bar")

        WinMove 320, 240, 300, 200, "ahk_id " item.hwnd
        Sleep 150
        group.answer := "Yes"
        group.ResetLayout()
        group.ResetLayout()
        Sleep 150
        Check(group.bar.GetText() = "@1 echo draft", "confirming the reset keeps the command bar draft")
        Check(item.w = Round(Config.DefaultSize * group.scale) && item.h = Round(Config.DefaultSize * group.scale)
            , "confirming the reset restores the default size")
    } finally {
        if group
            group.Shutdown()
        Terminals.DefineProp("Spawn", spawn)
        for hwnd, peer in peers
            try peer.Destroy()
        if foreground && Win32.IsWindow(foreground)
            try WinActivate "ahk_id " foreground
    }
}

RunChecks()
ExitApp 0
