# DialogTerminal 图标

Logo 以错位双浮窗表现「弹出终端」，前景的 `>_` 表现命令行。采用深墨蓝 `#152536`、薄荷青 `#80EDCD` 和雾白 `#F2F7FA`，图标背景透明，图形不依赖字体。

![设计预览](preview.png)

| 用途 | SVG 源文件 | Windows ICO |
|---|---|---|
| EXE、桌面快捷方式、项目 Logo | [dialog-terminal.svg](dialog-terminal.svg) | [dialog-terminal.ico](dialog-terminal.ico) |
| 彩色托盘，适用于深浅任务栏 | [tray.svg](tray.svg) | [tray.ico](tray.ico) |
| 托盘完成提醒，右上角带红点 | [tray-done.svg](tray-done.svg) | [tray-done.ico](tray-done.ico) |
| 浅色单色图形，适用于深色任务栏 | [tray-light.svg](tray-light.svg) | [tray-light.ico](tray-light.ico) |
| 深色单色图形，适用于浅色任务栏 | [tray-dark.svg](tray-dark.svg) | [tray-dark.ico](tray-dark.ico) |

主 SVG 的画布为 `512×512`；托盘 SVG 按 `16×16` 单独绘制，省略标题栏细节与渐变。

每个 ICO 包含 `16 / 20 / 24 / 32 / 48 / 64 / 128 / 256` 像素的 RGBA PNG 图层。EXE 图标的 `16–32` 像素使用简化版，其余尺寸使用主 Logo。

编译 EXE 时选择 `dialog-terminal.ico` 作为程序图标；运行时托盘图标使用 `tray.ico`。单色文件按任务栏背景手动选择。
