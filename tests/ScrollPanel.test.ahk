#Requires AutoHotkey v2.0
#Warn All, StdOut
#Include ..\src\Config.ahk
#Include ..\src\Win32.ahk
#Include ..\src\ScrollPanel.ahk

OnError((err, *) => (TestLog(err.Message), ExitApp(1)))
owner := Gui("+ToolWindow")
initial := ScrollPanel((*) => 0)
try {
    for right in [600, 900, 600] {
        initial.Show(right, 20, 360, 1.25, 180, 0, 80, owner.Hwnd)
        initial.gui.GetPos(&actualX, &actualY, &actualW, &actualH)
        if actualX + actualW != right || actualY != 20 || actualW != Round(Config.ScrollbarWidth * 1.25) || actualH != 360
            throw Error("Shown scrollbar does not occupy its requested screen rectangle")
        if right = 900
            initial.Hide()
    }
} finally {
    initial.Destroy()
    owner.Destroy()
}
state := {calls: 0}
panel := ScrollPanel((*) => state.calls++)
panel.gui := Gui()
panel.bar := panel.gui.AddCustom("ClassScrollBar +0x1 w17 h300").Hwnd
panel.top := 50, panel.bottom := 350, panel.step := 120, panel.max := 100000
try {
    for check in [
        {code: 0, start: 500, want: 380},
        {code: 1, start: 500, want: 620},
        {code: 2, start: 500, want: 200},
        {code: 3, start: 500, want: 800},
        {code: 0, start: 20, want: 0},
        {code: 3, start: 99900, want: 100000},
        {code: 6, start: 70000, want: 0},
        {code: 7, start: 500, want: 100000}
    ] {
        panel.pos := panel.displayedPos := check.start, state.calls := 0
        panel.OnScroll(check.code, panel.bar, 0x115, panel.gui.Hwnd)
        if panel.displayedPos != check.start
            throw Error("A scroll request must preserve the displayed offset until placement")
        if panel.pos != check.want || state.calls != 1
            throw Error("Scroll request " check.code " produced " panel.pos "; expected " check.want)
    }
    state.calls := 0
    panel.OnScroll(8, panel.bar, 0x115, panel.gui.Hwnd)
    panel.OnScroll(0, 0, 0x115, panel.gui.Hwnd)
    if panel.pos != 100000 || state.calls != 0
        throw Error("End-scroll and unrelated notifications must not change layout")
    panel.Reset()
    if panel.pos || panel.displayedPos
        throw Error("Reset must clear both offsets")
    TestLog "All scroll panel checks passed."
} finally panel.Destroy()
ExitApp 0

TestLog(text) {
    try FileAppend(text "`n", A_ScriptDir "\ScrollPanel.test.log", "UTF-8")
    try FileAppend(text "`n", "*", "UTF-8")
}
