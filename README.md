<p align="center">
  <img src="assets/banner.png" width="100%" alt="Capslock2 — 把 CapsLock 变成你的第二套键盘">
</p>

<p align="center">
  <a href="https://github.com/matrix1001/Capslock2/releases/latest"><b>下载最新版</b></a>
  · <a href="#quickstart">30 秒上手</a>
  · <a href="#shortcuts">快捷键</a>
  · <a href="#launcher">启动器</a>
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

## 为什么是 Capslock2？

按住 CapsLock，它就是一个**修饰键层**：光标、窗口切换、翻译都能在主键区完成；`Caps+Space` 把启动器、本地工具和文件搜索放到同一个输入框；`Caps+S` 和 `Ctrl+Enter` 则直接调用 AI。松开 Caps，默认仍是普通 CapsLock（短按动作可配）。

和大多数 AHK 键位脚本不同，Capslock2 **没有硬编码键位**：`Settings.ini` 一行就是一条绑定；自带左侧分类导航的设置编辑器，支持深色/浅色主题，改键和管理启动器内容不用翻代码。

- **快捷键与窗口切换**：`Caps+h/j/k/l` 移动光标；`Caps+Alt+1..5` 绑定当前窗口、`Caps+1..5` 跳回；`Caps+Tab` 切换同一应用的窗口；`Caps+t` 翻译选中文本。Caps / Caps+Alt / Caps+Win 三层都可改。
- **Caps+Space 启动器**：搜应用、文件、窗口、命令、文本片段和剪贴板历史；也能直接计算、换算、人民币大写和显式网页搜索。
- **AI 就在 Caps 层**：`Caps+S` 对选中文字执行 AI 动作；在启动器输入问题后按 `Ctrl+Enter`，聊天直接在同一个窗口展开。支持多轮追问和 Markdown 富文本回答。
- **改键与扩展**：应用级覆盖、命名窗口、Python 脚本、自定义函数和后台托管都在设置里管理。
- **安全与交付**：Caps 层未绑定的键会被拦截，避免误触前台应用；有免安装 EXE 和脚本版，无后台服务，界面中英双语。

<a id="quickstart"></a>
## 30 秒上手

