; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Win32 {
    static EnableDpiAwareness() {
        try DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
    }

    static Fg() {
        return DllCall("GetForegroundWindow", "ptr")
    }

    static IsWindow(hwnd) {
        return hwnd && DllCall("IsWindow", "ptr", hwnd)
    }

    static IsVisible(hwnd) {
        return hwnd && DllCall("IsWindowVisible", "ptr", hwnd)
    }

    static OnCurrentDesktop(hwnd) {
        try {
            static manager := ComObject("{AA509086-5CA9-4C25-8F95-589D3C07B48A}", "{A5CD92FF-29BE-454C-8D04-D82879FB3F1B}")
            current := 0
            ComCall(3, manager, "ptr", hwnd, "int*", &current)
            return !!current
        }
        return true
    }

    static DesktopService() {
        static service := 0
        if service
            return service
        shell := ComObject("{C2F03A33-21F5-47FA-B4BB-156362A2F239}", "{6D5140C1-7436-11CE-8034-00AA006009FA}")
        views := ComObjQuery(shell, "{1841C6D7-4F9D-42C0-AF41-8747538F10E5}", "{1841C6D7-4F9D-42C0-AF41-8747538F10E5}")
        for entry in [["{53F5CA0B-158F-4124-900C-057158060B27}", false]
            , ["{F31574D6-B682-4CDC-BD56-1827860ABEC6}", false]
            , ["{B2F925B9-5A0F-4D2E-9F4D-2B1507593C10}", true]] {
            try {
                manager := ComObjQuery(shell, "{C5E0CDCA-7B6E-41B2-9FC4-D93975CC467B}", entry[1])
                service := {manager: manager, views: views, perMonitor: entry[2]}
                return service
            }
        }
        throw Error("当前 Windows 版本不支持移动虚拟桌面窗口")
    }

    static CurrentDesktop() {
        service := this.DesktopService(), desktop := 0
        if service.perMonitor
            ComCall(6, service.manager, "ptr", 0, "ptr*", &desktop)
        else
            ComCall(6, service.manager, "ptr*", &desktop)
        return ComValue(13, desktop, 1)
    }

    static DesktopId(desktop) {
        id := Buffer(16), text := Buffer(78)
        ComCall(4, desktop, "ptr", id)
        DllCall("ole32\StringFromGUID2", "ptr", id, "ptr", text, "int", 39)
        return StrGet(text)
    }

    static MoveToDesktop(hwnd, desktop) {
        service := this.DesktopService(), view := 0
        deadline := A_TickCount + 1000
        Loop {
            try {
                ComCall(6, service.views, "ptr", hwnd, "ptr*", &view)
                break
            } catch OSError as err {
                if (err.Number & 0xFFFFFFFF) != 0x8002802B || !this.IsWindow(hwnd) || A_TickCount >= deadline
                    throw err
            }
            Sleep 25
        }
        try ComCall(4, service.manager, "ptr", view, "ptr", desktop.Ptr)
        finally ObjRelease(view)
    }

    static Iconic(hwnd) {
        return hwnd && DllCall("IsIconic", "ptr", hwnd)
    }

    static IsDesktop(hwnd) {
        cls := this.ClassName(hwnd)
        return cls = "Progman" || cls = "WorkerW"
    }

    static MinimizeUnderDesktop() {
        fg := this.Fg()
        if !this.IsDesktop(fg)
            return
        list := []
        h := DllCall("GetWindow", "ptr", fg, "uint", 2, "ptr")
        while h {
            if this.IsVisible(h) && !this.Iconic(h) && !(DllCall("GetWindowLong", "ptr", h, "int", -20) & 8)
                list.Push(h)
            h := DllCall("GetWindow", "ptr", h, "uint", 2, "ptr")
        }
        for h in list
            DllCall("ShowWindowAsync", "ptr", h, "int", 6)
    }

    static CursorPos() {
        pt := Buffer(8), DllCall("GetCursorPos", "ptr", pt)
        return {x: NumGet(pt, "int"), y: NumGet(pt, 4, "int")}
    }

    static MonitorAt(x, y) {
        mon := DllCall("MonitorFromPoint", "int64", (y << 32) | (x & 0xFFFFFFFF), "uint", 2, "ptr")
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", mon, "ptr", mi)
        return {left: NumGet(mi, 20, "int"), top: NumGet(mi, 24, "int")
            , right: NumGet(mi, 28, "int"), bottom: NumGet(mi, 32, "int")}
    }

    static WorkArea() {
        r := Buffer(16, 0)
        DllCall("SystemParametersInfoW", "uint", 0x30, "uint", 0, "ptr", r, "uint", 0)
        return {left: NumGet(r, 0, "int"), top: NumGet(r, 4, "int")
            , right: NumGet(r, 8, "int"), bottom: NumGet(r, 12, "int")}
    }

    static ClassName(hwnd) {
        cls := Buffer(256), DllCall("GetClassNameW", "ptr", hwnd, "ptr", cls, "int", 128)
        return StrGet(cls)
    }

    ; Layout reads back the applied size. Skip a stalled peer instead of using stale geometry.
    static Responsive(hwnd) {
        return DllCall("SendMessageTimeoutW", "ptr", hwnd, "uint", 0, "ptr", 0, "ptr", 0
            , "uint", 0x22, "uint", 50, "ptr", 0, "ptr")
    }

    static Place(hwnd, x, y, w, h) {
        if !this.Responsive(hwnd)
            return false
        return DllCall("SetWindowPos", "ptr", hwnd, "ptr", 0, "int", x, "int", y, "int", w, "int", h, "uint", 0x0014)
    }

    static Move(hwnd, x, y) {
        if !this.Responsive(hwnd)
            return false
        return DllCall("SetWindowPos", "ptr", hwnd, "ptr", 0, "int", x, "int", y, "int", 0, "int", 0, "uint", 0x0015)
    }

    static TopMost(hwnd) {
        return DllCall("SetWindowPos", "ptr", hwnd, "ptr", -1, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x213)
    }

    static Close(hwnd) {
        if DllCall("IsWindow", "ptr", hwnd)
            DllCall("PostMessageW", "ptr", hwnd, "uint", 0x10, "ptr", 0, "ptr", 0)
    }

    static ActiveTitle(hwnd) {
        query := TabQuery(hwnd)
        while query.Pending()
            Sleep 10
        return query.Result()
    }
}

;@Ahk2Exe-AddResource src\TabTitle.ahk, TABTITLE
class TabQuery {
    __New(hwnd) {
        SplitPath A_LineFile, , &dir
        script := A_IsCompiled ? "*TABTITLE" : dir "\TabTitle.ahk"
        this.worker := 0, this.started := A_TickCount
        try this.worker := ComObject("WScript.Shell").Exec('"' A_AhkPath '" /script /ErrorStdOut "' script '" ' hwnd)
    }

    Pending() {
        if !this.worker || this.worker.Status
            return false
        if A_TickCount - this.started < 600
            return true
        this.Cancel()
        return false
    }

    Result() {
        if this.worker && this.worker.Status && !this.worker.ExitCode
            try return this.worker.StdOut.ReadAll()
        return ""
    }

    Cancel() {
        ; WshScriptExec.Terminate waits two seconds for an unresponsive GUI.
        if this.worker && !this.worker.Status {
            handle := DllCall("OpenProcess", "uint", 1, "int", false, "uint", this.worker.ProcessID, "ptr")
            if handle {
                if !this.worker.Status
                    DllCall("TerminateProcess", "ptr", handle, "uint", 1)
                DllCall("CloseHandle", "ptr", handle)
            }
        }
        this.worker := 0
    }
}
