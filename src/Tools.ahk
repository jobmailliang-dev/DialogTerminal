; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0
#Include HostEnv.ahk

class Tools {
    static Catalog := [["Claude Code", "claude"], ["Codex", "codex"], ["OpenCode", "opencode"], ["Pi", "pi"]]

    static Available() {
        found := [["命令提示符", ""]]
        for t in this.Catalog
            if HostEnv.HasCommand(t[2])
                found.Push(t)
        return found
    }
}
