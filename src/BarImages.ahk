#Requires AutoHotkey v2.0

class BarImages {
    static png := DllCall("RegisterClipboardFormatW", "wstr", "PNG", "uint")
    static mime := DllCall("RegisterClipboardFormatW", "wstr", "image/png", "uint")
    entries := Map()
    revision := 0
    folder := A_Temp "\DialogTerminal\images"

    Paste(bar) {
        try {
            images := this.ReadClipboard(bar.editHwnd)
            if !images.Length
                return false
            for image in images
                this.Insert(bar, image)
        } catch as err
            this.Notify("图片粘贴失败", err)
        return true
    }

    Insert(bar, image) {
        data := image.path = "" ? image.data : FileRead(image.path, "RAW")
        stream := DllCall("shlwapi\SHCreateMemStream", "ptr", data, "uint", data.Size, "ptr")
        if !stream
            throw Error("无法创建图像流")
        try {
            if DllCall("gdiplus\GdipLoadImageFromStream", "ptr", stream, "ptr*", &preview := 0)
                throw Error("无法解码图片")
            try {
                DllCall("gdiplus\GdipGetImageWidth", "ptr", preview, "uint*", &width := 0)
                DllCall("gdiplus\GdipGetImageHeight", "ptr", preview, "uint*", &height := 0)
            } finally DllCall("gdiplus\GdipDisposeImage", "ptr", preview)
            ComCall(5, stream, "int64", 0, "uint", 0, "ptr", 0)
            scale := Min(1, 160 / width, 56 / height) * 2540 / 96
            params := Buffer(16 + 2 * A_PtrSize, 0), alt := "图片"
            NumPut("int", Max(1, Round(width * scale)), "int", Max(1, Round(height * scale)), "int", 0, "int", 8, "ptr", StrPtr(alt), "ptr", stream, params)
            sel := Buffer(8, 0)
            CommandBar.SM(bar.editHwnd, 0x0434, 0, sel.Ptr)
            pos := NumGet(sel, "int")
            if CommandBar.SM(bar.editHwnd, 0x053A, 0, params.Ptr)
                throw Error("无法插入图片")
            image.object := this.ObjectAt(bar.textDoc, pos)
            this.entries[ComObjValue(image.object)] := image
            this.revision++
            bar.SelectRange(pos + 1, pos + 1)
            bar.OnChange()
        } finally ObjRelease(stream)
    }

    ObjectAt(doc, pos) {
        ComCall(24, doc, "int", pos, "int", pos + 1, "ptr*", &span := 0)
        try ComCall(57, span, "ptr*", &embedded := 0)
        finally ObjRelease(span)
        if !embedded
            throw Error("无法读取内嵌图片")
        return ComValue(13, embedded, 1)
    }

    static Available(kind) => DllCall("IsClipboardFormatAvailable", "uint", kind)

    ReadClipboard(hwnd) {
        images := []
        if BarImages.Available(15) {
            for path in StrSplit(A_Clipboard, Chr(10), Chr(13)) {
                if !RegExMatch(path, "i)\.(png|jpe?g|gif|bmp|tiff?)$") || !FileExist(path)
                    return []
                images.Push({path: path})
            }
            return images
        }
        if !BarImages.Available(2) && !BarImages.Available(BarImages.png) && !BarImages.Available(BarImages.mime)
            return images
        if !DllCall("OpenClipboard", "ptr", hwnd)
            throw Error("剪贴板正被占用，请重新粘贴")
        try {
            for kind in [BarImages.png, BarImages.mime] {
                if handle := DllCall("GetClipboardData", "uint", kind, "ptr") {
                    data := BarImages.CopyData(handle, DllCall("GlobalSize", "ptr", handle, "uptr"))
                    if data.Size >= 8 && NumGet(data, "int64") = 0x0A1A0A0D474E5089
                        return [{data: data, path: ""}]
                }
            }
            bitmap := DllCall("GetClipboardData", "uint", 2, "ptr")
            if !bitmap || DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "ptr", bitmap, "ptr", 0, "ptr*", &image := 0)
                throw Error("无法读取剪贴板图片")
        } finally DllCall("CloseClipboard")
        try return [{data: BarImages.EncodePNG(image), path: ""}]
        finally DllCall("gdiplus\GdipDisposeImage", "ptr", image)
    }

    static CopyData(handle, size) {
        address := DllCall("GlobalLock", "ptr", handle, "ptr")
        if !address
            throw Error("无法读取图片数据")
        try {
            data := Buffer(size)
            DllCall("RtlMoveMemory", "ptr", data, "ptr", address, "uptr", size)
            return data
        } finally DllCall("GlobalUnlock", "ptr", handle)
    }

    static EncodePNG(image) {
        encoder := Buffer(16)
        DllCall("ole32\CLSIDFromString", "wstr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "ptr", encoder, "hresult")
        DllCall("ole32\CreateStreamOnHGlobal", "ptr", 0, "int", true, "ptr*", &stream := 0, "hresult")
        try {
            if DllCall("gdiplus\GdipSaveImageToStream", "ptr", image, "ptr", stream, "ptr", encoder, "ptr", 0)
                throw Error("无法转换为 PNG")
            ComCall(5, stream, "int64", 0, "uint", 2, "int64*", &size := 0)
            DllCall("ole32\GetHGlobalFromStream", "ptr", stream, "ptr*", &handle := 0, "hresult")
            return this.CopyData(handle, size)
        } finally ObjRelease(stream)
    }

    Save(image) {
        if image.path != "" && FileExist(image.path)
            return image.path
        if !image.HasOwnProp("data")
            throw Error("原图片已移动或删除，请重新粘贴")
        DirCreate this.folder
        loop {
            path := this.folder "\" A_Now "-" Random(10000000, 99999999) ".png"
            if !FileExist(path)
                break
        }
        try {
            writer := FileOpen(path, "w", "UTF-8-RAW")
            try written := writer.RawWrite(image.data)
            finally writer.Close()
            if written != image.data.Size || FileGetSize(path) != written
                throw Error("图片写入不完整")
        } catch {
            if IsSet(writer)
                try FileDelete path
            throw
        }
        image.path := path
        return path
    }

    ReplaceText(bar, current, text) {
        before := StrSplit(StrReplace(current, Chr(13)), Chr(0xFFFC))
        after := StrSplit(StrReplace(text, Chr(13)), Chr(0xFFFC))
        if before.Length != after.Length
            return
        start := 0
        for index, part in before {
            if !(part == after[index]) {
                bar.SelectRange(start, start + StrLen(part))
                bar.ReplaceSelection(after[index])
            }
            start += StrLen(after[index]) + 1
        }
    }

    Resolve(raw, doc) {
        result := "", start := 1, offset := 0
        while pos := InStr(raw, Chr(0xFFFC), , start) {
            part := SubStr(raw, start, pos - start)
            result .= part
            offset += StrLen(StrReplace(part, Chr(13)))
            embedded := this.ObjectAt(doc, offset)
            if !this.entries.Has(ComObjValue(embedded))
                throw Error("无法读取该图片，请重新粘贴原图")
            path := this.Save(this.entries[ComObjValue(embedded)])
            if RegExMatch(result, "\S\z")
                result .= " "
            result .= Chr(34) path Chr(34)
            start := pos + 1, offset++
            if RegExMatch(SubStr(raw, start, 1), "\S")
                result .= " "
        }
        return result SubStr(raw, start)
    }

    Notify(title, err) {
        ToolTip title "，" err.Message
        SetTimer () => ToolTip(), -3500
    }
}
