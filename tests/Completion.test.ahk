#Requires AutoHotkey v2.0
#Warn All, StdOut
#Include ..\src\Config.ahk
#Include ..\src\Win32.ahk
#Include ..\src\Badge.ahk
#Include ..\src\Proc.ahk
#Include ..\src\HostEnv.ahk
#Include ..\src\Tools.ahk
#Include ..\src\Settings.ahk
#Include ..\src\ToolState.ahk
#Include ..\src\Terminals.ahk
#Include ..\src\Layout.ahk
#Include ..\src\ScrollPanel.ahk
#Include ..\src\ToolMenu.ahk
#Include ..\src\ClinkHistory.ahk
#Include ..\src\BarCompletion.ahk
#Include ..\src\CommandBar.ahk
#Include ..\src\DialogTerminal.ahk

class CompletionHost extends DialogTerminal {
    __New(bar) {
        this.bar := bar, this.target := {hwnd: bar.hwnd, id: 1, name: ""}, this.sent := ""
        this.floaters := [this.target], this.floatersHidden := false
        this.sendOk := true, this.afterSend := 0
    }
    FindFloater(label) => label = "1" ? this.target : 0
    FindTokenFloater(text) => InStr(text, "@1 ") = 1 ? this.target : 0
    SendToShell(item, cmd) {
        this.sent := cmd
        if this.afterSend
            this.afterSend.Call()
        return this.sendOk
    }
    FloaterShown() => true
    PreviewFloater(item) {
        this.preview := item
    }
    RevealFloater(*) {
    }
    FocusFloater(*) {
        this.targetFocused := true
    }
}

Assert(condition, name) {
    if !condition
        throw Error(name)
    TestLog("PASS " name)
}

TestLog(text) {
    FileAppend(text "`n", A_ScriptDir "\" RegExReplace(A_ScriptName, "i)\.(ahk|exe)$", ".log"), "UTF-8")
    try FileAppend(text "`n", "*", "UTF-8")
}

Write(path, text) {
    writer := FileOpen(path, "w", "UTF-8-RAW")
    writer.Write(text), writer.Close()
}

SetInput(bar, text) {
    bar.SetText(text)
    bar.SelectRange(StrLen(text), StrLen(text))
    bar.focused := true
    bar.completion.dismissed := false
    bar.completion.Update()
}

if A_LineFile = A_ScriptFullPath {
    RunChecks()
    ExitApp 0
}

