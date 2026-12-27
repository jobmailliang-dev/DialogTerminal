#Requires AutoHotkey v2.0
#Warn All, StdOut
#Include ..\src\Config.ahk
#Include ..\src\Layout.ahk

OnError((err, *) => (FileAppend(err.Message " " err.Stack, "*"), ExitApp(1)))

Check(ok, message) {
    if !ok
        throw Error(message)
}

TestStack(bigOnRight) {
    work := {left: 0, right: 1554, top: 0, bottom: 1200}
    bar := {x: 477, y: 1116, w: 600}
    small := {x: bigOnRight ? 23 : 991, y: 568, w: 540, h: 540}
    big := {x: bigOnRight ? 571 : 23, y: 20, w: 960, h: 1088}
    added := {x: "", y: "", w: 540, h: 540}
    items := [small, big, added]
    pos := Layout.Pack(items, 8, work, bar, 1, 0).positions
    Check(Layout.MoveCost(items, pos).moved = 0, "Existing terminals should stay in place")
    Check(pos[3].x = small.x && pos[3].y = 20, "New terminal belongs above the small one")
    added.x := pos[3].x, added.y := pos[3].y
    again := Layout.Pack(items, 8, work, bar, 1, 0)
    Check(Layout.MoveCost(items, again.positions).moved = 0, "Repeated layout should be stable")
}

TestStack(true)
TestStack(false)

TestMovePriority() {
    items := [{x: 0, y: 0}, {x: 100, y: 0}]
    single := Layout.MoveCost(items, [{x: 0, y: 0}, {x: 150, y: 0}])
    both := Layout.MoveCost(items, [{x: 5, y: 0}, {x: 105, y: 0}])
    closer := Layout.MoveCost(items, [{x: 0, y: 0}, {x: 120, y: 0}])
    tie := Layout.MoveCost(items, [{x: 5, y: 0}, {x: 115, y: 0}])
    Check(Layout.Better(both, single), "Two small moves beat a long jump")
    Check(Layout.Better(closer, tie), "Move fewer terminals at equal distance")
}
TestMovePriority()

TestSplitColumn(viewHeight, offset) {
    work := {left: 0, top: 0, right: 1800, bottom: viewHeight}
    bar := {x: 600, y: viewHeight + 8, w: 600}
    big := {x: 701, y: 35, w: 1050, h: 900}
    small := {x: 140, y: 380, w: 465, h: 480}
    added := {x: "", y: "", w: 540, h: 540}
    items := [small, big, added]
    result := Layout.Pack(items, 8, work, bar, 1, offset)
    pos := result.positions
    Check(pos[2].x = big.x && pos[2].y = big.y - offset, "Keep the off-center right window anchored")
    if viewHeight >= small.h + added.h + 8 {
        Check(pos[1].x = small.x && pos[3].x = small.x, "Align the two small windows on the left")
        Check(pos[3].y + added.h + 8 = pos[1].y, "Move the existing window down only as far as needed")
    } else {
        Check(pos[1].x = small.x && pos[1].y = small.y - offset, "Overflow keeps both existing windows fixed")
        Check(pos[3].y = pos[1].y + small.h + 8, "Use the shorter column before adding a full row")
    }
    Check(small.w = 465 && small.h = 480 && big.w = 1050 && big.h = 900, "Keep original sizes")
    for i, p in pos
        items[i].x := p.x, items[i].y := p.y
    again := Layout.Pack(items, 8, work, bar, 1, 0, offset)
    for i, p in again.positions
        Check(p.x = pos[i].x && p.y = pos[i].y + offset, "Re-layout keeps columns when scrolling back")
}
TestSplitColumn(1150, 0)
TestSplitColumn(1028, 0)
TestSplitColumn(1000, 0)
TestSplitColumn(1000, 28)

