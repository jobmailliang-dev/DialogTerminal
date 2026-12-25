#Requires AutoHotkey v2.0
#Warn All, StdOut
#Include Completion.test.ahk

class TitleTestManager {
    NextBadgeId() => 1
}

AssertBadgeCorner(item) {
    deadline := A_TickCount + 3000
    client := Buffer(16), origin := Buffer(8, 0), badge := Buffer(16)
    Loop {
        if DllCall("GetClientRect", "ptr", item.hwnd, "ptr", client) && Win32.IsVisible(item.badge.hwnd) {
            DllCall("ClientToScreen", "ptr", item.hwnd, "ptr", origin)
            DllCall("GetWindowRect", "ptr", item.badge.hwnd, "ptr", badge)
            above := item.hwnd
            while above && above != item.badge.hwnd
                above := DllCall("GetWindow", "ptr", above, "uint", 3, "ptr")
            if Abs(NumGet(badge, 8, "int") - NumGet(origin, 0, "int") - NumGet(client, 8, "int") + item.badge.gap) <= 1
                && Abs(NumGet(badge, 12, "int") - NumGet(origin, 4, "int") - NumGet(client, 12, "int") + item.badge.gap) <= 1
                && above = item.badge.hwnd
                break
        }
        if A_TickCount >= deadline
            throw Error("real terminal badge did not follow window events")
        Sleep 20
    }
    TestLog("PASS real terminal badge follows window events")
}

Write(A_ScriptDir "\WindowTitle.test.log", "")
group := 0, foreground := Win32.Fg()
try {
    Settings.Load()
    group := DialogTerminal(TitleTestManager())
    group.Start()
    item := group.NewFloater()
    Assert(!!item, "real terminal window starts")
    TestLog("Terminal window class: " Win32.ClassName(item.hwnd))
    SetTimer group.watchFn, 0
    Sleep 200
    AssertBadgeCorner(item)
    style := WinGetStyle("ahk_id " item.hwnd)
    WinActivate "ahk_id " item.hwnd
    Assert(WinWaitActive("ahk_id " item.hwnd, , 1), "terminal activates for keyboard and mouse moves")
    WinGetPos &beforeX, &beforeY, , , "ahk_id " item.hwnd
    PostMessage 0x112, 0xF010, 0, , "ahk_id " item.hwnd
    info := Buffer(72, 0), deadline := A_TickCount + 2000
    NumPut("uint", info.Size, info)
    threadId := DllCall("GetWindowThreadProcessId", "ptr", item.hwnd, "ptr", 0)
    while DllCall("GetGUIThreadInfo", "uint", threadId, "ptr", info) && !(NumGet(info, 4, "uint") & 2) && A_TickCount < deadline
        Sleep 10
    Assert(NumGet(info, 4, "uint") & 2, "terminal enters native keyboard move mode")
    SendEvent "{Right 3}{Down 2}{Enter}"
    Sleep 100
    WinGetPos &afterX, &afterY, , , "ahk_id " item.hwnd
    Assert(beforeX != afterX || beforeY != afterY, "native keyboard move changes the terminal position")
    AssertBadgeCorner(item)
    WinSetStyle "+0xC00000", "ahk_id " item.hwnd
    DllCall("SetWindowPos", "ptr", item.hwnd, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x37)
    CoordMode "Mouse", "Screen"
    MouseGetPos &mouseX, &mouseY
    try MouseClickDrag "Left", afterX + 70, afterY + 12, afterX + 150, afterY + 52, 10
    finally MouseMove mouseX, mouseY, 0
    WinGetPos &dragX, &dragY, , , "ahk_id " item.hwnd
    Assert(dragX != afterX || dragY != afterY, "native mouse drag changes the terminal position")
    AssertBadgeCorner(item)
    WinSetStyle "-0xC00000", "ahk_id " item.hwnd
    DllCall("SetWindowPos", "ptr", item.hwnd, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x37)
    AssertBadgeCorner(item)
    WinGetPos &x, &y, &w, &h, "ahk_id " item.hwnd
    WinMove x + 30, y + 20, w + 20, h + 20, "ahk_id " item.hwnd
    AssertBadgeCorner(item)
    WinSetStyle style, "ahk_id " item.hwnd
    DllCall("SetWindowPos", "ptr", item.hwnd, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x37)
    AssertBadgeCorner(item)
    originalTab := Win32.ActiveTitle(item.hwnd), storedTab := item.tabs[1].title
    expected := Win32.ClassName(item.hwnd) = "CASCADIA_HOSTING_WINDOW_CLASS" ? "Terminal(1)" : "命令提示符(1)"
    Assert(WinGetTitle("ahk_id " item.hwnd) = expected, "real application window displays its numbered title")
    group.ApplyRename(item, "后端")
    Sleep 100
    Assert(WinGetTitle("ahk_id " item.hwnd) = "后端", "real application window accepts a Chinese name")
    Assert(item.tabs[1].title = storedTab && Win32.ActiveTitle(item.hwnd) = originalTab, "application rename leaves tab identity unchanged")
    Assert(Terminals.Activate(item, 1), "tab activation still works after renaming")
    group.ApplyRename(item, "日志")
    Assert(WinGetTitle("ahk_id " item.hwnd) = "日志", "real application window can be renamed again")
    TestLog("All real window title checks passed.")
} catch as err {
    TestLog("FAIL " err.Message " at " err.File " line " err.Line)
    ExitApp 1
} finally {
    if group
        group.Shutdown()
    if foreground && Win32.IsWindow(foreground)
        try WinActivate "ahk_id " foreground
}
ExitApp 0
