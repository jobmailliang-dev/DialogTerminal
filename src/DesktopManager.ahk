; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class DesktopManager {
    __New() {
        this.groups := [], this.singleGroup := 0, this.lastGroup := 0, this.badgeSeq := 0
        this.allDesktops := Settings.BarAllDesktops()
        this.hkBound := Map(), this.hkActions := Map()
        this.hkCondFloater := ObjBindMethod(this, "FloaterShown")
        this.hkCondActive := ObjBindMethod(this, "FloaterActive")
        for h in Config.Hotkeys
            this.hkActions[h.id] := ObjBindMethod(this, "HotkeyAction", h.id)
        this.tray := Tray(this)
        HostEnv.Sanitize()
        this.desktopId := "", this.desktopFn := ObjBindMethod(this, "RefreshDesktop")
        this.RefreshDesktop()
        SetTimer this.desktopFn, Config.WatchInterval
    }

    Start(*) {
        ClaudeState.Init()
        this.ReloadHotkeys()
        this.exitFn := ObjBindMethod(this, "Shutdown")
        OnExit this.exitFn
        this.tray.Build()
    }

    RefreshDesktop(autoShow := true) {
        try id := Win32.DesktopId(Win32.CurrentDesktop())
        catch
            return
        if id = this.desktopId
            return
        this.desktopId := id
        if autoShow
            for group in this.groups
                if group.desktopId = id && group.autoHidden
                    group.ShowFloaters()
    }

    FindCurrentGroup() {
        for group in this.groups
            if group.desktopId = this.desktopId
                return group
        return 0
    }

    NextBadgeId() {
        for group in this.groups
            for item in group.floaters
                if Win32.IsWindow(item.hwnd)
                    return ++this.badgeSeq
        return this.badgeSeq := 1
    }

    NameInUse(name, except) {
        for group in this.groups
            for item in group.floaters
                if item != except && Win32.IsWindow(item.hwnd) && StrCompare(group.ItemLabel(item), name, false) = 0
                    return true
        return false
    }

    CurrentGroup(create := false) {
        group := Settings.BarAllDesktops() ? this.FindCurrentGroup() : this.singleGroup
        if !group && !Settings.BarAllDesktops() {
            group := this.FindCurrentGroup()
            if !group
                group := this.lastGroup
        }
        if !group && create {
            for saved in this.groups {
                saved.PruneFloaters()
                if !saved.floaters.Length {
                    group := saved
                    break
                }
            }
            if !group {
                group := DialogTerminal(this)
                group.Start()
                this.groups.Push(group)
            }
        }
        if !Settings.BarAllDesktops()
            this.singleGroup := group
        return group
    }

    __Call(name, args) {
        group := this.CurrentGroup()
        return group ? group.%name%(args*) : false
    }

    FloaterShown(*) {
        group := this.CurrentGroup()
        return group && group.FloaterShown() && group.desktopId = this.desktopId
    }

    FloaterActive(*) {
        group := this.CurrentGroup()
        return group && group.FloaterActive() && group.desktopId = this.desktopId
    }

    BarScrollActive(*) {
        group := this.CurrentGroup()
        return group && group.BarScrollActive() && group.desktopId = this.desktopId
    }

    OpenFloater(*) => this.HotkeyAction("Toggle")

    HotkeyAction(id, *) {
        this.RefreshDesktop(false)
        group := this.CurrentGroup(id = "Toggle")
        if group {
            if id != "Toggle" && group.desktopId != this.desktopId
                return
            this.lastGroup := group
            group.HotkeyAction(id)
        }
    }

    ApplySettings(*) {
        this.RefreshDesktop(false)
        if this.allDesktops != Settings.BarAllDesktops() {
            this.allDesktops := Settings.BarAllDesktops()
            this.singleGroup := 0
        }
        selected := this.CurrentGroup()
        for group in this.groups {
            group.SyncBarDesktop()
            if group != selected
                group.HideFloaters(false)
        }
        this.ReloadHotkeys()
    }

    ReloadHotkeys(*) {
        keys := Settings.GetKeys()
        for h in Config.Hotkeys {
            old := this.hkBound.Has(h.id) ? this.hkBound[h.id] : ""
            if old = ""
                continue
            this.ApplyHotkeyScope(h.scope)
            try Hotkey old, , "Off"
        }
        HotIf()
        this.hkBound := Map()
        for h in Config.Hotkeys {
            key := keys.Has(h.id) ? keys[h.id] : h.key
            if key = ""
                continue
            try {
                this.ApplyHotkeyScope(h.scope)
                Hotkey key, this.hkActions[h.id], "On"
                this.hkBound[h.id] := key
            } catch {
                if key != h.key {
                    try {
                        this.ApplyHotkeyScope(h.scope)
                        Hotkey h.key, this.hkActions[h.id], "On"
                        this.hkBound[h.id] := h.key
                    }
                }
            }
        }
        HotIf()
    }

    ApplyHotkeyScope(scope) {
        if scope = "floater"
            HotIf(this.hkCondFloater)
        else if scope = "active"
            HotIf(this.hkCondActive)
        else
            HotIf()
    }

    Shutdown(*) {
        SetTimer this.desktopFn, 0
        for group in this.groups
            group.Shutdown()
    }
}
