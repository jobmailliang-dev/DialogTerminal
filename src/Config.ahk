; Copyright (C) 2026 lei.liang
#Requires AutoHotkey v2.0

class Config {
    static Name := "DialogTerminal"
    static TrayTip := "DialogTerminal 终端浮窗"
    static StartupKey := "DialogTerminal"
    static DefaultSize := 540
    static MinWidth := 200
    static MinHeight := 140
    static GridGap := 8
    static LayoutConfirmMs := 2000
    static WatchInterval := 50
    static FocusGraceMs := 1500
    static RecallMs := 360
    static ScrollbarWidth := 17
    static ScrollbarGap := 6
    static BarWidth := 600
    static BarHeight := 60
    static BarMaxLines := 6
    static BarGap := 8
    static BarColor := "F4F4F6"
    static BarInputColor := "F7F7F9"
    static BarText := "34343B"
    static BarMuted := "92929C"
    static BarAccent := "6757D5"
    static BarSelection := "E6E6EB"
    static BarFocusColor := "C6BFE8"
    static Hotkeys := [
        {id: "Toggle", name: "显示/隐藏测试浮窗", key: "^!a", scope: "global"},
        {id: "ResetLayout", name: "智能排布", key: "^!m", scope: "global"},
        {id: "Pin", name: "固定浮窗/恢复自动隐藏", key: "^!p", scope: "global"},
        {id: "FocusBar", name: "总控台与浮窗切换焦点", key: "^q", scope: "floater"},
        {id: "AddFloater", name: "新增测试浮窗", key: "^n", scope: "floater"},
        {id: "CloseFloater", name: "关闭当前测试浮窗", key: "^w", scope: "floater"},
        {id: "CloseAll", name: "关闭所有浮窗", key: "^+w", scope: "floater"},
        {id: "PickFloater", name: "选择/切换终端工具", key: "^p", scope: "floater"},
        {id: "MoveUp", name: "切换到上方浮窗", key: "^Up", scope: "active"},
        {id: "MoveDown", name: "切换到下方浮窗", key: "^Down", scope: "active"},
        {id: "MoveLeft", name: "切换到左侧浮窗", key: "^Left", scope: "active"},
        {id: "MoveRight", name: "切换到右侧浮窗", key: "^Right", scope: "active"},
        {id: "ZoomIn", name: "放大全部浮窗", key: "^+=", scope: "floater"},
        {id: "ZoomOut", name: "缩小全部浮窗", key: "^+-", scope: "floater"},
        {id: "ResizeUp", name: "放大当前浮窗", key: "!=", scope: "floater"},
        {id: "ResizeDown", name: "缩小当前浮窗", key: "!-", scope: "floater"},
        {id: "MoveEdge", name: "移动边缘调整当前浮窗", key: "^!+Arrows", scope: "floater"},
        {id: "ExpandEdge", name: "向四边外扩当前浮窗", key: "!+Arrows", scope: "floater"},
        {id: "ScrollFloaters", name: "滚动浮窗", key: "^Wheel", scope: "floater"}
    ]
}
