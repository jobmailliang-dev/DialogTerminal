# DialogTerminal

[![GitHub](https://img.shields.io/badge/GitHub-jobmailliang--dev-181717?style=for-the-badge&logo=github&logoColor=white)](https://github.com/jobmailliang-dev)

基于 AutoHotkey v2 的 Windows 终端弹窗工具：一个快捷键唤出多个终端浮窗，按窗口尺寸智能拼排，支持位置切换、缩放、滚动，以及在当前浮窗内通过 `Ctrl+P` 直接启动和切换常见 TUI 编程工具（Claude Code、Codex、OpenCode 等）。

![DialogTerminal 示例](example.png)

## 功能特性

- **一键唤出**：`Ctrl+Alt+A` 显示/隐藏终端浮窗；首次自动创建，之后沿用已有终端。
- **多终端浮窗**：`Ctrl+N` 新增、`Ctrl+W` 关闭，每个浮窗都是一个独立的终端窗口，默认正方形 `540×540`（按屏幕 DPI 缩放），新增时优先复用现有浮窗位置并插入屏幕空白块。浮窗右下角显示编号或自定义名称角标，并随移动、缩放和显示/隐藏同步；数字序号跨桌面连续分配，所有桌面的终端全部关闭后才从 1 计数，可重命名为字母或中文。
- **Windows Terminal 优先**：检测到 `wt.exe` 时使用 Windows Terminal，否则自动回退系统控制台（conhost）。
- **Clink 自动启用**：检测到系统安装 Clink 时，命令提示符自动加载 Clink（保留注册表 AutoRun）。
- **位置切换**：`Ctrl+方向键` 按浮窗的实际空间位置切换到相邻浮窗，超出一屏时自动滚动到可见区域。
- **缩放**：`Ctrl+Shift+=` / `Ctrl+Shift+-` 统一放大或缩小全部浮窗；`Alt+=` / `Alt+-` 缩放当前浮窗，`Alt+Shift+方向键` 分别向左/右/上/下外扩当前浮窗，`Ctrl+Alt+Shift+方向键` 向内移动当前浮窗边缘。
- **智能排布**：新增浮窗和单按 `Ctrl+Alt+M` 都保留当前尺寸，优先让所有窗口完整显示，并尽量缩短已有窗口的总移动距离。距离相同时优先少移动窗口。能原地插入时，尽量为后续窗口留下较大的连续空白。
- **重新布局**：在 2 秒内再按一次 `Ctrl+Alt+M`，选择「恢复大小和位置」可恢复默认尺寸并重排。选择「调整布局」会保留各窗口尺寸，尽量紧凑地排在一屏内。两种布局都会在空间允许时将整组浮窗水平居中，并自动滚动到当前激活的终端。按 `Esc` 或关闭弹框可保留第一次排布的结果。排布不会清空总控台草稿。
- **Ctrl+P 工具面板**：在当前浮窗内选择或切换 TUI 工具，每个工具与一个终端标签页一对一绑定；支持数字键直达、`Esc` 关闭、再次按 `Ctrl+P` 关闭。
- **失焦自动隐藏**：点击其他窗口后浮窗自动隐藏且不抢回焦点，再次 `Ctrl+Alt+A` 唤起并聚焦上次激活的浮窗。
- **滚动条**：浮窗排布超过可视高度时，垂直滚动条固定在当前显示器工作区的最右侧，宽度只随 DPI 缩放。支持拖动、点击、悬停滚轮和按住 `Ctrl` 滚轮上下滚动。
- **命令追加**：托盘菜单「设置」可为 `Ctrl+P` 的每个 TUI 工具追加启动命令或参数，例如给 Claude Code 追加 `--dangerously-skip-permissions`，新启动的终端生效。
- **任务栏总控台**：随浮窗一起显示/隐藏的置顶富文本输入框，位于 Windows 任务栏上方且不被重叠的终端浮窗遮挡；输入 `@` 弹出全部浮窗列表，方向键选择后回车在输入框中保留高亮的 `@名称`，再次回车聚焦该浮窗，`@名称 命令`（如 `@1 ls`）回车把命令发送到该浮窗执行；支持多行输入（`Shift+Enter` 换行）与逐行自适应的动态高度，`Ctrl+Q` 回到输入框。命令通过 `CommandBar.Register(pattern, handler)` 注册，便于后续扩展互动命令。
- **任务状态**：用 `Ctrl+P` 启动 Claude Code、Codex、OpenCode 或 Pi 后，可在工具面板和总控台查看状态。同一浮窗的各个工具独立显示，首次使用 Codex 需在 `/hooks` 中审阅状态钩子。
- **环境隔离**：启动时清理从宿主进程继承的 `NO_COLOR`、`CLAUDE*`、`ANTHROPIC_*`、`TERM` 等环境变量，避免 TUI 工具失去配色或带上嵌套会话标记。
- **托盘菜单**：显示/隐藏、设置、开机启动、使用说明、重启、退出。

## 环境要求

- Windows 10 / Windows 11
- 源码版需要 [AutoHotkey v2.0](https://www.autohotkey.com/)（**64 位**），编译版已内含解释器。
- 推荐安装 [Windows Terminal](https://aka.ms/terminal)（多标签页与 `Ctrl+P` 工具绑定依赖它）
- 可选：[Clink](https://chrisant996.github.io/clink/)（命令提示符增强）

DialogTerminal 本身不需要额外安装 PowerShell、Python、Node.js 或第三方 DLL。各 CLI 及其 hooks 使用各自的运行环境。

## 快速开始

**分发编译版**时只需复制新版 `DialogTerminal.exe`。要使用 `Ctrl+P` 工具面板，目标电脑需装好 Windows Terminal 和相应的 CLI。首次运行会自动配置状态钩子，无需复制原电脑的 AppData 目录。移动 EXE 后请从新位置重新启动程序和工具会话。

**运行源码版**时按以下步骤操作。

1. 安装 AutoHotkey v2.0（64 位）。
2. 下载或克隆本仓库，保持目录结构完整（入口脚本会通过 `src\` 加载模块）。
3. 双击运行 `DialogTerminal.ahk`。
4. 按 `Ctrl+Alt+A` 打开终端浮窗。

也可以在托盘图标右键菜单中选择「开机启动」，脚本会写入 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run\DialogTerminal`（脚本未编译时通过 `AutoHotkey64.exe` 启动）。

## 快捷键

下表为默认快捷键，可在托盘菜单「设置 → 快捷键」中修改，保存后立即生效。重复按 `Ctrl+P` 可关闭面板。

| 快捷键 | 作用域 | 功能 |
|---|---|---|
| `Ctrl+Alt+A` | 全局 | 显示/隐藏测试浮窗；不存在时创建第一个浮窗并显示在总控台输入框正上方；隐藏后再次唤起沿用已有终端，拖动过的浮窗保持原位置 |
| `Ctrl+Alt+M` | 全局 | 单按保留尺寸并尽量减少移动，连按两次可选「恢复大小和位置」或「调整布局」 |
| `Ctrl+Alt+P` | 全局 | 固定浮窗/恢复自动隐藏；固定时点击外部不会隐藏，切换桌面仍会隐藏，返回后恢复 |
| `Ctrl+Q` | 浮窗显示时 | 在总控台输入框与测试浮窗之间切换焦点（默认位置有浮窗时优先） |
| `Ctrl+N` | 浮窗显示时 | 新增一个浮窗 |
| `Ctrl+W` | 浮窗显示时 | 关闭当前激活的浮窗；全部关闭后自动隐藏 |
| `Ctrl+Shift+W` | 浮窗显示时 | 关闭所有浮窗 |
| `Ctrl+方向键` | 浮窗激活时 | 按空间位置切换到对应方向的相邻浮窗，目标在屏幕外时自动滚动 |
| `Ctrl+Shift+=` / `Ctrl+Shift+-` | 浮窗显示时 | 放大 / 缩小全部浮窗（焦点在浮窗或总控台输入框时均生效） |
| `Alt+=` / `Alt+-` | 浮窗显示时 | 放大 / 缩小当前选中的浮窗；其余浮窗在剩余空间自动重排，不重叠、不改变各自尺寸 |
| `Alt+Shift+方向键` | 浮窗显示时 | 向对应方向外扩当前选中的浮窗：`←` 向左、`→` 向右、`↑` 向上、`↓` 向下，对边保持不动；其余浮窗自动避让 |
| `Ctrl+Alt+Shift+方向键` | 浮窗显示时 | 向内移动当前选中浮窗的边缘：`↑` 下边向上、`↓` 上边向下、`←` 右边向左、`→` 左边向右，对边保持不动；其余浮窗自动避让 |
| `Ctrl+P` | 浮窗显示时 | 在当前浮窗内弹出工具面板；再次按下或按 `Esc` 关闭 |
| `Up` / `Down` | 工具面板打开时 | 移动面板焦点 |
| `1`–`9`（含小键盘） | 工具面板打开时 | 直接选择并跳转到对应编号的终端项 |
| 滚轮 | 鼠标悬停在滚动条上，或焦点在总控台且浮窗超出屏幕时 | 上下滚动浮窗 |
| `Ctrl+滚轮` | 浮窗显示时 | 在任意位置上下滚动浮窗 |

## 使用说明

### 浮窗与终端

- 每个浮窗是一个独立的终端窗口，创建后置顶显示。浮窗间距为 `8 × DPI 缩放`，智能排布会按实际窗口尺寸寻找合适空块拼排。
- 默认创建的浮窗显示在任务栏总控台输入框的正上方。新增浮窗会尽量保留现有浮窗位置并插入屏幕空白块，必要时自动重新排布。手动拖动或缩放过的浮窗在下次显示时保持原位置。
- 浮窗失去焦点（例如点击其他窗口）时自动隐藏，不抢焦点；`Ctrl+Alt+A` 重新显示时激活上次激活的浮窗，未移动过的浮窗重新排布在总控台上方。
- 设置 → Dock运行方式默认选择「集成模式」：终端、总控台和候选列表是一个整体，在其他 Windows 虚拟桌面按 `Ctrl+Alt+A` 会把整组带到当前桌面，沿用已有终端。「分离模式」按桌面独立管理终端：快捷键只唤出当前桌面的终端组，不存在时在当前桌面创建；总控台的候选列表、命令、布局和关闭操作只作用于当前组。切换模式会保留已有终端。
- 浮窗高度超出屏幕时显示右侧滚动条，排布内容从顶部开始纵向滚动；新增浮窗导致滚动范围增大时自动滚动到底部。鼠标悬停滚动条、焦点在总控台，或按住 `Ctrl` 滚动滚轮时均可上下滚动浮窗（仅在浮窗超出屏幕、显示滚动条时生效）。

### 任务栏总控台

- 位于主显示器工作区底部居中、任务栏上方，始终置顶且不会被重叠的终端浮窗遮挡；随浮窗一起由 `Ctrl+Alt+A` 显示/隐藏，浮窗失焦自动隐藏时同步隐藏。
- 输入 `@` 后弹出当前全部浮窗列表（可继续输入名称过滤），用 `↑`/`↓` 选择时对应浮窗即时移到总控台正上方的默认位置预览，`Esc` 关闭列表；回车确认后输入框保留高亮的 `@名称`，焦点仍在输入框，仅当输入框内容只有 `@名称`、前后不包含其他文本时再次回车才聚焦该浮窗；`@名称` 后跟其他文本（如 `@1 ls`）时回车会把名称后的文本发送到该浮窗的 shell 并执行（不包含 `@名称`），焦点留在输入框；浮窗保持在默认位置，直到删除或修改输入框中的 `@名称` 后回到原位置；鼠标双击列表项也可确认。仅有一个浮窗时该浮窗即默认浮窗，输入不含 `@` 的内容回车会直接发送给它。
- `Ctrl+Q` 仅在浮窗显示时生效：焦点不在总控台时回到总控台输入框（不清空、不全选当前内容），焦点在总控台时切回当前浮窗（默认位置有浮窗时优先切到该浮窗）；应用隐藏或无浮窗时不响应。
- 命令扩展：`CommandBar.Register(pattern, handler)` 按正则表达式注册处理器；未匹配到浮窗目标且不是单浮窗默认发送时，回车交给注册的处理器。
- 编辑：`Ctrl+Backspace` 智能删除前一个词、连续中文、`@名称` 或连续标点（连同其前的空格）。
- 输入历史：总控在当前会话保留最近 200 条成功发送的输入，相邻重复合并，无需 Clink。光标在第一行时按 `↑` 打开全部历史，默认选中底部最新记录。`↑` 和 `↓` 在列表中选择，到首尾停止。多行记录以 `↵` 预览，应用时保留换行。已有候选列表优先。选中文本、中文组合输入或按住修饰键时不会打开历史。
- 历史筛选：列表打开后，在输入框末尾追加文字，实时检索所有包含该文字的记录，忽略大小写。例如草稿为 `@1 abc`，按 `↑` 再输入 `x`，只用 `x` 检索全部历史。编辑原草稿中间的文字不会触发检索。删空检索词或将光标移到检索起点之前，会恢复全部历史。`Esc` 关闭列表并保留当前输入。`Enter` 或双击应用选中记录，保留原草稿已选的 `@名称`，不发送命令。`Ctrl+Z` 可一次撤销回填。
- Clink 历史补全：安装 Clink 后读取本地主历史与会话历史，按最近使用的前缀匹配显示行尾灰字；`→` / `End` 接受整条提示，`Ctrl+→` 接受下一个词。`Tab` 展开候选，`↑` / `↓` 选择后按 `Enter` 或 `Tab` 回填（保留 `@名称`）。候选列表打开时 `Enter` 只回填，列表关闭后 `Enter` 发送已输入内容；只有灰字时直接发送当前输入。`Esc` 隐藏提示。灰字不进入正文，候选不抢焦点；选中文本、光标位于行中、多行编辑及中文组合输入时暂停提示。
- 本地路径补全：无需 Clink，也无需路径曾出现在历史中。输入 `cd D:\work\` 后按 `Tab` 可选择其子目录；目录回填追加 `\`，再次 `Tab` 继续进入下一级。支持 `cd`、`cd /d`、`chdir`、`pushd`，以及其他命令中明确带路径形式的末尾参数；目录优先、随后列出文件。路径候选优先于历史候选；中文、空格路径自动加引号，目录回填后光标留在结束引号前。相对路径依据 `@名称` 对应浮窗当前标签页的工作目录解析；仅有一个浮窗时使用默认目标，多浮窗未指定目标时只补全绝对路径。支持 `%变量%\`、`~\` 和完整 UNC 共享路径；暂不解析复合命令、盘符相对路径（如 `D:foo`）和 UNC 服务器/共享名称。目录在后台枚举，缓存 1.5 秒，最多展示 80 条，扫描超过 3 秒自动取消。
- 路径历史复用：安装 Clink 时，路径命令成功发送到终端后，通过 Clink 自带的 `history add` 写入当前 profile 的历史，去除 `@名称`，下次启动可继续匹配复用。仅浏览或回填候选、发送失败时不写入；“成功发送”表示输入已交给终端，不代表命令执行成功。
- 多行输入：总控台采用卡片式输入框，`Shift+Enter` 换行、`Enter` 发送；内容随行数自动增高（最多 `BarMaxLines` 行，超出后在框内滚动），浮窗与 `@` 列表会跟随输入框高度自动避让。
- 全局状态灯：输入框右侧圆点按 失败 > 等待确认 > 执行中 > 未查看完成 汇总当前终端组状态（集成模式覆盖整组，分离模式仅当前桌面组），多行输入时保持在首行右侧；悬停显示各状态数量说明，点击打开 `@` 候选列表并定位最高优先级状态对应的终端，完成结果在对应终端被实际查看后清除。
- 重命名：`Ctrl+P` 面板底部「重命名当前浮窗」可修改浮窗名称，仅支持字母和中文（不允许数字，跨桌面查重且不区分大小写，隐藏终端仍占用名称）；新建浮窗仍默认使用数字序号，避免与自定义名称冲突。名称显示在总控的 `@` 候选中，重命名同步更新当前命令目标。

### Ctrl+P 工具面板

菜单采用 360px 宽的浅灰扁平列表，随实际工具数量调整高度。整行可点击，方向键选中与鼠标悬停以柔和灰底区分。勾选表示工具绑定，独立的小圆点和文字显示各工具的任务状态。底部保留重命名与操作提示。面板使用统一绘制，无原生按钮焦点框，仅内容或交互状态变化时重绘，支持 DPI 缩放。

浮窗的应用窗口标题默认显示为 `Terminal(编号)`（系统控制台为 `命令提示符(编号)`）；重命名后直接显示自定义名称，再次重命名同步更新。右下角角标显示相同的编号或名称，通过 Windows 窗口事件跟随鼠标拖动、键盘移动及缩放，隐藏标题栏时同样生效，不使用定时轮询定位，不接收鼠标点击。仅修改应用窗口标题，标签页名称及切换标识保持不变。终端覆盖窗口标题时通过标题变化事件恢复，不使用周期性重绘。

- 面板首项为「命令提示符 (cmd)」，其后按 `PATH` 检测结果列出 `claude`、`codex`、`opencode`、`pi`。
- 面板只操作当前激活浮窗内的标签页：
  - 每个工具与该浮窗内的一个标签页一对一绑定，可以同时运行多个工具，面板中以 ✓ 标识正在运行的工具。
  - 选择未绑定的工具时，直接在 Windows Terminal 中新建标签页执行命令（如 `wt -w 0 new-tab --title "Claude Code #2" -d "D:\work" cmd.exe /k claude`），默认工作目录取当前浮窗内首个命令提示符标签页的当前目录，不经过「先开命令行再输入命令」。
  - 每个绑定标签页带有唯一标题，切换时在窗口内按标题循环定位，手动 `Ctrl+T` 新建的标签页不会影响匹配。
  - 选择已勾选的工具时直接切换到对应标签页，不重复执行命令。
  - 选择 cmd 时切换到默认命令提示符标签页。
- 当工具进程退出、标签页回到命令提示符后，会自动取消勾选；再次选择该工具会关闭原来的提示符标签页并重新直接执行命令。
- 手动关闭的标签页会从绑定中自动移除。
- 面板底部提供「重命名当前浮窗」：新名称仅支持字母和中文，不能包含数字且不能与已有浮窗重名；新建浮窗仍沿用数字序号。
- 面板会贴近当前浮窗显示并限制在显示器工作区内；点击面板外区域或切换到其他窗口时自动关闭面板并隐藏浮窗。

### 多标签页任务状态

从 `Ctrl+P` 新开工具标签页，提交任务后再次按 `Ctrl+P` 查看各工具行。总控右侧的状态灯按失败、等待确认、执行中、已完成的顺序显示最高优先级，悬停查看各状态数量。点击状态灯或输入 `@`，每个浮窗右侧并排显示工具名称、状态图标和文字，例如 `Claude 已完成` 与 `Codex 执行中`。空闲工具不占位置。

同一浮窗的 Claude Code 和 Codex 都在后台完成时，总控显示 2 个已完成。聚焦命令提示符时保留两个标记。切到 Claude Code 后只清除它的标记，再切到 Codex 才清除另一个。任务完成时对应标签页已在前台则视为已查看。Windows Terminal 的工具标签页使用固定标题，自动切换时经过的其他页不会被标为已读。

总控台、工具菜单和角标使用独立窗口。状态刷新遇到未读完成任务时，通过后台进程确认当前标签页。读取超时或焦点已切走时保留完成标记，稍后重试。编译版已内嵌读取脚本。

仅通过工具面板新启动的会话会自动接入。普通 cmd 手动启动的工具不会加载这些配置。每个标签页通过 `DT_TAB` 独立上报，`%APPDATA%\DialogTerminal\state\<DT_TAB>.state` 只保存状态词。总控可见且有任务状态时，约每两秒同步一次终端进程，清除已退出工具的残留状态。

钩子源码随项目保存在 `src\ToolHook.ahk` 和 `src\ToolEvents.mjs` 中。启动时自动安装到当前用户环境，每次通过 `Ctrl+P` 启动工具时检查并补齐需要的运行文件。若目录不可写，工具仍按原命令启动，该会话没有状态通知。

#### Claude Code 与 Codex

- 编译版直接运行 EXE 内嵌的 `*TOOLHOOK`，命令中包含当前 `DialogTerminal.exe` 的完整路径和本机状态目录。源码版使用当前 AutoHotkey 解释器运行自动复制到 `%APPDATA%\DialogTerminal\ToolHook.ahk` 的脚本。
- Claude Code 通过 `--settings` 加载本机生成的 `%APPDATA%\DialogTerminal\claude-hooks.json`。用 `command` 和 `args` 分开传递程序与参数，避免 Git Bash 改写 `/script`。
- **首次启用 Codex** 时在新开的 Codex 中输入 `/hooks`，核对并信任下表中指向上述 EXE 或脚本的七个会话钩子。换电脑、移动 EXE 或切换版本后可能需要重新审阅。未信任、禁用 hooks 或组织策略限制都会影响上报。参见 [Codex Hooks](https://developers.openai.com/codex/hooks/)。
- 本地 Codex 使用 `--no-daemon` 让每个标签页独立继承 `DT_TAB`，通过 `-c hooks.<事件>=…` 注入当前会话配置，保留已有 `notify`。DialogTerminal 不写入 Codex 全局配置。

| Codex 事件 | 显示 |
| --- | --- |
| `UserPromptSubmit`、`PreModelRequest` | 执行中，包括重试 |
| `PermissionRequest` | 等待确认，审批后到下一次模型请求或结束事件才更新 |
| `PostModelRequest` 返回 `failed` | 本次请求失败，自动重试时可短暂显示失败 |
| `Stop` | 已完成 |
| `Interrupt`、请求取消、`SessionEnd` | 空闲 |

已验证 Codex CLI 0.180.0。远程、云端及帮助中没有 `--no-daemon` 的客户端按原命令启动，不注入状态配置。Windows 下同步启动 hook 有额外耗时，长任务会随模型请求次数累积。

#### Pi 与 OpenCode

两者使用各自的运行环境加载 `%APPDATA%\DialogTerminal\ToolEvents.mjs`，无需手工安装插件或修改全局配置。

- **Pi 1.11.0** 通过 `--extension` 加载扩展。`agent_start` 标记执行，扩展的阻塞式交互提示显示等待确认。自动重试、压缩和排队消息处理完毕后，`agent_settled` 结合最后一条助手消息判断完成、失败或中断。旧版本需要支持该事件。参见 [Pi 扩展文档](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/extensions.md)。
- **OpenCode 1.19.6** 使用 [V1 事件插件](https://opencode.ai/v1/docs/plugins/)跟踪执行、重试、权限审批和提问。按会话 ID 区分主会话与子会话，失败或取消后的空闲事件不会覆盖结果。
- OpenCode 优先在该标签页设置 `OPENCODE_CONFIG`。若已有自定义配置文件，则改用 `OPENCODE_CONFIG_DIR`，OpenCode 可能在专用目录初始化插件依赖。两个变量均已设置时保留原值，不自动接入。远程 `attach`、`--pure`、`serve` 和 `web` 也不注入插件。参见 [OpenCode 配置](https://opencode.ai/v1/docs/config/)。

### 设置

托盘右键菜单 →「设置」打开独立设置窗口，采用浅灰背景、侧栏导航与白色配置列表，包含四个页面：

- **终端命令**：为 `Ctrl+P` 中的每个 TUI 工具追加启动命令或参数（例如 `--dangerously-skip-permissions`）。追加内容会拼接在工具命令之后（如 `claude --dangerously-skip-permissions`），留空使用默认命令；保存后对新启动的标签页生效，已运行的终端不受影响。
- **快捷键**：修改全局、浮窗显示时、浮窗激活时的全部快捷键。输入格式如 `Ctrl+Alt+A`、`Ctrl+滚轮`、`Alt+Shift+方向键`、`Ctrl+Alt+Shift+方向键`，须包含 `Ctrl`/`Alt`/`Shift`/`Win` 至少一个修饰键；不同功能不可使用相同快捷键。每行「默认」按钮可恢复该项默认值，保存后立即重新注册并生效，托盘菜单提示与使用说明同步更新。
- **Dock 运行方式**：选择「集成模式」让终端与总控台整组跟随当前桌面，或选择「分离模式」按桌面独立管理，保存后立即生效。
- **设置**：可勾选「使用 Windows 命令行」强制新浮窗走 cmd.exe 分支，或填写 Windows Terminal 路径（目录或 `wt.exe` 完整路径，留空自动检测），设置了有效路径时优先使用该路径下的 `wt.exe`。

终端参数输入时显示完整命令预览，底部提示尚未保存的修改；快捷键校验失败时直接显示原因并聚焦对应输入框。「取消」、`Esc` 和关闭窗口均不保存修改。界面背景使用 SVG 源图及其 PNG 导出，不需要 WebView 或额外运行时。

设置保存在 `%APPDATA%\DialogTerminal\settings.ini`（快捷键位于 `[Hotkey]` 节，使用 AutoHotkey 写法如 `^!a`；Dock运行方式位于 `[Window]` 节的 `BarAllDesktops`，`1` 为分离模式，`0` 为集成模式，默认 `0`；命令行开关位于 `[Window]` 节的 `UseWindowsCmd`，Windows Terminal 路径位于 `[Window]` 节的 `WtPath`）。

### 终端细节

- 启动命令为 `cmd.exe /k ...`；系统存在 Clink 时省略 `/d`，由 cmd 的 AutoRun 自动加载 Clink。
- 关闭标签页的按键读取 Windows Terminal `settings.json` 中的 `Terminal.ClosePane` / `Terminal.CloseTab` 配置（未找到时回退为 `Ctrl+Shift+W`）。

## 配置

主要参数集中在 `src/Config.ahk`：

| 配置项 | 默认值 | 说明 |
|---|---|---|
| `Name` | `DialogTerminal` | 程序名，用于窗口标题、开机启动键名等 |
| `DefaultSize` | `540` | 浮窗默认边长（逻辑像素，按 DPI 缩放） |
| `MinWidth` / `MinHeight` | `200` / `140` | 缩放下限 |
| `GridGap` | `8` | 浮窗间距 |
| `LayoutConfirmMs` | `2000` | 连续按 `Ctrl+Alt+M` 打开排布选择框的时间窗口（毫秒） |
| `WatchInterval` | `50` | 普通监听定时器周期（毫秒） |
| `FocusGraceMs` | `1500` | 新浮窗/恢复显示后的焦点宽限时间 |
| `ScrollbarWidth` / `ScrollbarGap` | `17` / `6` | 滚动条宽度与预留间距 |
| `BarWidth` / `BarHeight` | `600` / `60` | 任务栏总控台的宽度与最小高度（逻辑像素） |
| `BarMaxLines` | `6` | 总控台输入框随内容增高的最大行数 |
| `BarGap` / `BarColor` | `8` / `F4F4F6` | 总控台与工作区底部的间距、卡片背景色 |
| `BarInputColor` / `BarSelection` | `F7F7F9` / `E6E6EB` | 输入区背景色与候选选中行背景色 |
| `BarText` / `BarMuted` / `BarAccent` | `34343B` / `92929C` / `6757D5` | 总控台文字、占位符/提示与强调色 |
| `BarFocusColor` | `C6BFE8` | 总控台聚焦高亮色 |
| `TrayTip` | `DialogTerminal 终端浮窗` | 托盘提示文字 |
| `StartupKey` | `DialogTerminal` | 开机启动注册表值名 |

工具列表在 `src/Tools.ahk` 的 `Tools.Catalog` 中维护，格式为 `["显示名称", "命令"]`。新增工具只需添加一项，例如：

```ahk
["MyTool", "mytool"]
```

## 项目结构

```
DialogTerminal/
├── DialogTerminal.ahk        # 入口：加载模块、初始化应用、注册固定快捷键
├── src/
│   ├── Config.ahk            # 全局配置常量
│   ├── Win32.ahk             # Win32 API 封装（前台窗口、光标、显示器、窗口操作）
│   ├── TabTitle.ahk          # 独立进程读取 Windows Terminal 活动标签页
│   ├── Proc.ahk              # 进程快照与查询
│   ├── HostEnv.ahk           # 环境清理、PATH 工具检测、Clink / WT 路径、关闭标签按键解析
│   ├── Tools.ahk             # TUI 工具目录与可用工具筛选
│   ├── Settings.ahk          # 工具追加命令与快捷键的读取、校验与保存
│   ├── SettingsDialog.ahk    # 设置窗口 GUI（终端命令 / 快捷键 / Dock运行方式）
│   ├── DesktopManager.ahk    # Dock 运行方式、虚拟桌面分组与快捷键路由
│   ├── Terminals.ahk         # 终端启动、标签页生命周期、工具绑定与同步
│   ├── ToolState.ahk         # 状态配置、工具行与总控汇总
│   ├── ToolHook.ahk          # 独立的 Claude Code / Codex 事件接收脚本
│   ├── ToolEvents.mjs        # Pi 扩展与 OpenCode 事件插件
│   ├── Layout.ahk            # 纯几何计算：矩形拼排、自由空块切分与浮窗坐标
│   ├── ScrollPanel.ahk       # 原生垂直滚动条窗口与滚动消息处理
│   ├── CommandBar.ahk        # 任务栏上方总控台输入框与命令路由
│   ├── ToolMenu.ahk          # Ctrl+P 工具面板 GUI
│   ├── Tray.ahk              # 托盘菜单、开机启动、使用说明
│   └── DialogTerminal.ahk    # 核心控制器：浮窗管理、显示/隐藏、切换、缩放、监听
├── assets/
│   └── icons/                # 应用 Logo 与托盘图标（SVG / ICO）
├── .gitignore
└── README.md
```

模块划分原则：

- `Layout`、`HostEnv`、`Proc`、`Win32` 等为无状态或纯工具模块，便于单测与复用。
- `Terminals` 负责终端与标签页领域逻辑；`ToolMenu`、`ScrollPanel`、`Tray` 各自封装 UI 与状态，通过回调与控制器解耦。
- `DialogTerminal` 只做编排：维护浮窗列表、定时监听、协调布局/菜单/滚动条。

## 开发与验证

### 语法检查

```powershell
& 'D:\Program Files\AutoHotkey\v2\AutoHotkey64.exe' /Validate '.\DialogTerminal.ahk'
```

### 运行时验证

脚本会创建真实的 Windows Terminal 测试浮窗。改动后需要运行 `DialogTerminal.ahk` 并在桌面上实际验证：

- 显示/隐藏与失焦自动隐藏、重新唤起后聚焦上次激活的浮窗
- 多浮窗排布、`Ctrl+方向键` 切换、缩放、滚动条与滚轮
- `Ctrl+P` 面板：打开/关闭、数字键选择、工具标签页启动与退出回退

临时测试脚本请放在仓库外部，不提交到版本库。

### 编译 EXE

```powershell
& 'D:\Program Files\AutoHotkey\Compiler\Ahk2Exe.exe' /in '.\DialogTerminal.ahk' /out '.\dist\DialogTerminal.exe' /base 'D:\Program Files\AutoHotkey\v2\AutoHotkey64.exe' /compress 0 /silent verbose
```

脚本顶部的 `;@Ahk2Exe-SetMainIcon` 会使用 `assets\icons\dialog-terminal.ico` 作为 EXE 图标；托盘图标 `assets\icons\tray.ico` 会自动打包并在运行时释放到 `%APPDATA%\DialogTerminal\tray.ico`。

请在项目根目录用上述 64 位 EXE 作为编译基底。编译器会将 Claude Code 和 Codex 共用的 `TOOLHOOK` 脚本资源及 Pi 和 OpenCode 共用的 `ToolEvents.mjs` 一起打包。更新源码后需要重新编译再分发。

### 代码约定

- 主程序使用 AutoHotkey v2.0 和标准库。Pi 与 OpenCode 的扩展只用 CLI 自带运行环境的标准模块。
- 类名与文件名保持一致；公开方法保持语义清晰，UI 状态封装在对应模块内。
- 纯计算逻辑优先放入无副作用函数（如 `Layout.Pack`、`Layout.PackFree`、`Layout.Compute`），便于回归验证。
- 提交信息保持简短明确，说明改动目的与影响范围。

## 已知限制

- 多标签页与 `Ctrl+P` 工具绑定依赖 Windows Terminal；回退到 conhost 时只支持单终端浮窗，无法新建标签页。
- 仅实现垂直滚动；单行浮窗总宽度超出屏幕时无法横向滚动（当前列数已按屏幕宽度限制，通常不会触发）。
- 仅在 Windows 10/11 与 AutoHotkey v2.0 64 位环境下测试。

## Roadmap

- 自定义工具列表（不依赖默认扫描目录）
- 多显示器下的布局优化与横向滚动
- 更细粒度的工具状态显示（运行中 / 已退出 / 未安装）
- 发布编译版 `DialogTerminal.exe` 与 GitHub Releases 自动构建

## 许可证

本项目采用 [GNU General Public License v2.0 or later](LICENSE)（`GPL-2.0-or-later`）授权，完整条款见根目录 [LICENSE](LICENSE)。

通过 Ahk2Exe 编译发布的 `DialogTerminal.exe` 内嵌 AutoHotkey v2 解释器（同样以 GPL-2.0-or-later 授权），整体按 GPL-2.0-or-later 分发。每个 Release 同时提供对应版本的完整源码、本许可证及 AutoHotkey 解释器源码获取方式（<https://github.com/AutoHotkey/AutoHotkey>）。
