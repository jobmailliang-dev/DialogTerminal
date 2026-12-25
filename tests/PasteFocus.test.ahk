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

OnError((err, *) => (FileAppend(err.Message Chr(10) err.Stack, "*"), ExitApp(1)))

class PasteFocusHost extends DialogTerminal {
    __New(returnWindow) {
        this.floatersHidden := false
        this.bar := {Refocus: (*) => WinActivate("ahk_id " returnWindow)}
    }
    PreviewFloater(*) {
    }
    FocusFloater(item, *) {
        WinActivate "ahk_id " item.hwnd
        WinWaitActive "ahk_id " item.hwnd, , 1
    }
}

Check(ok, message) {
    if !ok
        throw Error(message)
    FileAppend("PASS " message Chr(10), "*")
}

SwitchAfterSnapshot(state, otherWindow, otherEdit, *) {
    snapshot := DllCall("GetForegroundWindow", "ptr")
    state.calls++
    if state.calls = 1 {
        WinActivate "ahk_id " otherWindow
        WinWaitActive "ahk_id " otherWindow, , 1
        otherEdit.Focus()
    } else {
        state.clipboardReady := A_Clipboard = "focus-race-command"
    }
    return snapshot
}

RunChecks() {
    foreground := Win32.Fg(), clipboard := ClipboardAll(), winDelay := A_WinDelay
    fgMethod := Win32.GetOwnPropDesc("Fg")
    target := Gui("+ToolWindow", "Paste focus target")
    targetEdit := target.AddEdit("w250", "")
    other := Gui("+ToolWindow", "Paste focus other window")
    otherEdit := other.AddEdit("w250", "unchanged")
    try {
        target.Show("x30 y30"), other.Show("x330 y30")
        host := PasteFocusHost(other.Hwnd)
        A_Clipboard := "original clipboard"
        state := {calls: 0, clipboardReady: false}
        Win32.DefineProp("Fg", {Call: SwitchAfterSnapshot.Bind(state, other.Hwnd, otherEdit)})
        sent := host.SendToShell({hwnd: target.Hwnd}, "focus-race-command")
        Sleep 100
        Check(!sent, "focus change cancels send")
        Check(otherEdit.Value = "unchanged", "other window receives no pasted command")
        Check(targetEdit.Value = "", "cancelled send does not paste into target")
        Check(state.clipboardReady, "focus rechecked after preparing clipboard")
        Check(A_Clipboard = "original clipboard", "cancelled send restores clipboard")
        Check(!DialogTerminal.Sending && A_WinDelay = winDelay, "cancelled send restores guard and delay")

        Win32.DefineProp("Fg", fgMethod)
        Check(host.SendToShell({hwnd: target.Hwnd}, "normal paste"), "focused send succeeds")
        Sleep 100
        Check(InStr(targetEdit.Value, "normal paste"), "focused send pastes text")
        Check(A_Clipboard = "original clipboard", "successful send restores clipboard")
        Check(!DialogTerminal.Sending && A_WinDelay = winDelay, "successful send restores guard and delay")
    } finally {
        Win32.DefineProp("Fg", fgMethod)
        target.Destroy(), other.Destroy()
        A_Clipboard := clipboard
        if foreground && Win32.IsWindow(foreground)
            try WinActivate "ahk_id " foreground
    }
}
RunChecks()
ExitApp 0
