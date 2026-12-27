#Requires AutoHotkey v2.0
#SingleInstance Off
#Warn All, StdOut
#Include ..\src\Config.ahk
#Include ..\src\Win32.ahk
#Include ..\src\Badge.ahk
#Include ..\src\Proc.ahk
#Include ..\src\HostEnv.ahk
#Include ..\src\Tools.ahk
#Include ..\src\Settings.ahk
#Include ..\src\ToolState.ahk
#Include ..\src\SettingsDialog.ahk
#Include ..\src\Terminals.ahk
#Include ..\src\Layout.ahk
#Include ..\src\ScrollPanel.ahk
#Include ..\src\ClinkHistory.ahk
#Include ..\src\BarCompletion.ahk
#Include ..\src\CommandBar.ahk
#Include ..\src\ToolMenu.ahk
#Include ..\src\DialogTerminal.ahk

OnError((err, *) => (TestLog(err.Message "`n" err.Stack), ExitApp(1)))

class ResetTestManager {
    nextId := 0
    NextBadgeId() => ++this.nextId
}

AnswerLayout(button := "") {
    dialog := WinWait(Config.Name " 智能排布 ahk_pid " DllCall("GetCurrentProcessId"), , 2)
    if !dialog
        throw Error("Layout dialog did not open")
    if button = "Escape"
        ControlSend "{Esc}", , "ahk_id " dialog
    else if button
        ControlClick button, "ahk_id " dialog
    else
        WinClose "ahk_id " dialog
}

Check(ok, message) {
    if !ok
        throw Error(message)
    TestLog "PASS " message
}

TestLog(text) {
    try FileAppend(text "`n", A_ScriptDir "\ResetLayout.test.log", "UTF-8")
    try FileAppend(text "`n", "*", "UTF-8")
}

SpawnPeer(peers, *) {
    peer := Gui("+ToolWindow", "Reset layout test terminal")
    peers[peer.Hwnd] := peer
    peer.Show()
    return {hwnd: peer.Hwnd, pid: 0, title: "Reset layout test", id: Terminals.NextId()}
}

FocusBar(group) {
    deadline := A_TickCount + 3000
    while A_TickCount < deadline {
        group.bar.Show(), group.bar.Focus()
        if group.BarActive()
            return true
        Sleep 100
    }
    return false
}

CheckCentered(group, work, message) {
    left := work.right, right := work.left
    for window in group.floaters {
        WinGetPos &x, , &w, , "ahk_id " window.hwnd
        left := Min(left, x), right := Max(right, x + w)
    }
    margin := group.scroll.max ? Layout.Margin(group.scale) : 0
    l := left - work.left, r := work.right - right
    Check(l >= 0 && r >= margin && (Abs(l - r) <= 1 || (r = margin && l < r)), message " (" l ", " r ")")
}

