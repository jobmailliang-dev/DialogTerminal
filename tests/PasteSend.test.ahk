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
class PasteTestManager {
    nextId := 0
    NextBadgeId() => ++this.nextId
}
TestLog(text) {
    FileAppend(text Chr(10), A_ScriptDir "\PasteSend.test.log", "UTF-8")
}
Check(ok, message) {
    if !ok
        throw Error(message)
    TestLog "PASS " message
}
WaitFor(condition) {
    deadline := A_TickCount + 4000
    while !condition.Call() && A_TickCount < deadline
        Sleep 10
    Check(condition.Call(), "command executed")
}
InterruptSend(other, hwnd, state) {
    if !DialogTerminal.Sending || Win32.Fg() != hwnd || A_Clipboard != state.clipboard
        return
    SetTimer state.timer, 0
    other.Show("w220 h80")
    WinActivate "ahk_id " other.Hwnd
}
TryNestedSend(group, item, state) {
    if !DialogTerminal.Sending
        return
    SetTimer state.timer, 0
    state.called := true
    state.ok := group.SendToShell(item, "echo nested")
}
RunChecks() {
    Settings.Load()
    Config.DefaultSize := 200
    group := DialogTerminal(PasteTestManager())
    originalClipboard := ClipboardAll()
    temp := A_Temp "\DialogTerminalPaste-" A_TickCount
    DirCreate temp
    try {
        group.Start()
        item := group.NewFloater()
        Check(IsObject(item) && Win32.ClassName(item.hwnd) = "CASCADIA_HOSTING_WINDOW_CLASS", "uses configured Windows Terminal")
        SetTimer group.watchFn, 0
        group.pinned := true
        group.bar.Focus()
        A_Clipboard := "clipboard retained"
        output := temp "\中文-result.txt"
        cmd := 'echo paste-ok>"' output '"'
        winDelay := A_WinDelay
        started := A_TickCount
        Check(group.SendToShell(item, cmd), "clipboard send succeeds")
        elapsed := A_TickCount - started
        WaitFor(() => FileExist(output))
        Check(InStr(FileRead(output), "paste-ok"), "command text intact with Chinese output path")
        Check(A_Clipboard = "clipboard retained", "clipboard restored")
        Check(group.bar.IsForeground(), "focus returns to command bar")
        Check(!DialogTerminal.Sending, "sending guard released")
        Check(A_WinDelay = winDelay, "window delay restored")
        TestLog "SendToShell elapsed_ms=" elapsed

        output := temp "\second.txt"
        group.bar.SetText('echo second-ok>"' output '"')
        group.BarEnter()
        WaitFor(() => FileExist(output))
        Check(group.bar.GetText() = "", "normal Enter clears successfully sent text")

        output := temp "\third.txt"
        group.bar.SetText('echo third-ok>"' output '"')
        SetTimer (() => group.bar.SetText("next input")), -30
        group.BarEnter()
        WaitFor(() => FileExist(output))
        Check(group.bar.GetText() = "next input", "typing during a send survives cleanup")

        nested := {called: false, ok: true}
        nested.timer := TryNestedSend.Bind(group, item, nested)
        SetTimer nested.timer, 10
        output := temp "\fourth.txt"
        Check(group.SendToShell(item, 'echo fourth-ok>"' output '"'), "outer send succeeds")
        WaitFor(() => FileExist(output))
        Check(nested.called && !nested.ok, "overlapping send cannot replace clipboard")
        SetTimer nested.timer, 0
        Check(!DialogTerminal.Sending && A_Clipboard = "clipboard retained", "overlapping send preserves cleanup")

        other := Gui("+AlwaysOnTop +ToolWindow", "Paste send focus test")
        other.AddEdit("w200", "")
        state := {clipboard: "echo interrupted"}
        state.timer := InterruptSend.Bind(other, item.hwnd, state)
        SetTimer state.timer, 10
        Check(!group.SendToShell(item, "echo interrupted"), "focus loss cancels Enter")
        SetTimer state.timer, 0
        Check(group.bar.IsForeground() && !DialogTerminal.Sending, "interrupted send restores focus and guard")
        Check(A_WinDelay = winDelay, "interrupted send restores window delay")
        other.Destroy()
        Check(!group.SendToShell({hwnd: 0}, "echo missing"), "invalid terminal rejected")
        TestLog "All paste send checks passed."
    } finally {
        if IsSet(nested)
            SetTimer nested.timer, 0
        if IsSet(state)
            SetTimer state.timer, 0
        group.Shutdown()
        try A_Clipboard := originalClipboard
        if IsSet(other)
            try other.Destroy()
        DirDelete temp, true
    }
}
RunChecks()
ExitApp 0
