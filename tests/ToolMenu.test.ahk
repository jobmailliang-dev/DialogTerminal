#Requires AutoHotkey v2.0
#SingleInstance Off
#Warn All, StdOut
#Include Completion.test.ahk
OnError((err, *) => (TestLog("FAIL " err.Message " " err.Stack), ExitApp(1)))

class MenuFixture {
    picked := ""
    restored := 0
    renamed := 0
    stateTag := ""
    bound := false
    Pick(tool, item) => this.picked := tool[2] = "" ? "cmd" : tool[2]
    Checked(item, tool) => this.bound && tool[2] = "claude"
    Status(item, tool) => tool[2] = "claude" ? this.stateTag : ""
    Restore(item) {
        this.restored++
        WinActivate "ahk_id " item.hwnd
    }
    Rename(item) => this.renamed++
}

; Capture the real popup client surface, including its selected and status states.
SaveMenu(popup, path) {
    library := DllCall("LoadLibraryW", "wstr", "gdiplus.dll", "ptr")
    DllCall("RedrawWindow", "ptr", popup.gui.Hwnd, "ptr", 0, "ptr", 0, "uint", 0x101)
    dc := DllCall("GetDC", "ptr", popup.gui.Hwnd, "ptr")
    mem := DllCall("CreateCompatibleDC", "ptr", dc, "ptr")
    bmp := DllCall("CreateCompatibleBitmap", "ptr", dc, "int", popup.w, "int", popup.h, "ptr")
    old := DllCall("SelectObject", "ptr", mem, "ptr", bmp, "ptr")
    DllCall("BitBlt", "ptr", mem, "int", 0, "int", 0, "int", popup.w, "int", popup.h, "ptr", dc, "int", 0, "int", 0, "uint", 0xCC0020)
    DllCall("SelectObject", "ptr", mem, "ptr", old)
    DllCall("DeleteDC", "ptr", mem)
    DllCall("ReleaseDC", "ptr", popup.gui.Hwnd, "ptr", dc)
    startup := Buffer(24, 0), token := 0, bitmap := 0, encoder := Buffer(16)
    NumPut("uint", 1, startup)
    DllCall("gdiplus\GdiplusStartup", "ptr*", &token, "ptr", startup, "ptr", 0)
    try {
        DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", bmp, "ptr", 0, "ptr*", &bitmap)
        DllCall("ole32\CLSIDFromString", "wstr", "{557cf406-1a04-11d3-9a73-0000f81ef32e}", "ptr", encoder)
        Assert(DllCall("gdiplus\GdipSaveImageToFile", "ptr", bitmap, "wstr", path, "ptr", encoder, "ptr", 0) = 0, "actual popup preview saved")
    } finally {
        if bitmap
            DllCall("gdiplus\GdipDisposeImage", "ptr", bitmap)
        DllCall("gdiplus\GdiplusShutdown", "ptr", token)
        DllCall("FreeLibrary", "ptr", library)
        DllCall("DeleteObject", "ptr", bmp)
    }
}

