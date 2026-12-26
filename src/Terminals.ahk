; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Terminals {
    static Serial := 0, IdSerial := 0

    static NextTitle(label) {
        this.Serial += 1
        return label " #" this.Serial
    }

    static NextId() {
        this.IdSerial += 1
        return this.IdSerial
    }

    static Processes() {
        alive := Map(), parents := Map()
        for p in Proc.Snapshot() {
            alive[p.pid] := true
            if p.name != "conhost.exe"
                parents[p.ppid] := true
        }
        return {alive: alive, parents: parents}
    }

    static Sync(item, processes := 0) {
        if !processes
            processes := this.Processes()
        if !processes.alive.Count
            return
        keep := []
        for tab in item.tabs {
            if tab.pid && !processes.alive.Has(tab.pid) {
                ToolState.Clear(tab.id)
                continue
            }
            if tab.cmd != "" && tab.launched && tab.pid && A_TickCount - tab.runAt >= 1500 && !processes.parents.Has(tab.pid) {
                ToolState.Clear(tab.id)
                tab.cmd := "", tab.launched := false
            }
            keep.Push(tab)
        }
        if keep.Length != item.tabs.Length {
            item.tabs := keep
            item.active := Max(1, Min(item.active, item.tabs.Length))
        }
    }

    static Checked(item, t) {
        for tab in item.tabs {
            if t[2] = "" {
                if tab.bound = "" && tab.cmd = ""
                    return true
            } else if tab.bound = t[2] && tab.cmd = t[2] && tab.launched
                return true
        }
        return false
    }

    static CmdIndex(item) {
        for i, tab in item.tabs
            if tab.bound = ""
                return i
        return 0
    }

    static Activate(item, idx) {
        if idx < 1 || idx > item.tabs.Length || !Win32.Responsive(item.hwnd)
            return false
        tab := item.tabs[idx]
        try WinActivate "ahk_id " item.hwnd
        if !WinWaitActive("ahk_id " item.hwnd, , 1)
            return false
        try cls := WinGetClass("ahk_id " item.hwnd)
        if cls != "CASCADIA_HOSTING_WINDOW_CLASS" {
            item.active := idx
            return true
        }
        cur := Win32.ActiveTitle(item.hwnd)
        if Win32.Fg() != item.hwnd || !Win32.Responsive(item.hwnd)
            return false
        if cur = ""
            return this.ActivateIndex(item, idx)
        if cur != tab.title && !this.CycleToTab(item, tab.title, cur)
            return false
        item.active := idx
        return true
    }

    static CycleToTab(item, title, cur) {
        seen := Map(cur, true)
        Loop 16 {
            if Win32.Fg() != item.hwnd
                return false
            Send "^{Tab}"
            next := this.WaitTitle(item.hwnd, cur, title)
            if next = title
                return true
            if next = "" || seen.Has(next)
                return false
            seen[next] := true, cur := next
        }
        return false
    }

    static WaitTitle(hwnd, prev, target) {
        end := A_TickCount + 400, cur := prev
        while A_TickCount < end {
            Sleep 25
            cur := Win32.ActiveTitle(hwnd)
            if cur = target
                return cur
            if cur != "" && cur != prev {
                Sleep 40
                return Win32.ActiveTitle(hwnd)
            }
        }
        return cur
    }

    static ActivateIndex(item, idx) {
        if idx <= 8
            Send("!" . idx)
        else if idx = item.tabs.Length
            Send("!9")
        else
            return false
        Sleep 150
        item.active := idx
        return true
    }

    static CmdCwd(item) {
        idx := this.CmdIndex(item)
        return idx ? Proc.Cwd(item.tabs[idx].pid) : ""
    }

    static NewTab(item, cmd := "", tool := "") {
        if !Win32.Responsive(item.hwnd)
            return 0
        try WinActivate "ahk_id " item.hwnd
        if !WinWaitActive("ahk_id " item.hwnd, , 1)
            return 0
        wt := HostEnv.WtPath()
        try cls := WinGetClass("ahk_id " item.hwnd)
        if !wt || cls != "CASCADIA_HOSTING_WINDOW_CLASS"
            return 0
        wtPid := WinGetPID("ahk_id " item.hwnd)
        dir := cmd != "" ? this.CmdCwd(item) : ""
        if dir != "" {
            if SubStr(dir, -1) = "\"
                dir := StrLen(dir) = 3 ? dir "\" : RTrim(dir, "\")
            dir := '-d "' dir '" '
        }
        title := this.NextTitle(cmd = "" ? "FastCmd" : tool), id := this.NextId()
        cmdline := cmd = "" ? "title " title : ToolState.Command(cmd, Settings.Get(cmd))
        if cmd != ""
            dir .= "--suppressApplicationTitle "
        arg := '--title "' title '" ' dir HostEnv.CmdKeep() "set DT_TAB=" id "&& " cmdline
        cmds := Proc.CmdPids()
        try Run('"' wt '" -w 0 new-tab ' arg)
        catch
            return 0
        pid := 0, fallback := 0
        Loop 80 {
            Sleep 25
            for p in Proc.Snapshot()
                if p.name = "cmd.exe" && !cmds.Has(p.pid) {
                    if p.ppid = wtPid {
                        pid := p.pid
                        break
                    }
                    if !fallback
                        fallback := p.pid
                }
            if pid
                break
        }
        if !pid
            pid := fallback
        if !pid
            return 0
        tab := {bound: cmd, tool: cmd = "" ? "命令提示符" : tool, cmd: cmd, launched: cmd != "", pid: pid, runAt: cmd != "" ? A_TickCount : 0, title: title, id: id}
        item.tabs.Push(tab)
        item.active := item.tabs.Length
        Sleep 300
        return tab
    }

    static LaunchTool(item, tool) {
        if !IsObject(item) || !Win32.IsWindow(item.hwnd)
            return
        this.Sync(item)
        if tool[2] = "" {
            idx := this.CmdIndex(item)
            if idx
                this.Activate(item, idx)
            else
                this.NewTab(item)
            return
        }
        idx := 0, tab := 0
        for i, tb in item.tabs
            if tb.bound = tool[2] {
                idx := i, tab := tb
                break
            }
        if tab && tab.launched && tab.cmd = tool[2] {
            this.Activate(item, idx)
            return
        }
        if this.NewTab(item, tool[2], tool[1]) && tab
            this.CloseTab(item, idx)
    }

    static CloseTab(item, idx) {
        if !this.Activate(item, idx)
            return
        tab := item.tabs[idx]
        if Win32.ActiveTitle(item.hwnd) != tab.title || Win32.Fg() != item.hwnd
            return
        Send(HostEnv.CloseKey())
        closed := false
        Loop 20 {
            Sleep 50
            if !Proc.IsAlive(tab.pid) {
                closed := true
                break
            }
        }
        if idx < 1 || idx > item.tabs.Length
            return
        if !closed {
            tab.bound := "", tab.tool := "命令提示符", tab.cmd := "", tab.launched := false
            ToolState.Clear(tab.id)
            this.Activate(item, item.tabs.Length)
            return
        }
        item.tabs.RemoveAt(idx)
        ToolState.Clear(tab.id)
        item.active := item.tabs.Length
        this.Activate(item, item.tabs.Length)
    }

    static Spawn() {
        title := this.NextTitle("FastCmd"), id := this.NextId()
        arg := HostEnv.CmdKeep() "set DT_TAB=" id "&& title " title
        tries := [["conhost.exe " arg, "ConsoleWindowClass"]]
        wt := !Settings.UseWindowsCmd() ? HostEnv.WtPath() : ""
        if wt
            tries.InsertAt(1, ['"' wt '" -w new --title "' title '" ' arg, "CASCADIA_HOSTING_WINDOW_CLASS"])
        oldDHW := A_DetectHiddenWindows
        DetectHiddenWindows true
        try {
            for t in tries {
                before := WinGetList("ahk_class " t[2])
                cmds := Proc.CmdPids()
                try Run(t[1])
                catch
                    continue
                Loop 80 {
                    Sleep 25
                    for win in WinGetList("ahk_class " t[2]) {
                        known := false
                        for old in before
                            if old = win
                                known := true
                        if !known {
                            DllCall("ShowWindow", "ptr", win, "int", 0)
                            pid := 0
                            Loop 40 {
                                if DllCall("IsWindowVisible", "ptr", win)
                                    DllCall("ShowWindow", "ptr", win, "int", 0)
                                for p in Proc.Snapshot()
                                    if p.name = "cmd.exe" && !cmds.Has(p.pid) {
                                        pid := p.pid
                                        break
                                    }
                                if pid
                                    break
                                Sleep 25
                            }
                            return {hwnd: win, pid: pid, title: title, id: id}
                        }
                    }
                }
            }
            return 0
        } finally DetectHiddenWindows oldDHW
    }
}
