<p align="center">
  <img src="assets/banner.png" width="100%" alt="Capslock2 — 把 CapsLock 变成你的第二套键盘">
</p>

<p align="center">
  <a href="https://github.com/matrix1001/Capslock2/releases/latest"><b>下载最新版</b></a>
  · <a href="#30-秒上手">30 秒上手</a>
  · <a href="#界面预览">界面预览</a>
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

按住 CapsLock，它就是一个**修饰键层**：不离开主键区就能移动光标、切换窗口、翻译选中文本，或者直接调用 AI。松开 Caps，默认仍是普通 CapsLock（短按动作可配）。

和大多数 AHK 键位脚本不同，Capslock2 **没有硬编码键位**：`Settings.ini` 一行就是一条绑定；自带 6 标签页图形编辑器，改键不用翻代码。

- **AI 就在 Caps 层**：`Caps+S` 动作菜单、`Caps+B` 通用小助手，支持多轮追问、上下文确认和自定义提示词。
- **一个键，三层快捷键**：Caps / Caps+Alt / Caps+Win，光标、窗口和常用操作都在主键区。
- **改键与扩展**：应用级覆盖、命名窗口、Python 脚本、自定义函数和后台托管。
- **Caps 层不漏键盘键**：当前层没有绑定的键盘键会被拦截并提示，不会误触前台应用。
- **轻量、双语、可审计**：纯 AutoHotkey v2，无 exe、无安装器、无后台服务；界面中英双语。

## 界面预览

<p align="center"><sub>短 GIF 示意动画（非录屏），每条只演示一个功能；点击可看原尺寸。</sub></p>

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
  <a href="assets/gifs/ai-actions-zh.gif"><img src="assets/gifs/ai-actions-zh.gif" width="48%" alt="Caps+s 打开 AI 动作菜单并选择总结"></a>
  <a href="assets/gifs/ai-assistant-zh.gif"><img src="assets/gifs/ai-assistant-zh.gif" width="48%" alt="Caps+b 打开 AI 小助手并提问"></a>
</p>
<p align="center"><sub>AI 动作菜单 · AI 小助手</sub></p>
<p align="center">
  <a href="assets/gifs/ai-followup-zh.gif"><img src="assets/gifs/ai-followup-zh.gif" width="48%" alt="在结果窗里继续输入，开始第 2 轮追问"></a>
  <a href="assets/gifs/custom-prompt-zh.gif"><img src="assets/gifs/custom-prompt-zh.gif" width="48%" alt="Caps+s 输入提示词，发送一次性自定义提示词"></a>
</p>
<p align="center"><sub>多轮追问 · 临时提示词</sub></p>
<p align="center">
  <a href="assets/gifs/double-tap-zh.gif"><img src="assets/gifs/double-tap-zh.gif" width="48%" alt="双击 Caps 锁定，然后不按住 Caps 直接移动光标，Esc 解锁"></a>
  <a href="assets/gifs/managed-zh.gif"><img src="assets/gifs/managed-zh.gif" width="48%" alt="后台托管面板启动、停止条目"></a>
</p>
<p align="center"><sub>双击 Caps 锁定 · 后台托管</sub></p>

> 命名窗口 GIF 使用示例绑定 `a=Window(Edge)`；`Caps+a` 不是默认键位。默认是 `Caps+Alt+1..5` 绑定、`Caps+1..5` 切换（见[指南的命名窗口](docs/guide.md#named-windows)）。

## 30 秒上手

1. 安装 [AutoHotkey v2.0.33+](https://www.autohotkey.com/)：
   ```powershell
   winget install AutoHotkey.AutoHotkey
   ```
2. 从 [Releases](https://github.com/matrix1001/Capslock2/releases/latest) 下载最新的 `Capslock2-*.zip` 并解压。
3. 双击 `capslock2.ahk`，托盘出现黄色闪电图标即可使用。

先试这三招：

- 按住 Caps，按 `h/j/k/l`：光标 ← ↓ ↑ →
- 按住 Caps，按 `Alt+1` 绑定当前窗口；之后再按住 Caps 按 `1` 跳回（`2..5` 同理；绑定只在本次运行有效）
- 选中文本，按 `Caps+t`：翻译

启用 AI 后还可以：

- 选中文本，按 `Caps+s`：AI 动作菜单
- 直接按 `Caps+b`：打开 AI 小助手（不依赖选中文本）

`Settings.ini` 会自动生成，带合理默认值；仓库里的 `Settings.ini.example` 是同一份默认配置。首次运行会弹一次上手提示，检测 PowerToys Keyboard Manager / CapsLockX / Scancode Map 等常见冲突，并询问是否随 Windows 启动。

> 想从源码运行？`git clone https://github.com/matrix1001/Capslock2`，双击 `capslock2.ahk` 即可。遇到问题先看 [FAQ.md](FAQ.md)。

## 更新记录

**3.2.0** 带来 AI 动作菜单、通用小助手、多轮追问、上下文确认、结果窗打磨和瞬时错误自动重试。完整变更见 [CHANGELOG.md](CHANGELOG.md)。

> 升级自 3.1.x：旧配置不会自动获得新键位，需自行在 `[Keymap]` 添加 `s=AiMenu` / `b=AiAssistant`；AI 默认关闭，在 设置 → AI 启用。

## 安全与隐私

- Caps 层只在按住 Caps 或锁定态下生效；未绑定的键盘键会被拦截。标准 `Edit` 的取词不占用剪贴板，密码框拒绝取词。
- 翻译文本会发往 MyMemory，AI 文本会发往你配置的 `[AI] BaseUrl`；两者只在快捷键触发时发送，没有遥测。`{{app}}`、`{{window}}`、`{{clipboard}}` 只在提示词显式需要时读取，非空剪贴板发送前会确认。
- 完整说明（包括 API Key 的本机保存方式和提权窗口限制）见 [使用指南](docs/guide.md)。

## 文档

- [使用指南](docs/guide.md)：设置界面、默认键位、配置参考、AI、翻译、后台托管、自定义函数与开发说明
- [English guide](docs/guide-en.md)
- [FAQ](FAQ.md) · [架构说明](docs/architecture.md) · [更新记录](CHANGELOG.md)
- [GitHub Releases](https://github.com/matrix1001/Capslock2/releases/latest) · [问题反馈](https://github.com/matrix1001/Capslock2/issues)

## 环境要求

- Windows 10 1809 或更高
- [AutoHotkey v2.0.33+](https://www.autohotkey.com/)（测试基线 2.0.33；2.1 未验证）
- Python 3.x（可选 —— 用于 `TestPython`/自定义 Python 适配器）

## 许可

MIT License。可自由使用、修改、分发，包括商业用途；保留版权和许可声明即可。

`lib/vendor/json.ahk` 来自 [cocobelgica/AutoHotkey-JSON](https://github.com/cocobelgica/AutoHotkey-JSON)，遵循其原始许可。
