<p align="center">
  <img src="assets/banner.png" width="100%" alt="CapsLock2 — 以 CapsLock 为核心的全能效率工具">
</p>

<p align="center">
  <a href="https://github.com/matrix1001/Capslock2/releases/latest"><b>下载最新版</b></a>
  · <a href="#quickstart">30 秒上手</a>
  · <a href="#overview">功能总览</a>
  · <a href="#shortcuts">Caps 键层</a>
  · <a href="#launcher">启动器</a>
  · <a href="#screenshot">截图与 OCR</a>
  · <a href="#ai">AI</a>
  · <a href="docs/guide.md">使用指南</a>
  · <a href="FAQ.md">FAQ</a>
  · <a href="README-EN.md">English</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/AutoHotkey-v2.0.33%2B-blue" alt="AutoHotkey v2.0.33+">
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4" alt="Windows 10/11">
  <img src="https://img.shields.io/badge/License-MIT-green" alt="MIT License">
  <a href="https://github.com/matrix1001/Capslock2/actions/workflows/tests.yml"><img src="https://github.com/matrix1001/Capslock2/actions/workflows/tests.yml/badge.svg" alt="tests"></a>
</p>

---

## 以 CapsLock 为核心的全能效率工具

Capslock2 是一个以 CapsLock 为入口的 Windows 效率工具：把快捷键与窗口操作、搜索启动、AI 对话、截图与 OCR 放进同一套键盘流程。

<a id="quickstart"></a>
## 30 秒上手