TestShrunkColumn(upperY, lowerY, expectedOrder, expectedTravel) {
    work := {left: 0, top: 0, right: 1100, bottom: 740}
    bar := {x: 250, y: 740, w: 600}
    big := {x: 440, y: 40, w: 610, h: 640}
    upper := {x: 90, y: upperY, w: 200, h: 193}
    lower := {x: 90, y: lowerY, w: 200, h: 193}
    added := {x: "", y: "", w: 300, h: 300}
    ; Creation order can differ from the actual vertical order.
    items := [big, lower, upper, added]
    result := Layout.Pack(items, 8, work, bar, 1, 0)
    pos := result.positions
    Check(!result.scrollMax && pos[1].x = big.x && pos[1].y = big.y, "Keep the right terminal fixed after two resizes")
    prevBottom := work.top
    for idx in expectedOrder {
        Check(pos[idx].x = upper.x && pos[idx].y >= prevBottom, "Keep left column aligned and in order")
        prevBottom := pos[idx].y + items[idx].h + 8
    }
    Check(prevBottom <= bar.y, "Column fits above the bar")
    Check(Layout.MoveCost(items, pos).distance = expectedTravel, "Choose the shortest insertion in the column")
    for i, p in pos
        items[i].x := p.x, items[i].y := p.y
    again := Layout.Pack(items, 8, work, bar, 1, 0)
    Check(Layout.MoveCost(items, again.positions).moved = 0, "Keep the new column stable on the next layout")
}
TestShrunkColumn(176, 484, [4, 3, 2], 157)
TestShrunkColumn(60, 470, [3, 4, 2], 99)
TestShrunkColumn(50, 350, [3, 2, 4], 139)
testArea := {left: 0, top: 0, right: 900, bottom: 300}
tiles := [{x: 600, y: 0, w: 292, h: 292}, {x: 0, y: 0, w: 292, h: 292}]
testFixed := [{x: 300, y: 0, w: 292, h: 292}]
Check(Layout.MoveCost(tiles, Layout.PackFree(tiles, testArea, testFixed, 8)).moved = 0, "Keep positions around a fixed window")
tiles[1].x := 150
tiles.Push({w: 292, h: 292})
Check(Layout.PackFree(tiles, testArea, [], 8).Length = 3, "Retry when nearest placement fragments space")

TestMany() {
    work := {left: -1500, top: 0, right: 0, bottom: 1000}
    bar := {x: -1050, y: 980, w: 600}
    items := []
    Loop 8 {
        items.Push({x: -1500 + Mod(A_Index - 1, 4) * 400, y: A_Index <= 4 ? 10 : 600, w: 280, h: 290})
    }
    Check(Layout.MoveCost(items, Layout.Pack(items, 8, work, bar, 1, 0).positions).moved = 0, "Keep scattered windows in place")
    items[1].x := 5000
    items[2].x := items[3].x
    result := Layout.Pack(items, 8, work, bar, 1, 0)
    Check(!result.scrollMax, "All windows fit")
    rects := [], stationary := 0
    for i, p in result.positions {
        Check(p.x >= work.left && p.x + 280 <= work.right && p.y >= 0 && p.y + 290 <= bar.y, "Window outside work area")
        rect := {x: p.x, y: p.y, w: 288, h: 298}
        for prior in rects
            Check(!Layout.Overlap(prior, rect), "Window overlap")
        rects.Push(rect)
        stationary += p.x = items[i].x && p.y = items[i].y
    }
    Check(stationary = 6, "Only move the two displaced windows")
}
TestMany()

TestScroll() {
    work := {left: 0, top: 0, right: 1000, bottom: 650}
    bar := {x: 200, y: 650, w: 600}
    items := []
    Loop 9
        items.Push({x: "", y: "", w: 450, h: 290})
    first := Layout.Pack(items, 8, work, bar, 1, 0)
    Check(first.scrollMax > 0, "Overflow needs scrolling")
    for i, p in first.positions
        items[i].x := p.x, items[i].y := p.y
    for i, item in items {
        offset := Min(item.y, first.scrollMax)
        view := Layout.Pack(items, 8, work, bar, 1, offset)
        p := view.positions[i]
        Check(p.x = item.x && p.y = item.y - offset, "Scrolling must keep the same slots")
        Check(p.y >= 0 && p.y + item.h <= work.bottom, "Every terminal must be reachable")
    }
}
TestScroll()

