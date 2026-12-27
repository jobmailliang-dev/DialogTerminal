; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class DialogTerminal {
    static Sending := false
    layoutMode := ""
    hasDone := false
    onDoneChange := 0

    __New(manager) {
        Win32.EnableDpiAwareness()
        this.scale := A_ScreenDPI / 96
        this.desktop := Win32.CurrentDesktop(), this.desktopId := Win32.DesktopId(this.desktop)
        this.manager := manager, this.floaters := [], this.floatersHidden := false
        this.lastFloater := 0, this.floaterReturn := 0, this.barReturn := false
        this.sawFloater := false, this.focusGrace := 0, this.previewId := 0, this.suggestItems := [], this.pendingLayout := 0, this.autoHidden := false, this.pinned := false, this.seenFocus := 0
        this.watchFn := ObjBindMethod(this, "WatchFloaters")
        this.pruneFn := ObjBindMethod(this, "CheckFloaters")
        this.animFn := ObjBindMethod(this, "StepMotions")
        this.scroll := ScrollPanel(ObjBindMethod(this, "ApplyScroll"))
        this.menu := ToolMenu(ObjBindMethod(this, "OnMenuPick"), ObjBindMethod(this, "OnMenuChecked"), ObjBindMethod(this, "RestoreMenuFocus"), ObjBindMethod(this, "OnMenuStatus"), ObjBindMethod(this, "OnMenuRename"))
        this.menuFromBar := false
        this.lastStatusSync := 0
        this.tabQuery := 0, this.checkedTabs := "", this.recheckAt := 0
        this.tabFn := ObjBindMethod(this, "FinishTabQuery")
        this.bar := 0
        this.titleHook := 0, this.visibilityHook := 0, this.titleCallback := 0
        this.titleFn := ObjBindMethod(this, "SyncWindowTitles")
        this.badgeFn := ObjBindMethod(this, "SyncBadges")
    }

    Start(*) {
        this.bar := CommandBar(this.scale)
        this.bar.completion.paths.cwdFn := ObjBindMethod(this, "CompletionCwd")
        this.bar.OnTextChange(ObjBindMethod(this, "OnBarChange"))
        this.bar.OnSuggestChange(ObjBindMethod(this, "OnSuggestChange"))
        this.bar.OnSuggestPick(ObjBindMethod(this, "OnSuggestPick"))
        this.bar.OnSuggestStatus(ObjBindMethod(this, "OnBarSuggestStatus"))
        this.bar.OnStatusSummary(ObjBindMethod(this, "StatusSummary"))
        this.bar.OnStatusClick(ObjBindMethod(this, "OpenStatusSuggest"))
        this.bar.OnResize(ObjBindMethod(this, "OnBarResize"))
        if this.titleCallback
            return
        this.titleCallback := CallbackCreate(ObjBindMethod(this, "WindowChanged"), , 7)
        this.titleHook := DllCall("SetWinEventHook", "uint", 0x800B, "uint", 0x800C, "ptr", 0, "ptr", this.titleCallback, "uint", 0, "uint", 0, "uint", 0, "ptr")
        this.visibilityHook := DllCall("SetWinEventHook", "uint", 0x8002, "uint", 0x8003, "ptr", 0, "ptr", this.titleCallback, "uint", 0, "uint", 0, "uint", 0, "ptr")
    }

    HotkeyAction(id, *) {
        switch id {
            case "Toggle": this.OpenFloater()
            case "ResetLayout": this.ResetLayout()
            case "Pin": this.TogglePin()
            case "FocusBar": this.FocusBar()
            case "AddFloater": this.AddFloater()
            case "CloseFloater": this.CloseFloater()
            case "CloseAll": this.CloseFloaters()
            case "PickFloater": this.PickFloater()
            case "MoveUp": this.MoveFloater("up")
            case "MoveDown": this.MoveFloater("down")
            case "MoveLeft": this.MoveFloater("left")
            case "MoveRight": this.MoveFloater("right")
            case "ZoomIn": this.ZoomFloaters(1)
            case "ZoomOut": this.ZoomFloaters(-1)
            case "ResizeUp": this.ResizeFloater(1)
            case "ResizeDown": this.ResizeFloater(-1)
            case "EdgeUp": this.AdjustEdge("up")
            case "EdgeDown": this.AdjustEdge("down")
            case "EdgeLeft": this.AdjustEdge("left")
            case "EdgeRight": this.AdjustEdge("right")
            case "ExpandUp": this.AdjustEdge("up", true)
            case "ExpandDown": this.AdjustEdge("down", true)
            case "ExpandLeft": this.AdjustEdge("left", true)
            case "ExpandRight": this.AdjustEdge("right", true)
            case "ScrollUp": this.ScrollFloaters(-1)
            case "ScrollDown": this.ScrollFloaters(1)
        }
    }

    OpenFloater(*) {
        this.PruneFloaters()
        if this.FloaterShown() {
            if Win32.OnCurrentDesktop(this.ActiveFloater().hwnd) {
                this.HideFloaters()
                return
            }
            this.HideFloaters(false)
        }
        fg := Win32.Fg()
        if fg && !this.IsFloater(fg) && !this.IsBar(fg) && !Win32.Iconic(fg) && !Win32.IsDesktop(fg)
            this.floaterReturn := fg
        Win32.MinimizeUnderDesktop()
        if !this.floaters.Length {
            this.floatersHidden := false
            this.AddFloater()
            return
        }
        this.ShowFloaters()
    }

    AddFloater(*) {
        this.NewFloater()
    }

    NewFloater() {
        if this.floatersHidden
            return
        try this.desktop := Win32.CurrentDesktop(), this.desktopId := Win32.DesktopId(this.desktop)
        keepBar := this.bar && this.bar.IsForeground()
        anchor := this.ActiveFloater()
        SetTimer this.watchFn, 0
        this.focusGrace := A_TickCount + Config.FocusGraceMs
        s := this.scale, w := Round(Config.DefaultSize * s), h := w
        la := Terminals.Spawn()
        if !la {
            if this.FloaterShown()
                SetTimer this.watchFn, Config.WatchInterval
            return
        }
        oldDHW := A_DetectHiddenWindows
        DetectHiddenWindows true
        try {
            WinSetAlwaysOnTop true, "ahk_id " la.hwnd
            tab := {bound: "", tool: "命令提示符", cmd: "", launched: false, pid: la.pid, runAt: 0, title: la.title, id: la.id}
            item := {hwnd: la.hwnd, w: w, h: h, x: "", y: "", moved: false, preview: 0, motion: 0, tabs: [tab], active: 1, id: this.manager.NextBadgeId(), name: ""}
            this.floaters.Push(item)
            cls := Win32.ClassName(item.hwnd)
            item.baseTitle := cls = "CASCADIA_HOSTING_WINDOW_CLASS" ? "Terminal"
                : (cls = "ConsoleWindowClass" ? "命令提示符" : WinGetTitle("ahk_id " item.hwnd))
            item.badge := TerminalBadge(item.hwnd, this.ItemLabel(item), s)
            this.SyncWindowTitle(item)
            this.LayoutFloaters(true, true, anchor)
            try DllCall("ShowWindow", "ptr", la.hwnd, "int", 5)
            this.RevealFloater(item)
            Loop 100 {
                if DllCall("IsWindowVisible", "ptr", la.hwnd)
                    break
                Sleep 10
            }
            this.RaiseFloater(item)
        } finally DetectHiddenWindows oldDHW
        if keepBar {
            this.barReturn := true
            this.bar.Raise()
            if !this.bar.IsForeground()
                this.bar.Refocus()
        } else {
            try WinActivate "ahk_id " la.hwnd
            if Win32.Fg() = la.hwnd {
                this.sawFloater := true, this.barReturn := false
                this.RaiseFloater(item)
            }
            this.bar.Show()
        }
        SetTimer this.pruneFn, Config.WatchInterval
        SetTimer this.watchFn, Config.WatchInterval
        return item
    }

    FocusBar(*) {
        if !this.bar || !this.FloaterShown()
            return
        if this.bar.IsForeground() {
            item := this.FindTokenFloater(this.bar.GetText())
            if !item
                item := this.ActiveFloater()
            if item
                this.FocusFloater(item)
            return
        }
        fg := Win32.Fg()
        for item in this.floaters
            if item.hwnd = fg
                this.lastFloater := item
        this.bar.Focus()
        if this.bar.IsForeground()
            this.barReturn := true
    }

    ItemLabel(item) => item.name != "" ? item.name : String(item.id)

    FindFloater(text) {
        for it in this.floaters
            if Win32.IsWindow(it.hwnd) && StrCompare(this.ItemLabel(it), text, false) = 0
                return it
        return 0
    }

    OnBarSuggestStatus(idx) {
        if idx > this.suggestItems.Length
            return []
        item := this.suggestItems[idx]
        return Win32.IsWindow(item.hwnd) ? ToolState.SuggestStatus(item) : []
    }

    ViewedTab(item, title) {
        if title = "" || Win32.Fg() != item.hwnd
            return 0
        for i, tab in item.tabs
            if tab.title = title {
                item.active := i
                return tab
            }
        return 0
    }

    CheckViewed(item) {
        if this.tabQuery || this.floatersHidden || Win32.Fg() != item.hwnd || (item.HasOwnProp("switching") && item.switching)
            return
        if Win32.ClassName(item.hwnd) != "CASCADIA_HOSTING_WINDOW_CLASS"
            return item.tabs.Length = 1 && ToolState.ClearDone(item.tabs[1])
        this.tabQuery := {item: item, reader: TabQuery(item.hwnd), stale: false}
        SetTimer this.tabFn, 30
    }

    FinishTabQuery() {
        job := this.tabQuery
        if !job || job.reader.Pending()
            return
        SetTimer this.tabFn, 0
        this.tabQuery := 0, item := job.item
        if this.floatersHidden || !this.IsFloater(item.hwnd) || (item.HasOwnProp("switching") && item.switching)
            return
        if job.stale
            return this.CheckViewed(item)
        title := job.reader.Result()
        if title != ""
            this.recheckAt := A_TickCount + 15000
        if ToolState.ClearDone(this.ViewedTab(item, title))
            this.bar.RefreshStatusLight()
    }

    StatusSummary() {
        fg := Win32.Fg(), items := [], current := 0
        for item in this.floaters {
            if !Win32.IsWindow(item.hwnd)
                continue
            if item.hwnd = fg
                current := item
            items.Push(item)
        }
        ; TUI workers can exit without delivering their shutdown event.
        if this.bar.statusState != "idle" && A_TickCount - this.lastStatusSync >= 2000 {
            this.lastStatusSync := A_TickCount
            processes := Terminals.Processes()
            for item in items
                if item.HasOwnProp("tabs") && !(item.HasOwnProp("switching") && item.switching)
                    Terminals.Sync(item, processes)
        }
        summary := ToolState.Summary(items, current)
        ; A background tab may stay unread for hours. Recheck on changes, with a slow fallback for missed events.
        if summary.unread = ""
            this.checkedTabs := ""
        else if !this.tabQuery && !(current.HasOwnProp("switching") && current.switching)
            && (summary.unread != this.checkedTabs || A_TickCount >= this.recheckAt) {
            this.checkedTabs := summary.unread, this.recheckAt := A_TickCount + 3000
            if this.CheckViewed(current)
                summary := ToolState.Summary(items, current)
        }
        hasDone := summary.counts.done > 0
        if this.hasDone != hasDone {
            this.hasDone := hasDone
            if this.onDoneChange
                this.onDoneChange.Call()
        }
        return summary
    }

    OpenStatusSuggest() {
        if !this.bar || !this.FloaterShown()
            return
        summary := this.StatusSummary(), items := [], labels := [], idx := 1
        for it in this.floaters {
            if !Win32.IsWindow(it.hwnd)
                continue
            items.Push(it), labels.Push(this.ItemLabel(it))
            if it = summary.target
                idx := items.Length
        }
        if !items.Length
            return
        this.bar.HideSuggest()
        this.suggestItems := items
        this.bar.ShowSuggest(labels, idx)
        this.PreviewFloater(items[idx])
    }

    OnBarChange(raw) {
        pos := InStr(raw, "@", , -1)
        if pos && !RegExMatch(SubStr(raw, pos + 1), "\s") {
            partial := SubStr(raw, pos + 1)
            items := [], labels := [], keep := 0
            for it in this.floaters {
                if !Win32.IsWindow(it.hwnd)
                    continue
                label := this.ItemLabel(it)
                if partial = "" || InStr(label, partial, false) {
                    items.Push(it), labels.Push(label)
                    if this.bar.SuggestActive() && label = this.bar.SuggestLabel()
                        keep := items.Length
                }
            }
            if !items.Length || !this.FloaterShown() {
                this.bar.HideSuggest(), this.suggestItems := []
                return this.PreviewFloater(0)
            }
            idx := keep ? keep : 1
            this.suggestItems := items
            this.bar.ShowSuggest(labels, idx)
            this.PreviewFloater(items[idx])
            return
        }
        item := this.FindTokenFloater(raw)
        if item {
            norm := this.BuildTokenText(raw, this.ItemLabel(item))
            if norm != raw
                return this.bar.SetText(norm)
        }
        if this.bar.suggestKind != "history"
            this.bar.HideSuggest()
        this.suggestItems := []
        this.PreviewFloater(item)
    }

    BuildTokenText(raw, label, cutLast := false) {
        if cutLast {
            pos := InStr(raw, "@", , -1)
            if pos
                raw := SubStr(raw, 1, pos - 1)
        }
        rest := cutLast ? Trim(raw, " `t`r`n") : LTrim(raw, " `t`r`n")
        if RegExMatch(rest, "^@[^\s@]+[ `t]*", &m)
            rest := SubStr(rest, m.Len + 1)
        return "@" label " " rest
    }

    FindTokenFloater(text) {
        if RegExMatch(Trim(text, " `t`r`n"), "^@([^\s@]+)", &m)
            return this.FindFloater(m[1])
        return 0
    }

    FindSoleTokenFloater(text) {
        if RegExMatch(Trim(text, " `t`r`n"), "^@([^\s@]+)$", &m)
            return this.FindFloater(m[1])
        return 0
    }

    ParseTokenCommand(text) {
        t := Trim(text, " `t`r`n")
        if !RegExMatch(t, "^@([^\s@]+)\s+([\s\S]+)$", &m)
            return 0
        item := this.FindFloater(m[1])
        if !item || this.FindTokenFloater(t) != item
            return 0
        cmd := Trim(m[2], " `t`r`n")
        return cmd = "" ? 0 : {item: item, cmd: cmd}
    }

    CompletionCwd() {
        raw := this.bar.GetText()
        parsed := this.ParseTokenCommand(raw)
        item := parsed ? parsed.item : (!this.FindTokenFloater(raw) && this.floaters.Length = 1 ? this.floaters[1] : 0)
        if !item || !item.HasOwnProp("tabs") || item.active < 1 || item.active > item.tabs.Length
            return ""
        return Proc.Cwd(item.tabs[item.active].pid)
    }

    OnSuggestChange(idx) {
        if this.bar.IsInputHistoryList() || this.bar.completion.IsList()
            return
        if idx && idx <= this.suggestItems.Length
            this.PreviewFloater(this.suggestItems[idx])
    }

    OnSuggestPick(idx) {
        if this.bar.IsInputHistoryList()
            return this.bar.AcceptInputHistory(idx)
        if this.bar.completion.IsList()
            return this.bar.completion.Accept(idx)
        this.ConfirmSuggest(idx)
    }

    ConfirmSuggest(idx) {
        if !idx || idx > this.suggestItems.Length
            return
        item := this.suggestItems[idx]
        raw := this.bar.GetText()
        this.bar.HideSuggest(), this.suggestItems := []
        this.bar.SetText(this.BuildTokenText(raw, this.ItemLabel(item), true))
        if this.floatersHidden
            this.ShowFloaters()
        this.PreviewFloater(item)
        this.RevealFloater(item)
    }

    BarActive() {
        return this.bar && this.bar.IsForeground()
    }

    BarSuggestActive() {
        return this.BarInputActive() && this.bar.SuggestActive()
    }

    BarInputActive() => this.BarActive() && !this.bar.completion.composing

    BarNewline(*) {
        if this.bar
            this.bar.NewLine()
    }

    OnBarResize() {
        if !this.FloaterShown()
            return
        for item in this.floaters {
            if item.preview && item.id = this.previewId {
                this.PlacePreviewDefault(item)
                break
            }
        }
        this.LayoutFloaters(, , , "refresh")
        this.bar.RaiseSuggest()
    }

    BarNav(step, *) {
        if !this.bar || !this.bar.SuggestActive()
            return
        idx := this.bar.MoveSuggest(step)
        if idx
            this.OnSuggestChange(idx)
    }

    BarEsc(*) {
        if this.bar && this.bar.IsInputHistoryList() {
            this.bar.HideSuggest()
            return this.bar.completion.Hide(true)
        }
        if this.bar && (this.bar.completion.ghost != "" || this.bar.completion.IsList() || this.bar.completion.openRequested)
            return this.bar.completion.Hide(true)
        if !this.bar || !this.bar.SuggestActive()
            return
        this.bar.HideSuggest(), this.suggestItems := []
        this.PreviewFloater(this.FindTokenFloater(this.bar.GetText()))
    }

    BarEnter(*) {
        if !this.bar || DialogTerminal.Sending
            return
        if this.bar.IsInputHistoryList()
            return this.bar.AcceptInputHistory(this.bar.SuggestIndex())
        if this.bar.completion.IsList()
            return this.bar.completion.Accept(this.bar.SuggestIndex())
        this.bar.completion.Hide(true)
        if this.bar.SuggestActive()
            return this.ConfirmSuggest(this.bar.SuggestIndex())
        raw := this.bar.GetText()
        if Trim(raw, " `t`r`n") = ""
            return
        if item := this.FindSoleTokenFloater(raw) {
            if this.floatersHidden
                this.ShowFloaters()
            this.PreviewFloater(item)
            this.FocusFloater(item)
            return this.RevealFloater(item)
        }
        targeted := this.FindTokenFloater(StrReplace(raw, Chr(0xFFFC), " " Chr(0xFFFC)))
        if !targeted && (this.floaters.Length != 1 || !Win32.IsWindow(this.floaters[1].hwnd))
            return this.bar.Submit()
        revision := this.bar.images.revision
        text := this.bar.SubmissionText(raw)
        if text = ""
            return
        parsed := targeted ? this.ParseTokenCommand(text) : {item: this.floaters[1], cmd: Trim(text, " `t`r`n")}
        if parsed && this.SendToShell(parsed.item, parsed.cmd)
            this.ClearSent(raw, text, revision)
    }

    ClearSent(raw, text, revision) {
        this.bar.RememberInput(text)
        this.bar.completion.Remember(text)
        if this.bar.images.revision != revision || !(this.bar.GetText() == raw)
            return
        prefix := ""
        if RegExMatch(Trim(text, " `t`r`n"), "^(@([^\s@]+)\s+)", &m) && this.FindFloater(m[2])
            prefix := m[1]
        this.bar.SetText(prefix)
    }

    SendToShell(item, cmd) {
        if DialogTerminal.Sending || !Win32.IsWindow(item.hwnd)
            return false
        DialogTerminal.Sending := true
        winDelay := A_WinDelay
        SetWinDelay -1
        try {
            if this.floatersHidden
                this.ShowFloaters()
            this.PreviewFloater(item)
            cls := Win32.ClassName(item.hwnd)
            if cls = "ConsoleWindowClass"
                return this.SendToConsole(item.hwnd, cmd)
            try {
                this.FocusFloater(item, false)
                if Win32.Fg() != item.hwnd
                    return false
                old := ClipboardAll()
                A_Clipboard := cmd
                if Win32.Fg() != item.hwnd
                    return false
                SendInput cls = "CASCADIA_HOSTING_WINDOW_CLASS" ? "^+v" : "^v"
                Sleep Settings.enterDelayMs
                if Win32.Fg() != item.hwnd
                    return false
                SendInput "{Enter}"
                return true
            } finally {
                if IsSet(old)
                    try A_Clipboard := old
                this.bar.Refocus()
            }
        } finally {
            SetWinDelay winDelay
            DialogTerminal.Sending := false
        }
    }

    SendToConsole(hwnd, cmd) {
        if !hwnd || !Win32.IsWindow(hwnd)
            return false
        ok := 1
        for ch in StrSplit(cmd) {
            code := Ord(ch)
            if code = 0x0D
                continue
            if code = 0x0A {
                ok := DllCall("PostMessageW", "ptr", hwnd, "uint", 0x0102, "ptr", 13, "ptr", 1) && ok
            } else if code > 0xFFFF {
                code -= 0x10000
                ok := DllCall("PostMessageW", "ptr", hwnd, "uint", 0x0102, "ptr", 0xD800 + (code >> 10), "ptr", 1) && ok
                ok := DllCall("PostMessageW", "ptr", hwnd, "uint", 0x0102, "ptr", 0xDC00 + (code & 0x3FF), "ptr", 1) && ok
            } else
                ok := DllCall("PostMessageW", "ptr", hwnd, "uint", 0x0102, "ptr", code, "ptr", 1) && ok
        }
        Sleep 40
        ok := DllCall("PostMessageW", "ptr", hwnd, "uint", 0x0102, "ptr", 13, "ptr", 1) && ok
        Sleep 40
        return ok
    }

    PreviewFloater(item) {
        id := item && Win32.IsWindow(item.hwnd) ? item.id : 0
        if id = this.previewId
            return this.bar.RaiseSuggest()
        this.SyncPositions()
        this.EndPreview()
        if !id || !this.FloaterShown()
            return this.bar.RaiseSuggest()
        item.preview := {x: item.x, y: item.y, w: item.w, h: item.h}
        this.PlacePreviewDefault(item)
        this.RaiseFloater(item)
        this.previewId := id
        this.bar.RaiseSuggest()
    }

    PlacePreviewDefault(item) {
        p := this.DefaultPos(item.w, item.h)
        this.MoveFloaterTo(item, p.x, p.y)
    }

    IsMoving(item) => item.HasOwnProp("motion") && item.motion

    MoveFloaterTo(item, x, y) {
        if item.HasOwnProp("motion")
            item.motion := 0
        item.x := x, item.y := y
        if !Win32.IsWindow(item.hwnd) || !Win32.IsVisible(item.hwnd)
            return this.StopAnimIfIdle()
        try WinGetPos &ax, &ay, &aw, &ah, "ahk_id " item.hwnd
        catch
            return this.StopAnimIfIdle()
        if !aw || !ah || (ax = x && ay = y)
            return this.StopAnimIfIdle()
        if !this.AnimationsEnabled() {
            Win32.Place(item.hwnd, x, y, item.w, item.h)
            if item.HasOwnProp("badge")
                item.badge.Update()
            return this.StopAnimIfIdle()
        }
        dist := Sqrt((x - ax) ** 2 + (y - ay) ** 2)
        dur := Round(Config.RecallMs * Min(1, 0.6 + 0.4 * dist / (360 * this.scale)))
        item.motion := {fromX: ax, fromY: ay, fromW: aw, fromH: ah, toX: x, toY: y, start: A_TickCount, dur: dur, lastX: ax, lastY: ay}
        SetTimer this.animFn, 16
    }

    AnimationsEnabled() {
        enabled := 1
        if !DllCall("SystemParametersInfoW", "uint", 0x1042, "uint", 0, "int*", &enabled, "uint", 0)
            return true
        return enabled != 0
    }

    HasMotions() {
        for item in this.floaters
            if this.IsMoving(item)
                return true
        return false
    }

    StopAnimIfIdle() {
        if !this.HasMotions()
            SetTimer this.animFn, 0
    }

    CancelMotions(snap := false) {
        for item in this.floaters {
            if !this.IsMoving(item)
                continue
            m := item.motion, item.motion := 0
            if snap && Win32.IsWindow(item.hwnd)
                Win32.Place(item.hwnd, m.toX, m.toY, item.w, item.h)
        }
        SetTimer this.animFn, 0
    }

    StepMotions(*) {
        active := false, now := A_TickCount
        for item in this.floaters {
            if !this.IsMoving(item)
                continue
            m := item.motion
            if !Win32.IsWindow(item.hwnd) || !Win32.IsVisible(item.hwnd) {
                item.motion := 0
                continue
            }
            try WinGetPos &ax, &ay, &aw, &ah, "ahk_id " item.hwnd
            catch {
                item.motion := 0
                continue
            }
            if !aw || !ah {
                item.motion := 0
                continue
            }
            if Abs(ax - m.lastX) > 1 || Abs(ay - m.lastY) > 1 || aw != m.fromW || ah != m.fromH {
                item.motion := 0
                this.HandleManualMove(item, ax, ay, aw, ah)
                continue
            }
            elapsed := now - m.start
            if elapsed >= m.dur {
                item.motion := 0
                if ax != m.toX || ay != m.toY || aw != item.w || ah != item.h
                    Win32.Place(item.hwnd, m.toX, m.toY, item.w, item.h)
                if item.HasOwnProp("badge")
                    item.badge.Update()
                item.x := m.toX, item.y := m.toY
                continue
            }
            p := elapsed / m.dur, k := 1 - (1 - p) ** 3
            x := Round(m.fromX + (m.toX - m.fromX) * k)
            y := Round(m.fromY + (m.toY - m.fromY) * k)
            if x != ax || y != ay {
                Win32.Move(item.hwnd, x, y)
                m.lastX := x, m.lastY := y
                if item.HasOwnProp("badge")
                    item.badge.Update()
            }
            active := true
        }
        if !active
            SetTimer this.animFn, 0
    }

    HandleManualMove(item, ax, ay, aw, ah) {
        this.layoutMode := ""
        if item.HasOwnProp("preview") && item.preview {
            item.preview := 0
            if this.previewId = item.id
                this.previewId := 0
        }
        item.x := ax, item.y := ay, item.w := aw, item.h := ah, item.moved := true
    }

    DefaultPos(w, h) {
        bar := this.bar.Rect(), s := this.scale, gap := Round(Config.GridGap * s)
        work := Win32.MonitorAt(bar.x + bar.w // 2, bar.y + bar.h // 2)
        geo := Layout.Compute(1, w, h, gap, work, bar, s, 0)
        return {x: geo.x0, y: geo.y0}
    }

    DefaultFloater() {
        for item in this.floaters {
            if !Win32.IsWindow(item.hwnd)
                continue
            try WinGetPos &x, &y, &w, &h, "ahk_id " item.hwnd
            catch
                continue
            if !w || !h
                continue
            p := this.DefaultPos(w, h)
            if Abs(x - p.x) <= 2 && Abs(y - p.y) <= 2
                return item
        }
        return 0
    }

    EndPreview() {
        this.previewId := 0
        for item in this.floaters {
            p := item.preview
            if !p
                continue
            item.preview := 0
            if !IsObject(p)
                continue
            if Win32.IsWindow(item.hwnd) && Win32.IsVisible(item.hwnd)
                this.MoveFloaterTo(item, p.x, p.y)
            else
                item.x := p.x, item.y := p.y
        }
    }

    OnMenuRename(item) {
        if !item
            return
        fromBar := this.menuFromBar
        this.menuFromBar := false
        SetTimer this.watchFn, 0
        for it in this.floaters
            try WinSetAlwaysOnTop false, "ahk_id " it.hwnd
        try {
            name := this.ItemLabel(item)
            while true {
                ib := InputBox("请输入新名称（仅支持字母和中文，不能包含数字）`n重名无效", "重命名浮窗", "w360 h150", name)
                if ib.Result != "OK"
                    break
                name := Trim(ib.Value)
                if name = ""
                    break
                err := this.ValidateName(item, name)
                if err = "" {
                    this.ApplyRename(item, name)
                    break
                }
                MsgBox err, Config.Name, "Icon!"
            }
        } finally {
            for it in this.floaters
                try WinSetAlwaysOnTop true, "ahk_id " it.hwnd
            if this.FloaterShown()
                SetTimer this.watchFn, Config.WatchInterval
        }
        if fromBar
            this.bar.Refocus()
        else
            try this.FocusFloater(item)
    }

    ValidateName(item, name) {
        Loop StrLen(name) {
            code := Ord(SubStr(name, A_Index, 1))
            if (code >= 0x30 && code <= 0x39) || (code >= 0xFF10 && code <= 0xFF19)
                return "名称不能包含数字"
            ok := (code >= 0x41 && code <= 0x5A) || (code >= 0x61 && code <= 0x7A)
                || (code >= 0xFF21 && code <= 0xFF3A) || (code >= 0xFF41 && code <= 0xFF5A)
                || (code >= 0x4E00 && code <= 0x9FFF)
            if !ok
                return "仅支持字母和中文"
        }
        return this.manager.NameInUse(name, item) ? "名称已存在" : ""
    }

    ApplyRename(item, name) {
        old := this.ItemLabel(item)
        item.name := name
        if item.HasOwnProp("badge")
            item.badge.SetText(this.ItemLabel(item))
        this.SyncWindowTitle(item)
        if this.previewId = item.id
            this.bar.SetText(StrReplace(this.bar.GetText(), "@" old, "@" name))
    }

    SyncWindowTitle(item) {
        if !item.HasOwnProp("baseTitle") || !Win32.IsWindow(item.hwnd)
            return
        title := item.name != "" ? item.name : item.baseTitle "(" item.id ")"
        hidden := A_DetectHiddenWindows
        DetectHiddenWindows true
        try {
            if StrCompare(WinGetTitle("ahk_id " item.hwnd), title, true) != 0 {
                DllCall("SendMessageTimeoutW", "ptr", item.hwnd, "uint", 0xC, "ptr", 0, "wstr", title
                    , "uint", 0x22, "uint", 100, "ptr", 0, "ptr")
                return
            }
            return true
        } finally DetectHiddenWindows hidden
    }

    SyncWindowTitles() {
        for item in this.floaters {
            if !item.HasOwnProp("titleDirty") || !item.titleDirty
                continue
            item.titleDirty := false
            try {
                ; Check once after our restored caption settles, including manual tab changes.
                if this.SyncWindowTitle(item) && item.tabs.Length > 1 && Win32.Fg() = item.hwnd
                    this.CheckViewed(item)
            }
        }
    }

    SyncBadges() {
        for item in this.floaters {
            if !item.HasOwnProp("badgeDirty") || !item.badgeDirty
                continue
            item.badgeDirty := false
            if this.floatersHidden
                item.badge.Hide()
            else
                item.badge.Update(true)
        }
    }

    WindowChanged(hook, event, hwnd, objectId, childId, threadId, time) {
        ; WinEvent DWORD/LONG arguments occupy pointer-sized callback slots on x64.
        event &= 0xFFFFFFFF, objectId := objectId << 32 >> 32, childId &= 0xFFFFFFFF
        if childId != 0 || (objectId != 0 && !(event = 0x800B && objectId = -4))
            return
        for item in this.floaters
            if item.hwnd = hwnd {
                if event = 0x800C {
                    item.titleDirty := true
                    this.checkedTabs := ""
                    if this.tabQuery && this.tabQuery.item = item
                        this.tabQuery.stale := true
                    SetTimer this.titleFn, -30
                } else if item.HasOwnProp("badge") && !(item.HasOwnProp("badgeDirty") && item.badgeDirty) {
                    item.badgeDirty := true
                    SetTimer this.badgeFn, -1
                }
                return
            }
    }

    IsBar(hwnd) {
        return this.bar && this.bar.IsForeground(hwnd)
    }

    ActiveFloater() {
        fg := Win32.Fg()
        for item in this.floaters
            if item.hwnd = fg
                return item
        for item in this.floaters
            if item = this.lastFloater
                return item
        return this.floaters.Length ? this.floaters[1] : 0
    }

    PickFloater(*) {
        if this.menu.open {
            this.menu.Close(true)
            return
        }
        if !this.FloaterShown()
            return
        item := this.BarActive() ? this.FindTokenFloater(this.bar.GetText()) : 0
        if !item
            item := this.ActiveFloater()
        if !item
            return
        Terminals.Sync(item)
        this.menuFromBar := this.BarActive()
        this.menu.Show(item, Tools.Available(), this.scale)
    }

    RestoreMenuFocus(item) {
        if this.menuFromBar
            this.bar.Refocus()
        else
            this.FocusFloater(item)
    }

    OnMenuPick(tool, item, *) {
        fromBar := this.menuFromBar
        Terminals.LaunchTool(item, tool)
        if fromBar {
            if tool[2] != "" && ToolState.Status(item, tool[2]) = "done" && Win32.Fg() = item.hwnd {
                tab := this.ViewedTab(item, Win32.ActiveTitle(item.hwnd))
                if tab && tab.cmd = tool[2] && ToolState.ClearDone(tab)
                    this.bar.RefreshStatusLight()
            }
            this.bar.Refocus()
            this.menuFromBar := false
        }
    }

    OnMenuChecked(item, tool) {
        return Terminals.Checked(item, tool)
    }

    OnMenuStatus(item, tool) {
        meta := CommandBar.StatusMeta(ToolState.Status(item, tool[2]))
        return meta ? meta.text : ""
    }

    MenuNav(step, *) {
        this.menu.Nav(step)
    }

    MenuKey(n, *) {
        this.menu.Key(n)
    }

    MenuActive() {
        return this.menu.Active()
    }

    EnsureBar() {
        if !Win32.IsWindow(this.bar.hwnd) {
            this.bar.Destroy()
            this.Start()
        }
    }

    WatchFloaters(*) {
        this.CheckFloaters()
        if this.floatersHidden || !this.floaters.Length
            return
        this.EnsureBar()
        try
            id := Win32.DesktopId(Win32.CurrentDesktop())
        catch
            id := this.desktopId
        if this.desktopId != id {
            this.HideFloaters(false, true)
            return
        }
        if this.scroll.visible
            this.scroll.Dock(this.ScrollRight())
        this.SyncPositions()
        fg := Win32.Fg()
        if this.menu.open {
            if !this.menu.ready || this.menu.IsForeground()
                return
            this.menu.Close(false)
        }
        if this.IsBar(fg) {
            if !this.barReturn
                this.bar.Raise()
            this.sawFloater := true, this.barReturn := true, this.seenFocus := 0
            return
        }
        for item in this.floaters {
            if item.hwnd = fg {
                if this.seenFocus != item.hwnd || this.FloaterCovered(item.hwnd) {
                    this.RaiseFloater(item)
                    this.bar.Raise()
                }
                if this.seenFocus != item.hwnd {
                    this.seenFocus := item.hwnd, this.checkedTabs := ""
                    this.bar.RefreshStatusLight()
                }
                this.lastFloater := item, this.sawFloater := true, this.barReturn := false
                return
            }
        }
        this.seenFocus := 0
        if this.pinned
            return
        if !this.sawFloater && A_TickCount < this.focusGrace
            return
        if Win32.ClassName(fg) = "#32768"
            return
        Win32.MinimizeUnderDesktop()
        this.HideFloaters(false)
    }

    TogglePin(*) {
        this.pinned := !this.pinned
        if !this.pinned || !this.FloaterShown()
            return
        for item in this.floaters
            if Win32.IsWindow(item.hwnd)
                this.RaiseFloater(item)
        if this.lastFloater && Win32.IsWindow(this.lastFloater.hwnd)
            this.RaiseFloater(this.lastFloater)
    }

    SyncPositions() {
        for item in this.floaters {
            if item.preview || this.IsMoving(item) || item.x = "" || !Win32.IsWindow(item.hwnd) || !Win32.IsVisible(item.hwnd)
                continue
            try WinGetPos &x, &y, &w, &h, "ahk_id " item.hwnd
            catch
                continue
            if !w || !h
                continue
            if x != item.x || y != item.y || w != item.w || h != item.h
                this.HandleManualMove(item, x, y, w, h)
        }
    }

    ApplyPack(items, gap, work, bar, s, scrollBottom := false, anchor := 0, mode := "") {
        ; Reflow the preview's return slot while the window stays above the bar.
        slots := items
        if this.previewId {
            slots := items.Clone()
            for i, item in items
                if item.preview
                    slots[i] := item.preview
        }
        if mode = "compact"
            res := Layout.Compact(slots, gap, work, bar, s, this.scroll.pos)
        else {
            res := Layout.Pack(slots, gap, work, bar, s, this.scroll.pos, this.scroll.displayedPos, anchor)
            if scrollBottom && res.scrollMax > this.scroll.max
                res := Layout.Pack(slots, gap, work, bar, s, res.scrollMax, this.scroll.displayedPos, anchor)
            if mode = "nearby"
                Layout.AlignLeft(slots, res.positions, gap, work, bar, res.scrollMax ? Layout.Margin(s) : 0)
            else if mode = "restore"
                Layout.CenterGroup(slots, res, gap, work, bar, s)
        }
        this.layoutMode := mode = "nearby" ? "" : mode
        if res.scrollMax > 0 {
            this.scroll.Show(work.right, work.top, res.contentH - res.scrollMax, s
                , res.scrollMax, res.scroll, res.scrollStep, this.bar.hwnd)
        } else {
            this.scroll.Reset()
            this.scroll.Hide()
        }
        for i, item in items {
            p := res.positions[i]
            if slots[i] != item {
                item.preview.x := p.x, item.preview.y := p.y
                continue
            }
            moveOnly := Layout.HasPosition(item)
            if moveOnly && item.x = p.x && item.y = p.y && !this.IsMoving(item)
                continue
            item.x := p.x, item.y := p.y
            this.PlaceFloater(item, moveOnly)
        }
    }

    LayoutFloaters(forceAll := false, scrollBottom := false, anchor := 0, mode := "") {
        this.PruneFloaters()
        this.SyncPositions()
        if !this.floaters.Length || this.floatersHidden
            return
        s := this.scale, gap := Round(Config.GridGap * s)
        bar := this.bar.Rect()
        work := Win32.MonitorAt(bar.x + bar.w // 2, bar.y + bar.h // 2)
        if mode = "refresh"
            mode := this.layoutMode
        if forceAll || mode || this.scroll.max > 0 || this.previewId {
            this.ApplyPack(this.floaters, gap, work, bar, s, scrollBottom, anchor, mode)
            return
        }
        fixed := [], movable := []
        for item in this.floaters {
            if item.preview || item.moved || this.IsMoving(item)
                fixed.Push(item)
            else
                movable.Push(item)
        }
        if !movable.Length {
            this.scroll.Reset(), this.scroll.Hide()
            return
        }
        if fixed.Length {
            obs := []
            for item in fixed
                if item.x != ""
                    obs.Push({x: item.x, y: item.y, w: item.w, h: item.h})
            pos := Layout.PackFree(movable, Layout.Area(work, bar, gap), obs, gap)
            if pos {
                for i, item in movable {
                    item.x := pos[i].x, item.y := pos[i].y
                    this.PlaceFloater(item, true)
                }
                this.scroll.Reset(), this.scroll.Hide()
                return
            }
        }
        this.ApplyPack(this.floaters, gap, work, bar, s, scrollBottom, anchor)
    }

    ScrollFloaters(step, *) {
        if !this.FloaterShown() || this.scroll.max <= 0
            return
        this.scroll.ScrollBy(step)
    }

    ScrollRight() {
        bar := this.bar.Rect()
        return Win32.MonitorAt(bar.x + bar.w // 2, bar.y + bar.h // 2).right
    }

    ApplyScroll() {
        if !this.layoutMode
            return this.LayoutFloaters()
        ; Scroll the chosen layout without repacking its rows or columns.
        sc := this.scroll, offset := Max(0, Min(sc.pos, sc.max)), delta := sc.displayedPos - offset
        sc.Show(this.ScrollRight(), sc.top, sc.bottom - sc.top, this.scale, sc.max, offset, sc.step, this.bar.hwnd)
        if !delta
            return
        for item in this.floaters {
            if item.preview
                item.preview.y += delta
            else {
                item.y += delta
                this.PlaceFloater(item, true)
            }
        }
    }

    FloaterScrollHover() {
        return this.scroll.Hover()
    }

    BarScrollActive() {
        return this.FloaterShown() && this.BarActive() && this.scroll.max > 0
    }

    RevealFloater(item) {
        if this.scroll.max <= 0 || item.preview || !Win32.IsWindow(item.hwnd)
            return
        if this.IsMoving(item)
            x := item.x, y := item.y, h := item.h
        else {
            WinGetPos &x, &y, &w, &h, "ahk_id " item.hwnd
            if !h
                return
        }
        ; A tall window is already fully exposed when it spans the viewport.
        top := this.scroll.top, bottomAligned := this.scroll.bottom - h
        target := Max(Min(top, bottomAligned), Min(y, Max(top, bottomAligned)))
        if target = y
            return
        this.scroll.pos += y - target
        this.ApplyScroll()
    }

    CheckFloaters(*) {
        changed := false, next := 0
        for i, item in this.floaters {
            if !Win32.IsWindow(item.hwnd) {
                changed := true
                if item = this.lastFloater
                    next := i
            }
        }
        if !changed
            return
        fg := Win32.Fg()
        focus := next && (this.IsFloater(fg) || this.IsBar(fg))
        this.LayoutFloaters()
        if focus && this.FloaterShown()
            this.FocusFloater(this.floaters[Min(next, this.floaters.Length)])
    }

    PruneFloaters() {
        keep := []
        for item in this.floaters {
            if Win32.IsWindow(item.hwnd)
                keep.Push(item)
            else {
                if this.menu.target = item
                    this.menu.Close(false)
                if item.HasOwnProp("badge")
                    item.badge.Destroy()
                if item = this.lastFloater
                    this.lastFloater := 0
                if item.preview
                    this.previewId := 0
                if item.HasOwnProp("motion")
                    item.motion := 0
            }
        }
        this.floaters := keep
        this.StopAnimIfIdle()
        this.EnsureBar()
        if !this.floaters.Length {
            this.CancelPendingLayout()
            SetTimer this.watchFn, 0
            SetTimer this.pruneFn, 0
            this.menu.Close(false)
            this.floatersHidden := false
            this.bar.Clear()
            this.bar.Hide()
            this.scroll.Reset(), this.scroll.Hide()
        }
    }

    PlaceFloater(item, moveOnly := false) {
        if item.HasOwnProp("motion")
            item.motion := 0
        if !Win32.IsWindow(item.hwnd)
            return
        if moveOnly
            Win32.Move(item.hwnd, item.x, item.y)
        else
            Win32.Place(item.hwnd, item.x, item.y, item.w, item.h)
        if item.HasOwnProp("badge")
            item.badge.Update()
        try
            WinGetPos &ax, &ay, &aw, &ah, "ahk_id " item.hwnd
        catch
            return
        if aw > 0 && ah > 0
            item.x := ax, item.y := ay, item.w := aw, item.h := ah
    }

    RaiseFloater(item) {
        if Win32.Responsive(item.hwnd)
            Win32.TopMost(item.hwnd)
        if item.HasOwnProp("badge")
            item.badge.Update(true)
    }

    FloaterCovered(hwnd) {
        h := DllCall("GetWindow", "ptr", hwnd, "uint", 3, "ptr")
        while h {
            if this.IsFloater(h)
                return true
            h := DllCall("GetWindow", "ptr", h, "uint", 3, "ptr")
        }
        return false
    }

    IsFloater(hwnd) {
        for item in this.floaters
            if item.hwnd = hwnd
                return true
        return false
    }

    FloaterActive(*) {
        return this.IsFloater(Win32.Fg())
    }

    FloaterShown(*) {
        return this.floaters.Length > 0 && !this.floatersHidden
    }

    ZoomFloaters(step, *) {
        if !this.floaters.Length || this.floatersHidden
            return
        target := this.ActiveFloater()
        this.SyncPositions()
        if !this.BarActive()
            this.bar.Clear()
        this.CancelMotions()
        factor := step > 0 ? 1.05 : 1 / 1.05
        s := this.scale, bar := this.bar.Rect()
        work := Win32.MonitorAt(bar.x + bar.w // 2, bar.y + bar.h // 2)
        limit := Layout.AvailWidth(work, s)
        for item in this.floaters {
            cap := Min(work.right - work.left, Max(limit, item.w))
            item.w := Min(cap, Max(Round(Config.MinWidth * s), Round(item.w * factor)))
            item.h := Max(Round(Config.MinHeight * s), Round(item.h * factor))
            item.x := "", item.y := "", item.moved := false, item.preview := 0
        }
        this.previewId := 0
        this.LayoutFloaters()
        if target
            this.RevealFloater(target)
    }

    ResizeFloater(step, *) {
        if !(ctx := this.ResizeContext())
            return
        item := ctx.item, area := ctx.area, s := ctx.s
        factor := step > 0 ? 1.05 : 1 / 1.05
        w := Min(ctx.work.right - area.left, Max(Round(Config.MinWidth * s), Round(item.w * factor)))
        h := Min(area.bottom - area.top, Max(Round(Config.MinHeight * s), Round(item.h * factor)))
        if w = item.w && h = item.h && item.x >= area.left && item.y >= area.top && item.x + item.w <= ctx.work.right && item.y + item.h <= area.bottom
            return
        this.ApplyResize(ctx, item.x + (item.w - w) // 2, item.y + (item.h - h) // 2, w, h, true)
    }

    AdjustEdge(dir, grow := false, *) {
        if !(ctx := this.ResizeContext())
            return
        item := ctx.item, area := ctx.area, s := ctx.s
        horiz := dir = "left" || dir = "right"
        size := horiz ? item.w : item.h, start := horiz ? item.x : item.y, orig := size
        fixStart := (dir = "up" || dir = "left") != grow
        if grow {
            room := fixStart ? (horiz ? ctx.work.right : area.bottom) - start : start + size - (horiz ? area.left : area.top)
            size := Min(room, Round(size * 1.05))
            if size <= orig
                return
        } else {
            size := Max(Round((horiz ? Config.MinWidth : Config.MinHeight) * s), Round(size / 1.05))
            if size = orig
                return
        }
        x := item.x, y := item.y, w := item.w, h := item.h
        if horiz
            w := size, x := fixStart ? start : start + orig - size
        else
            h := size, y := fixStart ? start : start + orig - size
        this.ApplyResize(ctx, x, y, w, h)
    }

    ResizeContext() {
        if !this.FloaterShown()
            return 0
        item := this.BarActive() ? this.FindTokenFloater(this.bar.GetText()) : 0
        if !item
            item := this.ActiveFloater()
        if !item || !Win32.IsWindow(item.hwnd)
            return 0
        this.SyncPositions()
        if item.x = "" || !item.w || !item.h
            return 0
        if !this.BarActive()
            this.bar.Clear()
        this.CancelMotions()
        s := this.scale, gap := Round(Config.GridGap * s)
        bar := this.bar.Rect()
        work := Win32.MonitorAt(bar.x + bar.w // 2, bar.y + bar.h // 2)
        return {item: item, area: Layout.Area(work, bar, gap), work: work, bar: bar, s: s, gap: gap}
    }

    ApplyResize(ctx, x, y, w, h, centered := false) {
        item := ctx.item, area := ctx.area
        oldX := item.x, oldY := item.y, oldW := item.w, oldH := item.h
        this.HandleManualMove(item, x, y, w, h)
        this.PlaceFloater(item)
        if centered {
            x := oldX + (oldW - item.w) // 2
            y := oldY + (oldH - item.h) // 2
        } else {
            if x != oldX
                x := oldX + oldW - item.w
            if y != oldY
                y := oldY + oldH - item.h
        }
        x := Max(area.left, Min(x, ctx.work.right - item.w))
        y := Max(area.top, Min(y, area.bottom - item.h))
        if x != item.x || y != item.y {
            item.x := x, item.y := y
            this.PlaceFloater(item, true)
        }
        if this.scroll.max
            return this.ApplyPack(this.floaters, ctx.gap, ctx.work, ctx.bar, ctx.s)
        if item.x >= oldX && item.y >= oldY && item.x + item.w <= oldX + oldW && item.y + item.h <= oldY + oldH
            return
        this.LayoutAround(item, area, ctx.work, ctx.bar, ctx.s, ctx.gap)
    }

    LayoutAround(anchor, area, work, bar, s, gap) {
        fixed := [anchor], movable := []
        bounds := {x: anchor.x - gap, y: anchor.y - gap, w: anchor.w + 2 * gap, h: anchor.h + 2 * gap}
        for it in this.floaters {
            if it = anchor || !Win32.IsWindow(it.hwnd) || it.x = ""
                continue
            if (it.moved || it.preview) && !Layout.Overlap(bounds, it)
                fixed.Push(it)
            else
                movable.Push(it)
        }
        if !movable.Length {
            this.scroll.Reset(), this.scroll.Hide()
            return
        }
        pos := Layout.PackFree(movable, area, fixed, gap)
        if pos {
            for i, it in movable {
                if it.x = pos[i].x && it.y = pos[i].y
                    continue
                it.x := pos[i].x, it.y := pos[i].y
                this.PlaceFloater(it, true)
            }
            this.scroll.Reset(), this.scroll.Hide()
            return
        }
        this.ApplyPack(this.floaters, gap, work, bar, s)
    }

    ResetLayout(*) {
        if !this.FloaterShown()
            return
        if this.pendingLayout {
            this.CancelPendingLayout()
            return this.ChooseLayout()
        }
        this.pendingLayout := ObjBindMethod(this, "RunSingleLayout")
        SetTimer this.pendingLayout, -Config.LayoutConfirmMs
    }

    CancelPendingLayout() {
        if this.pendingLayout {
            SetTimer this.pendingLayout, 0
            this.pendingLayout := 0
        }
    }

    RunSingleLayout() {
        this.pendingLayout := 0
        if this.FloaterShown()
            this.SmartLayout()
    }

    SmartLayout(mode := "nearby") {
        target := 0, fg := mode = "nearby" ? 0 : Win32.Fg()
        this.CancelMotions()
        this.EndPreview()
        size := Round(Config.DefaultSize * this.scale)
        for item in this.floaters {
            item.preview := 0, item.moved := false
            if item.hwnd = fg
                target := item
            if mode = "restore"
                item.w := size, item.h := size, item.x := "", item.y := ""
        }
        this.previewId := 0
        this.LayoutFloaters(true, , , mode)
        if target
            this.RevealFloater(target)
    }

    ChooseLayout() {
        prev := Win32.Fg()
        SetTimer this.watchFn, 0
        for item in this.floaters
            try WinSetAlwaysOnTop false, "ahk_id " item.hwnd
        try
            mode := this.LayoutDialog()
        finally {
            for item in this.floaters
                try WinSetAlwaysOnTop true, "ahk_id " item.hwnd
            if this.FloaterShown()
                SetTimer this.watchFn, Config.WatchInterval
        }
        if prev && Win32.IsWindow(prev) && Win32.IsVisible(prev) && !Win32.Iconic(prev)
            try WinActivate "ahk_id " prev
        if this.IsBar(prev)
            this.bar.Focus()
        if mode
            this.SmartLayout(mode)
    }

    LayoutDialog() {
        choice := ""
        g := Gui("+AlwaysOnTop -MinimizeBox -MaximizeBox", Config.Name " 智能排布")
        g.SetFont("s10", "Microsoft YaHei UI")
        g.MarginX := 20, g.MarginY := 16
        g.AddButton("w146 h36", "恢复大小和位置").OnEvent("Click", Finish.Bind("restore"))
        compact := g.AddButton("x+16 yp w146 h36 Default", "调整布局")
        compact.OnEvent("Click", Finish.Bind("compact"))
        g.AddText("xm y+6 w146 Center c60606A", "恢复默认大小并重排")
        g.AddText("x+16 yp w146 Center c60606A", "保持大小，紧凑排布")
        g.OnEvent("Escape", Finish.Bind(""))
        g.OnEvent("Close", Finish.Bind(""))
        hwnd := g.Hwnd
        g.Show()
        compact.Focus()
        WinWaitClose "ahk_id " hwnd
        return choice

        Finish(mode, *) {
            choice := mode
            g.Destroy()
        }
    }

    MoveFloater(dir, *) {
        if this.floaters.Length < 2
            return
        active := Win32.Fg(), cur := 0, pos := Map()
        for item in this.floaters {
            if !Win32.IsWindow(item.hwnd)
                continue
            WinGetPos &x, &y, &w, &h, "ahk_id " item.hwnd
            if !w || !h
                continue
            pos[item.hwnd] := [x + w / 2, y + h / 2]
            if item.hwnd = active
                cur := item
        }
        if !cur
            return
        cx := pos[cur.hwnd][1], cy := pos[cur.hwnd][2]
        best := 0, bestScore := 0
        for item in this.floaters {
            if item = cur || !pos.Has(item.hwnd)
                continue
            dx := pos[item.hwnd][1] - cx, dy := pos[item.hwnd][2] - cy
            if dir = "up"
                d := -dy, p := Abs(dx)
            else if dir = "down"
                d := dy, p := Abs(dx)
            else if dir = "left"
                d := -dx, p := Abs(dy)
            else
                d := dx, p := Abs(dy)
            if d <= 0 || d < p
                continue
            score := d + p * 2
            if !best || score < bestScore
                best := item, bestScore := score
        }
        if best {
            this.FocusFloater(best)
            this.RevealFloater(best)
        }
    }

    FocusFloater(item, raiseBar := true) {
        hwnd := item.hwnd
        if !Win32.Responsive(hwnd)
            return
        try WinActivate "ahk_id " hwnd
        if !WinWaitActive("ahk_id " hwnd, , 0.15) {
            try DllCall("SwitchToThisWindow", "ptr", hwnd, "int", 1)
            WinWaitActive "ahk_id " hwnd, , 0.15
        }
        if Win32.Fg() = hwnd {
            this.lastFloater := item
            this.barReturn := false
            this.RaiseFloater(item)
        }
        if raiseBar
            this.bar.Raise()
    }

    HideFloaters(restoreFocus := true, auto := false) {
        this.CancelPendingLayout()
        this.menu.Close(false)
        if !auto
            this.autoHidden := false
        if !this.floaters.Length || this.floatersHidden
            return
        SetTimer this.watchFn, 0
        this.PruneFloaters()
        if !this.floaters.Length
            return
        fg := Win32.Fg()
        for item in this.floaters
            if item.hwnd = fg
                this.lastFloater := item
        if this.IsBar(fg)
            this.barReturn := true
        else if this.IsFloater(fg)
            this.barReturn := false
        this.floatersHidden := true, this.sawFloater := false, this.autoHidden := auto
        this.seenFocus := 0
        if this.tabQuery
            this.tabQuery.stale := true
        this.scroll.Hide()
        this.bar.Hide()
        this.CancelMotions(true)
        this.SyncPositions()
        for item in this.floaters {
            if item.HasOwnProp("badge")
                item.badge.Hide()
            try DllCall("ShowWindowAsync", "ptr", item.hwnd, "int", 0)
        }
        hwnd := this.floaterReturn
        if restoreFocus && hwnd && Win32.IsWindow(hwnd) && Win32.IsVisible(hwnd) && !Win32.Iconic(hwnd)
            try WinActivate "ahk_id " hwnd
    }

    ShowFloaters() {
        if !this.floaters.Length || !this.floatersHidden
            return
        this.PruneFloaters()
        if !this.floaters.Length
            return
        SetTimer this.watchFn, 0
        target := this.ActiveFloater()
        desktop := this.desktop, id := this.desktopId
        try {
            desktop := Win32.CurrentDesktop()
            id := Win32.DesktopId(desktop)
        }
        if id != this.desktopId {
            moved := []
            try {
                for item in this.floaters {
                    if !Win32.Responsive(item.hwnd)
                        throw Error("终端暂时未响应，请稍后重试")
                    DllCall("ShowWindow", "ptr", item.hwnd, "int", 4)
                    Win32.MoveToDesktop(item.hwnd, desktop)
                    moved.Push(item)
                }
            } catch as err {
                for item in moved
                    try Win32.MoveToDesktop(item.hwnd, this.desktop)
                for item in this.floaters
                    try DllCall("ShowWindowAsync", "ptr", item.hwnd, "int", 0)
                MsgBox "移动终端到当前桌面失败：" err.Message, Config.Name, "Icon!"
                return
            }
            this.desktop := desktop, this.desktopId := id
        }
        toBar := this.barReturn
        this.barReturn := false
        this.floatersHidden := false, this.autoHidden := false, this.sawFloater := false, this.focusGrace := A_TickCount + Config.FocusGraceMs
        this.bar.Show()
        for item in this.floaters {
            if !Win32.Responsive(item.hwnd) {
                DllCall("ShowWindowAsync", "ptr", item.hwnd, "int", 4)
                continue
            }
            try DllCall("ShowWindow", "ptr", item.hwnd, "int", 4)
            if item.HasOwnProp("badge")
                item.badge.Update()
        }
        this.LayoutFloaters(, , , "refresh")
        okBar := false
        if toBar {
            this.bar.Focus()
            okBar := this.bar.IsForeground()
            if okBar
                this.sawFloater := true, this.barReturn := true
        }
        if !okBar && Win32.Responsive(target.hwnd) {
            try WinActivate "ahk_id " target.hwnd
            if Win32.Fg() = target.hwnd {
                this.sawFloater := true, this.barReturn := false
                this.RaiseFloater(target)
            }
        }
        this.bar.Raise()
        SetTimer this.watchFn, Config.WatchInterval
    }

    CloseFloater(item := 0) {
        idx := 0
        if IsObject(item) {
            for i, it in this.floaters
                if it = item
                    idx := i
        } else {
            active := Win32.Fg()
            for i, it in this.floaters
                if it.hwnd = active
                    idx := i
            if !idx
                idx := this.floaters.Length
        }
        if !idx
            return
        it := this.floaters[idx]
        this.menu.Close(false)
        if !this.floatersHidden
            this.FocusFloater(it)
        Win32.Close(it.hwnd)
    }

    CloseFloaters(*) {
        this.menu.Close(false)
        for item in this.floaters.Clone()
            Win32.Close(item.hwnd)
    }

    Shutdown(*) {
        this.CancelPendingLayout()
        if this.titleHook
            DllCall("UnhookWinEvent", "ptr", this.titleHook)
        if this.visibilityHook
            DllCall("UnhookWinEvent", "ptr", this.visibilityHook)
        this.visibilityHook := 0
        this.titleHook := 0
        SetTimer this.titleFn, 0
        SetTimer this.badgeFn, 0
        SetTimer this.tabFn, 0
        if this.tabQuery
            this.tabQuery.reader.Cancel(), this.tabQuery := 0
        this.CancelMotions()
        if this.titleCallback
            CallbackFree(this.titleCallback)
        this.titleCallback := 0
        SetTimer this.watchFn, 0
        SetTimer this.pruneFn, 0
        this.CloseFloaters()
        for item in this.floaters
            if item.HasOwnProp("badge")
                item.badge.Destroy()
        this.floaters := []
        this.scroll.Destroy()
        if this.bar
            this.bar.Destroy()
    }
}
