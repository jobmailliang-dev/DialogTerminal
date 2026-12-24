#Requires AutoHotkey v2.0
#Include Completion.test.ahk

CheckSingleScrollbar(bar) {
    hwnd := bar.suggestLbHwnd
    style := DllCall("GetWindowLongW", "ptr", hwnd, "int", -16, "uint")
    Assert(!(style & 0x300000), "native scrollbars stay disabled")
    rect := Buffer(16)
    DllCall("GetClientRect", "ptr", hwnd, "ptr", rect)
    bar.suggestLb.GetPos(, , &width)
    Assert(NumGet(rect, 8, "int") = width, "no nonclient scrollbar consumes list width")
}

RunScrollbarChecks() {
    Write(A_ScriptDir "\SuggestScrollbar.test.log", "")
    bar := 0
    try {
        for scale in [1, 1.5, 2] {
            bar := CommandBar(scale)
            SetTimer bar.completion.refreshFn, 0
            labels := []
            Loop 80
                labels.Push("candidate " A_Index)
            bar.ShowSuggest(labels, 1, "history")
            Assert(bar.suggestSbW = Round(6 * scale), "custom scrollbar width follows DPI")
            CheckSingleScrollbar(bar)
            bar.UpdateSuggest(80)
            CheckSingleScrollbar(bar)
            Assert(bar.SuggestScrollInfo().first = 68, "keyboard selection scrolls to final row")
            CommandBar.SM(bar.suggestLbHwnd, 0x020A, 120 << 16)
            Assert(bar.SuggestScrollInfo().first = 65, "mouse wheel scrolls the list")
            CheckSingleScrollbar(bar)
            x := bar.suggestW - bar.suggestPad - bar.suggestSbW // 2
            y := bar.suggestPad + 1
            CommandBar.SM(bar.suggestGui.Hwnd, 0x0201, 1, x | (y << 16))
            CommandBar.SM(bar.suggestGui.Hwnd, 0x0200, 1, x | (bar.suggestPad << 16))
            CommandBar.SM(bar.suggestGui.Hwnd, 0x0202, 0, x | (bar.suggestPad << 16))
            Assert(!bar.suggestDrag && bar.SuggestScrollInfo().first = 0, "custom track click and drag reach top")
            bar.suggestLb.Move(, , bar.w - 30, bar.suggestIh * 10)
            CheckSingleScrollbar(bar)
            bar.HideSuggest()
            bar.ShowSuggest(["one", "two"], 1, "history")
            Assert(!bar.SuggestScrollInfo(), "short lists have no custom scrollbar")
            CheckSingleScrollbar(bar)
            bar.ShowSuggest(labels, 40, "history")
            CheckSingleScrollbar(bar)
            bar.Destroy(), bar := 0
        }
        TestLog("All scrollbar checks passed.")
    } catch as err {
        TestLog("FAIL " err.Message " at " err.Line)
        ExitApp 1
    } finally {
        if bar
            bar.Destroy()
    }
}
RunScrollbarChecks()
ExitApp 0
