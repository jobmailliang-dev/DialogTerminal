; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class PathCompletion {
    static Source := A_LineFile

    __New(onReady) {
        this.onReady := onReady, this.cwdFn := 0, this.job := 0, this.pending := false, this.cache := Map()
        this.cache.CaseSense := false
        this.pollFn := ObjBindMethod(this, "Poll")
        this.worker := A_Temp "\DialogTerminal-path-" DllCall("GetCurrentProcessId") "-" Random(100000, 999999)
        DirCreate this.worker
        if A_IsCompiled
            FileInstall "src\PathScan.ahk", this.worker "\scan.ahk", true
        else {
            SplitPath PathCompletion.Source, , &sourceDir
            FileCopy sourceDir "\PathScan.ahk", this.worker "\scan.ahk", true
        }
    }

    Parse(query) {
        inQuote := false, start := 0, quoted := false
        loop StrLen(query) {
            ch := SubStr(query, A_Index, 1)
            if !inQuote && InStr("&|<>()", ch)
                return 0
            if ch = Chr(34)
                inQuote := !inQuote
            if !inQuote && (ch = " " || ch = "`t")
                start := A_Index
        }
        prefix := SubStr(query, 1, start), token := SubStr(query, start + 1)
        dirsOnly := RegExMatch(prefix, "i)^\s*(?:cd|chdir)(?:\s+/d)?\s+$|^\s*pushd\s+$")
        if !dirsOnly && (!start || !RegExMatch(token, '[\\/]|^["%~]'))
            return 0
        if InStr(token, Chr(34)) {
            if SubStr(token, 1, 1) != Chr(34)
                return 0
            quoted := true, token := SubStr(token, 2)
            if SubStr(token, -1) = Chr(34)
                token := SubStr(token, 1, -1)
            if InStr(token, Chr(34))
                return 0
        }
        token := StrReplace(token, "/", "\")
        if RegExMatch(token, "[<>|?*`r`n]") || RegExMatch(token, "i)^[a-z]:(?:[^\\]|$)")
            return 0
        if RegExMatch(token, "^~(?=\\|$)")
            expanded := EnvGet("USERPROFILE") SubStr(token, 2)
        else {
            buf := Buffer(65536, 0)
            DllCall("ExpandEnvironmentStringsW", "wstr", token, "ptr", buf, "uint", 32768)
            expanded := StrGet(buf)
        }
        if InStr(expanded, "%") || RegExMatch(expanded, "[<>|?*`r`n]")
            return 0
        if RegExMatch(token, "^%[^%]+%$|^~$")
            token .= "\", expanded := RTrim(expanded, "\") "\"
        if RegExMatch(expanded, "^\\\\[?.]\\") || (SubStr(expanded, 1, 2) = "\\" && !RegExMatch(expanded, "^\\\\[^\\]+\\[^\\]+"))
            return 0
        absolute := RegExMatch(expanded, "i)^[a-z]:\\|^\\\\[^\\]+\\[^\\]+")
        cwd := ""
        if !absolute {
            cwd := this.cwdFn ? this.cwdFn.Call() : ""
            if cwd = ""
                return 0
            expanded := SubStr(expanded, 1, 1) = "\" ? SubStr(cwd, 1, 2) expanded : RTrim(cwd, "\") "\" expanded
        }
        split := InStr(expanded, "\", , -1), typedSplit := InStr(token, "\", , -1)
        return {prefix: prefix, typed: typedSplit ? SubStr(token, 1, typedSplit) : "", quoted: quoted,
            dir: SubStr(expanded, 1, split), leaf: SubStr(expanded, split + 1), mode: dirsOnly ? "D" : "FD"}
    }

    Match(query, limit := 80) {
        this.pending := false
        ctx := this.Parse(query)
        if !ctx {
            this.Cancel()
            return []
        }
        key := ctx.dir "|" ctx.leaf "|" ctx.mode
        if !this.cache.Has(key) || A_TickCount - this.cache[key].at > 1500 {
            this.Start(key, ctx)
            this.pending := !!this.job
            if !this.cache.Has(key)
                return []
        }
        if this.job && this.job.key != key
            this.Cancel()
        matches := []
        for name in this.cache[key].names {
            path := ctx.typed name
            text := ctx.quoted || RegExMatch(path, "[\s&()^]") ? Chr(34) path Chr(34) : path
            matches.Push(ctx.prefix text)
            if matches.Length >= limit
                break
        }
        return matches
    }

    Start(key, ctx) {
        if this.job && this.job.key = key
            return
        this.Cancel()
        try {
            FileAppend ctx.dir "`n" ctx.leaf "`n" ctx.mode, this.worker "\request", "UTF-8-RAW"
            Run '"' A_AhkPath '" /script /ErrorStdOut "' this.worker '\scan.ahk" "' this.worker '"', , "Hide", &pid
            handle := DllCall("OpenProcess", "uint", 0x100001, "int", false, "uint", pid, "ptr")
            this.job := {key: key, pid: pid, handle: handle, at: A_TickCount}
            SetTimer this.pollFn, 40
        }
    }

    Poll() {
        if !this.job
            return
        if FileExist(this.worker "\done") {
            names := StrSplit(RTrim(FileRead(this.worker "\done", "UTF-8"), "`n"), "`n")
            if names.Length = 1 && names[1] = ""
                names := []
            if this.cache.Count >= 32
                this.cache.Clear()
            this.cache[this.job.key] := {at: A_TickCount, names: names}
            this.Cancel()
            this.onReady.Call()
        } else if A_TickCount - this.job.at > 3000 || !this.job.handle || DllCall("WaitForSingleObject", "ptr", this.job.handle, "uint", 0) = 0 {
            this.cache[this.job.key] := {at: A_TickCount, names: []}
            this.Cancel()
            this.onReady.Call()
        }
    }

    Cancel() {
        SetTimer this.pollFn, 0
        if this.job && this.job.handle {
            DllCall("TerminateProcess", "ptr", this.job.handle, "uint", 0)
            DllCall("WaitForSingleObject", "ptr", this.job.handle, "uint", 100)
            DllCall("CloseHandle", "ptr", this.job.handle)
        }
        this.job := 0, this.pending := false
        for name in ["request", "result", "done"]
            try FileDelete this.worker "\" name
    }

    Destroy() {
        this.Cancel()
        try DirDelete this.worker, true
    }
}
