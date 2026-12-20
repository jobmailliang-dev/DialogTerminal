; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Layout {
    static Compute(n, w, h, gap, work, px, py, s, scroll) {
        availW := work.right - work.left - 2 * (Round(Config.ScrollbarWidth * s) + Round(Config.ScrollbarGap * s))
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
        x0 := px + Round(14 * s), y0 := py + Round(12 * s)
        if x0 + gridW > work.right
            x0 := px - gridW - Round(14 * s)
        if y0 + gridH > work.bottom
            y0 := py - gridH - Round(22 * s)
        res.x0 := Max(work.left, Min(x0, work.right - gridW))
        res.y0 := Max(work.top, Min(y0, work.bottom - gridH))
        return res
    }

    static Cell(res, index, w, h, gap) {
        return {x: res.x0 + Mod(index - 1, res.cols) * (w + gap)
            , y: res.y0 + ((index - 1) // res.cols) * (h + gap)}
    }
}