RunChecks() {
    foreground := Win32.Fg(), peers := Map(), group := 0
    spawn := Terminals.GetOwnPropDesc("Spawn")
    Terminals.DefineProp("Spawn", {Call: SpawnPeer.Bind(peers)})
    try {
        Settings.Load()
        group := DialogTerminal(ResetTestManager())
        group.pinned := true
        group.Start()
        item := group.NewFloater()
        SetTimer group.watchFn, 0
        Check(group.floaters.Length = 1 && group.IsFloater(item.hwnd), "the test terminal is managed")

        Check(FocusBar(group), "the command bar holds the focus while a draft is typed")
        group.bar.SetText("@1 echo draft")
        Sleep 100
        Check(group.previewId = item.id, "the draft previews its target terminal")
        Check(group.bar.GetText() = "@1 echo draft", "the draft is ready before layout")

        group.ResetLayout()
        Check(group.previewId = item.id, "first press waits without changing layout")
        SetTimer AnswerLayout, -100
        group.ResetLayout()
        Sleep Config.LayoutConfirmMs + 100
        Check(group.previewId = item.id, "cancelled double press never runs the single layout")
        Check(group.bar.GetText() = "@1 echo draft", "cancelling the reset prompt keeps the command bar draft")
        Check(group.BarActive(), "cancelling the reset prompt returns the focus to the command bar")

        group.ResetLayout()
        Sleep Config.LayoutConfirmMs + 100
        Check(group.bar.GetText() = "@1 echo draft", "a single layout press keeps the command bar draft")
        Check(!item.preview && !group.previewId, "the delayed single press releases the preview pin")

        WinMove 320, 240, 300, 200, "ahk_id " item.hwnd
        Sleep 150
        group.ResetLayout()
        SetTimer AnswerLayout.Bind("调整布局"), -100
        group.ResetLayout()
        bar := group.bar.Rect()
        work := Win32.MonitorAt(bar.x + bar.w // 2, bar.y + bar.h // 2)
        WinGetPos , &cy, &cw, &ch, "ahk_id " item.hwnd
        Check(cw = 300 && ch = 200 && cy = group.DefaultPos(300, 200).y, "compact moves the window without resizing it")
        CheckCentered(group, work, "compact centers a single window")
        Check(group.BarActive() && group.bar.GetText() = "@1 echo draft", "compact keeps the draft and focus")
        group.ResetLayout()
        SetTimer AnswerLayout.Bind("恢复大小和位置"), -100
        group.ResetLayout()
        Sleep 150
        Check(group.bar.GetText() = "@1 echo draft", "confirming the reset keeps the command bar draft")
        Check(item.w = Round(Config.DefaultSize * group.scale) && item.h = Round(Config.DefaultSize * group.scale)
            , "confirming the reset restores the default size")
        Check(item.y = group.DefaultPos(item.w, item.h).y, "restore returns to the default height above the bar")
        CheckCentered(group, work, "restore centers a single window")
        group.bar.Clear()
        s := group.scale, gap := Round(Config.GridGap * s), full := work.right - work.left
        other := group.NewFloater()
        group.NewFloater()
        group.NewFloater()
        SetTimer group.watchFn, 0
        half := (full - gap) // 2, height := (bar.y - work.top) * 2 // 3
        for i, window in group.floaters
            WinMove work.left, work.top, i <= 2 ? half : half - Layout.Margin(s), height, "ahk_id " window.hwnd
        group.SmartLayout("compact")
        group.ScrollFloaters(-999)
        expected := 2 * (height + gap) - (bar.y - work.top)
        startY := item.y
        Check(group.scroll.max = expected && Min(item.y, other.y) = work.top, "compact fits four windows in two scrolling rows")
        CheckCentered(group, work, "wide compact rows leave room for the scrollbar")
        group.ScrollFloaters(999)
        Check(group.scroll.max = expected && item.y = startY - expected, "scrolling preserves compact rows")
        for i, window in group.floaters {
            WinGetPos , &wy, &ww, &wh, "ahk_id " window.hwnd
            Check(ww = (i <= 2 ? half : half - Layout.Margin(s)) && wh = height && wy + wh <= bar.y - gap
                , "compact preserves window " i " and clears the bar")
        }

        group.NewFloater()
        SetTimer group.watchFn, 0
        group.scroll.Reset()
        width := full * 37 // 100
        for i, window in group.floaters
            WinMove work.left + Mod(i - 1, 2) * (width + gap), work.top + ((i - 1) // 2) * (height + gap)
                , width, height, "ahk_id " window.hwnd
        group.SyncPositions()
        plan := Layout.Compact(group.floaters, gap, work, bar, s, 0)
        for i, p in plan.positions {
            if p.y < work.bottom
                continue
            active := group.floaters[i]
            if active.y != work.top {
                WinMove active.x, active.y, , , "ahk_id " item.hwnd
                WinMove work.left, work.top, , , "ahk_id " active.hwnd
            }
            break
        }
        group.SyncPositions(), group.FocusFloater(active)
        group.ResetLayout()
        Check(active.y = work.top && Win32.Fg() = active.hwnd, "active terminal starts in the first row")
        SetTimer AnswerLayout.Bind("调整布局"), -100
        group.ResetLayout()
        WinGetPos , &wy, , &wh, "ahk_id " active.hwnd
        group.scroll.gui.GetPos(&sx, , &sw)
        Check(sx + sw = work.right && sw = Round(Config.ScrollbarWidth * s), "two columns keep the fixed-width scrollbar at the right edge")
        Check(Win32.Fg() = active.hwnd && wy >= work.top && wy + wh <= bar.y - gap, "compact keeps the focused terminal visible")
        CheckCentered(group, work, "compact centers both columns after revealing the active terminal")
        SetTimer group.watchFn, 0
        sc := group.scroll
        sc.gui.Move(work.left + full // 2, sc.top, sw + 5, sc.bottom - sc.top)
        group.ScrollFloaters(-999)
        sc.gui.GetPos(&sx, , &sw)
        CheckCentered(group, work, "scrolling keeps the compact columns centered")
        Check(sx + sw = work.right && sw = Round(Config.ScrollbarWidth * s), "scrolling repairs a displaced scrollbar")
        sc.Show(work.right - 300, sc.top, sc.bottom - sc.top, s, sc.max, sc.pos, sc.step, group.bar.hwnd)
        group.WatchFloaters()
        sc.gui.GetPos(&sx, , &sw)
        Check(sx + sw = work.right, "idle scrollbar follows the current work area")
        group.SmartLayout("restore")
        CheckCentered(group, work, "restore centers the default-size windows")
        if sc.max {
            group.ScrollFloaters(999)
            CheckCentered(group, work, "scrolling keeps restored windows centered")
            sc.gui.GetPos(&sx, , &sw)
            Check(sx + sw = work.right && sw = Round(Config.ScrollbarWidth * s), "restore keeps the scrollbar at the right edge")
        }
    } finally {
        if group
            group.Shutdown()
        Terminals.DefineProp("Spawn", spawn)
        for hwnd, peer in peers
            try peer.Destroy()
        if foreground && Win32.IsWindow(foreground)
            try WinActivate "ahk_id " foreground
    }
}

RunChecks()
ExitApp 0
