#Requires AutoHotkey v2.0
#SingleInstance Off
#Include Completion.test.ahk

StartHook(id, event, fields := "") {
    EnvSet "DT_TAB", id
    child := ComObject("WScript.Shell").Exec(ToolState.Hook)
    child.StdIn.Write('{"hook_event_name":"' event '"' fields '}')
    child.StdIn.Close()
    return child
}

EmitHook(id, event, fields := "") => WaitHook(StartHook(id, event, fields))

WaitHook(child) {
    deadline := A_TickCount + 3000
    while !child.Status && A_TickCount < deadline
        Sleep 10
    if !child.Status || child.ExitCode || child.StdOut.ReadAll() != ""
        throw Error("Hook process failed")
}

CheckDisplay(group, state, label) {
    expected := state = "idle" ? [] : [{name: "Codex", state: state}]
    deadline := A_TickCount + 2000
    while A_TickCount < deadline {
        if group.menu.states[3].text = label && group.bar.statusState = state
            && CommandBar.SameBadges(group.bar.suggestStatuses[1], expected) {
            Assert(group.menu.states[3].bound, "Codex menu, status light and @ list: " state)
            return
        }
        Sleep 25
    }
    throw Error(Format("Expected {}, got file={}, menu={}, light={}, badges={}", state, ToolState.Read(2), group.menu.states[3].text, group.bar.statusState, group.bar.suggestStatuses[1].Length))
}

CheckPair(group, first, second, top) {
    expected := [{name: "Claude", state: first}, {name: "Codex", state: second}]
    deadline := A_TickCount + 2000
    while A_TickCount < deadline {
        if CommandBar.SameBadges(group.bar.suggestStatuses[1], expected) && group.bar.statusState = top
            && group.menu.states[2].text = CommandBar.StatusMeta(first).text && group.menu.states[3].text = CommandBar.StatusMeta(second).text {
            Assert(true, "independent badges: Claude " first ", Codex " second)
            return
        }
        Sleep 25
    }
    throw Error("Expected Claude " first " and Codex " second)
}

