; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Layout {
    static Margin(s) => Round(Config.ScrollbarWidth * s) + Round(Config.ScrollbarGap * s)

    static AvailWidth(work, s) => work.right - work.left - 2 * this.Margin(s)

    static Compute(n, w, h, gap, work, bar, s, scroll) {
        availW := this.AvailWidth(work, s)
        cols := Min(n, Max(1, (availW + gap) // (w + gap)))
        rows := Ceil(n / cols)
        gridW := cols * w + (cols - 1) * gap
        gridH := rows * h + (rows - 1) * gap
        scrollMax := Max(0, gridH - (work.bottom - work.top))
        res := {cols: cols, gridW: gridW, gridH: gridH, scrollMax: scrollMax, scrollStep: 0, scroll: 0, x0: 0, y0: 0}
        if scrollMax > 0 {
            res.scrollStep := h + gap
            res.scroll := Max(0, Min(scroll, scrollMax))
            res.x0 := work.left + Max(0, (work.right - work.left - gridW) // 2)
            res.y0 := work.top - res.scroll
            return res
        }
        res.x0 := Max(work.left, Min(bar.x + (bar.w - gridW) // 2, work.right - gridW))
        res.y0 := Max(work.top, bar.y - gap - gridH)
        return res
    }

    static Area(work, bar, s) {
        m := this.Margin(s)
        return {left: work.left + m, top: work.top, right: work.right - m
            , bottom: Max(work.top + 1, bar.y)}
    }

    static Pack(items, gap, work, bar, s, scroll) {
        n := items.Length
        if !n
            return {positions: [], contentW: 0, contentH: 0, scrollMax: 0, scroll: 0, scrollStep: 0, x0: 0, y0: 0}
        availW := this.AvailWidth(work, s)
        binW := availW + gap, binH := 0
        for item in items {
            binH += item.h + gap
            binW := Max(binW, item.w + gap)
        }
        free := [{x: 0, y: 0, w: binW, h: binH}]
        pos := Map(), contentW := 0, contentH := 0
        for idx in this.Order(items) {
            item := items[idx]
            pw := item.w + gap, ph := item.h + gap
            fr := this.BestTopLeft(free, pw, ph)
            if !fr
                fr := {x: 0, y: contentH}
            pos[idx] := {x: fr.x, y: fr.y}
            contentW := Max(contentW, fr.x + item.w)
            contentH := Max(contentH, fr.y + item.h)
            free := this.Subtract(free, {x: fr.x, y: fr.y, w: pw, h: ph})
        }
        viewH := work.bottom - work.top
        scrollMax := Max(0, contentH - viewH)
        sc := Max(0, Min(scroll, scrollMax))
        res := {positions: [], contentW: contentW, contentH: contentH, scrollMax: scrollMax, scroll: sc, scrollStep: 0, x0: 0, y0: 0}
        if scrollMax > 0 {
            res.x0 := work.left + Max(0, (work.right - work.left - contentW) // 2)
            res.y0 := work.top - sc
            res.scrollStep := Max(60, Round(120 * s))
        } else {
            res.x0 := Max(work.left, Min(bar.x + (bar.w - contentW) // 2, work.right - contentW))
            res.y0 := Max(work.top, bar.y - gap - contentH)
        }
        for i, item in items {
            p := pos[i]
            res.positions.Push({x: p.x + res.x0, y: p.y + res.y0})
        }
        return res
    }

    static Insert(area, obstacles, w, h, gap) {
        pos := this.PackFree([{w: w, h: h}], area, obstacles, gap)
        return pos ? pos[1] : 0
    }

    static PackFree(items, area, obstacles, gap) {
        free := this.FreeRects(area, obstacles, gap)
        pos := Map()
        for idx in this.Order(items) {
            item := items[idx]
            pw := item.w + gap, ph := item.h + gap
            fr := this.BestFree(free, pw, ph)
            if !fr
                return 0
            p := {x: fr.x, y: fr.y + fr.h - ph}
            pos[idx] := p
            free := this.Subtract(free, {x: p.x, y: p.y, w: pw, h: ph})
        }
        res := []
        for i, item in items
            res.Push(pos[i])
        return res
    }

    static FreeRects(area, obstacles, gap) {
        rects := [{x: area.left, y: area.top, w: area.right - area.left, h: area.bottom - area.top}]
        for obs in obstacles
            rects := this.Subtract(rects, {x: obs.x, y: obs.y, w: obs.w + gap, h: obs.h + gap})
        return rects
    }

    static Order(items) {
        order := [], used := Map()
        Loop items.Length {
            best := 0, bestArea := -1, bestH := -1
            for i, item in items {
                if used.Has(i)
                    continue
                area := item.w * item.h
                if area > bestArea || (area = bestArea && item.h > bestH)
                    best := i, bestArea := area, bestH := item.h
            }
            order.Push(best), used[best] := true
        }
        return order
    }

    static BestTopLeft(free, pw, ph) {
        best := 0
        for fr in free {
            if pw > fr.w || ph > fr.h
                continue
            if !best || fr.y < best.y || (fr.y = best.y && fr.x < best.x)
                best := fr
        }
        return best
    }

    static BestFree(free, pw, ph) {
        best := 0, bestShort := 0, bestLong := 0
        for fr in free {
            if pw > fr.w || ph > fr.h
                continue
            short := Min(fr.w - pw, fr.h - ph), long := Max(fr.w - pw, fr.h - ph)
            if !best || short < bestShort || (short = bestShort && long < bestLong)
                || (short = bestShort && long = bestLong && (fr.y < best.y || (fr.y = best.y && fr.x < best.x)))
                best := fr, bestShort := short, bestLong := long
        }
        return best
    }

    static Subtract(free, used) {
        out := []
        for fr in free {
            if !this.Overlap(fr, used) {
                out.Push(fr)
                continue
            }
            if used.x > fr.x
                out.Push({x: fr.x, y: fr.y, w: used.x - fr.x, h: fr.h})
            if used.x + used.w < fr.x + fr.w
                out.Push({x: used.x + used.w, y: fr.y, w: fr.x + fr.w - used.x - used.w, h: fr.h})
            if used.y > fr.y
                out.Push({x: fr.x, y: fr.y, w: fr.w, h: used.y - fr.y})
            if used.y + used.h < fr.y + fr.h
                out.Push({x: fr.x, y: used.y + used.h, w: fr.w, h: fr.y + fr.h - used.y - used.h})
        }
        return this.Prune(out)
    }

    static Prune(rects) {
        out := []
        for i, a in rects {
            keep := true
            for j, b in rects {
                if i = j
                    continue
                if a.x >= b.x && a.y >= b.y && a.x + a.w <= b.x + b.w && a.y + a.h <= b.y + b.h {
                    same := a.x = b.x && a.y = b.y && a.w = b.w && a.h = b.h
                    if !same || j < i {
                        keep := false
                        break
                    }
                }
            }
            if keep
                out.Push(a)
        }
        return out
    }

    static Overlap(a, b) {
        return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y
    }
}
