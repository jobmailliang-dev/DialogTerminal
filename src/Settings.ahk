; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Settings {
    static vals := ""
    static keys := ""
    static barAcrossDesktops := false
    static windowsCmd := false
    static wtExe := ""
    static DefaultEnterDelayMs := 200
    static enterDelayMs := this.DefaultEnterDelayMs
    static KeyMap := Map(
        "up", "Up", "down", "Down", "left", "Left", "right", "Right",
        "enter", "Enter", "return", "Enter", "esc", "Esc", "escape", "Esc",
        "space", "Space", "tab", "Tab", "backspace", "Backspace", "bs", "Backspace",
        "delete", "Delete", "del", "Delete", "insert", "Insert", "ins", "Insert",
        "home", "Home", "end", "End", "pgup", "PgUp", "pageup", "PgUp", "pgdn", "PgDn", "pagedown", "PgDn",
        "capslock", "CapsLock", "numlock", "NumLock", "scrolllock", "ScrollLock",
        "printscreen", "PrintScreen", "pause", "Pause", "appskey", "AppsKey",
        "numpadenter", "NumpadEnter", "numpaddot", "NumpadDot", "numpaddiv", "NumpadDiv", "numpadmult", "NumpadMult",
        "numpadadd", "NumpadAdd", "numpadsub", "NumpadSub", "numpadup", "NumpadUp", "numpaddown", "NumpadDown",
        "numpadleft", "NumpadLeft", "numpadright", "NumpadRight", "numpadhome", "NumpadHome", "numpadend", "NumpadEnd",
        "numpadpgup", "NumpadPgUp", "numpadpgdn", "NumpadPgDn", "numpadins", "NumpadIns", "numpaddel", "NumpadDel",
        "numpadclear", "NumpadClear",
        "wheel", "Wheel", "arrows", "Arrows", "arrow", "Arrows",
        "滚轮", "Wheel", "方向键", "Arrows", "箭头", "Arrows"
    )

    static Path() {
        dir := A_AppData "\" Config.Name
        DirCreate dir
        return dir "\settings.ini"
    }

    static DefaultKeys() {
        keys := Map()
        for h in Config.Hotkeys
            keys[h.id] := h.key
        return keys
    }

    static Load() {
        vals := Map(), keys := this.DefaultKeys(), path := this.Path()
        if FileExist(path) {
            for t in Tools.Catalog
                vals[t[2]] := Trim(IniRead(path, "Append", t[2], ""))
            for h in Config.Hotkeys {
                key := this.ParseHotkey(Trim(IniRead(path, "Hotkey", h.id, "")))
                if key != ""
                    keys[h.id] := key
            }
        }
        this.barAcrossDesktops := IniRead(path, "Window", "BarAllDesktops", 0) = "1"
        this.windowsCmd := IniRead(path, "Window", "UseWindowsCmd", 0) = "1"
        this.wtExe := Trim(IniRead(path, "Window", "WtPath", ""))
        delay := IniRead(path, "Window", "EnterDelayMs", "")
        this.enterDelayMs := this.ValidEnterDelay(delay) ? Integer(delay) : this.DefaultEnterDelayMs
        this.vals := vals, this.keys := keys
        return vals
    }

    static Get(cmd) {
        if !IsObject(this.vals)
            this.Load()
        return this.vals.Has(cmd) ? this.vals[cmd] : ""
    }

    static GetKeys() {
        if !IsObject(this.keys)
            this.Load()
        return this.keys
    }

    static GetKey(id) {
        keys := this.GetKeys()
        return keys.Has(id) ? keys[id] : ""
    }

    static BarAllDesktops() {
        if !IsObject(this.keys)
            this.Load()
        return this.barAcrossDesktops
    }

    static UseWindowsCmd() {
        if !IsObject(this.keys)
            this.Load()
        return this.windowsCmd
    }

    static WtPath() {
        if !IsObject(this.keys)
            this.Load()
        return this.wtExe
    }

    static ValidEnterDelay(value) => RegExMatch(value, "^[0-9]{1,5}$") && value <= 10000

    static Save(vals, keys := "", barAllDesktops := unset, windowsCmd := unset, wtExe := unset, delay := unset) {
        if !IsObject(keys)
            keys := this.GetKeys()
        if !IsSet(barAllDesktops)
            barAllDesktops := this.BarAllDesktops()
        if !IsSet(windowsCmd)
            windowsCmd := this.UseWindowsCmd()
        if !IsSet(wtExe)
            wtExe := this.WtPath()
        if !IsSet(delay)
            delay := this.enterDelayMs
        path := this.Path()
        for t in Tools.Catalog
            IniWrite(vals.Has(t[2]) ? vals[t[2]] : "", path, "Append", t[2])
        for h in Config.Hotkeys
            IniWrite(keys.Has(h.id) ? keys[h.id] : h.key, path, "Hotkey", h.id)
        IniWrite(barAllDesktops ? 1 : 0, path, "Window", "BarAllDesktops")
        IniWrite(windowsCmd ? 1 : 0, path, "Window", "UseWindowsCmd")
        IniWrite(Trim(wtExe), path, "Window", "WtPath")
        IniWrite(delay, path, "Window", "EnterDelayMs")
        this.enterDelayMs := delay
        this.barAcrossDesktops := !!barAllDesktops, this.windowsCmd := !!windowsCmd, this.wtExe := Trim(wtExe)
        this.vals := vals, this.keys := keys
    }

    static ParseHotkey(text) {
        text := Trim(text, " `t")
        if text = ""
            return ""
        mods := {ctrl: false, alt: false, shift: false, win: false}
        if RegExMatch(text, "[\^!#]") || SubStr(text, 1, 1) = "+" {
            key := text
            while key != "" {
                c := SubStr(key, 1, 1)
                if c = "^"
                    mods.ctrl := true
                else if c = "!"
                    mods.alt := true
                else if c = "+"
                    mods.shift := true
                else if c = "#"
                    mods.win := true
                else
                    break
                key := SubStr(key, 2)
            }
        } else {
            parts := StrSplit(text, "+")
            if parts.Length < 2
                return ""
            key := ""
            for i, p in parts {
                p := Trim(p, " `t")
                if i = parts.Length {
                    key := p
                    break
                }
                switch StrLower(p) {
                    case "ctrl", "control": mods.ctrl := true
                    case "alt": mods.alt := true
                    case "shift": mods.shift := true
                    case "win", "windows": mods.win := true
                    default: return ""
                }
            }
        }
        if !(mods.ctrl || mods.alt || mods.shift || mods.win)
            return ""
        key := this.NormalizeKeyName(key)
        if key = ""
            return ""
        return (mods.ctrl ? "^" : "") (mods.alt ? "!" : "") (mods.shift ? "+" : "") (mods.win ? "#" : "") key
    }

    static NormalizeKeyName(k) {
        k := Trim(k, " `t")
        if k = ""
            return ""
        if RegExMatch(k, "^[A-Za-z0-9]$")
            return StrLower(k)
        if StrLen(k) = 1 && InStr("=-[]\;',./", k)
            return k
        l := StrLower(k)
        if this.KeyMap.Has(l)
            return this.KeyMap[l]
        if RegExMatch(l, "^f([1-9]|1[0-9]|2[0-4])$")
            return StrUpper(l)
        if RegExMatch(l, "^numpad[0-9]$")
            return "Numpad" SubStr(l, 7)
        return ""
    }

    static HotkeyDisplay(key) {
        mods := ""
        while key != "" {
            c := SubStr(key, 1, 1)
            if c = "^"
                mods .= (mods ? "+" : "") "Ctrl"
            else if c = "!"
                mods .= (mods ? "+" : "") "Alt"
            else if c = "+"
                mods .= (mods ? "+" : "") "Shift"
            else if c = "#"
                mods .= (mods ? "+" : "") "Win"
            else
                break
            key := SubStr(key, 2)
        }
        if key = "Wheel"
            key := "滚轮"
        else if key = "Arrows"
            key := "方向键"
        if StrLen(key) = 1 && RegExMatch(key, "[a-z]")
            key := StrUpper(key)
        return mods = "" ? key : mods "+" key
    }
}