1. 从 [Releases](https://github.com/matrix1001/Capslock2/releases/latest) 下载 `Capslock2-*.exe`，双击运行（**不需要安装 AutoHotkey**）。
2. 托盘出现黄色闪电图标即可使用。

> 脚本版：下载 `Capslock2-*.zip`，安装 [AutoHotkey v2.0.33+](https://www.autohotkey.com/) 后双击 `capslock2.ahk`。需要修改 `lib/user.ahk`、源码或使用脚本变更监控时选它。

先试这几招：

- 按住 Caps，按 `h/j/k/l`：光标 ← ↓ ↑ →
- 按住 Caps 约 0.3 秒：HUD 显示当前层的全部键位；按 `Caps+/` 打开键位速查
- 按住 Caps，按 `Alt+1` 绑定当前窗口；之后再按住 Caps 按 `1` 跳回（`2..5` 同理；绑定只在本次运行有效）
- 选中文本，按 `Caps+t`：翻译
- 按 `Caps+x`：开始截图
- 按 `Caps+Space`：启动器，搜索应用、窗口、文件、命令；输入问题后按 `Ctrl+Enter` 问 AI

配置 AI 后还可以：选中文本按 `Caps+S` 打开 AI 动作菜单。想直接看截图能做什么，见[截图与 OCR](#screenshot)。

`Settings.ini` 会自动生成，带合理默认值；仓库里的 `Settings.ini.example` 是同一份默认配置。首次运行会出现一次上手引导（包含 Caps 层模型），检测 PowerToys Keyboard Manager / CapsLockX / Scancode Map 等常见冲突，并询问是否随 Windows 启动。

> 想从源码运行？`git clone https://github.com/matrix1001/Capslock2`，双击 `capslock2.ahk` 即可。遇到问题先看 [FAQ.md](FAQ.md)。

<a id="overview"></a>
## 功能总览

| 分类 | 从哪里进入 | 主要能力 |
|---|---|---|
| **Caps 键层** | 按住 Caps 显示 HUD；双击 Caps 锁定，或 `Caps+Alt` / `Caps+Win` | 完整键位 HUD、`Caps+/` 键位速查；光标与翻页、快速窗口、同应用切换、置顶/关闭、翻译 |
| **启动器** | `Caps+Space` | 应用、窗口、命令、文件、文本片段和剪贴板历史搜索；计算、换算、显式网页搜索；直接问 AI |
| **AI** | `Caps+S`、启动器 `Ctrl+Enter`、截图工具条 `AI`、OCR 结果卡 `问 AI` | 文字动作、同窗对话、流式回答、Markdown、联网搜索、写回原窗口、截图与 OCR 文本问答 |
| **截图与 OCR** | `Caps+x`、托盘 **截图...** | 框选、窗口吸附、放大镜、标注、复制、保存、贴图、本机 OCR（可选云端）、AI 问图 |
| **设置与扩展** | 设置窗口、托盘、`Settings.ini` | 图形化改键与冲突校验、主题与语言、导入/导出、配置对比、Python、`lib/user.ahk`、后台托管 |

与多数 AHK 键位脚本不同，Capslock2 **没有硬编码键位**：`Settings.ini` 一行就是一条绑定；带左侧分类导航、深浅主题的设置编辑器可管理键位、启动器内容、AI 动作和配置对比，不用翻代码。

<a id="shortcuts"></a>
## Caps 键层：光标、窗口与翻译

`Caps` 不只是组合键：按住进入层，松开判定短按，双击进入锁定态（`Esc` 或再按一次 Caps 解锁；锁定后按住 Caps 再松开、期间没按其他键也会解锁）。`Caps` / `Caps+Alt` / `Caps+Win` 三层快捷键都在 `[Keymap]` 中定义，全部可改。

> Win 层默认没有绑定：`Caps+Win` 会进入 `WIN` 层并显示“该层暂无绑定”；需要在 **设置 → 键位** 或 `[Keymap]` 里添加 `win_*` 条目才会执行动作（例如 `win_e=Send({Blind}#{e})`）。

按住 Caps 约 0.3 秒（250ms）后，当前活动窗口所在显示器的任务栏上方会出现 **Caps 状态条（HUD）**：显示 `BASE / ALT / WIN`、是否锁定、当前应用专用覆盖，以及当前层全部已生效的键位和简短说明；列表自动换行并显示“共 N 项”，`Window(...)` 直接显示目标应用或条目名。轻按不会闪现；双击锁定先从完整提示条收缩为持续可见的小徽标（如 `Caps · BASE · 已锁定`），解锁或暂停后消失。HUD 不抢焦点、点击穿透、也不出现在 Alt+Tab；打开设置、截图、键位速查，或进入全屏/暂停时隐藏。可在 **设置 → 基础 → 显示 Caps 状态提示** 或托盘 **更多 → 选项 → 显示 Caps 状态提示** 关闭（对应 `[Basic] ShowCapsHud`）；托盘 tooltip 会随 Caps 状态实时更新。HUD 可见时按到当前层未绑定的键，会短暂显示“当前层未绑定：X”，不依赖消息级别里的 Info toast。

<p align="center"><img src="assets/caps-hud-zh.png" width="70%" alt="Caps 状态条 HUD：按住 Caps 显示当前层全部键位和共 29 项"></p>
<p align="center"><sub>Caps 状态条（HUD）：当前层全部键位，自动换行；按 <code>Caps+/</code> 可随时打开完整速查。</sub></p>

按 `Caps+/` 可打开键位速查，也可从托盘 **键位速查...**、**设置 → 键位 → 键位速查** 或启动器命令打开。窗口顶部说明怎样按住 Caps、进入 Alt/Win 层、锁定/解锁以及“未绑定键不会传给应用”；列表按当前应用实际生效的 BASE/ALT/WIN 层分组，显示按键、说明、空层占位、应用专用覆盖和无效绑定。可搜索、复制当前列表；选中一行后 **在设置中编辑** 会打开对应配置层并直接进入该键的编辑对话框；从设置页打开时沿用进入设置前的前台应用。新配置默认带 `slash=KeyHelp`；旧配置可在升级提示中采纳（只在 `slash` 未占用时推荐），或自行添加 `slash=KeyHelp`。

<p align="center"><img src="assets/key-help-zh.png" width="70%" alt="Caps+/ 键位速查窗口：层模型图例、按键列表、空层占位和设置编辑按钮"></p>
<p align="center"><sub>键位速查：搜索、复制，选中一行可直接跳到设置编辑。</sub></p>

<p align="center"><sub>以下为功能示意动画（非录屏）。</sub></p>

<p align="center">
  <a href="assets/gifs/cursor-zh.gif"><img src="assets/gifs/cursor-zh.gif" width="48%" alt="Caps + h/j/k/l 移动光标"></a>
  <a href="assets/gifs/window-quick-zh.gif"><img src="assets/gifs/window-quick-zh.gif" width="48%" alt="Caps+Alt+1 绑定当前窗口，切走后 Caps+1 跳回"></a>
</p>
<p align="center"><sub>光标导航 · 快速窗口（绑定 / 跳回）</sub></p>
<p align="center">
  <a href="assets/gifs/named-window-zh.gif"><img src="assets/gifs/named-window-zh.gif" width="48%" alt="示例 a=Window(Edge)：Caps+a 启动、最小化并切回 Edge"></a>
  <a href="assets/gifs/translate-zh.gif"><img src="assets/gifs/translate-zh.gif" width="48%" alt="Caps+t 翻译选中的英文文本"></a>
</p>
<p align="center"><sub>命名窗口（示例 Caps+a） · 翻译</sub></p>
<p align="center">
  <a href="assets/gifs/double-tap-zh.gif"><img src="assets/gifs/double-tap-zh.gif" width="48%" alt="双击 Caps 锁定，然后不按住 Caps 直接移动光标，Esc 解锁"></a>
  <a href="assets/gifs/managed-zh.gif"><img src="assets/gifs/managed-zh.gif" width="48%" alt="后台托管面板启动、停止条目"></a>
</p>
<p align="center"><sub>双击 Caps 锁定 · 后台托管</sub></p>

> 命名窗口 GIF 使用示例绑定 `a=Window(Edge)`；`Caps+a` 不是默认键位。默认是 `Caps+Alt+1..5` 绑定、`Caps+1..5` 切换（见[指南的命名窗口](docs/guide.md#named-windows)）。

| 想做什么 | 默认按键 |
|---|---|
| 查看当前层全部键位 | 按住 `Caps` 约 0.3 秒 |
| 打开键位速查 | `Caps+/` |
| 截图 | `Caps` + `x` |
| 移动光标 | `Caps` + `h/j/k/l`（`i`/`o` Home/End，`u`/`p` 翻页） |
| 绑定当前窗口 | `Caps` + `Alt` + `1..5` |
| 切回快速窗口 | `Caps` + `1..5` |
| 同应用窗口切换 | `Caps` + `Tab` |
| 窗口置顶 / 关闭当前窗口 | `Caps`+`Alt`+`Space` / `Caps`+`g` |
| 翻译选中文本 | `Caps` + `t` |
| 打开启动器 | `Caps` + `Space` |
| AI 动作 | `Caps` + `s`（启用 AI 后） |

完整默认键位和自定义函数见[使用指南](docs/guide.md)。

<a id="launcher"></a>
## Caps+Space 启动器

<p align="center">
  <a href="assets/gifs/caps-space-launcher-zh.gif"><img src="assets/gifs/caps-space-launcher-zh.gif" width="70%" alt="Caps+Space 启动器：输入 e → ed → edge，候选收窄到 Microsoft Edge，出现 Enter 键帽"></a>
</p>
<p align="center"><sub>输入 <code>e</code> → <code>ed</code> → <code>edge</code>，候选收窄到 Microsoft Edge，按 <code>Enter</code> 启动。</sub></p>

输入应用名、快捷方式名、exe 名或显式别名即可，例如 `edge`、`notepad` 或 `记事本`。只有内置中文命令和预置 AI 动作带有拼音首字母别名（如 `sz` 找设置）；应用和文件名搜索不做任意中文转拼音。正在运行的应用会切回已有窗口；`Ctrl+K` 可以**打开新窗口**、**固定到首页**或调整固定项顺序，`PalettePin(1)`… 可直接执行当前固定项。`↑`/`↓` 或 `PageUp`/`PageDown` 选择，`Enter` 执行，`Esc` 关闭。

| Caps+Space 还能 | 输入例子 | Enter 后 |
|---|---|---|
| **文件搜索** | `report`、`ext:pdf,docx report`、`in:Downloads` | 打开文件/文件夹；`Ctrl+K` 打开所在位置或复制路径 |
| **计算** | `2+3*4`、`sqrt(2)` | 结果在顶部，Enter 复制 |
| **换算** | `10 km to mi`、`30 c to f`、`1234.56` | 单位换算或人民币大写 |
| **网页搜索** | `g 关键词`；还有 `b`、`bd`、`gh` | 用浏览器搜索；只有显式前缀才联网 |
| **文本片段** | 片段名称或别名 | 粘贴展开后的文本，支持日期时间和 `{{clipboard}}` |
| **剪贴板历史** | 直接搜内容，或 `剪贴板`、`clipboard`、`cb` | Enter 放回剪贴板；`Ctrl+K` 可收藏、粘贴或删除 |
| **自定义命令** | 命令名称 | 启动程序；参数支持日期时间和 `{{clipboard}}` |
| **窗口和命令** | 窗口标题、`设置`、`重载脚本`、`键位速查`、当前键位等 | 切换窗口或执行命令 |

文件搜索默认开启：后台索引**桌面、文档和下载**中的文件名与所在路径，不读取文件内容；`ext:` 和 `in:` 过滤可以组合使用。可在 **设置 → 启动器 → 文件搜索** 中修改目录、排除项或关闭；文本片段、自定义命令和剪贴板历史也在 **设置 → 启动器** 管理。完整搜索范围、配置和 `Ctrl+K` 动作见[使用指南](docs/guide.md)。启动器也能直接发起 AI 对话，见 [AI](#ai)。

<p align="center">
  <a href="assets/gifs/launcher-tools-zh.gif"><img src="assets/gifs/launcher-tools-zh.gif" width="70%" alt="Caps+Space 本地小工具：同一个输入框依次计算 2+3*4、换算 10 km to mi 与 30 c to f"></a>
</p>
<p align="center"><sub>同一个输入框：计算与单位换算；更多本地工具见上表。</sub></p>

<a id="screenshot"></a>
## 截图与 OCR：从框选到问 AI

默认按 `Caps+x` 开始截图，也可从托盘菜单的 **截图...** 进入。进入后会冻结鼠标所在显示器供框选：拖动时显示像素放大镜、坐标和颜色提示，按 `Tab` 可吸附光标下的窗口边界，方向键微调选区，拖动边角调整大小。

选择区域后，工具条提供 **复制 / 保存 / 标注 / OCR (O) / AI (A) / 贴图 / 取消**；OCR 和 AI 也可直接按 `O` / `A`。`Esc` 退出截图。

- **标注**：矩形、箭头、文字或模糊，可撤销并回到选区；有标注后选区锁定。没有标注时 `Backspace` 可清除当前选区。
- **复制 / 保存 / 贴图**：复制或另存 PNG（默认写入“图片”文件夹）；贴图会把选区变成置顶小窗，可拖动、滚轮缩放、右键关闭，可同时保留多张。
- **OCR**：默认只在本机使用 Windows OCR，不上传截图；可在 **设置 → 翻译 → 截图 OCR** 里独立选择本机识别语言。只有显式切到 **DeepSeek 云端 OCR**（需要官方端点和 `[AI] ApiKey`）才会联网；云端失败或超时会回退本机并在结果卡标明来源。识别结果出现在可编辑结果卡中，不会自动复制或退出截图；可查看原图、修改文字、复制全文或复制所选，或点 **问 AI** 继续提问。
- **AI**：点工具条 `AI` 会把当前选区的合成图（含标注）作为图片上下文打开现有 AI 对话窗，**不会自动发送**；输入问题并发送后，图片才随第一条提问上传。关闭对话后回到截图工具条。
- **问 AI（OCR 结果卡）**：只把当前编辑后的 OCR 文本作为上下文发送，不附原图。

<p align="center">
  <a href="assets/gifs/screenshot-annotate-zh.gif"><img src="assets/gifs/screenshot-annotate-zh.gif" width="48%" alt="截图框选本周完成度图表，点标注后用箭头指向最高柱，工具条按钮等宽排列"></a>
  <a href="assets/gifs/screenshot-ocr-zh.gif"><img src="assets/gifs/screenshot-ocr-zh.gif" width="48%" alt="截图框选一段文字后点 OCR，右侧出现可编辑的 OCR 识别结果卡"></a>
</p>
<p align="center"><sub><b>标注</b>：框选 → 箭头 → 完成　·　<b>OCR</b>：识别 → 编辑 → 复制或问 AI</sub></p>

<p align="center">
  <a href="assets/gifs/screenshot-ai-zh.gif"><img src="assets/gifs/screenshot-ai-zh.gif" width="70%" alt="截图框选图表后点 AI，对话窗显示已附加截图并回答图表所示趋势"></a>
</p>
<p align="center"><sub>截图 AI：当前选区图作为上下文进入同一个对话窗，发送时才上传。</sub></p>

OCR 结果卡打开时会暂停普通截图快捷键；除了 `Esc` 返回选区，还可用 `Ctrl+Shift+C` 复制全文、`Ctrl+Enter` 问 AI（文本框中 `Ctrl+C` 仍复制所选）。这些快捷键会显示在结果卡底部。截图会话、选区和标注会保留到你明确退出。截图来源的 AI 对话不显示“粘贴到原窗口”，流式回答、多轮追问、重新生成和复制沿用现有 AI 对话窗。完整操作见[使用指南](docs/guide.md)。

<a id="ai"></a>
## AI：文字动作、对话与截图问答

AI 需要在 **设置 → AI** 中填入 API Key 并启用（默认关闭）。启用后，可以从四处使用 AI：对选中文字执行动作、在启动器里同窗问答、用截图工具条把当前画面作为图片上下文提问，或在 OCR 结果卡里把编辑后的文字交给 AI。

> 新默认不再绑定单独的 `Caps+B` 小助手；`Caps+S` 仍是 AI 动作菜单，小助手从启动器进入。旧配置已有的 `b=AiAssistant` 不会被自动删除，可在 **设置 → 键位** 中移除或保留。

<p align="center">
  <a href="assets/gifs/caps-s-ai-zh.gif"><img src="assets/gifs/caps-s-ai-zh.gif" width="48%" alt="Caps+S：选中一段发布计划长文，打开动作菜单并选择总结，在结果窗查看三条要点"></a>
  <a href="assets/gifs/caps-space-ai-zh.gif"><img src="assets/gifs/caps-space-ai-zh.gif" width="48%" alt="Caps+Space 输入 autohotkey 是什么，出现问 AI 候选行；Ctrl+Enter 后在同一个窗口展开回答"></a>
</p>
<p align="center"><sub><b>Caps+S</b>：选中文字 → 动作菜单 → 总结　·　<b>Caps+Space</b>：输入问题 → <code>Ctrl+Enter</code> → 同窗回答</sub></p>

- **Caps+S 文字动作**：在动作菜单里选翻译、解释、总结、润色等，或在底部输入一次性提示词。结果在独立结果窗打开，支持多轮追问、流式回答和 Markdown 渲染；动作和提示词可在 **设置 → AI** 配置。
- **写回原窗口**：回答完成后可按 `Ctrl+Shift+Enter`，或点击结果窗里的“粘贴到原窗口”，把最近一条最终回答的纯文本发回建立会话时的来源窗口；失败时退化为复制并保留结果窗。来自截图的 AI 会话不显示该操作。
- **同窗问答**：在启动器输入问题后按 `Ctrl+Enter`；没有本地结果时会出现默认模式与相反模式两条 AI 候选行（例如默认联网、另一条不联网）。搜索框和聊天输入是同一个原生 `Edit`，输入栏原地不动，聊天从同一窗口上方展开。
- **联网搜索**：使用官方 DeepSeek `deepseek-flash` 时默认联网，聊天标题行的“联网”按钮可临时切换当前对话；联网回答的来源列在回答下方，不进入复制文本。其他兼容端点不会收到联网工具字段。
- **截图问答**：截图工具条的 `AI` 会用当前选区合成图作图片上下文；OCR 结果卡的 `问 AI` 会用编辑后的 OCR 文本作纯文本上下文；两者都只在用户发送时请求，详见[截图与 OCR](#screenshot)。
- 输入栏始终只有 `Caps` 徽标和文字，没有发送、停止、关闭或清除按钮：`Enter` 发送、`Shift+Enter` 换行、`Esc` 取消或关闭。

<a id="extend"></a>
## 设置、改键与扩展

**设置窗口**采用左侧分类导航，包含：基础、键位、窗口、后台托管、翻译、AI、启动器、配置对比。

- **图形化配置**：支持按键捕获、冲突校验、导入/导出、重载与当前配置备份；保存前会先在草稿上做全量校验，失败或放弃不会污染运行中的配置（已有的 0 字节配置文件按只读处理，不会被默认值覆盖）。界面支持深色/浅色主题和中英文切换。
- **配置对比**：把当前已保存配置与随包的 `Settings.ini.example` 对比，按示例新增项、不同值和自己的自定义项分组；可选中单一项恢复为示例值，不会自动改其他配置。
- **应用级覆盖**：`[Keymap_<应用>]` 为单个程序定义不同绑定；`[Switch]` 保存命名窗口。命名窗口用名称启动、最小化或切回窗口。
- **脚本扩展**：`lib/user.ahk` 可写自定义函数；内置 Python 适配器；后台托管可管理进程、计划任务和服务。
- **系统集成**：托盘菜单提供暂停、重载、诊断、检查更新等入口，以及 **键位速查...**；首次运行有上手提示，版本升级会显示更新重点。

<p align="center">
  <a href="assets/gifs/config-compare-zh.gif"><img src="assets/gifs/config-compare-zh.gif" width="70%" alt="设置中的配置对比页：选中与示例不同的 Theme 项并确认，单项恢复为示例值，其他配置不变"></a>
</p>
<p align="center"><sub>配置对比：逐项查看与示例的差异，只恢复选中的一项。</sub></p>

完整配置参考和示例见[使用指南](docs/guide.md)。

<a id="changes"></a>
## 更新记录

**3.5.1（2026-12-24）** 新配置默认把 `x` 绑定到 `Screenshot`，按 `Caps+x` 开始截图。旧配置不会被自动改写；需要时可在 **设置 → 键位** 添加。首次引导和更新提示也补充了这一默认键。

**3.5.0（2026-12-24）** 让 Caps 层更容易被发现和使用：按住 Caps 显示当前层全部键位的 **Caps 状态条（HUD）**，按 `Caps+/` 打开键位速查。OCR 默认仅本机并可选云端与识别语言。设置保存改为事务式，剪贴板历史遵守 Windows 敏感剪贴板标记，AI 写回/片段/剪贴板粘贴增加来源校验。AI 小助手不再占用默认 `Caps+B`，改由启动器进入；同时修复长按 Caps 误切换 CapsLock、锁定层长按无法解锁和 `Caps+Win` 无法进入 WIN 层。完整变更见 [CHANGELOG.md](CHANGELOG.md)。

**3.4.0（2026-12-22）** 带来完整截图工作流（标注、贴图、OCR、截图 AI）、AI 回答写回来源窗口、配置对比页、一次性首次引导、升级重点、可选推荐键位和手动“检查更新”。完整变更见 [CHANGELOG.md](CHANGELOG.md)。

**3.3.0** 把 AI 小助手放进 Caps 启动器的同一窗口，统一搜索框、内嵌聊天和独立结果窗的扁平 `Caps` 输入栏；启动器新增应用搜索、文件搜索、剪贴板历史、文本片段和本地小工具，并带来浅色主题、自绘结果行、无发送按钮的输入栏、独立 EXE 发布包和质量修复。完整变更见 [CHANGELOG.md](CHANGELOG.md)。

> 升级自 3.5.0：现有 `Settings.ini` 不会自动添加 `x=Screenshot`；`x` 未被占用时可在 **设置 → 键位** 手动添加。

> 升级自 3.4.0：现有 `Settings.ini` 可直接使用。新默认的 `Caps+/` 不会静默写入旧配置；升级提示会在 `slash` 未占用时推荐添加。旧配置里的 `b=AiAssistant` 也不会自动删除。

> 升级自 3.2.0：现有 `Settings.ini` 可直接使用。若之前手动保存过启动器位置，可通过托盘的“恢复启动器居中”清除后使用新的居中默认位置。

## 安全与隐私

- **快捷键与取词**：Caps 层只在按住 Caps 或锁定态下生效；未绑定的键盘键会被拦截。标准 `Edit` 的取词不占用剪贴板，密码框拒绝取词。
- **翻译与 AI 文本**：翻译文本会发往 MyMemory，AI 文本会发往你配置的 `[AI] BaseUrl`；两者只在快捷键触发时发送，没有遥测。`{{app}}`、`{{window}}`、`{{clipboard}}` 只在提示词显式需要时读取，非空剪贴板发送前会确认。使用官方 DeepSeek `deepseek-flash` 时 AI 对话默认联网：DeepSeek 服务端可能根据提问搜索或读取消息中的 URL，相关查询会离开本机；可在设置 → AI 关闭“默认联网”，或在当前会话标题行临时切到“联网：关”。其他兼容端点不会发送联网工具字段。
- **粘贴来源校验**：AI 写回、启动器片段和剪贴板快贴在发送 `Ctrl+V` 前会校验来源窗口、PID 和权限；来源失效、权限不足或激活失败时只复制文本并说明原因，不会向当前前台窗口粘贴。
- **截图与 OCR 上传**：点击截图工具条的 `OCR` 时默认只使用不联网的 Windows 本机 OCR，不上传图片。只有用户在 **设置 → 翻译 → 截图 OCR** 显式选择“DeepSeek 云端 OCR”、`[AI] BaseUrl` 为官方 `https://api.deepseek.com` 且 `[AI] ApiKey` 非空时，当前选区的裁剪图才会发往官方 `/v1/tools/ocr`；失败或超时（最多 30 秒）回退本机并在结果卡显示原因。OCR 仅在点击时触发，临时截图与辅助脚本用后删除。识别结果先显示在可编辑结果卡中，只有点击复制按钮才会写入剪贴板，截图与选区保持到用户明确退出。
- **截图 AI 与 OCR 结果问 AI**：点截图工具条的 `AI` 不会立即发送：只有在 AI 输入框按发送时才把当前选区合成图（含标注）发给 `[AI] BaseUrl`；OCR 结果卡的 `问 AI` 只发送编辑后的 OCR 文本、不附图片。
- **启动器网页搜索**：只有在启动器里显式输入网页搜索前缀（默认 `g`/`b`/`bd`/`gh`）并回车时，查询才会交给浏览器发往对应搜索服务；`[WebSearch]` 可关闭或改 URL，自定义 `http://` 模板是否加密取决于你的配置。普通本地搜索不会联网。
- **更新检查**：只有在“关于 Capslock2”点击“检查更新”时才请求 GitHub Releases API；启动时不查询、不自动下载或替换程序。
- **剪贴板历史**：默认只记录纯文本，以明文保存在本机 `%LOCALAPPDATA%\Capslock2\clipboard-history.json`，不写入 `Settings.ini`，也不上传；可在 `[ClipboardHistory]` 调整条数或关闭。带 Windows 敏感剪贴板排除标记（如部分密码管理器）的内容不会被记录，但并非所有应用都会设置这些标记；复制的密码、验证码或令牌仍可能被记录，敏感操作前请先关闭记录。
- **启动器快照**：启动器会把应用搜索所用的名称、启动路径和图标来源快照保存在本机 `%LOCALAPPDATA%\Capslock2\launcher-apps.json`，仅用于下次启动时先显示旧快照再后台刷新；不写入 `Settings.ini`，不上传。可在启动器关闭时删除该文件，下次扫描会重新生成。
- 完整说明（包括 API Key 的本机保存方式和提权窗口限制）见 [使用指南](docs/guide.md)。

## 文档

- [使用指南](docs/guide.md)：设置界面、默认键位、配置参考、AI、翻译、截图与 OCR、后台托管、自定义函数与开发说明
- [English guide](docs/guide-en.md)
- [UI 视觉规范](docs/ui-design.md)：实际界面的颜色、控件皮肤、截图/OCR 主题与视觉回归约定
- [FAQ](FAQ.md) · [架构说明](docs/architecture.md) · [更新记录](CHANGELOG.md)
- [GitHub Releases](https://github.com/matrix1001/Capslock2/releases/latest) · [问题反馈](https://github.com/matrix1001/Capslock2/issues)

## 环境要求

- Windows 10 1809 或更高
- AutoHotkey v2.0.33+（**仅脚本版需要**；EXE 版无需安装；测试基线 2.0.33，2.1 未验证）
- Python 3.x（可选 —— 用于 `TestPython`/自定义 Python 适配器）

## 许可

MIT License。可自由使用、修改、分发，包括商业用途；保留版权和许可声明即可。

`lib/vendor/json.ahk` 来自 [cocobelgica/AutoHotkey-JSON](https://github.com/cocobelgica/AutoHotkey-JSON)，遵循其原始许可。

发布的 EXE 内含 [AutoHotkey v2](https://www.autohotkey.com/) 运行时，遵循 AutoHotkey 的 GPLv2 许可。
