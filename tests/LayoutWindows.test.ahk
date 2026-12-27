#Requires AutoHotkey v2.0
#SingleInstance Off
#Include Completion.test.ahk
#Include ..\src\SettingsDialog.ahk
#Include ..\src\Tray.ahk
#Include ..\src\DesktopManager.ahk

; Use real terminals and the default keys, scoped to the test's foreground terminals.
RunWindowLayout() {
    foreground := Win32.Fg()
    Settings.Load()
    manager := DesktopManager()
    try {
        keys := Settings.DefaultKeys()
        HotIf(manager.hkCondActive)
        for id in ["AddFloater", "ResizeDown", "ResetLayout"]
            Hotkey "$" keys[id], manager.hkActions[id]
        HotIf()
        SendLevel 1
        manager.OpenFloater()
        group := manager.CurrentGroup(), right := group.floaters[1]
        scale := group.scale, gap := Round(Config.GridGap * scale), size := Round(Config.DefaultSize * scale)
        TestLog(Win32.ClassName(right.hwnd) " DPI=" A_ScreenDPI " default=" size " gap=" gap)
        bar := group.bar.Rect(), work := Win32.MonitorAt(bar.x, bar.y)
        lowerY := work.top + size + gap, lowerH := bar.y - lowerY - 3 * gap
        rightX := work.left + Round(2.2 * size), rightY := work.top + 3 * gap
        rightW := work.right - rightX - Round(0.05 * size), rightH := bar.y - rightY - 2 * gap
        if lowerH < Round(Config.MinHeight * scale) || rightW < Round(Config.MinWidth * scale) {
            TestLog("SKIP screen too small for the default-size two-row fixture")
            return
        }
        group.pinned := true
        lower := AddTerminal(group, right, keys), upper := AddTerminal(group, lower, keys)
        WinMove rightX, rightY, rightW, rightH, "ahk_id " right.hwnd
        WinMove work.left + Round(0.11 * size), lowerY, size, lowerH, "ahk_id " lower.hwnd
        WinMove work.left + Round(0.19 * size), work.top, size, size, "ahk_id " upper.hwnd
        Sleep 200
        big := Measure(right), bottom := Measure(lower)
        Assert(Measure(upper).w = size && Measure(upper).h = size, "upper console starts at the program default size")
        group.FocusFloater(upper)
        Loop 8 {
            before := Measure(upper)
            Press(upper, keys["ResizeDown"])
            after := Measure(upper)
            if after.h >= before.h || after.w > before.w
                throw Error("Alt+- did not shrink the active terminal")
            if after.x != before.x + (before.w - after.w) // 2
                throw Error("Console drifted horizontally at its minimum width")
        }
        small := Measure(upper)
        Assert(SameWindow(right, big) && SameWindow(lower, bottom), "shrinking preserves the other two terminals")
        added := AddTerminal(group, upper, keys), slot := Measure(added)
        Assert(slot.w = size && slot.h = size, "Ctrl+N creates a default-sized terminal")
        Assert(SameWindow(right, big) && SameWindow(lower, bottom) && SameWindow(upper, small), "all three old terminals stay put")
        Assert(slot.x = small.x + small.w + gap && slot.y = work.top, "fill the opening on the right of the upper terminal")
        Assert(!group.scroll.max, "no scroll is needed")
        Press(added, keys["ResetLayout"])
        Sleep Config.LayoutConfirmMs
        Assert(SameWindow(right, big) && SameWindow(lower, bottom) && SameWindow(upper, small) && SameWindow(added, slot)
            , "single Ctrl+Alt+M keeps positions and sizes")

        ; Close the fourth window, reduce the opening, then insert again.
        Win32.Close(added.hwnd)
        WaitCount(group, 3)
        expectedX := big.x - size - small.w - 2 * gap
        WinMove expectedX + Round(0.14 * size), small.y, , , "ahk_id " upper.hwnd
        Sleep 150
        added := AddTerminal(group, upper, keys), slot := Measure(added)
        small.x := expectedX
        Assert(SameWindow(right, big) && SameWindow(lower, bottom) && SameWindow(upper, small), "only the upper console shifts by the missing width")
        Assert(slot.x = expectedX + small.w + gap && slot.y = work.top && slot.w = size && slot.h = size
            , "the new default-sized terminal fits between the upper and right consoles")
        WinMove expectedX + 3 * gap, small.y, , , "ahk_id " upper.hwnd
        Press(added, keys["ResetLayout"])
        Sleep Config.LayoutConfirmMs
        Assert(SameWindow(right, big) && SameWindow(lower, bottom) && SameWindow(upper, small) && SameWindow(added, slot)
            , "Ctrl+Alt+M resolves a real overlap with the same local movement")
    } finally {
        manager.Shutdown()
        if foreground && Win32.IsWindow(foreground)
            try WinActivate "ahk_id " foreground
    }
}

Press(item, keys) {
    if !WinActive("ahk_id " item.hwnd)
        throw Error("Test terminal lost focus")
    SendEvent keys
    Sleep 150
}

WaitCount(group, count) {
    deadline := A_TickCount + 5000
    while group.floaters.Length != count && A_TickCount < deadline
        Sleep 25
    if group.floaters.Length != count
        throw Error("Expected " count " terminals, got " group.floaters.Length)
    Sleep 200
}

AddTerminal(group, source, keys) {
    count := group.floaters.Length
    group.FocusFloater(source)
    Press(source, keys["AddFloater"])
    WaitCount(group, count + 1)
    return group.floaters[count + 1]
}

Measure(item) {
    WinGetPos &x, &y, &w, &h, "ahk_id " item.hwnd
    return {x: x, y: y, w: w, h: h}
}

SameWindow(item, expected) {
    actual := Measure(item)
    return actual.x = expected.x && actual.y = expected.y && actual.w = expected.w && actual.h = expected.h
}

Write(A_ScriptDir "\LayoutWindows.test.log", "")
try RunWindowLayout()
catch as failure {
    TestLog("FAIL " failure.Message " " failure.Stack)
    ExitApp 1
}
ExitApp 0
