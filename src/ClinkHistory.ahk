; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class ClinkHistory {
    __New() {
        this.enabled := HostEnv.HasClink(), this.items := [], this.stamp := "", this.checked := 0
        this.path := this.enabled ? this.FindPath() : "", this.cache := Map()
    }

    FindPath() {
        profile := EnvGet("CLINK_PROFILE")
        if profile != ""
            return this.Expand(profile, false) "\clink_history" this.Label()
        for root in ["HKCU", "HKLM"] {
            try {
                autorun := RegRead(root "\Software\Microsoft\Command Processor", "AutoRun", "")
                if InStr(StrLower(autorun), "clink") && RegExMatch(autorun, 'i)--profile[=\s]+(?:"([^"]+)"|(\S+))', &m)
                    return this.Expand(m[1] != "" ? m[1] : m[2], true) "\clink_history" this.Label()
            }
        }
        return EnvGet("LOCALAPPDATA") "\clink\clink_history" this.Label()
    }

    Label() {
        label := SubStr(EnvGet("CLINK_HISTORY_LABEL"), 1, 32)
        return RegExMatch(label, "^[a-zA-Z0-9]+$") ? "-" label : ""
    }

    FindExe() {
        dirs := []
        for root in ["HKCU", "HKLM"] {
            try {
                autorun := RegRead(root "\Software\Microsoft\Command Processor", "AutoRun", "")
                if RegExMatch(autorun, 'i)"([^"]*[/\\]clink(?:_x(?:64|86))?\.(?:bat|exe))"', &m) {
                    SplitPath this.Expand(m[1], false), , &dir
                    dirs.Push(dir)
                }
            }
        }
        for dir in [EnvGet("ProgramFiles(x86)"), EnvGet("ProgramFiles"), EnvGet("LOCALAPPDATA")]
            dirs.Push(dir "\clink")
        for dir in StrSplit(EnvGet("PATH"), ";")
            dirs.Push(Trim(dir, '"'))
        for dir in dirs
            for name in ["clink_x64.exe", "clink_x86.exe", "clink.exe"]
                if FileExist(dir "\" name)
                    return dir "\" name
        return ""
    }

    Quote(arg) {
        arg := RegExReplace(arg, '(\\*)"', '$1$1\"')
        return '"' RegExReplace(arg, '(\\+)$', '$1$1') '"'
    }

    Add(command) {
        if !this.enabled || command = "" || RegExMatch(command, "[`r`n]")
            return 0
        exe := this.FindExe()
        if exe = ""
            return 0
        SplitPath this.path, , &profile
        try {
            Run this.Quote(exe) " --profile " this.Quote(profile) " history add " this.Quote(command), , "Hide", &pid
            items := [command]
            for line in this.items
                if StrCompare(line, command, false) != 0 && items.Length < 25000
                    items.Push(line)
            this.items := items
            return pid
        }
        return 0
    }

    Expand(path, autorun) {
        buf := Buffer(65536, 0)
        DllCall("ExpandEnvironmentStringsW", "wstr", path, "ptr", buf, "uint", 32768)
        path := StrGet(buf)
        if RegExMatch(path, "^~[\\/]")
            path := (autorun ? EnvGet("LOCALAPPDATA") : (EnvGet("HOME") != "" ? EnvGet("HOME") : EnvGet("USERPROFILE"))) SubStr(path, 2)
        return RTrim(path, "\/")
    }

    Refresh(force := false) {
        if !this.enabled || (!force && A_TickCount - this.checked < 1500)
            return
        this.checked := A_TickCount
        paths := [], stamp := "", sessions := ""
        if FileExist(this.path)
            paths.Push(this.path)
        Loop Files this.path "_*", "F"
            if RegExMatch(SubStr(A_LoopFileFullPath, StrLen(this.path) + 1), "^_\d+(?:\.removals)?$")
                sessions .= A_LoopFileTimeModified "|" A_LoopFileFullPath "`n"
        for entry in StrSplit(RTrim(Sort(sessions), "`n"), "`n")
            if entry != ""
                paths.Push(SubStr(entry, 16))
        try {
            for path in paths
                stamp .= path "|" FileGetTime(path, "M") "|" FileGetSize(path) "`n"
            if stamp = this.stamp
                return
            records := [], removals := Map(), tag := "", cache := Map()
            for path in paths {
                version := FileGetTime(path, "M") "|" FileGetSize(path)
                if this.cache.Has(path) && this.cache[path].version = version
                    data := this.cache[path]
                else {
                    data := this.Read(path), data.version := version, data.records := []
                    if SubStr(path, -9) != ".removals"
                        this.Parse(data.text, data.records, path = this.path, data.offset)
                }
                cache[path] := data
                if path = this.path && RegExMatch(data.text, "^([^`n]+)", &m)
                    tag := RTrim(m[1], "`r")
                if SubStr(path, -9) = ".removals" {
                    lines := StrSplit(data.text, "`n", "`r")
                    if lines.Length && lines[1] = tag
                        for line in lines
                            if RegExMatch(line, "^\d+$")
                                removals[Integer(line)] := true
                } else
                    for record in data.records
                        records.Push(record)
                Sleep -1
            }
            ranked := ""
            for i, record in records
                if !record.master || !removals.Has(record.offset)
                    ranked .= Format("{:012d}|{:08d}|{}", record.time, i, record.line) "`n"
            items := [], seen := Map()
            for entry in StrSplit(RTrim(Sort(ranked, "R"), "`n"), "`n") {
                line := SubStr(entry, 23)
                if line = "" || seen.Has(line)
                    continue
                seen[line] := true, items.Push(line)
                if items.Length >= 25000
                    break
            }
            this.items := items, this.stamp := stamp, this.cache := cache
        }
    }

    Read(path) {
        h := DllCall("CreateFileW", "wstr", path, "uint", 0x80000000, "uint", 7, "ptr", 0, "uint", 3, "uint", 0, "ptr", 0, "ptr")
        if h = -1
            throw OSError()
        try {
            size := 0
            if !DllCall("GetFileSizeEx", "ptr", h, "int64*", &size)
                throw OSError()
            offset := Max(0, size - 4194304), count := size - offset, read := 0
            DllCall("SetFilePointerEx", "ptr", h, "int64", offset, "ptr", 0, "uint", 0)
            buf := Buffer(count + 1, 0)
            if !DllCall("ReadFile", "ptr", h, "ptr", buf, "uint", count, "uint*", &read, "ptr", 0)
                throw OSError()
            skip := 0
            if offset
                while skip < read && NumGet(buf, skip++, "uchar") != 10 {
                }
            while read > skip && NumGet(buf, read - 1, "uchar") != 10
                read--
            return {text: read > skip ? StrGet(buf.Ptr + skip, read - skip, "CP28591") : "", offset: offset + skip}
        } finally DllCall("CloseHandle", "ptr", h)
    }

    Parse(text, records, master := false, offset := 0) {
        time := 0
        for i, line in StrSplit(text, "`n") {
            if Mod(i, 256) = 0
                Sleep -1
            bytes := StrLen(line) + 1, clean := RTrim(line, "`r")
            if RegExMatch(clean, "^\|`ttime=(\d+)$", &m)
                time := Integer(m[1])
            else if clean != "" && SubStr(clean, 1, 1) != "|" {
                buf := Buffer(StrLen(clean) + 1, 0)
                StrPut(clean, buf, "CP28591"), clean := StrGet(buf, "UTF-8")
                if !RegExMatch(clean, "[\x00-\x08\x0B-\x1F]")
                    records.Push({line: clean, time: time, master: master, offset: offset})
                time := 0
            } else if SubStr(clean, 1, 2) != "|`t"
                time := 0
            offset += bytes
        }
    }

    Match(query, limit := 80, fuzzy := false) {
        prefix := [], extra := [], q := StrLower(query)
        for line in this.items {
            if query = "" || InStr(line, query, false) = 1 {
                prefix.Push(line)
                if prefix.Length >= limit
                    break
            } else if fuzzy && extra.Length < limit && this.IsFuzzy(StrLower(line), q)
                extra.Push(line)
        }
        for line in extra {
            if prefix.Length >= limit
                break
            prefix.Push(line)
        }
        return prefix
    }

    IsFuzzy(line, query) {
        j := 1, n := StrLen(query)
        if !n
            return true
        loop StrLen(line) {
            if SubStr(line, A_Index, 1) = SubStr(query, j, 1) && ++j > n
                return true
        }
        return false
    }
}
