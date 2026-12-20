; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Settings {
    static vals := ""

    static Path() {
        dir := A_AppData "\" Config.Name
        DirCreate dir
        return dir "\settings.ini"
    }

    static Load() {
        vals := Map()
        path := this.Path()
        if FileExist(path)
            for t in Tools.Catalog
                vals[t[2]] := Trim(IniRead(path, "Append", t[2], ""))
        this.vals := vals
        return vals
    }

    static Get(cmd) {
        if !IsObject(this.vals)
            this.Load()
        return this.vals.Has(cmd) ? this.vals[cmd] : ""
    }

    static Append(cmd) {
        extra := this.Get(cmd)
        return extra = "" ? cmd : cmd " " extra
    }

    static Save(vals) {
        path := this.Path()
        for t in Tools.Catalog
            IniWrite(vals.Has(t[2]) ? vals[t[2]] : "", path, "Append", t[2])
        this.vals := vals
    }
}
