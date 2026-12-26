; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon

; The embedded hook receives the state directory from the launcher.
try {
    id := EnvGet("DT_TAB")
    if RegExMatch(id, "^[0-9]+$") {
        dir := A_Args.Length ? A_Args[1] : A_ScriptDir "\state"
        path := dir "\" id ".state"
        state := HookState(FileOpen("*", "r", "UTF-8").Read())
        if state != "" {
            if !DirExist(dir)
                DirCreate dir
            tmp := path "." DllCall("GetCurrentProcessId", "uint") ".tmp"
            FileOpen(tmp, "w", "UTF-8-RAW").Write(state)
            ; A reader can briefly prevent replacing the previous state.
            Loop 5 {
                try {
                    FileMove tmp, path, true
                    ExitApp 0
                }
                Sleep 15
            }
            FileDelete tmp
        }
    }
}
ExitApp 0

HookState(raw) {
    if !RegExMatch(raw, '"hook_event_name"\s*:\s*"(\w+)"', &event)
        return ""
    switch event[1] {
        case "UserPromptSubmit", "PreToolUse": return "running"
        case "PermissionRequest": return "waiting"
        case "PreModelRequest", "PostModelRequest":
            if RegExMatch(raw, '"agent_id"\s*:\s*"[^" ]+"')
                return ""
            if event[1] = "PreModelRequest"
                return "running"
            if RegExMatch(raw, '"status"\s*:\s*"(failed|cancelled)"', &status)
                return status[1] = "failed" ? "error" : "idle"
        case "Notification":
            if RegExMatch(raw, '"notification_type"\s*:\s*"(permission_prompt|elicitation_dialog)"')
                return "waiting"
        case "Stop": return "done"
        case "StopFailure": return "error"
        case "Interrupt", "SessionEnd": return "idle"
    }
    return ""
}
