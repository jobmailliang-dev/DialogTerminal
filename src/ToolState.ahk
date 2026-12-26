; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0
#Include Config.ahk
#Include Tools.ahk

class ToolState {
    static Root := A_AppData "\" Config.Name
    static Hook := ""

    static Init() {
        dir := this.StateDir()
        DirCreate dir
        Loop Files dir "\*.state"
            try FileDelete A_LoopFileFullPath
        try {
            if A_IsCompiled
                FileInstall "src\ToolEvents.mjs", this.ExtensionPath(), true
            else
                FileCopy A_LineFile "\..\ToolEvents.mjs", this.ExtensionPath(), true
            DirCreate this.OpenCodeDir()
            FileOpen(this.OpenCodeDir() "\opencode.json", "w", "UTF-8-RAW").Write('{"plugin":["../ToolEvents.mjs"]}')
        }
        path := this.Root "\ToolHook.ahk"
        try {
            if A_IsCompiled
                FileInstall "src\ToolHook.ahk", path, true
            else
                FileCopy A_LineFile "\..\ToolHook.ahk", path, true
        } catch
            return
        this.Hook := '"' A_AhkPath '" /script /ErrorStdOut "' path '"'
        hooks := ""
        for ev in ["UserPromptSubmit", "PreToolUse", "Notification", "Stop", "StopFailure", "SessionEnd"] {
            if hooks != ""
                hooks .= ","
            hooks .= this.JsonStr(ev) ':[{"hooks":[{"type":"command","command":' . this.JsonStr(this.Hook) . '}]}]'
        }
        try FileOpen(this.SettingsPath(), "w", "UTF-8-RAW").Write('{"hooks":{' hooks "}}")
    }

    static StateDir() => this.Root "\state"
    static SettingsPath() => this.Root "\claude-hooks.json"
    static ExtensionPath() => this.Root "\ToolEvents.mjs"
    ; A space keeps wt from dropping the quotes around cmd's SET argument.
    static OpenCodeDir() => this.Root "\OpenCode Hooks"

    static Command(cmd, extra) {
        args := extra = "" ? "" : " " extra, line := cmd args
        if cmd = "pi" && FileExist(this.ExtensionPath())
            return 'pi --extension "' this.ExtensionPath() '"' args
        if cmd = "opencode" && FileExist(this.OpenCodeDir() "\opencode.json") && FileExist(this.ExtensionPath()) {
            if RegExMatch(extra, "(^|\s)(attach|--attach|--pure|serve|web)(=|\s|$)")
                return line
            return '( if not defined OPENCODE_CONFIG ( set "OPENCODE_CONFIG=' this.OpenCodeDir() '\opencode.json" )'
                . ' else if not defined OPENCODE_CONFIG_DIR set "OPENCODE_CONFIG_DIR=' this.OpenCodeDir() '" ) & ' line
        }
        if !this.Hook
            return line
        if cmd = "claude" && FileExist(this.SettingsPath())
            return line ' --settings "' this.SettingsPath() '"'
        if cmd != "codex" || RegExMatch(extra, "(^|\s)--(remote|cloud)(=|\s|$)")
            return line
        ; Keep old clients launchable. Shared servers cannot reliably inherit DT_TAB.
        static localMode := unset
        if !IsSet(localMode) {
            localMode := false
            try localMode := RunWait(A_ComSpec ' /d /c codex --help | findstr /c:"--no-daemon"', , "Hide") = 0
        }
        if !localMode
            return line
        return cmd this.CodexFlags(extra) args
    }

    static CodexFlags(extra := "") {
        ; Codex runs Windows hooks under PowerShell. Quote the TOML string through wt and cmd.
        ps := "& " StrReplace(StrReplace(this.Hook, "'", "''"), '"', "'")
        value := StrReplace(this.JsonStr(ps), '"', '\\\"')
        for ch in ["&", "%", "!", ";", "^", "(", ")"]
            value := StrReplace(value, ch, Format("\u{:04X}", Ord(ch)))
        flags := RegExMatch(extra, "(^|\s)--no-daemon(\s|$)") ? "" : " --no-daemon"
        for ev in ["UserPromptSubmit", "PreModelRequest", "PostModelRequest", "PermissionRequest", "Stop", "Interrupt", "SessionEnd"]
            flags .= ' -c "hooks.' ev "=[{hooks=[{type='command',command=" value ',timeout=3}]}]"'
        return flags
    }

    static Tracks(tab) => tab.id && tab.launched && tab.cmd != "" && tab.bound = tab.cmd

    static Status(item, cmd) {
        for tab in item.tabs
            if this.Tracks(tab) && tab.cmd = cmd
                return this.Read(tab.id)
        return ""
    }

    static SuggestStatus(item) {
        badges := []
        for tool in Tools.Catalog {
            state := this.Status(item, tool[2])
            if state != "" && state != "idle"
                badges.Push({name: tool[2] = "claude" ? "Claude" : tool[1], state: state})
        }
        return badges
    }

    static ClearDone(tab) {
        if IsObject(tab) && this.Tracks(tab) && this.Read(tab.id) = "done" {
            this.Clear(tab.id)
            return true
        }
        return false
    }

    static Summary(items) {
        counts := {error: 0, waiting: 0, running: 0, done: 0}, targets := Map(), seen := Map()
        for item in items {
            if !item.HasOwnProp("tabs")
                continue
            for tab in item.tabs {
                if !this.Tracks(tab) || seen.Has(tab.id)
                    continue
                seen[tab.id] := true
                key := this.Read(tab.id)
                if key != "" && counts.HasOwnProp(key) {
                    counts.%key% += 1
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

    static Read(id) {
        path := this.StateDir() "\" id ".state"
        ; A concurrent replacement may briefly prevent opening the previous file.
        Loop 2 {
            if !FileExist(path)
                break
            try return Trim(FileRead(path, "UTF-8"))
        }
        return ""
    }

    static Clear(id) {
        if id
            try FileDelete this.StateDir() "\" id ".state"
    }

    static JsonStr(s) {
        return '"' StrReplace(StrReplace(s, "\", "\\"), '"', '\"') '"'
    }
}
