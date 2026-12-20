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
}
