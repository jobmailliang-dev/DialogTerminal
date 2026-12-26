# 回归验证

`ToolState.test.ahk` 在临时目录运行实际 hook 进程，回放 Claude Code 与 Codex 的事件。使用真实菜单和总控控件检查四工具并列显示、优先级、数量、按标签页清除及退出清理。无需模型或登录，结果写入 `ToolState.test.log`。

该测试还检查 Claude 的独立参数、运行文件恢复和配置不可写时的启动命令。验证单文件分发时，在项目副本根目录创建只包含 `#Include tests\ToolState.test.ahk` 的入口，用与主程序相同的 AutoHotkey v2 64 位基底编译，将测试 EXE 单独放到空目录运行。它会直接调用内嵌的 `*TOOLHOOK`，并从资源恢复 `ToolEvents.mjs`。

在项目根目录运行 `node --test tests/ToolEvents.test.mjs`，使用 Node.js 在临时目录加载 Pi 和 OpenCode 共用的扩展。覆盖自动重试、权限和提问并发、子会话、失败后重复空闲、取消和已读状态。无需安装 npm 依赖。

`InputHistory.test.ahk` 使用真实 RichEdit 按键消息和发送替身验证历史列表从底部向上选择、浏览时保留草稿/光标、Enter 与双击应用、一次撤销覆盖、Esc 取消、多行边界与预览、目标保留、200 条上限、重复与失败过滤、IME 和候选列表优先级；另发送真实 `Ctrl+Z` 验证键盘撤销。无需 Clink，不执行终端命令，结果写入 `InputHistory.test.log`。

`Layout.test.ahk` 用独立枚举检查单行和单列的插入距离，并验证混合尺寸拼排、缩小后插入、预留连续空白、负坐标、滚动可达性和重复排布稳定性。使用 AutoHotkey v2 运行，结果输出到控制台。

`ToolMenu.test.ahk` 使用替身回调验证扁平工具菜单的原生窗口消息、方向循环、Enter、数字与小键盘、鼠标整行选择、重命名、关闭及焦点恢复、100%–200% DPI 和屏幕边界。导出普通、选中、运行状态的实际窗口截图到 `tests/previews/popup-*.png`，不执行工具命令。

`WindowTitle.test.ahk` 创建一个真实终端窗口，验证首次角标显示与前后顺序、原生鼠标拖动与键盘移动、隐藏标题栏和移动/缩放时的事件跟随，以及默认标题、中文重命名、标签页标识及激活，完成后关闭测试终端并恢复原焦点。

`Badge.test.ahk` 停用周期监测，验证首次无标题栏显示、外部移动/缩放、标题栏切换、隐藏恢复及重命名时角标的事件跟随、尺寸与前后顺序；检查函数不刷新角标。另覆盖预览、总控目标同步和事件钩子清理。结果写入 `Badge.test.log`，完成后清理测试窗口并退出。

`CloseFloaters.test.ahk` 使用替身窗口验证取消关闭、确认关闭、批量部分关闭、隐藏时关闭及退出清理；不执行终端命令，结果写入 `CloseFloaters.test.log`，控制台可用时同步输出。

`ResetLayout.test.ahk` 使用替身窗口验证单按 `Ctrl+Alt+M` 与取消/确认恢复默认尺寸提示都不会清空总控台输入框的草稿，取消后焦点回到输入框，并确认恢复默认尺寸时浮窗尺寸被重置；不执行终端命令，结果写入 `ResetLayout.test.log`。

`ScrollPanel.test.ahk` 使用隐藏的原生滚动条验证箭头、翻页、顶部与底部定位、位置边界及无关通知过滤；结果写入 `ScrollPanel.test.log`，控制台可用时同步输出。不显示窗口、不切换桌面，执行完自动退出。

`DesktopIdentity.test.ahk` 验证分离模式的跨桌面连续编号、隐藏窗口的中文与大小写重名检查、关闭与模式切换后的编号保留，以及全部关闭后的编号重置。用例创建临时虚拟桌面及独立的测试窗口，不执行终端命令、不注册快捷键，使用独立设置文件，结束后清理窗口并返回原桌面。

使用 AutoHotkey v2 运行 `Completion.test.ahk`。用例覆盖 Clink 历史读取、会话增量、UTF-8、删除记录、匹配顺序、原生编辑消息、撤销、中文组合输入、候选回填、Enter 发送和无 Clink 的兼容行为。命令发送使用替身，不执行终端命令；结果同时写入控制台和 `Completion.test.log`，执行完自动退出。

`PathCompletion.test.ahk` 验证无 Clink 的本地路径补全、目录逐级进入、中文/空格/引号、文件过滤、相对路径与目标 cwd、环境变量、迟到结果、Esc、后台扫描超时及进程清理。历史写入部分需本机安装 Clink，使用临时 profile 验证成功发送后的持久化和重新加载，不修改日常历史，不执行终端命令；结果写入 `PathCompletion.test.log`。

`Completion.preview.ahk` 是独立界面用例，使用固定历史，无需安装 Clink，输入内容不会执行。默认预填 `git ch`，可按 `Tab` 展开清单，或使用 `--list` 参数启动时展示清单；用方向键选择后，`Enter` / `Tab` 回填，再次 `Enter` 走命令发送替身。每次验证重新启动，完成后关闭，30 秒后也会自动退出。
