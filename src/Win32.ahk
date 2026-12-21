; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Win32 {
    static Uia := 0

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
            DllCall("ShowWindow", "ptr", h, "int", 6)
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

    static Place(hwnd, x, y, w, h) {
        return DllCall("SetWindowPos", "ptr", hwnd, "ptr", -1, "int", x, "int", y, "int", w, "int", h, "uint", 0x0010)
    }

    static TopMost(hwnd) {
        return DllCall("SetWindowPos", "ptr", hwnd, "ptr", -1, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x13)
    }

    static Close(hwnd) {
        if DllCall("IsWindow", "ptr", hwnd)
            DllCall("PostMessageW", "ptr", hwnd, "uint", 0x10, "ptr", 0, "ptr", 0)
    }

    static ActiveTitle(hwnd) {
        if !this.Uia {
            clsid := Buffer(16), iid := Buffer(16)
            DllCall("ole32\CLSIDFromString", "wstr", "{ff48dba4-60ef-4201-aa87-54103eef594e}", "ptr", clsid.Ptr)
            DllCall("ole32\CLSIDFromString", "wstr", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}", "ptr", iid.Ptr)
            pUIA := 0
            if DllCall("ole32\CoCreateInstance", "ptr", clsid.Ptr, "ptr", 0, "uint", 1, "ptr", iid.Ptr, "ptr*", &pUIA, "hresult") || !pUIA
                return ""
            this.Uia := pUIA
        }
        try WinGetPos(&x, &y, &w, &h, "ahk_id " hwnd)
        catch
            return ""
        if !w || !h
            return ""
        pt := ((y + h // 2) << 32) | ((x + w // 2) & 0xFFFFFFFF)
        fn := NumGet(NumGet(this.Uia, "ptr"), 7 * A_PtrSize, "ptr")
        pElem := 0
        if DllCall(fn, "ptr", this.Uia, "int64", pt, "ptr*", &pElem, "hresult") || !pElem
            return ""
        title := ""
        vt := NumGet(pElem, "ptr")
        var := Buffer(24, 0)
        if !DllCall(NumGet(vt, 10 * A_PtrSize, "ptr"), "ptr", pElem, "int", 30005, "ptr", var.Ptr, "hresult")
            if NumGet(var, 0, "ushort") = 8 && NumGet(var, 8, "ptr")
                title := StrGet(NumGet(var, 8, "ptr"), "UTF-16")
        DllCall("oleaut32\VariantClear", "ptr", var.Ptr)
        DllCall(NumGet(vt, 2 * A_PtrSize, "ptr"), "ptr", pElem)
        return title
    }
}