TestFullCanvas() {
    work := {left: 0, top: 0, right: 2240, bottom: 1338}
    bar := {x: 729, y: 1250, w: 781}, s := 125 / 96
    ; Three uneven columns. The last column already occupies part of the scrollbar margin.
    items := [{x: 0, y: 0, w: 704, h: 943}, {x: 85, y: 953, w: 619, h: 262}
        , {x: 714, y: 0, w: 749, h: 222}, {x: 714, y: 249, w: 805, h: 991}
        , {x: 1529, y: 0, w: 683, h: 250}, {x: 1529, y: 260, w: 701, h: 921}]
    for growth in [0, 28, 112, 0] {
        bar.y := 1250 - growth
        res := Layout.Pack(items, 10, work, bar, s, 0)
        Check(!Layout.MoveCost(items, res.positions).moved && res.scrollMax = growth, "Bar height changes only the viewport")
    }
    items.Push({w: 703, h: 703})
    res := Layout.Pack(items, 10, work, bar, s, 0, 0, items[5])
    Check(!Layout.MoveCost(items, res.positions).moved, "The seventh window leaves all six slots intact")
    Check(res.positions[7].x = 0 && res.positions[7].y = 1225 && res.scrollMax = 688, "Extend below the left column by the actual overflow")
    items[7].x := 0, items[7].y := 1225
    offset := 0
    for target in [688, 173, 0, 688] {
        res := Layout.Pack(items, 10, work, bar, s, target, offset)
        for i, p in res.positions {
            Check(p.x = items[i].x && p.y = items[i].y + offset - target, "Scrolling translates every slot equally")
            items[i].y := p.y
        }
        offset := target
    }
    items.Push({w: 703, h: 703})
    res := Layout.Pack(items, 10, work, bar, s, offset, offset)
    Check(!Layout.MoveCost(items, res.positions).moved && res.positions[8].x = items[7].w + 10
        && res.positions[8].y + offset = 1250 && res.scrollMax = 713, "Adding while scrolled fills the next opening")
}
TestFullCanvas()

TestZoomRows(w, h, overflow) {
    work := {left: 0, top: 0, right: 2240, bottom: 1194}
    bar := {x: 745, y: 1204, w: 750}
    items := []
    Loop 4
        items.Push({x: "", y: "", w: w, h: h})
    res := Layout.Pack(items, 10, work, bar, 1.25, 0)
    Check(res.scrollMax = overflow, "Scroll only for vertical overflow")
    left := (work.right - 3 * w - 20) // 2
    for i, p in res.positions
        Check(p.x = left + Mod(i - 1, 3) * (w + 10) && p.y = res.y0 + (i = 4) * (h + 10)
            , "Zoom keeps three windows centered in the first row and the fourth below the first")
}
TestZoomRows(594, 590, 0)
TestZoomRows(625, 594, 4)

CheckVisible(items, result, work, gap) {
    Check(!result.scrollMax && items.Length = result.positions.Length, "All terminals should fit in the viewport")
    for i, p in result.positions {
        item := items[i]
        Check(p.x >= work.left && p.y >= work.top && p.x + item.w <= work.right
            && p.y + item.h <= work.bottom, "Terminal outside the work area")
        Loop i - 1 {
            q := result.positions[A_Index], other := items[A_Index]
            Check(p.x + item.w + gap <= q.x || q.x + other.w + gap <= p.x
                || p.y + item.h + gap <= q.y || q.y + other.h + gap <= p.y, "Missing window gap")
        }
    }
}

LineOpt(spans, length, extra) {
    ; Independently try every location on the grid for the new window.
    best := length * (spans.Length + 1)
    Loop length - extra + 1 {
        start := A_Index - 1
        Loop spans.Length + 1 {
            before := A_Index - 1, dist := 0, end := start
            Loop before {
                tile := spans[before - A_Index + 1]
                end := Min(tile.x, end - tile.len)
                dist += tile.x - end
            }
            if end < 0
                continue
            next := start + extra
            Loop spans.Length - before {
                tile := spans[before + A_Index]
                x := Max(tile.x, next)
                dist += x - tile.x
                next := x + tile.len
            }
            if next <= length
                best := Min(best, dist)
        }
    }
    return best
}

