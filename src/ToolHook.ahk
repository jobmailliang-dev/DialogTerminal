; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon

; Standalone hook, installed next to the state directory. Never echo the input.
try {
    id := EnvGet("DT_TAB")
    if RegExMatch(id, "^[0-9]+$") {
        path := A_ScriptDir "\state\" id ".state"
        state := HookState(FileOpen("*", "r", "UTF-8").Read())
        if state != "" {
            tmp := path "." DllCall("GetCurrentProcessId", "uint") ".tmp"
            FileOpen(tmp, "w", "UTF-8-RAW").Write(state)
            FileMove tmp, path, true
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
