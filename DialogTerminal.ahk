; Copyright (C) 2026 lei.liang
;@Ahk2Exe-SetMainIcon assets\icons\dialog-terminal.ico
#Requires AutoHotkey v2.0
#SingleInstance Force

#Include src\Config.ahk
#Include src\Win32.ahk
#Include src\Proc.ahk
#Include src\HostEnv.ahk
#Include src\Tools.ahk
#Include src\Settings.ahk
#Include src\ClaudeState.ahk
#Include src\SettingsDialog.ahk
#Include src\Terminals.ahk
#Include src\Layout.ahk
#Include src\ScrollPanel.ahk
#Include src\Badge.ahk
#Include src\CommandBar.ahk
#Include src\ToolMenu.ahk
#Include src\Tray.ahk
#Include src\DialogTerminal.ahk

SetWorkingDir A_ScriptDir
Persistent
global App := DialogTerminal()
App.Start()

#HotIf App.FloaterActive()
^Up::App.MoveFloater("up")
^Down::App.MoveFloater("down")
^Left::App.MoveFloater("left")
^Right::App.MoveFloater("right")
^+=::App.ZoomFloaters(1)
^+-::App.ZoomFloaters(-1)
#HotIf App.MenuActive()
Up::App.MenuNav(-1)
Down::App.MenuNav(1)
1::App.MenuKey(1)
2::App.MenuKey(2)
3::App.MenuKey(3)
4::App.MenuKey(4)
5::App.MenuKey(5)
6::App.MenuKey(6)
7::App.MenuKey(7)
8::App.MenuKey(8)
9::App.MenuKey(9)
Numpad1::App.MenuKey(1)
Numpad2::App.MenuKey(2)
Numpad3::App.MenuKey(3)
Numpad4::App.MenuKey(4)
Numpad5::App.MenuKey(5)
Numpad6::App.MenuKey(6)
Numpad7::App.MenuKey(7)
Numpad8::App.MenuKey(8)
Numpad9::App.MenuKey(9)
#HotIf App.BarActive()
Up::App.BarNav(-1)
Down::App.BarNav(1)
Enter::App.BarEnter()
NumpadEnter::App.BarEnter()
Esc::App.BarEsc()
#HotIf App.FloaterShown()
^n::App.AddFloater()
^w::App.CloseFloater()
^p::App.PickFloater()
#HotIf App.FloaterScrollHover()
WheelUp::App.ScrollFloaters(-1)
WheelDown::App.ScrollFloaters(1)
#HotIf