TestLineSweep(vertical) {
    ; Each unit is 20 pixels including the trailing gap. Try sparse and packed lines.
    Loop 150 {
        k := A_Index, spans := [], end := 0, occupied := 0
        extra := 11 + Mod(k * 7, 10)
        Loop Mod(k, 4) + 2 {
            i := A_Index
            x := end + Mod(k * i * 17 + i * i * 3, 12)
            len := 11 + Mod(k * 3 + i * 5, 6)
            spans.Push({x: x, len: len})
            end := x + len, occupied += len
        }
        length := end + Mod(k * 19, 13)
        if occupied + extra > length
            continue
        work := {left: -100, top: -50, right: -108 + (vertical ? 300 : length * 20)
            , bottom: -58 + (vertical ? length * 20 : 300)}
        bar := {x: 0, y: work.bottom + 8, w: 200}
        items := []
        for span in spans {
            if vertical
                items.Push({x: work.left, y: work.top + span.x * 20, w: 292, h: span.len * 20 - 8})
            else
                items.Push({x: work.left + span.x * 20, y: work.top, w: span.len * 20 - 8, h: 292})
        }
        items.Push({w: vertical ? 292 : extra * 20 - 8, h: vertical ? extra * 20 - 8 : 292})
        result := Layout.Pack(items, 8, work, bar, 1, 0)
        CheckVisible(items, result, work, 8)
        distance := Layout.MoveCost(items, result.positions).distance
        Check(distance <= LineOpt(spans, length, extra) * 20, "Excess travel in line case " k)
    }
}
TestLineSweep(true)
TestLineSweep(false)

TestMosaic() {
    work := {left: 0, top: 0, right: 1192, bottom: 892}
    bar := {x: 300, y: 900, w: 600}
    ; A known exact tiling. The large pieces have different horizontal cuts.
    goal := [{x: 0, y: 0, w: 742, h: 222}, {x: 0, y: 630, w: 542, h: 262}
        , {x: 750, y: 0, w: 442, h: 292}, {x: 0, y: 420, w: 742, h: 202}
        , {x: 550, y: 630, w: 372, h: 262}, {x: 0, y: 230, w: 742, h: 182}
        , {x: 750, y: 300, w: 442, h: 322}, {x: 930, y: 630, w: 262, h: 262}]
    for slack in [0, 5] {
        Loop goal.Length {
            added := A_Index, items := []
            for i, tile in goal {
                item := {w: tile.w - slack, h: tile.h - slack}
                if i != added
                    item.x := tile.x + Mod(i * 3, 11) - 5, item.y := tile.y + Mod(i * 7, 13) - 6
                items.Push(item)
            }
            result := Layout.Pack(items, 8, work, bar, 1, 0)
            CheckVisible(items, result, work, 8)
            Check(Layout.MoveCost(items, result.positions).distance <= Layout.MoveCost(items, goal).distance
                , "Excess movement around tile " added)
            for i, p in result.positions
                items[i].x := p.x, items[i].y := p.y
            again := Layout.Pack(items, 8, work, bar, 1, 0)
            Check(!Layout.MoveCost(items, again.positions).moved, "Second layout should be stable")
        }
    }
}
TestMosaic()

TestReserveSpace() {
    work := {left: 0, top: 0, right: 1192, bottom: 792}
    bar := {x: 300, y: 800, w: 600}
    items := [{x: 300, y: 230, w: 392, h: 192}, {w: 292, h: 292}]
    result := Layout.Pack(items, 8, work, bar, 1, 0)
    CheckVisible(items, result, work, 8)
    Check(!Layout.MoveCost(items, result.positions).moved, "Fill a free rectangle first")
    added := result.positions[2]
    Check(added.y + items[2].h + 8 <= 430, "Leave the entire bottom strip free")
    items[2].x := added.x, items[2].y := added.y
    items.Push({w: 1192, h: 362})
    nextLayout := Layout.Pack(items, 8, work, bar, 1, 0)
    CheckVisible(items, nextLayout, work, 8)
    Check(!Layout.MoveCost(items, nextLayout.positions).moved, "Reserved space fits the next wide terminal")
}
TestReserveSpace()

