#Requires AutoHotkey v2.0
#Warn All, StdOut
#Include Completion.test.ahk

AwaitPaths(bar) {
    bar.completion.Update()
    deadline := A_TickCount + 5000
    while bar.completion.paths.job && A_TickCount < deadline
        Sleep 20
    Assert(!bar.completion.paths.job, "background scan completes")
    bar.completion.Update()
}

HasMatch(bar, text) {
    for match in bar.completion.matches
        if match = text
            return true
    return false
}

Write(A_ScriptDir "\PathCompletion.test.log", "")
temp := A_Temp "\DialogTerminal-path-test-" DllCall("GetCurrentProcessId")
DirCreate temp "\alpha\child"
DirCreate temp "\中文 空格\下级"
Write(temp "\alpha.txt", "")
bar := 0, savedProfile := EnvGet("CLINK_PROFILE"), savedLabel := EnvGet("CLINK_HISTORY_LABEL")
try {
    bar := CommandBar(1)
    SetTimer bar.completion.refreshFn, 0
    bar.completion.history.enabled := false
    bar.completion.paths.cwdFn := (*) => temp
    labels := []
    Loop 30
        labels.Push("candidate " A_Index)
    bar.ShowSuggest(labels, 1, "history")
    CommandBar.SM(bar.suggestLbHwnd, 0x0197, 5)
    bar.suggestGui.GetPos(&listX, &listY, &listW, &listH)
    bar.ShowSuggest(labels.Clone(), 1, "history")
    bar.suggestGui.GetPos(&nextX, &nextY, &nextW, &nextH)
    Assert(CommandBar.SM(bar.suggestLbHwnd, 0x018E) = 5, "unchanged candidates preserve native scroll position")
    Assert(listX = nextX && listY = nextY && listW = nextW && listH = nextH, "idle list refresh preserves window geometry")
    labels[1] := "changed candidate"
    bar.ShowSuggest(labels, 2, "history")
    Assert(CommandBar.SM(bar.suggestLbHwnd, 0x018B) = 30 && bar.SuggestIndex() = 2, "changed candidates update the native list and selection")
    itemText := Buffer(128, 0)
    CommandBar.SM(bar.suggestLbHwnd, 0x0189, 0, itemText.Ptr)
    Assert(StrGet(itemText) = labels[1], "changed candidate text reaches the native list")
    bar.HideSuggest()
    SetInput(bar, "cd " temp "\")
    Assert(bar.completion.Open(), "Tab request waits for an uncached path")
    AwaitPaths(bar)
    Assert(bar.completion.IsList() && bar.suggestLabels.Length = 2, "no Clink: local directories open asynchronously")
    Assert(HasMatch(bar, "cd " temp "\alpha\") && HasMatch(bar, "cd " temp "\alpha.txt"), "cd includes files and directories")
    bar.UpdateSuggest(2)
    selected := bar.SuggestLabel()
    Sleep 1600
    bar.completion.Update()
    Assert(bar.completion.paths.pending && bar.completion.IsList() && bar.SuggestLabel() = selected, "cache expiry keeps visible path candidates during refresh")
    AwaitPaths(bar)
    Assert(bar.completion.IsList() && bar.SuggestLabel() = selected && bar.SuggestIndex() = 2, "background results preserve the selected candidate")
    bar.completion.Accept(1)
    Assert(bar.GetText() = "cd " temp "\alpha\", "directory selection retains a trailing separator")
    bar.completion.Open(), AwaitPaths(bar)
    Assert(bar.completion.IsList() && HasMatch(bar, "cd " temp "\alpha\child\"), "next Tab lists the selected directory children")
    bar.completion.Hide()
    SetInput(bar, "@1 cd /d " temp "\中")
    AwaitPaths(bar)
    Assert(bar.completion.Open() && bar.completion.Accept(1), "Chinese partial name is selectable")
    expected := '@1 cd /d "' temp '\中文 空格\"'
    Assert(bar.GetText() = expected, "target and command survive automatic quoting")
    sel := Buffer(8, 0)
    CommandBar.SM(bar.editHwnd, 0x0434, 0, sel.Ptr)
    Assert(NumGet(sel, 0, "int") = StrLen(expected) - 1, "directory caret stays inside the closing quote")
    CommandBar.SM(bar.editHwnd, 0x0102, Ord("下"))
    AwaitPaths(bar)
    Assert(bar.completion.Open() && bar.completion.Accept(1), "typing inside quotes continues path completion")
    Assert(bar.GetText() = '@1 cd /d "' temp '\中文 空格\下级\"', "quoted nested directory round trip")
    bar.completion.Hide()
    SetInput(bar, "type " temp "\al")
    AwaitPaths(bar)
    Assert(HasMatch(bar, "type " temp "\alpha.txt") && HasMatch(bar, "type " temp "\alpha\"), "generic path arguments include files and directories")
    SetInput(bar, "pushd .\al"), AwaitPaths(bar)
    Assert(HasMatch(bar, "pushd .\alpha\"), "relative paths use supplied terminal cwd")
    SetInput(bar, "cd .\alpha\..\"), AwaitPaths(bar)
    Assert(bar.completion.matches.Length > 0, "parent directory is resolved")
    EnvSet "DT_PATH_COMPLETION_TEST", temp
    SetInput(bar, "cd %DT_PATH_COMPLETION_TEST%\al"), AwaitPaths(bar)
    Assert(HasMatch(bar, "cd %DT_PATH_COMPLETION_TEST%\alpha\"), "environment variable spelling survives completion")
    SetInput(bar, "cd %DT_PATH_COMPLETION_TEST%"), AwaitPaths(bar)
    Assert(HasMatch(bar, "cd %DT_PATH_COMPLETION_TEST%\alpha\"), "bare environment variable enumerates its directory")
    SetInput(bar, 'cd "' temp '\中文 空格\"'), AwaitPaths(bar)
    Assert(HasMatch(bar, 'cd "' temp '\中文 空格\下级\"'), "already closed quotes support another Tab")
    SetInput(bar, "cd " temp "\missing\"), AwaitPaths(bar)
    Assert(!bar.completion.Open(), "missing directory yields no candidates")
    SetInput(bar, "cd " temp "\")
    bar.completion.paths.cache.Clear()
    bar.completion.Open(), bar.completion.Hide(true)
    AwaitPaths(bar)
    Assert(!bar.SuggestActive() && bar.completion.ghost = "", "Escape prevents late results from reopening the list")
    SetInput(bar, "cd " temp "\")
    bar.completion.paths.cache.Clear()
    bar.completion.Open()
    SetInput(bar, "ordinary text"), AwaitPaths(bar)
    Assert(!bar.SuggestActive() && bar.GetText() = "ordinary text", "stale scan cannot replace fresh input")
    Assert(!bar.completion.paths.Parse("echo x & cd " temp "\"), "compound shell syntax is not misparsed")
    Assert(!bar.completion.paths.Parse("cd \\server") && !bar.completion.paths.Parse("cd \\.\pipe\"), "incomplete UNC and device paths are skipped")
    bar.completion.paths.cwdFn := 0
    Assert(!bar.completion.paths.Parse("cd .\"), "relative paths require an unambiguous target")

    host := CompletionHost(bar)
    host.target.tabs := [{pid: DllCall("GetCurrentProcessId")}], host.target.active := 1
    bar.completion.paths.cwdFn := ObjBindMethod(host, "CompletionCwd")
    SetInput(bar, "@1 cd .\")
    Assert(host.CompletionCwd() = Proc.Cwd(DllCall("GetCurrentProcessId")), "target routing supplies the active shell cwd")
    host.floaters.Push({hwnd: bar.hwnd, id: 2, name: ""})
    SetInput(bar, "cd .\")
    Assert(host.CompletionCwd() = "", "multiple untargeted windows do not guess a cwd")
    host.floaters.Pop()

    history := bar.completion.history
    exe := history.FindExe()
    Assert(exe != "", "installed Clink writer is available")
    EnvSet "CLINK_PROFILE", temp "\profile"
    EnvSet "CLINK_HISTORY_LABEL", "DTpaths"
    history.enabled := true, history.path := history.FindPath(), history.items := []
    command := 'cd /d "' temp '\中文 空格\"'
    SetInput(bar, "@1 " command)
    AwaitPaths(bar)
    bar.completion.Open(), bar.completion.Accept(1)
    Assert(!FileExist(history.path), "browsing and accepting candidates do not write history")
    SetInput(bar, "@1 " command)
    host.sendOk := false
    host.BarEnter()
    Assert(!FileExist(history.path), "failed sends do not persist history")
    host.sendOk := true
    host.BarEnter()
    deadline := A_TickCount + 4000
    while !FileExist(history.path) && A_TickCount < deadline
        Sleep 20
    Sleep 150
    reloaded := ClinkHistory()
    reloaded.Refresh(true)
    Assert(reloaded.Match(command).Length = 1, "successfully sent quoted path is reloaded from real Clink history")
    Assert(reloaded.Match("@1").Length = 0, "target token is not persisted")
    pid := history.Add(command)
    if pid
        ProcessWaitClose pid, 4
    reloaded.Refresh(true)
    Assert(reloaded.Match(command).Length = 1, "repeated path commands load without duplicates")
    history.enabled := false
    Assert(!history.Add(command), "missing Clink remains optional")
    bar.completion.Hide()
    bar.completion.paths.Cancel(), bar.completion.paths.cache.Clear()
    Write(bar.completion.paths.worker "\scan.ahk", "#Requires AutoHotkey v2.0`nSleep 10000")
    started := A_TickCount
    SetInput(bar, "cd " temp "\")
    scanPid := bar.completion.paths.job.pid
    Assert(A_TickCount - started < 1000, "a blocked scan does not block input")
    AwaitPaths(bar)
    Assert(!ProcessExist(scanPid) && !bar.completion.matches.Length, "hung scan times out and its worker is terminated")
    TestLog("All path completion checks passed.")
} catch as err {
    TestLog("FAIL " err.Message " at " err.File " line " err.Line)
    ExitApp 1
} finally {
    EnvSet "CLINK_PROFILE", savedProfile
    EnvSet "CLINK_HISTORY_LABEL", savedLabel
    EnvSet "DT_PATH_COMPLETION_TEST", ""
    if bar
        bar.Destroy()
    DirDelete temp, true
}
ExitApp 0
