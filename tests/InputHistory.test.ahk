#Requires AutoHotkey v2.0
#Warn All, StdOut
#Include Completion.test.ahk

HistoryKey(bar, key) {
    CommandBar.SM(bar.editHwnd, 0x0100, key)
    CommandBar.SM(bar.editHwnd, 0x0101, key)
}

HistoryUndo(bar) {
    ; EM_UNDO is the native RichEdit undo operation used by Ctrl+Z.
    CommandBar.SM(bar.editHwnd, 0x00C7)
}

RunInputHistoryChecks() {
    Write(A_ScriptDir "\InputHistory.test.log", "")
    bar := 0, foreground := Win32.Fg()
    try {
        bar := CommandBar(1)
        SetTimer bar.completion.refreshFn, 0
        bar.completion.history.enabled := false
        host := CompletionHost(bar)
        bar.OnTextChange(ObjBindMethod(host, "OnBarChange"))
        bar.OnSuggestChange(ObjBindMethod(host, "OnSuggestChange"))
        bar.OnSuggestPick(ObjBindMethod(host, "OnSuggestPick"))
        for text in ["xx1", "xx2", "xx3", "xx4"] {
            SetInput(bar, text)
            host.BarEnter()
        }
        Assert(bar.inputHistory.Length = 4, "successful sends are recorded")
        SetInput(bar, "hello")
        bar.SelectRange(2, 2)
        sent := host.sent
        HistoryKey(bar, 0x26)
        Assert(bar.IsInputHistoryList() && bar.SuggestLabel() = "xx4", "Up opens the list with the newest input selected at the bottom")
        Assert(bar.suggestLabels[1] = "xx1" && bar.SuggestIndex() = 4, "local history is ordered from oldest to newest")
        HistoryKey(bar, 0x26)
        Assert(bar.SuggestLabel() = "xx3" && bar.GetText() = "hello", "two Ups select xx3 without replacing the draft")
        sel := Buffer(8, 0)
        CommandBar.SM(bar.editHwnd, 0x0434, 0, sel.Ptr)
        Assert(NumGet(sel, 0, "int") = 2 && NumGet(sel, 4, "int") = 2, "browsing preserves the caret")
        bar.completion.Update()
        Assert(bar.IsInputHistoryList() && bar.SuggestLabel() = "xx3", "completion refresh leaves the local history list intact")
        HistoryKey(bar, 0x28)
        Assert(bar.SuggestLabel() = "xx4" && bar.GetText() = "hello", "Down selects a newer record without editing")
        Loop 8
            HistoryKey(bar, 0x28)
        Assert(bar.SuggestLabel() = "xx4", "Down stops at the newest record")
        Loop 8
            HistoryKey(bar, 0x26)
        Assert(bar.SuggestLabel() = "xx1", "Up stops at the oldest record")
        host.BarNav(1)
        Assert(bar.SuggestLabel() = "xx2" && host.sent = sent, "application navigation selects history without previewing or sending")
        host.BarEnter()
        Assert(bar.GetText() = "xx2" && !bar.SuggestActive() && host.sent = sent, "Enter applies the selected record without sending")
        HistoryUndo(bar)
        Assert(bar.GetText() = "hello", "Ctrl+Z restores the overwritten draft in one operation")
        bar.HideSuggest()
        SetInput(bar, "cancel draft")
        HistoryKey(bar, 0x26), HistoryKey(bar, 0x26)
        host.BarEsc()
        Assert(bar.GetText() = "cancel draft" && !bar.SuggestActive(), "application Escape cancels without changing the draft")
        HistoryKey(bar, 0x26), HistoryKey(bar, 0x1B)
        Assert(bar.GetText() = "cancel draft" && !bar.SuggestActive(), "native Escape also dismisses the history list")
        SetInput(bar, "")
        HistoryKey(bar, 0x26)
        host.BarEnter()
        Assert(bar.GetText() = "xx4", "history can be applied to an empty draft")
        HistoryUndo(bar)
        Assert(bar.GetText() = "", "Ctrl+Z restores an empty draft")
        host.sendOk := false
        SetInput(bar, "failed"), host.BarEnter()
        Assert(bar.inputHistory.Length = 4, "failed sends are not recorded")
        host.sendOk := true
        SetInput(bar, "xx4"), host.BarEnter()
        Assert(bar.inputHistory.Length = 4, "consecutive duplicates are skipped")
        SetInput(bar, "@1 echo 中文"), host.BarEnter()
        SetInput(bar, "draft")
        sent := host.sent
        HistoryKey(bar, 0x26)
        Assert(bar.SuggestLabel() = "@1 echo 中文" && bar.GetText() = "draft", "history lists the full target and command without replacing input")
        host.BarEnter()
        Assert(bar.GetText() = "@1 echo 中文" && host.sent = sent, "applying history preserves the target without sending")
        HistoryUndo(bar)
        Assert(bar.GetText() = "draft", "targeted history remains undoable with normal text callbacks")
        SetInput(bar, "@1 ")
        sent := host.sent
        HistoryKey(bar, 0x26)
        host.BarEnter()
        Assert(bar.GetText() = "@1 echo 中文" && host.sent = sent, "applying onto a selected target keeps the target and fills the command")
        HistoryUndo(bar)
        Assert(bar.GetText() = "@1 ", "target-preserving application stays undoable")
        SetInput(bar, "@1 ")
        HistoryKey(bar, 0x26), HistoryKey(bar, 0x26)
        host.BarEnter()
        Assert(bar.GetText() = "@1 xx4", "applying a plain record keeps the selected target prefix")
        HistoryUndo(bar)
        Assert(bar.GetText() = "@1 ", "undo restores the targeted draft")
        nl := Chr(13) Chr(10)
        bar.RememberInput("one" nl "two")
        SetInput(bar, "draft top" nl "draft bottom")
        draft := bar.GetText()
        Assert(!bar.OpenInputHistory(), "Up inside a lower line remains native")
        bar.SelectRange(3, 3)
        Assert(bar.OpenInputHistory() && bar.GetText() = draft, "Up on the first line opens history without changing multiline input")
        Assert(bar.SuggestLabel() = "one ↵ two", "multiline history uses a single-row preview")
        host.BarEnter()
        Assert(bar.GetText() = "one" nl "two", "Enter applies complete multiline content")
        HistoryUndo(bar)
        Assert(bar.GetText() = draft, "Ctrl+Z restores the complete multiline draft")
        bar.HideSuggest()
        SetInput(bar, "edited draft")
        HistoryKey(bar, 0x26)
        bar.ReplaceSelection("X")
        edited := bar.GetText()
        Assert(!bar.SuggestActive() && edited = "edited draftX", "editing dismisses history and preserves the edit")
        HistoryKey(bar, 0x26), host.BarEnter()
        HistoryUndo(bar)
        Assert(bar.GetText() = edited, "a fresh history selection undoes to the edited draft")
        bar.HideSuggest()
        SetInput(bar, "hello")
        bar.SelectRange(0, 2)
        Assert(!bar.OpenInputHistory(), "text selections are untouched")
        bar.SelectRange(5, 5)
        bar.completion.Message(0x010D, 0)
        HistoryKey(bar, 0x26)
        Assert(!bar.SuggestActive() && bar.GetText() = "hello", "IME composition bypasses history")
        bar.completion.Message(0x010E, 0)
        HistoryKey(bar, 0x26)
        CommandBar.SM(bar.editHwnd, 0x010D)
        Assert(!bar.IsInputHistoryList(), "starting IME composition dismisses local history")
        CommandBar.SM(bar.editHwnd, 0x010E)
        bar.ShowSuggest(["1", "other"], 1)
        Assert(!bar.OpenInputHistory(), "open floater candidates retain arrow key priority")
        bar.HideSuggest()
        bar.completion.history.enabled := true
        bar.completion.history.items := ["git checkout main", "git checkout topic"]
        SetInput(bar, "git ch")
        Assert(bar.completion.Open(), "Tab completion still opens")
        Assert(!bar.OpenInputHistory(), "Clink candidates retain priority over local history")
        host.BarNav(1)
        Assert(bar.GetText() = "git ch" && bar.completion.IsList() && bar.SuggestIndex() = 2, "candidate navigation does not browse local history")
        sent := host.sent
        host.BarEnter()
        Assert(bar.GetText() = "git checkout topic" && host.sent = sent, "Enter fills a Clink candidate without sending")
        HistoryKey(bar, 0x26)
        Assert(bar.IsInputHistoryList() && bar.completion.ghost = "", "local history suppresses inline hints")
        host.BarEnter(), HistoryUndo(bar)
        Assert(bar.GetText() = "git checkout topic", "completed drafts survive history application and undo")
        bar.HideSuggest()
        SetInput(bar, "git ch")
        CommandBar.SM(bar.editHwnd, 0x0100, 9)
        CommandBar.SM(bar.editHwnd, 0x0102, 9)
        Assert(bar.completion.IsList(), "native Tab reopens candidates after local history")
        host.BarEsc()
        Assert(!bar.SuggestActive(), "Escape still dismisses Clink candidates")
        bar.completion.history.enabled := false
        SetInput(bar, "native Enter draft")
        HistoryKey(bar, 0x26)
        HistoryKey(bar, 13)
        CommandBar.SM(bar.editHwnd, 0x0102, 13)
        Assert(bar.GetText() = "one" nl "two" && !bar.SuggestActive(), "native Enter applies history and swallows its newline")
        HistoryUndo(bar)
        Assert(bar.GetText() = "native Enter draft", "native Enter replacement is undoable")
        bar.HideSuggest()
        SetInput(bar, "mouse draft")
        HistoryKey(bar, 0x26)
        bar.suggestLb.Value := bar.suggestLabels.Length - 1
        bar.SuggestDoubleClick()
        Assert(bar.GetText() = "@1 echo 中文", "double-click applies the selected local history record")
        HistoryUndo(bar)
        Assert(bar.GetText() = "mouse draft", "mouse application is undoable")
        bar.HideSuggest()
        bar.inputHistory := []
        Assert(!bar.OpenInputHistory(), "empty history leaves input untouched")
        SetInput(bar, StrReplace(Format("{:0800}", 1), "0", "W"))
        bar.RememberInput("previous")
        Assert(CommandBar.SM(bar.editHwnd, 0x00BA) > 1 && !bar.OpenInputHistory(), "wrapped lower visual lines keep native Up movement")
        bar.inputHistory := []
        bar.RememberInput(" "), bar.RememberInput(Chr(10))
        Assert(!bar.inputHistory.Length, "blank inputs are ignored")
        Loop 205
            bar.RememberInput("entry " A_Index)
        Assert(bar.inputHistory.Length = 200 && bar.inputHistory[1] = "entry 205" && bar.inputHistory[200] = "entry 6", "history retains only the newest 200 successful inputs")
        SetInput(bar, "large history draft")
        HistoryKey(bar, 0x26)
        Assert(bar.SuggestIndex() = 200 && bar.SuggestScrollInfo().first = 188, "long history opens scrolled to the newest bottom row")
        bar.HideSuggest()
        bar.inputHistory := []
        for text in ["same", "same", "Same", "other", "same"]
            bar.RememberInput(text)
        Assert(bar.inputHistory.Length = 4, "only adjacent exact duplicates are merged")
        bar.Register(".*", (*) => 0)
        SetInput(bar, "extension input"), bar.Submit()
        Assert(bar.inputHistory[1] = "extension input", "registered handlers also record input")
        bar.Show(), bar.Focus()
        Assert(bar.IsForeground(), "keyboard undo test focuses only the test input")
        SetInput(bar, "modifier draft")
        SendEvent "^{Up}"
        Sleep 50
        Assert(!bar.SuggestActive() && bar.GetText() = "modifier draft", "real Ctrl+Up retains native editing without opening history")
        SetInput(bar, "modifier draft")
        SendEvent "+{Up}"
        Sleep 50
        Assert(!bar.SuggestActive() && bar.GetText() = "modifier draft", "real Shift+Up retains text selection without opening history")
        SetInput(bar, "keyboard undo draft")
        HistoryKey(bar, 0x26), host.BarEnter()
        SendEvent "^z"
        Sleep 100
        Assert(bar.GetText() = "keyboard undo draft", "real Ctrl+Z restores the draft through native keyboard handling")
        SetInput(bar, "second Enter draft")
        sent := host.sent
        HistoryKey(bar, 0x26), host.BarEnter()
        Assert(bar.GetText() = "extension input" && host.sent = sent, "first Enter applies local history only")
        host.BarEnter()
        Assert(host.sent = "extension input" && bar.GetText() = "", "second Enter sends the applied input normally")
        TestLog("All input history checks passed.")
    } catch as err {
        TestLog("FAIL " err.Message " at " err.File " line " err.Line)
        ExitApp 1
    } finally {
        if bar
            bar.Destroy()
        if foreground && Win32.IsWindow(foreground)
            try WinActivate "ahk_id " foreground
    }
}
RunInputHistoryChecks()
ExitApp 0