RunMenuChecks() {
Write(A_ScriptDir "\ToolMenu.test.log", "")
Win32.EnableDpiAwareness()
peer := Gui("+ToolWindow", "Menu test owner")
peer.Show("NoActivate x100 y100 w400 h360")
fixture := MenuFixture(), item := {hwnd: peer.Hwnd, x: 100, y: 100}
popup := ToolMenu(ObjBindMethod(fixture, "Pick"), ObjBindMethod(fixture, "Checked"), ObjBindMethod(fixture, "Restore"), ObjBindMethod(fixture, "Status"), ObjBindMethod(fixture, "Rename"))
availableTools := [["命令提示符", ""], ["Claude Code", "claude"], ["Codex", "codex"], ["OpenCode", "opencode"], ["Pi", "pi"]]
out := A_ScriptDir "\previews"
DirCreate out
try {
    popup.Show(item, availableTools, 1)
    Sleep 100
    Assert(popup.open && popup.ready && popup.w = 360 && popup.h = 302, "compact popup opens at the requested size")
    Assert(WinGetControls("ahk_id " popup.gui.Hwnd).Length = 0, "no native buttons or focus rectangles")
    popup.index := 0, popup.Invalidate()
    SaveMenu(popup, out "\popup-normal.png")
    popup.index := 1
    popup.Nav(1)
    Assert(popup.index = 2, "keyboard selects the next row")
    SaveMenu(popup, out "\popup-selected.png")
    fixture.bound := true, fixture.stateTag := "  ● 执行中"
    popup.Refresh()
    SaveMenu(popup, out "\popup-running.png")
    for tag in ["等待确认", "已完成", "失败"] {
        fixture.stateTag := tag, popup.Refresh()
        Assert(popup.states[2].text = tag && popup.states[2].bound, "status and binding are independent of keyboard selection: " tag)
    }
    popup.Nav(-2)
    Assert(popup.index = 6, "Up cycles to rename")
    popup.Nav(1)
    Assert(popup.index = 1, "Down cycles from rename")
    popup.Key(9)
    Assert(popup.open, "unavailable shortcut is ignored")
    CommandBar.SM(popup.gui.Hwnd, 0x0100, 98, 0)
    Assert(fixture.picked = "claude" && !popup.open && fixture.restored = 1, "numpad selection picks once and restores focus")
    popup.Show(item, availableTools, 1)
    CommandBar.SM(popup.gui.Hwnd, 0x0100, 51, 0)
    Assert(fixture.picked = "codex" && !popup.open, "number row selects the corresponding tool")
    popup.Show(item, availableTools, 1)
    popup.Nav(3)
    CommandBar.SM(popup.gui.Hwnd, 0x0100, 13, 0)
    Assert(fixture.picked = "opencode", "Enter confirms keyboard selection")
    popup.Show(item, availableTools, 1)
    point := 30 | (popup.pad + popup.row * 4 + 20) << 16
    CommandBar.SM(popup.gui.Hwnd, 0x0200, 0, point)
    Assert(popup.hover = 5 && popup.index = 1, "hover keeps keyboard selection independent")
    CommandBar.SM(popup.gui.Hwnd, 0x0201, 0, point)
    CommandBar.SM(popup.gui.Hwnd, 0x0202, 0, point)
    Assert(fixture.picked = "pi" && !popup.open, "full row mouse click picks the tool")
    popup.Show(item, availableTools, 1)
    popup.Nav(-1)
    CommandBar.SM(popup.gui.Hwnd, 0x0100, 13, 0)
    Assert(fixture.renamed = 1 && !popup.open, "rename remains reachable from keyboard")
    popup.Show(item, availableTools, 1)
    point := 30 | (popup.pad + popup.row * 5 + 20) << 16
    CommandBar.SM(popup.gui.Hwnd, 0x0201, 0, point)
    CommandBar.SM(popup.gui.Hwnd, 0x0202, 0, point)
    Assert(fixture.renamed = 2, "rename row is mouse clickable")
    popup.Show(item, availableTools, 1)
    popup.Escape()
    Assert(!popup.open && Win32.Fg() = peer.Hwnd && popup.handlers.Count = 0, "Escape restores owner focus and removes callbacks")
    popup.Show(item, availableTools, 1)
    popup.Close(true)
    Assert(!popup.open, "toggle close retains restore behavior")
    for scale in [1, 1.25, 1.5, 2] {
        popup.Show(item, [availableTools[1]], scale)
        popup.gui.GetPos(&x, &y, &w, &h)
        work := Win32.MonitorAt(x, y)
        Assert(popup.w = Round(360*scale) && x >= work.left && y >= work.top && x+w <= work.right && y+h <= work.bottom, "DPI and work area bounds: " scale)
    }
    TestLog("All popup checks passed.")
} catch as err {
    TestLog("FAIL " err.Message " at " err.File " line " err.Line)
    ExitApp 1
} finally {
    popup.Close()
    peer.Destroy()
}
}
RunMenuChecks()
ExitApp 0