; Captured at 125% DPI with three real consoles after eight Alt+- presses on the upper one.
TestRightOfShrunk(rightX, rightW, lowerX, upperX, expectedX) {
    work := {left: 0, top: 0, right: 2240, bottom: 1236}
    bar := {x: 745, y: 1150, w: 750, h: 76}
    scale := 1.25, gap := Round(Config.GridGap * scale), size := Round(Config.DefaultSize * scale)
    right := {x: rightX, y: 30, w: rightW, h: 1100}
    lower := {x: lowerX, y: 685, w: size, h: 435}
    upper := {x: upperX, y: 107, w: 457, h: 457}
    items := [right, lower, upper, {w: size, h: size}]
    result := Layout.Pack(items, gap, work, bar, scale, 0, 0, upper)
    CheckVisible(items, result, work, gap)
    pos := result.positions
    for i, fixed in [right, lower]
        Check(pos[i].x = fixed.x && pos[i].y = fixed.y, "Keep the right and lower terminals fixed")
    Check(pos[3].x = expectedX && pos[3].y = upper.y, "Move only the upper terminal by the missing width")
    Check(pos[4].x = expectedX + upper.w + gap && pos[4].y = work.top, "Insert beside the upper terminal")
    for i, p in pos
        items[i].x := p.x, items[i].y := p.y
    again := Layout.Pack(items, gap, work, bar, scale, 0)
    Check(!Layout.MoveCost(items, again.positions).moved, "Automatic packing preserves the insertion")
}
TestRightOfShrunk(1483, 723, 73, 235, 235)
TestRightOfShrunk(1483, 723, 73, 425, 331)
TestRightOfShrunk(1407, 833, 57, 441, 255)

TestBesideBar() {
    work := {left: 0, top: 0, right: 2240, bottom: 1236}
    bar := {x: 745, y: 1150, w: 750, h: 76}
    scale := 1.25, gap := Round(Config.GridGap * scale), size := Round(Config.DefaultSize * scale)
    upper := {x: 235, y: 35, w: 457, h: 457}
    lower := {x: 35, y: 539, w: size, h: size}
    big := {x: 1483, y: 30, w: 723, h: 1100}
    items := [big, lower, upper]
    result := Layout.Pack(items, gap, work, bar, scale, 0)
    Check(Layout.MoveCost(items, result.positions).moved = 0, "Use the space to the left of the command bar")
    items.Push({w: size, h: size})
    result := Layout.Pack(items, gap, work, bar, scale, 0, 0, upper)
    CheckVisible(items, result, work, gap)
    Check(Layout.MoveCost(items, result.positions).moved = 0, "Preserve the lower default-sized window beside the bar")
    Check(result.positions[4].x = lower.x + size + gap && result.positions[4].y = work.top, "Insert to the right of both left windows")
}
TestBesideBar()

TestScrollAboveBar() {
    work := {left: 0, top: -800, right: 1000, bottom: 0}
    bar := {x: 200, y: -80, w: 600}
    items := [{w: 900, h: 380}, {w: 900, h: 380}]
    grid := Layout.Compute(2, 900, 380, 8, work, bar, 1, 999)
    packed := Layout.Pack(items, 8, work, bar, 1, 999)
    Check(grid.scrollMax = 56 && packed.scrollMax = 56, "Reserve the command bar and gap even for a grid shorter than the screen")
    Check(Max(packed.positions[1].y, packed.positions[2].y) + 380 = bar.y - 8, "Last window clears the command bar at maximum scroll")
}
TestScrollAboveBar()

