; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class HostEnv {
    static Sanitize() {
        p := DllCall("GetEnvironmentStringsW", "ptr"), names := [], cur := p
        Loop {
            s := StrGet(cur, "UTF-16")
            if s = ""
                break
            if RegExMatch(s, "i)^(CLAUDE|ANTHROPIC_|AI_AGENT=|ENABLE_TOOL_SEARCH=|NO_COLOR=|TERM=|COLORTERM=)")
                names.Push(SubStr(s, 1, InStr(s, "=") - 1))
            cur += (StrLen(s) + 1) * 2
        }
        DllCall("FreeEnvironmentStringsW", "ptr", p)
        for name in names
            DllCall("SetEnvironmentVariableW", "wstr", name, "ptr", 0)
    }

    static HasCommand(name) {
        for dir in StrSplit(EnvGet("PATH"), ";") {
            dir := RTrim(dir, "\/")
            if dir = ""
                continue
            for ext in [".exe", ".cmd", ".bat", ".com", ""]
                if FileExist(dir "\" name ext)
                    return true
        }
        return false
    }

    static HasClink() {
        for root in ["HKCU", "HKLM"] {
            try {
                autorun := RegRead(root "\Software\Microsoft\Command Processor", "AutoRun", "")
                if RegExMatch(autorun, 'i)"([^"]*[/\\]clink(?:_x(?:64|86))?\.(?:bat|exe))"', &m) {
                    path := Buffer(65536, 0)
                    DllCall("ExpandEnvironmentStringsW", "wstr", m[1], "ptr", path, "uint", 32768)
                    if FileExist(StrGet(path))
                        return true
                }
            }
        }
        for dir in [EnvGet("ProgramFiles(x86)"), EnvGet("ProgramFiles"), EnvGet("LOCALAPPDATA")]
            if dir != "" && FileExist(dir "\clink\clink.bat")
                return true
        return this.HasCommand("clink")
    }

    static CmdKeep() {
        return "cmd.exe " (this.HasClink() ? "" : "/d ") "/k "
    }

    static WtPath() {
        custom := Trim(Settings.WtPath(), ' "')
        if custom != "" {
            exe := DirExist(custom) ? custom "\wt.exe" : custom
            if FileExist(exe)
                return exe
        }
        wt := EnvGet("LOCALAPPDATA") "\Microsoft\WindowsApps\wt.exe"
        return FileExist(wt) ? wt : ""
    }

    static CloseKey() {
        f := EnvGet("LOCALAPPDATA") "\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
        if !FileExist(f) {
            f := EnvGet("LOCALAPPDATA") "\Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState\settings.json"
            if !FileExist(f)
                return "^+w"
        }
        txt := FileRead(f, "UTF-8")
        for id in ["Terminal.ClosePane", "Terminal.CloseTab"]
            if RegExMatch(txt, 'is)"id"\s*:\s*"' id '"[^{}]*?"keys"\s*:\s*"([^"]+)"', &m) || RegExMatch(txt, 'is)"keys"\s*:\s*"([^"]+)"[^{}]*?"id"\s*:\s*"' id '"', &m) {
                mods := "", key := ""
                for p in StrSplit(StrLower(Trim(m[1])), "+") {
                    if p = "ctrl" || p = "control"
                        mods .= "^"
                    else if p = "shift"
                        mods .= "+"
                    else if p = "alt"
                        mods .= "!"
                    else if p = "win"
                        mods .= "#"
                    else
                        key := p
                }
                if key != ""
                    return mods "{" key "}"
            }
        return "^+w"
    }
}
