; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon

; UI Automation can wait on Terminal. Keep all provider calls off the controller thread.
try {
    DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
    hwnd := Integer(A_Args[1])
    WinGetPos &x, &y, &w, &h, "ahk_id " hwnd
    pt := ((y + h // 2) << 32) | ((x + w // 2) & 0xFFFFFFFF)
    if DllCall("GetAncestor", "ptr", DllCall("WindowFromPoint", "int64", pt, "ptr"), "uint", 2, "ptr") != hwnd
        ExitApp 1
    uia := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
    element := 0, value := Buffer(24, 0)
    ComCall(7, uia, "int64", pt, "ptr*", &element)
    ComCall(10, ComValue(13, element, 1), "int", 30005, "ptr", value)
    if NumGet(value, 0, "ushort") = 8 && NumGet(value, 8, "ptr")
        FileAppend SubStr(StrGet(NumGet(value, 8, "ptr")), 1, 256), "*", "CP0"
    DllCall("oleaut32\VariantClear", "ptr", value)
}
ExitApp 0