TestAlignLeft() {
    work := {left: 0, top: 0, right: 2240, bottom: 1340}
    bar := {x: 745, y: 1240, w: 750}
    ; Two staggered columns in creation order, with the lower left beside the bar.
    items := [{x: 961, y: 280, w: 1200, h: 572}, {x: 855, y: 0, w: 900, h: 263}
        , {x: 10, y: 0, w: 818, h: 607}, {x: 39, y: 625, w: 677, h: 695}
        , {x: 778, y: 872, w: 686, h: 346}]
    res := Layout.Pack(items, 10, work, bar, 1.25, 0)
    Check(!Layout.MoveCost(items, res.positions).moved, "Automatic packing preserves the staggered layout")
    Loop 2 {
        Layout.AlignLeft(items, res.positions, 10, work, bar)
        CheckVisible(items, res, work, 10)
        for i, x in [855, 855, 10, 10, 855]
            Check(res.positions[i].x = x && res.positions[i].y = items[i].y, "Align to each column's top window")
    }

    ; A shift of 50 pixels would violate the gap to a neighbor, the bar or the work edge.
    items := [{w: 300, h: 200}, {w: 320, h: 200}, {w: 250, h: 200}]
    for pos in [[{x: 450, y: 0}, {x: 400, y: 210}, {x: 775, y: 210}]
        , [{x: 450, y: 0}, {x: 400, y: 1100}, {x: 1200, y: 0}]
        , [{x: 1940, y: 0}, {x: 1890, y: 210}, {x: 1200, y: 0}]] {
        original := pos[2].x
        Layout.AlignLeft(items, pos, 10, work, bar)
        Check(pos[2].x = original, "Keep a blocked window in place")
    }
    pos := [{x: 1910, y: -100}, {x: 1850, y: 110}, {x: 1710, y: 320}]
    Layout.AlignLeft(items, pos, 10, work, bar, Layout.Margin(1))
    Check(pos[2].x = 1850 && pos[3].x = 1710, "Avoid the scrollbar and leave distant edges alone")
}
TestAlignLeft()

TestCompact() {
    work := {left: -1200, top: -800, right: -8, bottom: -8}
    bar := {x: -900, y: 0, w: 600}
    items := [{x: -1200, y: -800, w: 592, h: 392}, {x: -600, y: -400, w: 592, h: 192}
        , {x: -600, y: -800, w: 592, h: 192}]
    nearby := Layout.Pack(items, 8, work, bar, 1, 0)
    Check(!Layout.MoveCost(items, nearby.positions).moved, "Single press leaves scattered windows in place")
    result := Layout.Compact(items, 8, work, bar, 1, 0)
    CheckVisible(items, result, work, 8)
    Check(result.contentH = 392 && result.y0 = -400, "Use the full width and stack both short windows beside the tall one")
    for item in items
        item.x := item.y := 0
    again := Layout.Compact(items, 8, work, bar, 1, 0)
    for i, p in result.positions
        Check(p.x = again.positions[i].x && p.y = again.positions[i].y, "Compact ignores previous coordinates")

    bar.y := -100
    items := [{w: 270, h: 780}, {w: 860, h: 670}]
    result := Layout.Compact(items, 8, work, bar, 1, 0)
    CheckVisible(items, result, work, 8)
    Check(result.x0 > work.left && result.x0 + result.contentW < work.right, "Move the group inward when using the sides of the bar")
    items := [{w: 280, h: 780}, {w: 700, h: 670}]
    result := Layout.Compact(items, 8, work, bar, 1, 0)
    CheckVisible(items, result, work, 8)
    p := result.positions[1]
    Check(p.x + 280 + 8 <= bar.x || p.x >= bar.x + bar.w + 8, "Use the space beside the bar without covering it")

    items := [{w: 592, h: 492}, {w: 592, h: 492}, {w: 562, h: 492}, {w: 562, h: 492}]
    result := Layout.Compact(items, 8, work, bar, 1, 9999)
    Check(result.scrollMax = 300 && result.scroll = 300 && result.y0 = -1100, "Use two rows and clamp the scroll offset")
    Check(result.x0 + result.contentW <= work.right - Layout.Margin(1), "Center only within the scrollbar clearance")
    for p in result.positions
        Check(p.y + 492 <= bar.y - 8, "Scrolled compact layout clears the bar")
}
TestCompact()

FileAppend("Layout tests passed", "*")
ExitApp 0
