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
        work := {left: 0, top: 0, right: 1200, bottom: 800}
        bar := {x: 150, y: 720, w: 900, h: 80}
        item.x := item.y := "", item.w := 900, item.h := 832
        for offset in [124, 62, 0] {
            group.scroll.pos := offset
            group.ApplyPack([item], 12, work, bar, 1.5)
            group.scroll.gui.GetPos(&sx, , &sw)
            Check(sx + sw = work.right, "narrow layout keeps scrollbar at screen edge")
            Check(group.scroll.max = 124 && group.scroll.pos = offset, "tall window starts at " offset)
            Loop 3 {
                group.RevealFloater(item)
                Check(group.scroll.pos = offset && item.y = -offset, "repeat reveal preserves " offset)
            }
        }
        group.SmartLayout("restore")
        other := group.NewFloater()
        SetTimer group.watchFn, 0
        bar := group.bar.Rect(), s := group.scale, gap := Round(Config.GridGap * s)
        work := Win32.MonitorAt(bar.x + bar.w // 2, bar.y + bar.h // 2)
        x := work.left + 100, y := work.top + 100
        WinMove x, y, 300, 240, "ahk_id " item.hwnd
        WinMove x + 50, y + 240 + gap, 320, 200, "ahk_id " other.hwnd
        group.ResetLayout()
        SetTimer AnswerLayout.Bind("Escape"), -100
        group.ResetLayout()
        WinGetPos &ex, &ey, &ew, &eh, "ahk_id " other.hwnd
        Check(ex = x + 50 && ey = y + 240 + gap && ew = 320 && eh = 200, "Escape keeps the original unaligned layout")
        group.ResetLayout()
        Sleep Config.LayoutConfirmMs + 100
        WinGetPos &bx, &by, &bw, &bh, "ahk_id " other.hwnd
        Check(bx = x && by = y + 240 + gap && bw = 320 && bh = 200, "single press aligns only the lower window's left edge")
        WinMove x + 300 + gap, y, 300, 240, "ahk_id " other.hwnd
        group.SyncPositions(), group.FocusFloater(item)
        group.AdjustEdge("right", true)
        WinGetPos &ax, , &aw, , "ahk_id " item.hwnd
        WinGetPos &bx, , , , "ahk_id " other.hwnd
        Check(aw > 300 && ax + aw + gap <= bx && ax = x, "right growth keeps left edge and clears the moved neighbor")
        group.AdjustEdge("left", true)
        WinGetPos &lx, &ly, &lw, &lh, "ahk_id " item.hwnd
        Check(lx < ax && lx + lw = ax + aw, "left growth keeps right edge")
        group.AdjustEdge("up", true)
        WinGetPos , &uy, , &uh, "ahk_id " item.hwnd
        Check(uy < ly && uy + uh = ly + lh, "upward growth keeps bottom edge")
        group.AdjustEdge("down", true)
        WinGetPos , &dy, , &dh, "ahk_id " item.hwnd
        Check(dy = uy && dh > uh, "downward growth keeps top edge")

        limit := Layout.AvailWidth(work, s)
        for window in group.floaters
            WinMove work.left, work.top, limit, (work.bottom - work.top) // 2, "ahk_id " window.hwnd
        group.SyncPositions()
        group.ZoomFloaters(1)
        Check(group.scroll.max && group.scroll.bottom = bar.y - gap, "scrollbar ends above command bar")
        group.ScrollFloaters(999)
        group.scroll.gui.GetPos(&sx, , &sw)
        Check(sx + sw = work.right, "wide layout keeps scrollbar at screen edge")
        bottom := work.top
        for window in group.floaters {
            WinGetPos &wx, &wy, &ww, &wh, "ahk_id " window.hwnd
            Check(ww = limit && wx >= work.left && wx + ww <= work.right, "global zoom fits the available width")
            bottom := Max(bottom, wy + wh)
        }
        Check(bottom = bar.y - gap, "scrolling reveals the last window above the command bar")

        full := work.right - work.left
        WinMove work.left, work.top, full, 300, "ahk_id " other.hwnd
        group.ZoomFloaters(1)
        WinGetPos &wx, , &ww, &wh, "ahk_id " other.hwnd
        Check(wx = work.left && ww = full && wh = 315, "global zoom preserves full width and grows height independently")

        group.NewFloater()
        SetTimer group.watchFn, 0
        for window in group.floaters {
            window.w := limit, window.h := (bar.y - work.top) // (window = item ? 2 : 3)
            window.x := window.y := ""
        }
        group.scroll.Reset()
        group.LayoutFloaters(true)
        group.ScrollFloaters(999)
        original := {x: item.x, y: item.y}, target := group.DefaultPos(item.w, item.h)
        Check(FocusBar(group) && group.scroll.max, "three windows with a scrolling layout")
        group.bar.SetText("@1 ")
        draft := "modules:"
        for name in StrSplit("agent quartz mdc tpm dnc visual trace tool andon lms energy perf fms cps spc workflow social tdm aps", " ")
            draft .= Chr(13) Chr(10) "  " name ": true"
        group.bar.ReplaceSelection(draft)
        Sleep Config.RecallMs + 100
        raised := group.DefaultPos(item.w, item.h)
        WinGetPos &px, &py, , , "ahk_id " item.hwnd
        Check(raised.y < target.y && px = raised.x && py = raised.y, "multiline draft keeps @1 above the taller command bar")
        group.bar.SetText("@1")
        group.BarEnter()
        group.BarEnter()
        Sleep Config.RecallMs + 100
        WinGetPos &px, &py, , , "ahk_id " item.hwnd
        Check(group.bar.GetText() = "@1 " && group.previewId = item.id && Win32.Fg() = item.hwnd
            && px = target.x && py = target.y, "two Enters keep @1 above the command bar")
        group.bar.Clear()
        Sleep Config.RecallMs + 100
        Check(item.x = original.x && item.y = original.y, "removing @1 restores the original position")
        group.NewFloater()
        SetTimer group.watchFn, 0
        group.scroll.Reset()
        for window in group.floaters {
            window.w := (full - gap) // 2, window.h := (bar.y - gap - work.top) * 47 // 100
            window.x := window.y := ""
        }
        group.LayoutFloaters(true)
        group.FocusFloater(item)
        Check(!group.scroll.max && Win32.Fg() = item.hwnd, "four terminals fit before zoom")
        group.ZoomFloaters(1)
        WinGetPos , &wy, , &wh, "ahk_id " item.hwnd
        Check(group.scroll.max && Win32.Fg() = item.hwnd && wy >= work.top && wy + wh <= bar.y - gap
            , "zoom keeps the active terminal visible after switching to a single column")

        ; Cross the vertical scroll threshold while three columns still fit.
        width := (Layout.AvailWidth(work, s) - 2 * gap) * 3 // 10
        height := (bar.y - work.top - 2 * gap) // 2
        for window in group.floaters {
            window.w := width, window.h := height
            window.x := window.y := ""
        }
        group.LayoutFloaters(true)
        group.FocusFloater(group.floaters[4])
        for step in [1, -1] {
            group.ZoomFloaters(step)
            Check((group.scroll.max > 0) = (step > 0), "zoom toggles vertical scrolling")
            for i, window in group.floaters {
                WinGetPos &wx, &wy, , , "ahk_id " window.hwnd
                Check(wx = item.x + Mod(i - 1, 3) * (item.w + gap) && wy = item.y + (i = 4) * (item.h + gap)
                    , "zoom keeps three columns while revealing the fourth terminal")
            }
        }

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

        group.HideFloaters(false)
        Check(WinWaitClose("ahk_id " item.hwnd, , 2), "the compact window is hidden before showing it again")
        group.ShowFloaters()
        SetTimer group.watchFn, 0
        Check(group.scroll.max = expected && group.scroll.pos = expected, "showing the windows preserves compact rows and offset")
        group.bar.SetText("first`r`nsecond")
        growth := bar.y - group.bar.Rect().y
        Check(growth > 0 && group.scroll.max = expected + growth, "only the extra line increases the compact scroll range")
        group.bar.Clear()
        Check(group.scroll.max = expected, "clearing the draft restores the compact scroll range")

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
