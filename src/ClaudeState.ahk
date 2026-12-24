; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0
#Include Config.ahk

class ClaudeState {
    static Init() {
        dir := this.StateDir()
        DirCreate dir
        Loop Files dir "\*.state"
            try FileDelete A_LoopFileFullPath
        path := this.SettingsPath(), command := this.HookCommand()
        if command = "" {
            try FileDelete path
            return
        }
        DirCreate A_AppData "\" Config.Name
        hooks := ""
        for ev in ["UserPromptSubmit", "PreToolUse", "Notification", "Stop", "StopFailure", "SessionEnd"] {
            if hooks != ""
                hooks .= ","
            hooks .= this.JsonStr(ev) ':[{"hooks":[{"type":"command","command":' . this.JsonStr(command) . '}]}]'
        }
        try FileOpen(path, "w", "UTF-8-RAW").Write('{"hooks":{' hooks "}}")
    }

    static StateDir() => A_AppData "\" Config.Name "\state"
    static SettingsPath() => A_AppData "\" Config.Name "\claude-hooks.json"

    static HookCommand() {
        if !A_IsCompiled
            return '"' A_AhkPath '" "' A_ScriptDir '\src\ClaudeState.ahk"'
        for exe in [A_ScriptDir "\DialogTerminalHook.exe", A_AppData "\" Config.Name "\DialogTerminalHook.exe"]
            if FileExist(exe)
                return '"' exe '"'
        return ""
    }

    static Flag(cmd) {
        if cmd != "claude"
            return ""
        path := this.SettingsPath()
        return FileExist(path) ? ' --settings "' path '"' : ""
    }

    static MenuStatus(item, tool) {
        return this.Tag(this.Status(item, tool))
    }

    static SuggestStatus(item, tool) {
        state := this.Status(item, tool)
        return state = "running" || state = "waiting" || state = "done" || state = "error" ? state : ""
    }

    static ClearDone(item) {
        changed := false
        if !IsObject(item) || !item.HasOwnProp("tabs")
            return false
        for tab in item.tabs
            if tab.id && tab.bound = "claude" && tab.cmd = "claude" && tab.launched && this.Read(tab.id) = "done" {
                this.Clear(tab.id), changed := true
            }
        return changed
    }

    static Summary(items) {
        counts := {error: 0, waiting: 0, running: 0, done: 0}, targets := Map(), seen := Map()
        for item in items {
            if !item.HasOwnProp("tabs")
                continue
            for tab in item.tabs {
                if !(tab.id && tab.bound = "claude" && tab.cmd = "claude" && tab.launched) || seen.Has(tab.id)
                    continue
                seen[tab.id] := true
                state := this.Read(tab.id), key := state = "idle" ? "" : state
                if key != "" && counts.HasOwnProp(key) {
                    counts.%key% := counts.%key% + 1
                    if !targets.Has(key)
                        targets[key] := item
                }
            }
        }
        for key in ["error", "waiting", "running", "done"]
            if counts.%key% > 0
                return {state: key, target: targets[key], counts: counts, text: this.SummaryText(counts, key)}
        return {state: "idle", target: 0, counts: counts, text: "暂无任务状态"}
    }

    static SummaryText(counts, top) {
        text := ""
        for pair in [["error", "失败"], ["waiting", "等待确认"], ["running", "执行中"], ["done", "已完成"]] {
            n := counts.%pair[1]%
            if n
                text .= (text != "" ? " · " : "") n " 个" pair[2]
        }
        return top = "done" ? text "，待查看" : text
    }

    static Status(item, tool) {
        if !IsObject(tool) || tool[2] != "claude"
            return ""
        for tab in item.tabs
            if tab.id && tab.bound = "claude" && tab.cmd = "claude" && tab.launched
                return this.Read(tab.id)
        return ""
    }

    static Tag(state) {
        if state = "running"
            return "  ● 执行中"
        if state = "waiting"
            return "  ◐ 等待确认"
        if state = "done"
            return "  ★ 已完成"
        if state = "error"
            return "  ✕ 失败"
        return ""
    }

    static Read(id) {
        path := this.StateDir() "\" id ".state"
        if !FileExist(path)
            return ""
        try return Trim(FileRead(path, "UTF-8"))
        catch
            return ""
    }

    static Clear(id) {
        if id
            try FileDelete this.StateDir() "\" id ".state"
    }

    static JsonStr(s) {
        return '"' StrReplace(StrReplace(s, "\", "\\"), '"', '\"') '"'
    }

    static RunHook() {
        raw := ""
        try raw := FileOpen("*", "r", "UTF-8").Read()
        catch {
        }
        id := EnvGet("DT_TAB")
        if !RegExMatch(id, "^\d+$")
            ExitApp
        ev := ""
        if RegExMatch(raw, '"hook_event_name"\s*:\s*"([^"]+)"', &m)
            ev := m[1]
        state := ""
        if ev = "UserPromptSubmit" || ev = "PreToolUse"
            state := "running"
        else if ev = "Stop"
            state := "done"
        else if ev = "StopFailure"
            state := "error"
        else if ev = "SessionEnd"
            state := "idle"
        else if ev = "Notification" {
            typ := ""
            if RegExMatch(raw, '"notification_type"\s*:\s*"([^"]+)"', &m)
                typ := m[1]
            if typ = "permission_prompt" || typ = "elicitation_dialog"
                state := "waiting"
        }
        if state = ""
            ExitApp
        try {
            dir := this.StateDir()
            DirCreate dir
            FileOpen(dir "\" id ".state", "w", "UTF-8-RAW").Write(state)
        }
        ExitApp
    }
}

if A_LineFile = A_ScriptFullPath
    ClaudeState.RunHook()
