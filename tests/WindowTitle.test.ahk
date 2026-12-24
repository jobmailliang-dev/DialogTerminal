#Requires AutoHotkey v2.0
#Warn All, StdOut
#Include Completion.test.ahk

class TitleTestManager {
    NextBadgeId() => 1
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
