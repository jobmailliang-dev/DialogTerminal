#Requires AutoHotkey v2.0
#SingleInstance Off
#Warn All, StdOut
#Include Completion.test.ahk

if A_Args.Length && A_Args[1] = "--hook" {
    Config.Name := A_Args[2]
    ClaudeState.RunHook()
}
RunAtStatusChecks()
ExitApp 0

EmitClaudeEvent(id, event, notification := "") {
    EnvSet "DT_TAB", id
    inputPath := A_Temp "\" Config.Name ".json"
    Write(inputPath, '{"hook_event_name":' ClaudeState.JsonStr(event) ',"notification_type":' ClaudeState.JsonStr(notification) '}')
    try {
        code := RunWait(A_ComSpec ' /D /C ""' A_AhkPath '" /ErrorStdOut "' A_ScriptFullPath '" --hook "' Config.Name '" < "' inputPath '""', , "Hide")
        Assert(code = 0, "existing hook accepts " event)
    } finally {
        FileDelete inputPath
    }
}

RunAtStatusChecks() {
    Write(A_ScriptDir "\AtStatus.test.log", "")
    Config.Name := "DialogTerminal-at-test-" DllCall("GetCurrentProcessId")
    previousTab := EnvGet("DT_TAB"), bar := 0
    try {
        bar := CommandBar(1)
        host := CompletionHost(bar)
        host.suggestItems := []
        host.target.tabs := [{id: 900001, bound: "claude", cmd: "claude", launched: true}]
        Loop 11
            host.floaters.Push({id: A_Index + 1, name: "", hwnd: bar.hwnd, tabs: []})
        bar.OnSuggestStatus(ObjBindMethod(host, "OnBarSuggestStatus"))
        bar.OnTextChange(ObjBindMethod(host, "OnBarChange"))
        bar.SetText("@")
        Assert(bar.suggestStatuses[1] = "", "no hook state stays blank")
        bar.UpdateSuggest(2)
        CommandBar.SM(bar.suggestLbHwnd, 0x0197, 2)
        top := CommandBar.SM(bar.suggestLbHwnd, 0x018E)
        preview := host.preview
        EmitClaudeEvent(900001, "UserPromptSubmit")
        Sleep 450
        Assert(bar.suggestStatuses[1] = host.OnMenuStatus(host.target, ["Claude", "claude"]), "at list shares Ctrl+P status source")
        Assert(InStr(bar.suggestStatuses[1], "执行中"), "open list receives running without typing")
        Assert(bar.SuggestIndex() = 2 && CommandBar.SM(bar.suggestLbHwnd, 0x018E) = top, "refresh keeps selection and scroll")
        Assert(bar.GetText() = "@" && host.preview = preview && bar.suggestStatuses[2] = "", "refresh preserves input, preview and other terminals")
        for event, expected in Map("Notification", "等待确认", "Stop", "已完成", "StopFailure", "失败") {
            EmitClaudeEvent(900001, event, "permission_prompt")
            bar.RefreshSuggestStatus()
            Assert(InStr(bar.suggestStatuses[1], expected), "at list updates " expected)
        }
        bar.SetText("@3")
        Assert(bar.suggestStatuses.Length = 1 && bar.suggestStatuses[1] = "", "filtered rows keep their own terminal status")
        bar.SetText("@")
        bar.UpdateSuggest(1)
        Assert(InStr(bar.suggestStatuses[1], "失败"), "reopened candidate loads latest status")
        host.BarEnter()
        Assert(bar.GetText() = "@1 " && !bar.SuggestActive(), "Enter inserts only terminal name")
        EmitClaudeEvent(900001, "Stop")
        bar.ShowSuggest(["1"], 1, "history")
        bar.RefreshSuggestStatus()
        Assert(bar.suggestStatuses.Length = 0, "history candidates have no terminal status")
        bar.HideSuggest()
        EmitClaudeEvent(900001, "SessionEnd")
        bar.SetText("@1")
        Assert(bar.suggestStatuses[1] = "", "session end clears the status like Ctrl+P")
        host.target.tabs[1].launched := false
        EmitClaudeEvent(900001, "UserPromptSubmit")
        bar.RefreshSuggestStatus()
        Assert(bar.suggestStatuses[1] = "", "inactive Claude ignores stale hook state")
        TestLog("All at status checks passed.")
    } catch as err {
        TestLog("FAIL " err.Message " at " err.File " line " err.Line)
        ExitApp 1
    } finally {
        if bar
            bar.Destroy()
        EnvSet "DT_TAB", previousTab
        dir := A_AppData "\" Config.Name
        if DirExist(dir)
            DirDelete dir, true
    }
}
