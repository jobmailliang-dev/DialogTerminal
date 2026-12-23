# 设置窗口视觉资源

![设置窗口实际渲染](preview.png)

采用 `#F4F4F6` 浅灰背景、白色配置列表和细灰分隔线；导航选中项使用无边框灰底，保存按钮使用少量紫色 `#6757D5`。键盘焦点使用柔和下划线，无黑色虚线框。

`commands.svg`、`hotkeys.svg`、`dock.svg`、`settings.svg` 是四个页面的背景源图。PNG 为两倍尺寸导出，原生输入框、按钮和单选项由 `src/SettingsDialog.ahk` 叠加。编译 EXE 时通过 `FileInstall` 内嵌四个 PNG，运行时无需图像处理工具或 WebView。