RunChecks() {
    Write(A_ScriptDir "\Completion.test.log", "")
    temp := A_Temp "\DialogTerminal-completion-" DllCall("GetCurrentProcessId")
    DirCreate temp
    bar := 0
    try {
        history := ClinkHistory()
        started := A_TickCount
        history.Refresh(true)
        TestLog("Local history: " history.items.Length " unique entries loaded in " (A_TickCount - started) " ms.")
        history.enabled := true, history.path := temp "\clink_history"
        master := "|CTAG_test`n|`ttime=100`ngit checkout old`n|`ttime=200`necho 中文路径`n|`ttime=300`ngit checkout main`n"
        removedOffset := StrPut(SubStr(master, 1, InStr(master, "git checkout old") - 1), "UTF-8") - 1
        Write(history.path, master)
        Write(history.path "_123", "|`ttime=400`ngit checkout topic`n|`ttime=500`ngit checkout main`n|deleted`nunfinished")
        Write(history.path "_123.removals", "|CTAG_test`n" removedOffset "`n")
        history.Refresh(true)
        Assert(history.items.Length = 3, "master, active sessions, removals, partial writes and deduplication")
        Assert(history.items[1] = "git checkout main", "most recent matching command wins")
        Assert(history.Match("echo 中")[1] = "echo 中文路径", "UTF-8 history and paths")
        Assert(history.Match("checkout").Length = 0 && history.Match("checkout", 80, true).Length = 2, "prefix matching and explicit substring fallback")
        Write(history.path "_123", "|`ttime=600`ngit cherry-pick abc`n")
        history.Refresh(true)
        Assert(history.items[1] = "git cherry-pick abc", "changed session refreshes cache")
        Write(history.path "_123.removals", "|CTAG_stale`n" removedOffset "`n")
        history.Refresh(true)
        Assert(history.Match("git checkout old").Length = 1, "stale removal tags are ignored")

        bar := CommandBar(1)
        SetTimer bar.completion.refreshFn, 0
        SetTimer bar.completion.updateFn, 0
        bar.completion.history := history
        history.items := ["git checkout main", "gco"]
        Assert(history.Match("gco", 80, true)[1] = "gco" && history.Match("gco", 80, true)[2] = "git checkout main", "fuzzy matches rank after prefix matches")
        history.items := ["git checkout main", "git checkout topic", "echo 中文路径"]
        SetInput(bar, "@1 git ch")
        Assert(bar.GetText() = "@1 git ch" && bar.completion.ghost = "eckout main", "ghost never changes real input")
        Assert(bar.completion.Accept(), "accept inline suggestion")
        Assert(bar.GetText() = "@1 git checkout main", "target prefix survives completion")
        CommandBar.SM(bar.editHwnd, 0x00C7)
        Assert(bar.GetText() = "@1 git ch", "completion is one undo operation")
        SetInput(bar, "git ch")
        CommandBar.SM(bar.editHwnd, 0x0100, 0x27)
        Assert(bar.GetText() = "git checkout main", "native Right key accepts only at the end")
        SetInput(bar, "git ch")
        Assert(CommandBar.SM(bar.editHwnd, 0x0087, 9) & 2, "dialog navigation delivers Tab to completion")
        CommandBar.SM(bar.editHwnd, 0x0100, 9)
        CommandBar.SM(bar.editHwnd, 0x0102, 9)
        Assert(bar.completion.IsList() && bar.GetText() = "git ch", "native Tab opens a list without inserting tabs")
        bar.UpdateSuggest(2)
        CommandBar.SM(bar.editHwnd, 0x0100, 9)
        CommandBar.SM(bar.editHwnd, 0x0102, 9)
        Assert(bar.GetText() = "git checkout topic", "native Tab accepts selected candidate")
        SetInput(bar, "git ch")
        bar.completion.Open()
        CommandBar.SM(bar.editHwnd, 0x0102, Ord("e"))
        bar.completion.Update()
        Assert(bar.GetText() = "git che" && bar.completion.IsList() && bar.suggestLabels.Length = 2, "typing keeps the candidate list while matches remain")
        CommandBar.SM(bar.editHwnd, 0x0102, Ord("x"))
        bar.completion.Update()
        Assert(bar.GetText() = "git chex" && !bar.SuggestActive(), "typing closes the candidate list when nothing matches")
        SetInput(bar, "git ch")
        bar.SelectRange(4, 6), bar.completion.Update()
        CommandBar.SM(bar.editHwnd, 0x0102, Ord("s"))
        Assert(bar.GetText() = "git s" && bar.completion.ghost = "", "selection replacement does not accept hints")
        SetInput(bar, "git ch")
        bar.ReplaceSelection("x")
        Assert(!bar.completion.Accept() && bar.GetText() = "git chx", "stale suggestions cannot overwrite fresh input")
        SetInput(bar, "git ch")
        Assert(bar.completion.Accept(0, true) && bar.GetText() = "git checkout ", "word completion accepts only the next word")
        SetInput(bar, "git ch")
        bar.ShowSuggest(["1"], 1)
        bar.completion.Update()
        Assert(bar.suggestKind = "floater" && bar.completion.ghost = "" && !bar.completion.Open(), "existing target selection has priority")
        bar.HideSuggest()
        SetInput(bar, "git ch")
        Assert(bar.completion.Open() && bar.suggestLabels.Length = 2, "candidate list opens on demand")
        Assert(bar.GetText() = "git ch", "candidate list preserves typed text")
        bar.completion.Update()
        Assert(bar.completion.Accept(2) && bar.GetText() = "git checkout topic", "candidate selection fills input")
        SetInput(bar, "checkout")
        Assert(bar.completion.ghost = "" && bar.completion.Open(), "substring matches appear only on request")
        bar.completion.Update()
        Assert(bar.completion.matches.Length = 2, "substring list survives idle updates")
        SetInput(bar, "gcm")
        Assert(bar.completion.ghost = "" && bar.completion.matches.Length = 1 && bar.completion.Open(), "fuzzy matches enter the list without ghost")
        bar.completion.Hide(true)
        bar.completion.Update()
        Assert(!bar.SuggestActive() && bar.completion.ghost = "", "Escape suppresses hints until editing resumes")
        SetInput(bar, "git ch")
        bar.SelectRange(2, 2), bar.completion.Update()
        Assert(bar.completion.ghost = "" && !bar.completion.Accept(), "editing in the middle is untouched")
        SetInput(bar, "echo 中")
        Assert(bar.completion.ghost = "文路径", "Chinese history completion")
        bar.completion.Message(0x010D, 0)
        Assert(bar.completion.ghost = "" && !bar.completion.Open(), "IME composition suspends all hints")
        host := CompletionHost(bar)
        Assert(!host.BarInputActive(), "IME composition bypasses application hotkeys")
        bar.completion.Message(0x010E, 0)
        SetInput(bar, "git`r`nch")
        Assert(!bar.completion.Context() && bar.GetText() != "", "multiline input remains editable")
        SetInput(bar, "@1 git ch")
        bar.completion.Open()
        host.BarNav(1)
        host.BarEnter()
        Assert(host.sent = "" && bar.GetText() = "@1 git checkout topic" && !bar.SuggestActive(), "Enter fills the selected candidate without executing it")
        host.BarEnter()
        Assert(host.sent = "git checkout topic" && bar.GetText() = "@1 ", "a second Enter sends the command and retains only its target")
        host.sent := ""
        SetInput(bar, "@1 git ch")
        host.BarEnter()
        Assert(host.sent = "git ch" && bar.GetText() = "@1 ", "inline hints do not alter the sent command")
        host.sendOk := false
        SetInput(bar, "@1 git ch")
        host.BarEnter()
        Assert(bar.GetText() = "@1 git ch", "failed sends retain the command for retry")
        host.sendOk := true, host.afterSend := (*) => bar.SetText("@1 next command")
        host.BarEnter()
        Assert(bar.GetText() = "@1 next command", "input changed during sending survives cleanup")
        host.afterSend := 0
        host.sent := ""
        SetInput(bar, "@1 checkout")
        bar.completion.Open()
        bar.UpdateSuggest(2)
        host.BarEnter()
        Assert(host.sent = "" && bar.GetText() = "@1 git checkout topic", "Enter fills a substring candidate while preserving its target")
        SetInput(bar, "@1 git ch")
        bar.completion.Open()
        host.BarEsc()
        host.BarEnter()
        Assert(host.sent = "git ch", "Escape restores normal Enter sending")
        host.sent := ""
        bar.Register(".*", (text, *) => host.sent := text)
        SetInput(bar, "echo default")
        host.BarEnter()
        Assert(host.sent = "echo default" && bar.GetText() = "", "a sole terminal receives untargeted input and clears it on success")
        host.sendOk := false
        SetInput(bar, "echo retry")
        host.BarEnter()
        Assert(bar.GetText() = "echo retry", "a failed default send keeps its input")
        host.sendOk := true
        host.floaters.Push({hwnd: bar.hwnd, id: 2, name: ""})
        SetInput(bar, "extension command")
        host.BarEnter()
        Assert(host.sent = "extension command" && bar.GetText() = "extension command", "multiple terminals leave untargeted input to registered handlers")
        host.floaters.Pop(), host.sent := ""
        SetInput(bar, "git ch")
        bar.completion.Open()
        host.BarNav(1)
        host.BarEnter()
        Assert(host.sent = "" && bar.GetText() = "git checkout topic", "Enter also fills candidates without a target token")
        bar.OnTextChange(ObjBindMethod(host, "OnBarChange"))
        SetInput(bar, "@")
        Assert(bar.suggestKind = "floater", "native change notification opens existing target list")
        host.BarEnter()
        Assert(bar.GetText() = "@1 ", "existing Enter target confirmation stays intact")
        for char in StrSplit("git ch")
            CommandBar.SM(bar.editHwnd, 0x0102, Ord(char))
        bar.completion.Update()
        Assert(bar.GetText() = "@1 git ch" && bar.completion.ghost = "eckout main", "real command routing and completion work together")
        bar.completion.Open()
        CommandBar.SM(bar.editHwnd, 0x0102, Ord("e"))
        bar.completion.Update()
        Assert(bar.completion.IsList() && bar.suggestLabels.Length = 2, "command routing keeps the candidate list while matches remain")
        CommandBar.SM(bar.editHwnd, 0x0102, Ord("x"))
        bar.completion.Update()
        Assert(bar.GetText() = "@1 git chex" && !bar.SuggestActive(), "command routing preserves typing through candidate lists")
        bar.SetText("@1 ")
        host.BarEnter()
        Assert(host.targetFocused, "sole target Enter still focuses its terminal")
        bar.Destroy(), bar := 0

        original := HostEnv.GetOwnPropDesc("HasClink")
        HostEnv.DefineProp("HasClink", {Call: (*) => false})
        bar := CommandBar(1)
        SetInput(bar, "git ch")
        Assert(!bar.completion.history.enabled && bar.completion.ghost = "" && !bar.completion.Open(), "without Clink, input behavior stays unchanged")
        CommandBar.SM(bar.editHwnd, 0x0100, 0x27)
        CommandBar.SM(bar.editHwnd, 0x0102, Ord("x"))
        Assert(bar.GetText() = "git chx", "ordinary typing remains native without Clink")
        host := CompletionHost(bar)
        bar.OnTextChange(ObjBindMethod(host, "OnBarChange"))
        bar.completion.paths.cwdFn := (*) => temp
        DirCreate temp "\space directory"
        SetInput(bar, "@1 cd")
        CommandBar.SM(bar.editHwnd, 0x0102, 0x20)
        Assert(bar.GetText() = "@1 cd ", "without Clink, targeted cd retains a typed space")
        sel := Buffer(8, 0)
        CommandBar.SM(bar.editHwnd, 0x0434, 0, sel.Ptr)
        Assert(NumGet(sel, 0, "int") = 6 && NumGet(sel, 4, "int") = 6, "space keeps the caret at the command end")
        CommandBar.SM(bar.editHwnd, 0x0102, 0x20)
        Assert(bar.GetText() = "@1 cd  ", "repeated command spaces survive target normalization")
        CommandBar.SM(bar.editHwnd, 0x0102, Ord("s"))
        Assert(bar.GetText() = "@1 cd  s", "typing continues after command spaces")
        SetInput(bar, "@1 cd ")
        Assert(bar.completion.Open(), "without Clink, cd space requests path completion")
        deadline := A_TickCount + 5000
        while bar.completion.paths.job && A_TickCount < deadline
            Sleep 20
        bar.completion.Update()
        Assert(!bar.completion.paths.job && bar.completion.IsList(), "without Clink, path results appear after cd space")
        Assert(bar.GetText() = "@1 cd ", "background path results preserve typed command whitespace")
        bar.completion.Hide()
        SetInput(bar, "@1 echo")
        CommandBar.SM(bar.editHwnd, 0x0102, 0x20)
        Assert(bar.GetText() = "@1 echo ", "other targeted commands retain spaces without Clink")
        host.BarEnter()
        Assert(host.sent = "echo" && bar.GetText() = "@1 ", "submission trims command whitespace and keeps its target")
        Assert(CommandBar.SM(bar.editHwnd, 0x00D5) = 1048576, "RichEdit input limit matches Codex")
        script := ""
        Loop 700
            script .= "中文" Format("{:0100}", A_Index) "`r`n"
        bar.ReplaceSelection(script)
        CommandBar.SM(bar.editHwnd, 0x0102, Ord("尾")) ; WM_CHAR enforces the input limit
        Assert(bar.GetText() == "@1 " script "尾", "typing after 64K of multiline input retains the last line")
        host.BarEnter()
        Assert(host.sent == script "尾", "the full multiline input reaches the selected terminal")
        bar.Destroy(), bar := 0
        HostEnv.DefineProp("HasClink", {Call: (*) => true})
        bar := CommandBar(1)
        SetTimer bar.completion.refreshFn, 0
        host := CompletionHost(bar)
        bar.OnTextChange(ObjBindMethod(host, "OnBarChange"))
        bar.completion.history.items := ["cd sample"]
        Assert(bar.completion.history.enabled, "Clink detection enables history for the input regression")
        SetInput(bar, "@1 cd")
        Assert(bar.completion.ghost != "", "Clink history offers a hint before typing a space")
        CommandBar.SM(bar.editHwnd, 0x0102, 0x20)
        Assert(bar.GetText() = "@1 cd ", "targeted command spaces also survive with history enabled")
        CommandBar.SM(bar.editHwnd, 0x0102, 0x20)
        Assert(bar.GetText() = "@1 cd  ", "Clink history preserves repeated command spaces")
        CommandBar.SM(bar.editHwnd, 0x0102, Ord("s"))
        Assert(bar.GetText() = "@1 cd  s", "Clink history preserves typing after command spaces")
        HostEnv.DefineProp("HasClink", original)
        bar.Destroy(), bar := 0
        TestLog("All completion checks passed.")
    } catch as err {
        TestLog("FAIL " err.Message " at " err.File " line " err.Line)
        TestLog("Modifiers: Shift=" GetKeyState("Shift", "P") " Ctrl=" GetKeyState("Ctrl", "P") " Alt=" GetKeyState("Alt", "P"))
        ExitApp 1
    } finally {
        if bar
            bar.Destroy()
        DirDelete temp, true
    }
}
