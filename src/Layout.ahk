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
        scrollMax := Max(0, gridH - this.ViewHeight(work, bar, gap))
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

    static ViewHeight(work, bar, gap) {
        return Max(1, Min(work.bottom, bar.y - gap) - work.top)
    }

    ; PackFree includes the trailing gap in every rectangle, even at the screen edge.
    static Area(work, bar, gap) {
        return {left: work.left, top: work.top, right: work.right + gap
            , bottom: work.top + this.ViewHeight(work, bar, gap) + gap}
    }

    static Pack(items, gap, work, bar, s, scroll, displayedScroll := 0, anchor := 0) {
        n := items.Length
        if !n
            return {positions: [], contentW: 0, contentH: 0, scrollMax: 0, scroll: 0, scrollStep: 0, x0: 0, y0: 0}
        res := {}
        if this.HasPosition(items[n]) && this.KeepSlots(items, gap, res, work, bar, s, scroll, displayedScroll)
            return res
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
        viewH := this.ViewHeight(work, bar, gap)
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
        this.PreferNearby(items, gap, res, work, bar, s, displayedScroll, scroll)
        if n > 1 && !res.scrollMax && !this.HasPosition(items[n])
            this.ChooseInsertion(items, gap, res, work, bar, anchor)
        return res
    }

    static PositionOrder(pos, axis) {
        order := []
        for i, p in pos {
            at := order.Length + 1
            while at > 1 && pos[order[at - 1]].%axis% > p.%axis%
                at--
            order.InsertAt(at, i)
        }
        return order
    }

    static AlignLeft(items, pos, gap, work, bar, scrollMargin := 0) {
        ; Use the corrected edges above each window, regardless of creation order.
        order := this.PositionOrder(pos, "y")
        for i in order {
            p := pos[i], item := items[i], bottom := p.y + item.h + gap
            low := work.left, high := work.right - scrollMargin - item.w
            if !scrollMargin && bottom > bar.y {
                if p.x < bar.x
                    high := Min(high, bar.x - gap - item.w)
                else
                    low := Max(low, bar.x + bar.w + gap)
            }
            ; Side neighbors bound the horizontal space available at this height.
            for j, q in pos {
                if i = j || bottom <= q.y || q.y + items[j].h + gap <= p.y
                    continue
                if q.x < p.x
                    low := Max(low, q.x + items[j].w + gap)
                else
                    high := Min(high, q.x - gap - item.w)
            }
            ; Limit the adjustment to a third of the narrower window's width.
            target := p.x, best := item.w // 3
            for j in order {
                if j = i
                    break
                q := pos[j], dx := Abs(q.x - p.x)
                if dx <= best && dx <= items[j].w // 3 && low <= q.x && q.x <= high
                    target := q.x, best := dx
            }
            p.x := target
        }
    }

    ; Center the occupied span, excluding any empty space in the packing canvas.
    static CenterGroup(items, res, gap, work, bar, s) {
        left := right := res.positions[1].x
        low := work.left - left, high := work.right - right
        for i, p in res.positions {
            edge := p.x + items[i].w
            left := Min(left, p.x), right := Max(right, edge)
            if !res.scrollMax && p.y + items[i].h + gap > bar.y {
                if p.x < bar.x
                    high := Min(high, bar.x - gap - edge)
                else
                    low := Max(low, bar.x + bar.w + gap - p.x)
            }
        }
        low := Max(low, work.left - left)
        high := Min(high, work.right - right - (res.scrollMax ? this.Margin(s) : 0))
        dx := Max(low, Min(high, (work.left + work.right - left - right) // 2))
        for p in res.positions
            p.x += dx
        res.x0 := left + dx, res.contentW := right - left
        return res
    }

    static Compact(items, gap, work, bar, s, scroll) {
        ; Plan from dimensions alone. Keep the real coordinates for move-only placement.
        sizes := [], minH := 0, occupied := 0
        for item in items {
            sizes.Push({w: item.w, h: item.h})
            minH := Max(minH, item.h)
            occupied += (item.w + gap) * (item.h + gap)
        }
        res := this.Pack(sizes, gap, work, bar, s, 0)
        if !sizes.Length
            return res
        area := this.Area(work, bar, gap)
        viewH := this.ViewHeight(work, bar, gap)
        if res.contentH > viewH {
            ; Tall windows can sometimes fit on either side of the command bar.
            area.bottom := work.bottom + gap
            dock := {x: bar.x - gap, y: bar.y, w: bar.w + gap, h: work.bottom - bar.y}
            pos := this.PackFree(sizes, area, [dock], gap, false)
            ; A valid arrangement already on screen beats introducing a scrollbar.
            if !pos
                pos := this.PackFree(items, area, [dock], gap)
            if pos {
                this.UseVisible(sizes, pos, res)
                return this.CenterGroup(sizes, res, gap, work, bar, s)
            }
            area.right -= this.Margin(s)
            this.UseVisible(sizes, res.positions, res)
        }

        ; Search for a shorter packing, reserving the scrollbar only on overflow.
        minH := Max(minH, Ceil(occupied / (area.right - area.left)) - gap)
        maxH := res.contentH - 1
        while minH <= maxH {
            h := (minH + maxH) // 2
            area.bottom := area.top + h + gap
            pos := this.PackFree(sizes, area, [], gap, false)
            if !pos
                pos := this.ImprovePacking(sizes, area, gap, pos)
            if pos {
                this.UseVisible(sizes, pos, res)
                maxH := res.contentH - 1
            } else
                minH := h + 1
        }
        if res.contentH > viewH {
            res.scrollMax := res.contentH - viewH
            res.scroll := Max(0, Min(scroll, res.scrollMax))
            res.scrollStep := Max(60, Round(120 * s))
            y := work.top - res.scroll
        } else
            y := work.top + viewH - res.contentH
        for p in res.positions
            p.y += y - res.y0
        res.y0 := y
        return this.CenterGroup(sizes, res, gap, work, bar, s)
    }

    static HasPosition(item) {
        return item.HasOwnProp("x") && item.HasOwnProp("y") && item.x != "" && item.y != ""
    }

    static MoveCost(items, positions) {
        moved := 0, distance := 0, area := 0
        for i, item in items {
            if !this.HasPosition(item)
                continue
            p := positions[i]
            if item.x = p.x && item.y = p.y
                continue
            moved++
            distance += Sqrt((item.x - p.x) ** 2 + (item.y - p.y) ** 2)
            if item.HasOwnProp("w") && item.HasOwnProp("h")
                area += item.w * item.h
        }
        return {moved: moved, distance: distance, area: area}
    }

    static Better(cost, best) {
        if cost.distance != best.distance
            return cost.distance < best.distance
        if cost.moved != best.moved
            return cost.moved < best.moved
        return cost.area < best.area
    }

    ; Preserve valid slots in canvas coordinates. Only the new window needs scrollbar clearance.
    static KeepSlots(items, gap, res, work, bar, s, scroll, displayedScroll) {
        top := work.top - displayedScroll, bottom := top, pos := [], fixed := []
        viewH := this.ViewHeight(work, bar, gap), overflow := false
        for i, item in items {
            if this.HasPosition(item) {
                x := item.x, y := item.y
                if x < work.left || x + item.w > work.right || y < top
                    return false
                rect := {x: x, y: y, w: item.w + gap, h: item.h + gap}
                for prior in fixed
                    if this.Overlap(rect, prior)
                        return false
                fixed.Push(rect)
            } else {
                if i = 1 || i != items.Length
                    return false
                ; Extend by one row, then take the highest opening to minimize extra scrolling.
                area := {left: work.left, top: top, right: work.right - this.Margin(s) + gap
                    , bottom: bottom + item.h + 2 * gap}
                fr := this.BestTopLeft(this.FreeRects(area, fixed, 0), item.w + gap, item.h + gap)
                if !fr
                    return false
                x := fr.x, y := fr.y
            }
            pos.Push({x: x, y: y + displayedScroll})
            bottom := Max(bottom, y + item.h)
            if y + item.h > top + viewH && x < bar.x + bar.w + gap && x + item.w + gap > bar.x
                overflow := true
        }
        this.UseVisible(items, pos, res)
        if overflow || bottom - top > work.bottom - work.top {
            res.contentH := bottom - top, res.scrollMax := res.contentH - viewH
            res.scroll := Max(0, Min(scroll, res.scrollMax)), res.scrollStep := Max(60, Round(120 * s))
            res.y0 := work.top - res.scroll
            for p in pos
                p.y -= res.scroll
        }
        return true
    }

    static PreferNearby(items, gap, res, work, bar, s, displayedScroll, scroll) {
        best := this.MoveCost(items, res.positions)
        if !best.moved && !res.scrollMax
            return
        ; Preserve existing rectangles and fill holes before considering a full repack.
        area := this.Area(work, bar, gap)
        ; A console beside the command bar can extend below the bar's top edge.
        ; Preserve that usable space when a full-width bottom margin would displace it.
        beside := 0
        if area.bottom < work.bottom + gap {
            for item in items {
                if this.HasPosition(item) && item.y + item.h + gap > area.bottom {
                    screen := {left: work.left, top: work.top, right: work.right + gap, bottom: work.bottom + gap}
                    dock := {x: bar.x, y: bar.y, w: bar.w, h: work.bottom - bar.y}
                    beside := this.PackFree(items, screen, [dock], gap)
                    if beside && !this.MoveCost(items, beside).moved
                        return this.UseVisible(items, beside, res)
                    break
                }
            }
        }
        nearby := this.PackFree(items, area, [], gap)
        nearby := this.ImprovePacking(items, area, gap, nearby)
        if beside && (!nearby || this.Better(this.MoveCost(items, beside), this.MoveCost(items, nearby)))
            nearby := beside
        if nearby && res.scrollMax
            return this.UseVisible(items, nearby, res)
        if res.scrollMax && !this.HasPosition(items[items.Length])
            && this.KeepSlots(items, gap, res, work, bar, s, scroll, displayedScroll)
            return
        ; After zoom there are no old positions to preserve. Keep the top-left rows.
        if !best.moved
            return
        ; Mirrors keep the compact footprint even if greedy placement gets stuck.
        original := res.positions
        for flip in (res.scrollMax ? [] : [1, 2, 3]) {
            candidate := []
            for i, item in items {
                p := original[i]
                x := (flip & 1) ? 2 * res.x0 + res.contentW - p.x - item.w : p.x
                y := (flip & 2) ? 2 * res.y0 + res.contentH - p.y - item.h : p.y
                candidate.Push({x: x, y: y})
            }
            candidateCost := this.MoveCost(items, candidate)
            if this.Better(candidateCost, best)
                best := candidateCost, res.positions := candidate
        }
        if !res.scrollMax {
            if nearby && this.Better(this.MoveCost(items, nearby), best)
                this.UseVisible(items, nearby, res)
            return
        }

        ; Pack in the current viewport's coordinates, then apply only the scroll delta.
        canvas := {left: area.left, right: area.right - this.Margin(s), top: work.top - displayedScroll
            , bottom: work.top - displayedScroll + res.contentH + gap}
        positions := this.PackFree(items, canvas, [], gap)
        positions := this.ImprovePacking(items, canvas, gap, positions)
        if positions {
            right := work.left
            for i, p in positions {
                p.y += displayedScroll - res.scroll
                right := Max(right, p.x + items[i].w)
            }
            res.positions := positions
            res.x0 := work.left, res.contentW := right - work.left
        }
        ; A compact arrangement can expose a gap hidden by the starting positions.
        ; Try closing the overflow now, before showing a scrollbar.
        compact := []
        for i, p in res.positions
            compact.Push({x: p.x, y: p.y, w: items[i].w, h: items[i].h})
        visible := this.PackFree(compact, area, [], gap)
        if !visible
            visible := this.ImprovePacking(compact, area, gap, visible)
        if visible
            this.UseVisible(items, visible, res)
    }

    ; With the old windows stationary, prefer the opening next to the focused terminal.
    ; Use the largest remaining rectangle to break ties between equally close openings.
    static ChooseInsertion(items, gap, res, work, bar, anchor) {
        added := items[items.Length], pw := added.w + gap, ph := added.h + gap
        free := this.FreeRects(this.Area(work, bar, gap), [], gap)
        Loop items.Length - 1 {
            item := items[A_Index], p := res.positions[A_Index]
            if !this.HasPosition(item) || item.x != p.x || item.y != p.y
                return
            free := this.Subtract(free, {x: p.x, y: p.y, w: item.w + gap, h: item.h + gap})
        }
        current := res.positions[items.Length]
        if anchor && this.HasPosition(anchor) {
            target := {x: anchor.x + (anchor.w - added.w) // 2, y: anchor.y + (anchor.h - added.h) // 2}
            closest := this.Nearest(free, target, pw, ph)
            if !closest
                return
            limit := (target.x - closest.x) ** 2 + (target.y - closest.y) ** 2
            res.positions[items.Length] := closest
        } else
            closest := current
        best := this.RemainingArea(free, {x: closest.x, y: closest.y, w: pw, h: ph}, gap)
        for fr in free {
            if pw > fr.w || ph > fr.h
                continue
            for x in [fr.x, fr.x + fr.w - pw] {
                for y in [fr.y + fr.h - ph, fr.y] {
                    if IsSet(target) && (target.x - x) ** 2 + (target.y - y) ** 2 > limit
                        continue
                    remaining := this.RemainingArea(free, {x: x, y: y, w: pw, h: ph}, gap)
                    if remaining > best
                        best := remaining, res.positions[items.Length] := {x: x, y: y}
                }
            }
        }
        if res.positions[items.Length] != current
            this.UseVisible(items, res.positions, res)
    }

    static RemainingArea(free, used, gap) {
        largest := 0
        for fr in this.Subtract(free, used, false)
            largest := Max(largest, Max(0, fr.w - gap) * Max(0, fr.h - gap))
        return largest
    }

    static ImprovePacking(items, area, gap, positions) {
        cost := positions ? this.MoveCost(items, positions) : {distance: 1e30, moved: 0, area: 0}
        if !cost.distance
            return positions
        width := area.right - area.left, height := area.bottom - area.top
        remaining := width * height
        for item in items {
            remaining -= (item.w + gap) * (item.h + gap)
            if remaining < 0 || item.w + gap > width || item.h + gap > height
                return positions
        }
        if remaining && gap {
            repaired := this.RepairGaps(items, area, gap)
            if repaired {
                localCost := this.MoveCost(items, repaired)
                if this.Better(localCost, cost)
                    positions := repaired, cost := localCost
            }
        }
        ; Limit backtracking on the hotkey path. A complete layout is always available as fallback.
        budget := remaining ? Max(32, 768 // items.Length) : 512
        state := {cost: cost, best: positions, budget: budget, exact: !remaining}
        free := [{x: area.left, y: area.top, w: width, h: height}]
        this.SearchCorners(items, gap, free, this.Order(items), Map(), 0, state)
        if remaining && state.best && state.cost.distance
            this.RestoreNearby(items, area, gap, state.best)
        return state.best
    }

    ; A hole can be just a few pixels too narrow. Infer neighbor order without gaps,
    ; then enforce the full spacing and screen edges before accepting the result.
    static RepairGaps(items, area, gap) {
        hints := this.PackFree(items, area, [], 0)
        if !hints
            return 0
        after := {x: Map(), y: Map()}
        for i, p in hints {
            item := items[i]
            if this.HasPosition(item) && Max(Abs(item.x - p.x), Abs(item.y - p.y)) > gap
                return 0
            after.x[i] := [], after.y[i] := []
            Loop i - 1 {
                j := A_Index, q := hints[j]
                dx := Max(p.x - q.x - items[j].w, q.x - p.x - item.w)
                dy := Max(p.y - q.y - items[j].h, q.y - p.y - item.h)
                if dx >= dy
                    after.x[p.x < q.x ? i : j].Push(p.x < q.x ? j : i)
                else
                    after.y[p.y < q.y ? i : j].Push(p.y < q.y ? j : i)
            }
        }
        for axis in ["x", "y"] {
            size := axis = "x" ? "w" : "h"
            low := axis = "x" ? area.left : area.top
            high := axis = "x" ? area.right : area.bottom
            order := this.PositionOrder(hints, axis), successors := after.%axis%
            limit := Map(), start := Map()
            Loop order.Length {
                i := order[order.Length + 1 - A_Index]
                end := high
                for j in successors[i]
                    end := Min(end, limit[j])
                limit[i] := end - items[i].%size% - gap
                if limit[i] < low
                    return 0
                start[i] := low
            }
            for i in order {
                target := this.HasPosition(items[i]) ? items[i].%axis% : start[i]
                hints[i].%axis% := Max(start[i], Min(limit[i], target))
                for j in successors[i]
                    start[j] := Max(start[j], hints[i].%axis% + items[i].%size% + gap)
            }
        }
        return hints
    }

    ; Corner placement can leave slack at the far edges. Give it back to displaced windows.
    static RestoreNearby(items, area, gap, positions) {
        Loop items.Length {
            idx := items.Length + 1 - A_Index
            item := items[idx], p := positions[idx]
            if !this.HasPosition(item) || (item.x = p.x && item.y = p.y)
                continue
            fixed := []
            for i, other in positions {
                if i != idx
                    fixed.Push({x: other.x, y: other.y, w: items[i].w, h: items[i].h})
            }
            free := this.FreeRects(area, fixed, gap)
            positions[idx] := this.Nearest(free, item, item.w + gap, item.h + gap)
        }
    }

    static SearchCorners(items, gap, free, order, placed, distance, state) {
        if !order.Length {
            result := []
            for i, item in items
                result.Push(placed[i])
            cost := this.MoveCost(items, result)
            if this.Better(cost, state.cost)
                state.best := result, state.cost := cost
            return
        }
        ; For a perfect tiling some window must occupy the first uncovered pixel.
        corner := this.BestTopLeft(free, 1, 1)
        if !corner
            return
        choices := [], seen := Map()
        for i, idx in order {
            item := items[idx], pw := item.w + gap, ph := item.h + gap
            fr := this.BestTopLeft(free, pw, ph)
            if !fr
                return
            if state.exact && (fr.x != corner.x || fr.y != corner.y)
                continue
            travel := 0, key := pw "x" ph
            if this.HasPosition(item) {
                travel := Sqrt((item.x - fr.x) ** 2 + (item.y - fr.y) ** 2)
                key .= ":" item.x "," item.y
            }
            if seen.Has(key) || distance + travel > state.cost.distance
                continue
            seen[key] := true
            ; Give a window already next to this corner first choice over a new one.
            priority := this.HasPosition(item) ? travel : Max(gap, Min(pw, ph) // 4)
            at := choices.Length + 1
            while at > 1 && choices[at - 1].priority > priority
                at--
            choices.InsertAt(at, {i: i, priority: priority, travel: travel, rect: {x: fr.x, y: fr.y, w: pw, h: ph}})
        }
        for choice in choices {
            if state.budget <= 0 || !state.cost.distance
                return
            if distance + choice.travel > state.cost.distance
                continue
            state.budget--
            next := order.Clone(), idx := next.RemoveAt(choice.i)
            rect := choice.rect
            placed[idx] := {x: rect.x, y: rect.y}
            this.SearchCorners(items, gap, this.Subtract(free, rect), next, placed, distance + choice.travel, state)
            placed.Delete(idx)
        }
    }

    static UseVisible(items, positions, res) {
        left := right := positions[1].x, top := bottom := positions[1].y
        for i, p in positions {
            left := Min(left, p.x), top := Min(top, p.y)
            right := Max(right, p.x + items[i].w), bottom := Max(bottom, p.y + items[i].h)
        }
        res.positions := positions, res.x0 := left, res.y0 := top
        res.contentW := right - left, res.contentH := bottom - top
        res.scrollMax := res.scroll := res.scrollStep := 0
    }

    static PackFree(items, area, obstacles, gap, nearby := true) {
        available := (area.right - area.left) * (area.bottom - area.top)
        for item in items {
            available -= (item.w + gap) * (item.h + gap)
            if available < 0
                return 0
        }
        free := this.FreeRects(area, obstacles, gap)
        pos := Map(), order := this.Order(items)
        if nearby {
            displaced := [], added := []
            for idx in order {
                item := items[idx]
                if !this.HasPosition(item) {
                    added.Push(idx)
                    continue
                }
                pw := item.w + gap, ph := item.h + gap
                p := this.Nearest(free, item, pw, ph)
                if p && p.x = item.x && p.y = item.y {
                    pos[idx] := p
                    free := this.Subtract(free, {x: p.x, y: p.y, w: pw, h: ph})
                } else
                    displaced.Push(idx)
            }
            ; Repair small overlaps before a larger new window takes the only nearby space.
            order := displaced
            order.Push(added*)
        }
        for idx in order {
            item := items[idx]
            pw := item.w + gap, ph := item.h + gap
            if nearby && this.HasPosition(item) {
                p := this.Nearest(free, item, pw, ph)
            } else {
                fr := this.BestFree(free, pw, ph)
                p := fr ? {x: fr.x, y: fr.y + fr.h - ph} : 0
            }
            if !p {
                if nearby && pos.Count = items.Length - 1 && this.FitInsertion(items, pos, idx, area, obstacles, gap)
                    break
                if nearby && pos.Count
                    return this.PackFree(items, area, obstacles, gap, false)
                return 0
            }
            pos[idx] := p
            free := this.Subtract(free, {x: p.x, y: p.y, w: pw, h: ph})
        }
        res := []
        for i, item in items
            res.Push(pos[i])
        return res
    }

    ; Compare shifting a row or column with displacing just one neighbor.
    static FitInsertion(items, pos, pending, area, obstacles, gap) {
        best := 0
        for vertical in [true, false] {
            along := vertical ? "y" : "x", across := vertical ? "x" : "y"
            length := vertical ? "h" : "w", breadth := vertical ? "w" : "h"
            seen := Map()
            for anchor, origin in pos {
                center := origin.%across% + items[anchor].%breadth% // 2
                if seen.Has(center)
                    continue
                seen[center] := true
                line := [], fixed := obstacles.Clone()
                required := items[pending].%length% + gap
                width := items[pending].%breadth% + gap
                for idx, p in pos {
                    item := items[idx]
                    if center < p.%across% || center >= p.%across% + item.%breadth% {
                        fixed.Push({x: p.x, y: p.y, w: item.w, h: item.h})
                        continue
                    }
                    at := line.Length + 1
                    while at > 1 && pos[line[at - 1]].%along% > p.%along%
                        at--
                    line.InsertAt(at, idx)
                    required += item.%length% + gap
                    width := Max(width, item.%breadth% + gap)
                }
                if required > (vertical ? area.bottom - area.top : area.right - area.left)
                    continue
                for fr in this.FreeRects(area, fixed, gap) {
                    if required > fr.%length% || width > fr.%breadth%
                        continue
                    best := this.BestInsertion(items, pos, line, pending, gap, fr, vertical, best)
                }
            }
        }
        if !this.HasPosition(items[pending])
            best := this.MoveOneAside(items, pos, pending, area, obstacles, gap, best)
        if !best
            return false
        for idx, p in best.positions
            pos[idx] := p
        return true
    }

    ; A tall neighbor can span several rows. Removing one rectangle at a time
    ; exposes openings that cannot be represented by a single rectangular row.
    static MoveOneAside(items, pos, pending, area, obstacles, gap, best) {
        pw := items[pending].w + gap, ph := items[pending].h + gap
        for idx, origin in pos {
            item := items[idx]
            if !this.HasPosition(item)
                continue
            fixed := obstacles.Clone()
            for i, p in pos {
                if i != idx
                    fixed.Push({x: p.x, y: p.y, w: items[i].w, h: items[i].h})
            }
            free := this.FreeRects(area, fixed, gap)
            for fr in free {
                if pw > fr.w || ph > fr.h
                    continue
                ; Pushing the new window to an edge leaves the most room on the opposite side.
                for x in [fr.x + fr.w - pw, fr.x] {
                    for y in [fr.y, fr.y + fr.h - ph] {
                        remaining := this.Subtract(free, {x: x, y: y, w: pw, h: ph}, false)
                        nearest := this.Nearest(remaining, item, item.w + gap, item.h + gap)
                        if !nearest
                            continue
                        candidate := pos.Clone()
                        candidate[idx] := nearest, candidate[pending] := {x: x, y: y}
                        cost := this.MoveCost(items, candidate)
                        if !best || this.Better(cost, best.cost)
                            best := {positions: candidate, cost: cost}
                    }
                }
            }
        }
        return best
    }

    static BestInsertion(items, pos, line, pending, gap, fr, vertical, best) {
        along := vertical ? "y" : "x", across := vertical ? "x" : "y"
        length := vertical ? "h" : "w", breadth := vertical ? "w" : "h"
        crossEnd := fr.%across% + fr.%breadth% - gap
        preferred := pos[line[1]].%across%
        Loop line.Length + 1 {
            order := line.Clone(), insertAt := A_Index
            order.InsertAt(insertAt, pending)
            ; Subtract the packed prefix so every remaining coordinate is free space.
            offsets := Map(), targets := Map(), total := 0
            for idx in order {
                offsets[idx] := total
                if pos.Has(idx)
                    targets[idx] := pos[idx].%along% - total
                total += items[idx].%length% + gap
            }
            low := fr.%along%, high := low + fr.%length% - total
            ; Movement changes slope where a neighbor can stay at its original edge.
            starts := Map()
            for idx, target in targets
                starts[Max(low, Min(target, high))] := true
            for start in starts {
                candidate := pos.Clone()
                for i, idx in order {
                    if idx = pending {
                        value := start, cross := preferred
                    } else {
                        value := i < insertAt ? Max(low, Min(targets[idx], start)) : Min(high, Max(targets[idx], start))
                        cross := pos[idx].%across%
                    }
                    cross := Max(fr.%across%, Min(cross, crossEnd - items[idx].%breadth%))
                    coordinate := value + offsets[idx]
                    candidate[idx] := vertical ? {x: cross, y: coordinate} : {x: coordinate, y: cross}
                }
                cost := this.MoveCost(items, candidate)
                if !best || this.Better(cost, best.cost)
                    best := {positions: candidate, cost: cost}
            }
        }
        return best
    }

    static Nearest(free, item, pw, ph) {
        best := 0, shortest := 0
        for fr in free {
            if pw > fr.w || ph > fr.h
                continue
            x := Max(fr.x, Min(item.x, fr.x + fr.w - pw))
            y := Max(fr.y, Min(item.y, fr.y + fr.h - ph))
            distance := (item.x - x) ** 2 + (item.y - y) ** 2
            if !best || distance < shortest
                best := {x: x, y: y}, shortest := distance
        }
        return best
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

    static Subtract(free, used, prune := true) {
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
        return prune ? this.Prune(out) : out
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