RunStatusTest() {
    ToolState.Root := A_Temp "\DT 状态 '" A_TickCount "-" DllCall("GetCurrentProcessId")
    peer := Gui("+ToolWindow"), group := DialogTerminal(0), fg := Win32.Fg()
    originals := Map(), previousCheck := HostEnv.GetOwnPropDesc("HasCommand")
    for method in ["Fg", "ClassName"]
        originals[method] := Win32.GetOwnPropDesc(method)
    try {
        ToolState.Init()
        claudeExec := '"command":' ToolState.JsonStr(A_AhkPath) ',"args":["/script","/ErrorStdOut",'
            . (A_IsCompiled ? '"*TOOLHOOK",' ToolState.JsonStr(ToolState.StateDir()) : ToolState.JsonStr(ToolState.HookPath())) ']'
        StrReplace(FileRead(ToolState.SettingsPath(), "UTF-8"), claudeExec, , true, &hookCount)
        Assert(hookCount = 6, "All Claude hooks pass AHK switches without a shell")
        Write(ToolState.StateDir() "\99.state", "running")
        if !A_IsCompiled
            FileDelete ToolState.HookPath()
        Write(ToolState.SettingsPath(), "{}")
        FileDelete ToolState.ExtensionPath()
        FileDelete ToolState.OpenCodeDir() "\opencode.json"
        Assert(InStr(ToolState.Command("claude", ""), "--settings") && InStr(FileRead(ToolState.SettingsPath(), "UTF-8"), claudeExec)
            && InStr(ToolState.Command("opencode", ""), "OPENCODE_CONFIG") && ToolState.Read(99) = "running", "repair preserves other tabs")
        FileDelete ToolState.SettingsPath()
        DirCreate ToolState.SettingsPath()
        Assert(ToolState.Command("claude", "--resume") = "claude --resume", "unwritable settings do not block Claude")
        DirDelete ToolState.SettingsPath()
        flags := ToolState.CodexFlags()
        Assert(InStr(flags, "--no-daemon") && InStr(flags, "hooks.UserPromptSubmit") && InStr(flags, "hooks.Stop")
            && !InStr(flags, "bypass") && !InStr(flags, "notify="), "session flags preserve hook review and notify")
        Assert(InStr(ToolState.Command("claude", "--resume"), "claude --resume --settings")
            && ToolState.Command("codex", "--remote ws://localhost") = "codex --remote ws://localhost"
            && ToolState.Command("opencode", "attach http://localhost") = "opencode attach http://localhost"
            && ToolState.Command("opencode", "--pure") = "opencode --pure", "command isolation")
        Assert(FileExist(ToolState.ExtensionPath()) && InStr(FileRead(ToolState.OpenCodeDir() "\opencode.json"), "ToolEvents.mjs")
            && ToolState.Command("pi", "--resume") = 'pi --extension "' ToolState.ExtensionPath() '" --resume'
            && InStr(ToolState.Command("opencode", "-c"), 'if not defined OPENCODE_CONFIG_DIR set "OPENCODE_CONFIG_DIR=' ToolState.OpenCodeDir() '" ) & opencode -c'), "session plugins preserve custom arguments")
        peer.Show("NA w420 h320")
        claude := {id: 1, title: "Claude Code #1", cmd: "claude", bound: "claude", launched: true, pid: 0}
        codex := {id: 2, title: "Codex #2", cmd: "codex", bound: "codex", launched: true, pid: 0}
        oc := {id: 3, title: "OpenCode #3", cmd: "opencode", bound: "opencode", launched: true, pid: 0}
        pi := {id: 4, cmd: "pi", bound: "pi", launched: true, pid: 0}
        item := {hwnd: peer.Hwnd, tabs: [claude, codex, oc, pi], active: 1, x: 0, y: 0, id: 1, name: ""}
        group.Start()
        group.floaters := [item], group.previewId := item.id
        group.bar.Show()
        group.OnBarChange("@")
        HostEnv.DefineProp("HasCommand", {Call: (*) => true})
        group.HotkeyAction("PickFloater")
        Assert(group.menu.open && group.menu.states.Length = 5 && group.bar.SuggestActive(), "Ctrl+P and @ open the tool menu and floater list")
        EmitHook(2, "UserPromptSubmit")
        CheckDisplay(group, "running", "执行中")
        EmitHook(2, "PermissionRequest")
        CheckDisplay(group, "waiting", "等待确认")
        EmitHook(2, "PreModelRequest")
        EmitHook(2, "PostModelRequest", ',"status":"failed"')
        CheckDisplay(group, "error", "失败")
        EmitHook(2, "PreModelRequest")
        EmitHook(2, "PostModelRequest", ',"agent_id":"child","status":"failed"')
        CheckDisplay(group, "running", "执行中")
        EmitHook(2, "Stop")
        CheckDisplay(group, "done", "已完成")
        EmitHook(1, "Notification", ',"notification_type":"permission_prompt"')
        summary := group.StatusSummary()
        CheckPair(group, "waiting", "done", "waiting")
        Assert(summary.state = "waiting" && summary.counts.done = 1 && summary.target = item, "mixed tool priority and counts")
        Assert(!ToolState.ClearDone(claude) && ToolState.ClearDone(codex) && ToolState.Read(1) = "waiting", "per-tab acknowledgement")
        EmitHook(1, "StopFailure")
        Assert(group.StatusSummary().state = "error", "Claude failure")
        EmitHook(1, "SessionEnd")
        EmitHook(2, "Interrupt")
        CheckDisplay(group, "idle", "")
        first := StartHook(1, "UserPromptSubmit"), second := StartHook(2, "UserPromptSubmit")
        WaitHook(first), WaitHook(second)
        CheckPair(group, "running", "running", "running")
        EmitHook(1, "Stop")
        CheckPair(group, "done", "running", "running")
        Write(ToolState.StateDir() "\3.state", "waiting")
        Write(ToolState.StateDir() "\4.state", "error")
        Sleep 650
        expected := [{name: "Claude", state: "done"}, {name: "Codex", state: "running"}, {name: "OpenCode", state: "waiting"}, {name: "Pi", state: "error"}]
        Assert(CommandBar.SameBadges(group.bar.suggestStatuses[1], expected) && group.menu.states[4].text = "等待确认"
            && group.menu.states[5].text = "失败" && group.bar.statusState = "error", "all four named badges, tool rows and status light")
        counts := group.StatusSummary().counts
        Assert(counts.error = 1 && counts.waiting = 1 && counts.running = 1 && counts.done = 1, "four distinct tasks counted once")
        group.bar.ClickStatus()
        Assert(CommandBar.SameBadges(group.bar.suggestStatuses[1], expected), "clicking the status light retains all four badges")
        oc.pid := 999, oc.runAt := A_TickCount - 3000, pi.pid := 888
        Terminals.Sync(item, {alive: Map(999, true), parents: Map()})
        Assert(!oc.launched && item.tabs.Length = 3 && ToolState.Read(3) = "" && ToolState.Read(4) = "", "exited worker and closed tab cleared")
        EmitHook(2, "Stop")
        CheckPair(group, "done", "done", "done")
        Assert(group.StatusSummary().counts.done = 2, "both completions remain unread in background")
        group.bar.HideSuggest()
        title := "FastCmd #5"
        Win32.DefineProp("Fg", {Call: (*) => peer.Hwnd})
        Win32.DefineProp("ClassName", {Call: (*) => "CASCADIA_HOSTING_WINDOW_CLASS"})
        TabQuery.DefineProp("Call", {Call: (*) => {Pending: (*) => false, Result: (*) => title, Cancel: (*) => 0}})
        group.StatusSummary(), group.FinishTabQuery()
        Assert(group.StatusSummary().counts.done = 2 && !group.tabQuery, "foreground cmd preserves unread tabs without repeated queries")
        title := codex.title
        group.menu.onRestoreFocus := (*) => Assert(group.StatusSummary().counts.done = 2, "restoring focus preserves both badges")
        group.menu.onPick := (*) => Assert(group.StatusSummary().counts.done = 2, "passing through a tab preserves both badges")
        group.menu.Key(2)
        group.CheckViewed(item)
        item.switching := true
        group.FinishTabQuery()
        item.switching := false
        Assert(ToolState.Read(2) = "done", "late result during switching is ignored")
        group.CheckViewed(item)
        Win32.DefineProp("Fg", {Call: (*) => group.bar.hwnd})
        group.FinishTabQuery()
        Assert(ToolState.Read(2) = "done", "late result after losing focus is ignored")
        Win32.DefineProp("Fg", {Call: (*) => peer.Hwnd})
        title := claude.title
        group.CheckViewed(item), group.FinishTabQuery()
        Assert(group.StatusSummary().counts.done = 1 && ToolState.Read(1) = "" && ToolState.Read(2) = "done", "focus only acknowledges Claude")
        title := codex.title
        group.CheckViewed(item)
        Sleep 600
        Assert(item.active = 2 && group.bar.statusState = "idle" && ToolState.Read(2) = "", "same-window tab switch acknowledges Codex")
        EmitHook(2, "UserPromptSubmit")
        Assert(group.StatusSummary().state = "running" && !group.tabQuery, "running tasks do not poll the terminal UI")
    } finally {
        if TabQuery.HasOwnProp("Call")
            TabQuery.DeleteProp("Call")
        HostEnv.DefineProp("HasCommand", previousCheck)
        for method, descriptor in originals
            Win32.DefineProp(method, descriptor)
        group.menu.Close()
        group.floaters := []
        group.Shutdown()
        peer.Destroy()
        try DirDelete ToolState.Root, true
        if fg
            try WinActivate "ahk_id " fg
    }
}

OnError((err, *) => (TestLog("FAIL " err.Message " " err.Stack), ExitApp(1)))
RunStatusTest()
ExitApp 0
