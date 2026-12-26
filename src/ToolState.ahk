; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0
#Include Config.ahk
#Include Tools.ahk
;@Ahk2Exe-AddResource src\ToolHook.ahk, TOOLHOOK

class ToolState {
    static Root := A_AppData "\" Config.Name

    static Init() {
        Loop Files this.StateDir() "\*.state"
            try FileDelete A_LoopFileFullPath
        ; Claude's exec form keeps Git Bash from rewriting /script as a path.
        this.Hook := '"' A_AhkPath '" /script /ErrorStdOut'
        args := '["/script","/ErrorStdOut"'
        for arg in A_IsCompiled ? ["*TOOLHOOK", this.StateDir()] : [this.HookPath()] {
            this.Hook .= ' "' arg '"'
            args .= "," this.JsonStr(arg)
        }
        claudeHook := '{"type":"command","command":' this.JsonStr(A_AhkPath) ',"args":' args ']}'
        hooks := ""
        for ev in ["UserPromptSubmit", "PreToolUse", "Notification", "Stop", "StopFailure", "SessionEnd"] {
            if hooks != ""
                hooks .= ","
            hooks .= this.JsonStr(ev) ':[{"hooks":[' claudeHook ']}]'
        }
        this.ClaudeJson := '{"hooks":{' hooks "}}"
        this.Prepare("claude", true)
        this.Prepare("opencode", true)
    }

    ; Repair missing files on launch without clearing other tabs' state.
    static Prepare(cmd, refresh := false) {
        try {
            DirCreate this.StateDir()
            plugin := cmd = "pi" || cmd = "opencode"
            if plugin || !A_IsCompiled {
                path := plugin ? this.ExtensionPath() : this.HookPath()
                if DirExist(path)
                    return false
                if refresh || !FileExist(path) || !FileGetSize(path) {
                    if A_IsCompiled
                        FileInstall "src\ToolEvents.mjs", path, true
                    else {
                        SplitPath A_LineFile, , &sourceDir
                        SplitPath path, &name
                        FileCopy sourceDir "\" name, path, true
                    }
                }
            }
            if cmd = "claude"
                this.WriteConfig(this.SettingsPath(), this.ClaudeJson)
            if cmd = "opencode" {
                DirCreate this.OpenCodeDir()
                this.WriteConfig(this.OpenCodeDir() "\opencode.json", '{"plugin":["../ToolEvents.mjs"]}')
            }
            return true
        }
        return false
    }

    static WriteConfig(path, json) {
        if !FileExist(path) || FileRead(path, "UTF-8") !== json
            FileOpen(path, "w", "UTF-8-RAW").Write(json)
    }

    static StateDir() => this.Root "\state"
    static HookPath() => this.Root "\ToolHook.ahk"
    static SettingsPath() => this.Root "\claude-hooks.json"
    static ExtensionPath() => this.Root "\ToolEvents.mjs"
    ; A space keeps wt from dropping the quotes around cmd's SET argument.
    static OpenCodeDir() => this.Root "\OpenCode Hooks"

    static Command(cmd, extra) {
        args := extra = "" ? "" : " " extra, line := cmd args
        if !this.Prepare(cmd)
            return line
        if cmd = "pi"
            return 'pi --extension "' this.ExtensionPath() '"' args
        if cmd = "opencode" {
            if RegExMatch(extra, "(^|\s)(attach|--attach|--pure|serve|web)(=|\s|$)")
                return line
            return '( if not defined OPENCODE_CONFIG ( set "OPENCODE_CONFIG=' this.OpenCodeDir() '\opencode.json" )'
                . ' else if not defined OPENCODE_CONFIG_DIR set "OPENCODE_CONFIG_DIR=' this.OpenCodeDir() '" ) & ' line
        }
        if cmd = "claude"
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

    static Summary(items, current := 0) {
        counts := {error: 0, waiting: 0, running: 0, done: 0}, targets := Map(), seen := Map(), unread := ""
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
                    if key = "done" && item = current
                        unread .= ":" tab.id
                    if !targets.Has(key)
                        targets[key] := item
                }
            }
        }
        for key in ["error", "waiting", "running", "done"]
            if counts.%key% > 0
                return {state: key, target: targets[key], counts: counts, unread: unread, text: this.SummaryText(counts, key)}
        return {state: "idle", target: 0, counts: counts, unread: "", text: "暂无任务状态"}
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
