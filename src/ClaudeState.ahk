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
        if !IsObject(tool) || tool[2] != "claude"
            return ""
        for tab in item.tabs
            if tab.id && tab.bound = "claude" && tab.cmd = "claude" && tab.launched
                return this.Tag(this.Read(tab.id))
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
