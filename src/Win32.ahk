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

    static Iconic(hwnd) {
        return hwnd && DllCall("IsIconic", "ptr", hwnd)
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
}
