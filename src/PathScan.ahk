; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon

; Slow directory enumeration runs outside the input process.
try {
    request := StrSplit(FileRead(A_Args[1] "\request", "UTF-8"), "`n")
    names := "", result := "", count := 0
    Loop Files request[1] request[2] "*", "FD" {
        isDir := InStr(A_LoopFileAttrib, "D")
        names .= (isDir ? "0" : "1") A_LoopFileName (isDir ? "\" : "") "`n"
    }
    for name in StrSplit(RTrim(Sort(names), "`n"), "`n") {
        if name = ""
            continue
        result .= SubStr(name, 2) "`n"
        if ++count >= 80
            break
    }
    FileAppend result, A_Args[1] "\result", "UTF-8-RAW"
    FileMove A_Args[1] "\result", A_Args[1] "\done"
} catch {
    try FileAppend "", A_Args[1] "\done", "UTF-8-RAW"
}
ExitApp
