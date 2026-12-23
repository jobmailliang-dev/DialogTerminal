#Requires AutoHotkey v2.0
#Warn All, StdOut
#Include Completion.test.ahk

OnError(PreviewError)
Config.Name := "DialogTerminal 补全用例"
previewHasClink := HostEnv.GetOwnPropDesc("HasClink")
HostEnv.DefineProp("HasClink", {Call: (*) => true})
global DemoBar := CommandBar(A_ScreenDPI / 96)
HostEnv.DefineProp("HasClink", previewHasClink)
global DemoHost := CompletionHost(DemoBar)
DemoBar.gui.Opt("-ToolWindow +Caption +E0x40000")
SetTimer DemoBar.completion.refreshFn, 0
DemoBar.completion.history.items := ["git checkout main", "git checkout topic", "git cherry-pick abc", "cd D:\work\项目"]
DemoBar.OnSuggestPick((idx) => DemoBar.completion.Accept(idx))
DemoBar.Show()
DemoBar.Focus()
DemoBar.SetText("git ch")
if A_Args.Length && A_Args[1] = "--list"
    DemoBar.completion.Open()
OnExit((*) => DemoBar.Destroy())
SetTimer(() => ExitApp(), -30000)
Persistent

PreviewError(err, *) {
    FileAppend(err.Message " at " err.Line "`n", A_ScriptDir "\preview.error.log", "UTF-8")
    ExitApp 1
}

#HotIf IsSet(DemoHost) && DemoHost.BarSuggestActive()
Up::DemoHost.BarNav(-1)
Down::DemoHost.BarNav(1)
#HotIf IsSet(DemoHost) && DemoHost.BarInputActive()
Enter::DemoHost.BarEnter()
+Enter::DemoHost.BarNewline()
Esc::DemoHost.BarEsc()
#HotIf
