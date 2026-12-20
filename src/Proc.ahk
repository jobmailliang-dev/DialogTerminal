; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Proc {
    static Snapshot() {
        snap := DllCall("CreateToolhelp32Snapshot", "uint", 2, "uint", 0, "ptr")
        if !snap || snap = -1
            return []
        list := [], pe := Buffer(568, 0), NumPut("uint", 568, pe, 0)
        ok := DllCall("Process32FirstW", "ptr", snap, "ptr", pe, "int")
        while ok {
            list.Push({pid: NumGet(pe, 8, "uint"), ppid: NumGet(pe, 32, "uint"), name: StrGet(pe.Ptr + 44, "UTF-16")})
            ok := DllCall("Process32NextW", "ptr", snap, "ptr", pe, "int")
        }
        DllCall("CloseHandle", "ptr", snap)
        return list
    }

    static CmdPids() {
        pids := Map()
        for p in this.Snapshot()
            if p.name = "cmd.exe"
                pids[p.pid] := true
        return pids
    }

    static IsAlive(pid) {
        for p in this.Snapshot()
            if p.pid = pid
                return true
        return false
    }

    static Cwd(pid) {
        if !pid
            return ""
        h := DllCall("OpenProcess", "uint", 0x410, "int", 0, "uint", pid, "ptr")
        if !h
            return ""
        try {
            pbi := Buffer(48, 0)
            if DllCall("ntdll\NtQueryInformationProcess", "ptr", h, "int", 0, "ptr", pbi.Ptr, "uint", 48, "uint", 0, "int")
                return ""
            ptr := Buffer(8, 0)
            if !this.ReadMem(h, NumGet(pbi, 8, "ptr") + 0x20, ptr, 8)
                return ""
            cur := Buffer(24, 0)
            if !this.ReadMem(h, NumGet(ptr, "ptr") + 0x38, cur, 24)
                return ""
            len := NumGet(cur, 0, "ushort"), address := NumGet(cur, 8, "ptr")
            if !len || !address || len > 65534
                return ""
            path := Buffer(len, 0)
            if !this.ReadMem(h, address, path, len)
                return ""
            return StrGet(path, len // 2, "UTF-16")
        } finally {
            DllCall("CloseHandle", "ptr", h)
        }
    }

    static ReadMem(h, address, buf, size) {
        return DllCall("ReadProcessMemory", "ptr", h, "ptr", address, "ptr", buf.Ptr, "uptr", size, "uptr", 0)
    }
}