1. 从 [Releases](https://github.com/matrix1001/Capslock2/releases/latest) 下载 `Capslock2-*.exe`，双击运行（**不需要安装 AutoHotkey**）。
2. 托盘出现黄色闪电图标即可使用。

> 脚本版：下载 `Capslock2-*.zip`，安装 [AutoHotkey v2.0.33+](https://www.autohotkey.com/) 后双击 `capslock2.ahk`。需要修改 `lib/user.ahk`、源码或使用脚本变更监控时选它。

先试这三招：

- 按住 Caps，按 `h/j/k/l`：光标 ← ↓ ↑ →
- 按住 Caps，按 `Alt+1` 绑定当前窗口；之后再按住 Caps 按 `1` 跳回（`2..5` 同理；绑定只在本次运行有效）
- 选中文本，按 `Caps+t`：翻译

配置 AI 后还可以：选中文本按 `Caps+S` 打开 AI 动作菜单；或在启动器输入问题后按 `Ctrl+Enter` 直接问 AI。

`Settings.ini` 会自动生成，带合理默认值；仓库里的 `Settings.ini.example` 是同一份默认配置。首次运行会弹一次上手提示，检测 PowerToys Keyboard Manager / CapsLockX / Scancode Map 等常见冲突，并询问是否随 Windows 启动。

> 想从源码运行？`git clone https://github.com/matrix1001/Capslock2`，双击 `capslock2.ahk` 即可。遇到问题先看 [FAQ.md](FAQ.md)。

<a id="shortcuts"></a>
## 核心快捷键与窗口

`Caps` 不只是组合键：按住进入层，松开判定短按，双击进入锁定态（`Esc` 或再按一次 Caps 解锁）。`Caps` / `Caps+Alt` / `Caps+Win` 三层快捷键都在 `[Keymap]` 中定义，全部可改。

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

输入应用名、快捷方式名、exe 名、别名或拼音首字母即可，例如 `edge`、`notepad` 或 `记事本`。正在运行的应用会切回已有窗口；`Ctrl+K` 可以**打开新窗口**、**固定到首页**或调整固定项顺序，`PalettePin(1)`… 可直接执行当前固定项。`↑`/`↓` 或 `PageUp`/`PageDown` 选择，`Enter` 执行，`Esc` 关闭。

| Caps+Space 还能 | 输入例子 | Enter 后 |
|---|---|---|
| **文件搜索** | `report`、`ext:pdf,docx report`、`in:Downloads` | 打开文件/文件夹；`Ctrl+K` 打开所在位置或复制路径 |
| **计算** | `2+3*4`、`sqrt(2)` | 结果在顶部，Enter 复制 |
| **换算** | `10 km to mi`、`30 c to f`、`1234.56` | 单位换算或人民币大写 |
| **网页搜索** | `g 关键词`；还有 `b`、`bd`、`gh` | 用浏览器搜索；只有显式前缀才联网 |
| **文本片段** | 片段名称或别名 | 粘贴展开后的文本，支持日期时间和 `{{clipboard}}` |
| **剪贴板历史** | 直接搜内容，或 `剪贴板`、`clipboard`、`cb` | Enter 放回剪贴板；`Ctrl+K` 可收藏、粘贴或删除 |
| **自定义命令** | 命令名称 | 启动程序；参数支持日期时间和 `{{clipboard}}` |
| **窗口和命令** | 窗口标题、`设置`、`重载脚本`、当前键位等 | 切换窗口或执行命令 |

文件搜索默认开启：后台索引**桌面、文档和下载**中的文件名与所在路径，不读取文件内容；`ext:` 和 `in:` 过滤可以组合使用。可在 **设置 → 启动器 → 文件搜索** 中修改目录、排除项或关闭；文本片段、自定义命令和剪贴板历史也在 **设置 → 启动器** 管理。完整搜索范围、配置和 `Ctrl+K` 动作见[使用指南](docs/guide.md)。

<a id="ai"></a>
## AI 就在 Caps 层

AI 需要在 **设置 → AI** 中填入 API Key 并启用（默认关闭）；启用后，同一套 Caps 键位多了两条入口：选中文本走 AI 动作，或在启动器里直接发起同窗对话。

<p align="center">
  <a href="assets/gifs/caps-s-ai-zh.gif"><img src="assets/gifs/caps-s-ai-zh.gif" width="48%" alt="Caps+S：选中一段文字，打开动作菜单，选择总结，在结果窗查看回答"></a>
  <a href="assets/gifs/caps-space-ai-zh.gif"><img src="assets/gifs/caps-space-ai-zh.gif" width="48%" alt="Caps+Space 输入 autohotkey 是什么，出现问 AI 候选行；Ctrl+Enter 后在同一个窗口展开回答"></a>
</p>
<p align="center"><sub><b>Caps+S</b>：选中文字 → 动作菜单 → 总结　·　<b>Caps+Space</b>：输入问题 → <code>Ctrl+Enter</code> → 同窗回答</sub></p>

- **Caps+S**：在动作菜单里选翻译、解释、总结、润色等，或在底部输入一次性提示词。结果在独立结果窗打开，支持多轮追问和 Markdown 显示；动作和提示词可在 **设置 → AI** 配置。
- **同窗问答**：在启动器输入问题后按 `Ctrl+Enter`；没有本地结果时也会出现“问 AI：查询”候选行。搜索框和聊天输入是同一个原生 `Edit`，输入栏原地不动，聊天从同一窗口上方展开。
- 输入栏始终只有 `Caps` 徽标和文字，没有发送、停止、关闭或清除按钮：`Enter` 发送、`Shift+Enter` 换行、`Esc` 取消或关闭。

<a id="extend"></a>
## 改键与扩展

- **设置里改**：设置窗口支持按键捕获、冲突校验、导入导出、深/浅主题；可编辑键位、命名窗口、AI 动作和启动器条目。
- **应用级覆盖**：`[Keymap_<应用>]` 为单个程序定义不同绑定；`[Switch]` 保存命名窗口。
- **脚本扩展**：`lib/user.ahk` 可写自定义函数；内置 Python 适配器；后台托管可管理进程、计划任务和服务。

完整配置参考和示例见[使用指南](docs/guide.md)。

## 更新记录

**3.3.0** 把 AI 小助手放进 Caps 启动器的同一窗口，统一搜索框、内嵌聊天和独立结果窗的扁平 `Caps` 输入栏；启动器新增应用搜索、文件搜索、剪贴板历史、文本片段和本地小工具，并带来浅色主题、自绘结果行、无发送按钮的输入栏、独立 EXE 发布包和质量修复。完整变更见 [CHANGELOG.md](CHANGELOG.md)。

> 升级自 3.2.0：现有 `Settings.ini` 可直接使用。若之前手动保存过启动器位置，可通过托盘的“恢复启动器居中”清除后使用新的居中默认位置。

## 安全与隐私

- Caps 层只在按住 Caps 或锁定态下生效；未绑定的键盘键会被拦截。标准 `Edit` 的取词不占用剪贴板，密码框拒绝取词。
- 翻译文本会发往 MyMemory，AI 文本会发往你配置的 `[AI] BaseUrl`；两者只在快捷键触发时发送，没有遥测。`{{app}}`、`{{window}}`、`{{clipboard}}` 只在提示词显式需要时读取，非空剪贴板发送前会确认。
- 只有在启动器里显式输入网页搜索前缀（默认 `g`/`b`/`bd`/`gh`）并回车时，查询才会交给浏览器发往对应搜索服务；`[WebSearch]` 可关闭或改 URL，自定义 `http://` 模板是否加密取决于你的配置。普通本地搜索不会联网。
- 剪贴板历史默认只记录纯文本，以明文保存在本机 `%LOCALAPPDATA%\Capslock2\clipboard-history.json`，不写入 `Settings.ini`，也不上传；可在 `[ClipboardHistory]` 调整条数或关闭。复制过的密码、验证码或令牌也会被记录，敏感操作前请先关闭记录。
- 完整说明（包括 API Key 的本机保存方式和提权窗口限制）见 [使用指南](docs/guide.md)。

## 文档

- [使用指南](docs/guide.md)：设置界面、默认键位、配置参考、AI、翻译、后台托管、自定义函数与开发说明
- [English guide](docs/guide-en.md)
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
