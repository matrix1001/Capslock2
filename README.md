<p align="center">
  <img src="assets/banner.png" width="100%" alt="Capslock2 — 把 CapsLock 变成你的第二套键盘">
</p>

<p align="center">
  <a href="https://github.com/matrix1001/Capslock2/releases/latest"><b>下载最新版</b></a>
  · <a href="#30-秒上手">30 秒上手</a>
  · <a href="#界面预览">界面预览</a>
  · <a href="#它是怎么工作的">工作原理</a>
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

按住 CapsLock，它就是一个**修饰键层**：不离开主键区就能移动光标、切换窗口、翻译选中文本、运行 Python、管理后台程序。松开 Caps，默认仍是普通 CapsLock（短按动作可配）。

和大多数 AHK 键位脚本不同，Capslock2 **没有硬编码键位**：`Settings.ini` 一行就是一条绑定；自带 5 标签页图形编辑器，改键不用翻代码。

- **一个键，三层快捷键**：Caps / Caps+Alt / Caps+Win，互不打架。
- **Caps 层不漏键盘键**：当前层没有绑定的键盘键会被拦截并提示，不会误触前台应用。
- **键位-函数分离 + 应用级覆盖**：同一个键在不同应用里可以做不同的事；GUI 带窗口选择器。
- **不只是快捷键**：翻译（带内存缓存）、窗口切换、Python、后台托管、诊断面板都在同一个托盘图标里。
- **中英双语界面**：跟随 Windows 语言，或在设置里切换；INI 键名与适配器名保持英文。
- **轻量、便携、可审计**：纯 AutoHotkey v2 脚本，无 exe、无安装器、无后台服务。

## 它是怎么工作的

Caps 不是一个键，而是一个状态机：按住进入层、松开判定短按、双击进入锁定。层内每个按键再按“当前应用 + 修饰前缀”查出唯一动作，交给注册过的适配器执行。

```mermaid
flowchart LR
    cap["按住 Caps"] --> hook["InputHook 捕获"]
    hook --> state{"状态机<br/>Idle / Held / Latched"}
    state -->|"层内按键"| layer["解析层<br/>Caps / +Alt / +Win<br/>+ 应用级覆盖"]
    layer --> adapter["适配器"]
    adapter --> effect["光标 · 窗口 · 翻译 · Python · 后台托管"]
    state -->|"松开 Caps"| press{"短按 < 250ms？"}
    press -->|"是"| short["ShortPress（默认切 CapsLock）"]
    press -->|"双击"| latch["锁定修饰层<br/>Esc 或再按 Caps 解锁"]
```

## 界面预览

<p align="center">
  <img src="assets/demo-zh.gif" width="80%" alt="Caps 层示意图：Caps+h/j/k/l 在文本里移动光标，Caps+Alt+1..5 绑定窗口、Caps+1..5 切回，Caps+t 翻译选中文本">
</p>

<p align="center"><sub>示意图（非录屏）：文本光标 · 窗口绑定/切换 · 翻译</sub></p>

<p align="center">
  <img src="assets/screenshots/settings.png" width="48%" alt="Capslock2 设置窗口">
  <img src="assets/screenshots/managed.png" width="48%" alt="Capslock2 后台托管面板">
</p>
<p align="center">
  <img src="assets/screenshots/translate.png" width="60%" alt="Capslock2 翻译弹窗">
</p>

<p align="center"><sub>设置编辑器 · 后台托管面板 · 翻译浮窗（截图取自中文界面）</sub></p>

## 和其他工具对比

<details>
<summary><b>展开对比表（截至 2026-12）</b></summary>

| | Capslock2 | [capslock+](https://github.com/wo52616111/capslock-plus) | [CapsLockX](https://github.com/snolab/CapsLockX) | [Capslock-Plus-Lite](https://github.com/Ori-Replication/Capslock-Plus-Lite-AHK2) |
|---|---|---|---|---|
| **形态** | AutoHotkey v2 单进程，Windows 10/11 | AutoHotkey（仓库已标注由 Capslox 接棒） | Rust 跨平台 2.0 | AutoHotkey v2 轻量文本编辑复刻 |
| **键位来源** | `Settings.ini` + 5 标签页 GUI | 脚本内函数/命名约定 | 配置文件 | 脚本硬编码 |
| **修饰层** | Caps / Caps+Alt / Caps+Win | Caps 单层 | 多触发簇（层数未核实） | 单层（文本编辑复刻） |
| **GUI 设置** | ✅ 5 标签页 + 选择窗口 | — | — | — |
| **应用级覆盖** | ✅ `[Keymap_app]` | — | — | — |
| **翻译** | ✅ MyMemory + 原生取词 | ✅ 有道 | — | — |
| **Python / 托管 / 诊断** | ✅ | — | — | — |
| **平台** | Windows 10/11 | Windows | Windows / macOS / Linux | Windows |
| **额外依赖** | AutoHotkey v2 | AutoHotkey | 原生二进制（Rust，无需运行时） | AutoHotkey v2 |

> `—` = 对方公开文档未提及，不代表一定没有；本表只列可核实项，以各自仓库为准。Capslock2 另有窗口精确匹配、暗色通知/翻译浮窗、代理开关、CapsLock 防卡死自检和文件变更监控，未逐项对比。

</details>

> 对比信息来自各项目公开资料（截至 2026-12），仅供选型参考，以各自最新版本为准。

## 30 秒上手

1. 安装 [AutoHotkey v2.0.33+](https://www.autohotkey.com/)：
   ```powershell
   winget install AutoHotkey.AutoHotkey
   ```
2. 从 [Releases](https://github.com/matrix1001/Capslock2/releases/latest) 下载 `Capslock2-v3.1.0.zip` 并解压。
3. 双击 `capslock2.ahk`，托盘出现黄色闪电图标即可使用。

先试这三招：

- 按住 Caps，按 `h/j/k/l`：光标 ← ↓ ↑ →
- 按住 Caps，按 `1..5`：跳到快速窗口
- 选中文本，按 `Caps+t`：翻译

`Settings.ini` 会自动生成，带合理默认值；仓库里的 `Settings.ini.example` 是同一份默认配置。首次运行会弹一次上手提示，并询问是否随 Windows 启动。

> 想从源码运行？`git clone https://github.com/matrix1001/Capslock2`，双击 `capslock2.ahk` 即可。遇到问题先看 [FAQ.md](FAQ.md)。

## v3.1.0 有什么新东西

- **中英双语 UI**：托盘、设置、对话框、诊断、关于、托管面板、翻译浮窗都能选中文/英文，可在设置里切换。
- **更可靠的 Caps 层**：未绑定键不再穿透；密码框拒绝取词；`Caps+Esc` 暂停/恢复。
- **取词与翻译**：标准 `Edit` 原生取词不碰剪贴板；翻译异步、带内存缓存；浮窗贴近光标。
- **配置与诊断**：5 标签页设置（新增界面语言、紧急退出键、翻译缓存条数）、导入导出、Managed 面板、诊断快照、安全模式。完整变更见 [CHANGELOG.md](CHANGELOG.md)。

## 安全与隐私

- Caps 层只在按住 Caps 或处于锁定态时生效；全屏程序可在设置里排除。未绑定的**键盘键**会被拦截，不会误触前台应用；标准 `Edit` 取词不占用剪贴板，标准 `Edit` 密码框拒绝取词。
- 翻译会把选中文本通过 HTTPS 发往 MyMemory，请勿翻译敏感内容；Capslock2 没有遥测，不上传配置或按键记录。
- 管理员权限窗口需要 Capslock2 也以管理员运行（Windows UIPI）；否则 Caps 层在这些窗口里不可用。

## 设置界面

右键托盘图标 → **设置...**，打开 5 标签页编辑器：

| 标签页 | 功能 |
|--------|------|
| **基础** | 管理员模式、开机启动、全屏禁用、**界面语言**、**紧急退出键**、Python 路径/超时、代理模式、消息级别、短按动作、双击锁定层与间隔 |
| **键位** | 按键 → 函数列表：增删改、查找、`[Keymap_<app>]` 应用层（新建 / 从窗口 / 重命名 / 删除） |
| **窗口** | `[Switch]` 命名窗口，带 **选择窗口** 工具 |
| **后台托管** | `[Managed.*]` 图形化编辑：进程 / 计划任务 / 服务、启动/停止命令、打开界面 |
| **翻译** | 源语言 / 目标语言 / MyMemory Key / **缓存条数** |

编辑对话框支持 **按键捕获**、适配器下拉与参数提示，保存前就地校验：重复键、未知适配器、参数个数不符、窗口重名/非法名称、后台托管条目缺字段都会显示在底部可复制的状态栏并阻止保存。

**导出... / 导入...**：导出包含未保存的修改；导入先校验、列出警告，确认后覆盖并保留 `.bak`。关闭窗口有未保存确认；配置文件在窗口打开期间被外部修改时，保存前会提示。**重载** 丢弃编辑并从磁盘重新打开。

> **选择窗口**：点击后界面隐藏，点目标窗口自动填入 `路径 + ahk_exe + ahk_class`；Esc、右键或 15 秒超时取消。

## 后台托管（Managed）

托盘 **后台托管** 子菜单和 **后台托管面板** 可以查看/启停后台程序，无需再记命令行；面板支持 **全部启动 / 全部停止**，状态用 ●/○/…/! 标记。计划任务路径可用 `powershell -File tools\managed-task-smoke.ps1`（仓库内）在普通终端手工验证。每个条目在 `Settings.ini` 里声明一种 owner：

```ini
[Managed.Syncthing]
Kind=process
Process=syncthing.exe
StartCommand=schtasks.exe /run /tn "Syncthing"
StopCommand=taskkill.exe /F /IM syncthing.exe /T
OpenUI=http://127.0.0.1:8384

[Managed.SSHD]
Kind=service
Service=sshd
```

- `process`：按进程名观测，停止时结束进程；上面的 Syncthing 示例用这个。Syncthing 的 Task 只负责登录启动，`StopCommand` 用 `taskkill /T` 连 monitor 子进程一起结束；
- `task`：仍支持“任务动作本身就是一个进程”的场景，通过 Task Scheduler 观测/启停；
- `service`：状态查询不需要管理员；Capslock2 未提权时，启停会**弹出 UAC**（不在后台整体提权），已以管理员运行时直接执行；
- 条目名就是显示名；GUI 保存后按字母序写入 INI（手改 INI 时以文件顺序为准）；
- `OpenUI` 可选，面板里可一键打开 Web UI。

## 翻译弹窗

选中文本按 `Caps+T`，弹出暗色浮窗：可拖动，**复制** 一键复制译文，`Esc` 或 ✕ 关闭；译文过长可在框内滚动。

使用 [MyMemory](https://mymemory.translated.net/)（免费、无需 API Key）：单次最多 **500 个 UTF-8 字节**（约 160 个汉字），超出会提示过长；默认语言对是 `en → zh-CN`，可在设置 → 翻译里改。文本通过 HTTPS 发往 MyMemory，请勿翻译敏感内容。

重复翻译同一段内容会命中内存缓存，不再发请求（`[Trans] CacheSize=50`，范围 0–500，设为 `0` 关闭；缓存只在内存里，退出即清）。

取词优先走标准 Windows `Edit` 的原生消息（不占用剪贴板）；其他应用回退剪贴板；标准 `Edit` 密码框直接拒绝取词并提示“密码框不支持取词”。遇到问题见 [FAQ.md](FAQ.md)。

## 默认键位

### 光标导航

| 按键 | 功能 |
|------|------|
| `h` `j` `k` `l` | 光标 ← ↓ ↑ → |
| `i` `o` | Home / End |
| `u` `p` | Page Up / Down |
| `left` `right` | 上一个 / 下一个虚拟桌面 |

### 窗口管理

| 按键 | 功能 |
|------|------|
| `1`–`5` | 切换快速绑定窗口 |
| `Alt`+`1`–`5` | 绑定当前窗口到数字键 |
| `tab` | 同应用窗口间切换（如多个 VS Code 窗口之间） |
| `g` | 关闭当前窗口 |
| `space` | 窗口置顶开关 |

### 功能

| 按键 | 功能 |
|------|------|
| `t` | 翻译选中文本 |
| `c` / `v` | 复制 / 粘贴（Ctrl+Ins / Shift+Ins） |
| `up` / `down` / `滚轮` | 音量控制 |

### 系统

| 按键 | 功能 |
|------|------|
| `Alt`+`R` | 完整重载脚本/配置 |
| `Alt`+`P` | 系统代理开关 |
| `Alt`+`S` | 测试 Python 集成 |
| `Esc` | 暂停/恢复 Capslock2 |

短按 CapsLock（<250ms，且没有触发任何绑定）默认切换大小写状态。动作可配置，写法和 `[Keymap]` 一样：

```ini
[Basic]
ShortPress=ToggleCapsLock        ; 默认：切换大小写
; ShortPress=Send(^{Space})      ; 切换输入法
; ShortPress=Send({Esc})
```

双击 CapsLock（两次短按，间隔在 300ms 内）进入**修饰层锁定**：不用按住 Caps 也能直接触发 `[Keymap]` 绑定，`Esc` 或再点一下 Caps 退出。可用 `DoubleTapLatch=0` 关闭，`DoubleTapMs=300` 调整双击判定窗口。双击进入锁定状态时不会重复执行自定义短按动作；默认 `ToggleCapsLock` 会自动补一次，保持 CapsLock 状态不变。

## 配置

### 配置文件位置

`Settings.ini` 按下面的顺序解析：

1. `--config "<路径>"`（或 `--config=<路径>`）——在快捷方式里显式指定，最可靠
2. `%LOCALAPPDATA%\Capslock2\Settings.ini`——默认位置，首次运行自动生成

程序不会把配置写进脚本所在目录，避免机器相关的设置混进 Git 仓库。旧版“启动目录下的 `Settings.ini`”兼容分支已移除；请用 `--config` 固定路径。已有 Startup 快捷方式不会因为一次“无参数启动”而被悄悄改指向默认配置；要切换配置，请用 `--config` 启动一次。

启动参数：`--config <路径>`、`--no-autostart`、`--safe-mode`。`--safe-mode` 不安装输入钩子和热键、不加载 `user.ahk`、不改开机自启，只保留托盘、设置和诊断；配置损坏或 Caps 钩子异常时用它启动。紧急退出键默认 `Ctrl+Alt+Shift+Esc`：设置 → 基础 → 紧急退出键可选默认 / `Ctrl+Alt+Esc` / `Ctrl+Shift+Esc` / 禁用；自定义组合仍可改 `[Basic] PanicHotkey`（留空禁用）。安全模式下紧急退出键仍然有效。

界面语言：设置 → 基础 → 界面语言（跟随系统 / 中文 / English），保存后会询问是否立即重载脚本；也可以直接改 `[Basic] Language` 再从托盘重载。英文覆盖托盘、设置、对话框、诊断、关于、托管面板、翻译浮窗和通知；INI 键名、适配器名和底层 Win32/COM 错误保持原文。适配器帮助文本在启动时注册，切换语言后**必须重载脚本**才会更新。

一个显式指定的快捷方式示例：

```
Target:       C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe
Arguments:    "D:\path\to\capslock2.ahk" --config "D:\config\capslock2\Settings.ini"
```

### 键位 (`[Keymap]`)

键位格式：`按键=函数名` 或 `按键=函数名(参数)`。同时按住 Alt 和 Win 时按 Alt 层处理。支持以下几种写法：

```ini
[Keymap]
; --- 发送按键（AHK 内置 Send）---
h=Send({Left})                     ; 单键：光标左移
q=Send("^+{Esc}")                  ; 组合键：Ctrl+Shift+Esc（任务管理器）
x=Send("^{x}")                     ; 剪切

; --- 启动程序（通过 [Switch] 定义 + Window 适配器）---
n=Window(NotePad)                  ; 启动/激活 [Switch] 里的 NotePad
; Run 不是内置适配器；需要时在 lib/user.ahk 注册，见下文

; --- Capslock2 内置函数 ---
t=TranslateSelected                ; 翻译选中文本
g=WindowKill                       ; 关闭当前窗口
space=WindowToggleOnTop            ; 窗口置顶开关
tab=SameWindowSwitch               ; 同应用窗口循环
esc=ToggleSuspend                  ; 暂停/恢复
alt_p=ToggleProxy                  ; 系统代理开关
alt_r=ReloadScript                 ; 重载脚本/配置

; --- 窗口切换 ---
e=Window(DOpus)                    ; 启动/激活 [Switch] 里的 DOpus
r=Window(Terminal)                 ; 启动/激活 Terminal
a=Window(Edge)                     ; 启动/激活 Edge

; --- 快速窗口 ---
; 绑定只在本次运行有效；重启 Capslock2 后需要重新绑定
1=QWindow(1)                       ; 切换到数字键 1 绑定的窗口
alt_1=QWindowBind(1)               ; 将当前窗口绑定到数字 1

; --- 后台托管 ---
alt_m=ManagedPanel                   ; 打开后台托管面板
alt_t=ToggleManaged(Syncthing)          ; 启停某个 Managed 条目

; --- 自定义函数 ---
alt_w=CheckWeather                 ; 调用你自己写的函数（无参数）
alt_n=MyFunction(hello, 42)        ; 调用你自己写的函数（带参数）
```

<p align="center">
  <img src="assets/demo-config.gif" width="72%" alt="示意图：Settings.ini 里 a=Window(Edge) 对应 Caps+a 切到 Edge">
</p>

<p align="center"><sub>示意图：在 <code>Settings.ini</code> 的 <code>[Keymap]</code> 里加一行 <code>a=Window(Edge)</code>（<code>Edge</code> 需先在 <code>[Switch]</code> 定义，见下文），保存并重载后按 <code>Caps+a</code> 切到 Edge。</sub></p>

### 内置函数参考

| 函数 | 说明 | 示例 |
|------|------|------|
| `Window(name)` | 启动/激活/最小化命名窗口 | `e=Window(VSCode)` |
| `QWindow(idx)` | 切换到数字键绑定的窗口（本次运行有效） | `1=QWindow(1)` |
| `QWindowBind(idx)` | 绑定当前窗口到数字键（本次运行有效） | `alt_1=QWindowBind(1)` |
| `WindowKill()` | 关闭当前活动窗口 | `g=WindowKill` |
| `WindowToggleOnTop()` | 切换窗口置顶状态 | `space=WindowToggleOnTop` |
| `SameWindowSwitch()` | 同应用多窗口间循环（如多个 VS Code、多个记事本） | `tab=SameWindowSwitch` |
| `TranslateSelected()` | 翻译选中文本（MyMemory API） | `t=TranslateSelected` |
| `ToggleProxy()` | 开关系统代理 | `alt_p=ToggleProxy` |
| `ToggleSuspend()` | 暂停/恢复 Capslock2 | `esc=ToggleSuspend` |
| `ReloadScript()` | 完整重载脚本与配置（重启进程） | `alt_r=ReloadScript` |
| `ToggleManaged(name)` | 启动/关闭 `[Managed]` 中的条目 | `alt_t=ToggleManaged(Syncthing)` |
| `ManagedPanel()` | 打开后台托管状态面板 | `alt_m=ManagedPanel` |
| `ManagedStatus(name)` | 通知当前状态 | `ManagedStatus(Syncthing)` |
| `Send(keys)` | 发送按键序列（唯一内置的 AHK 函数适配器） | `h=Send({Left})` |
| `TestPython()` | 运行 Python 冒烟测试；自定义适配器里用 `app.python.Run(code)` | `alt_s=TestPython` |

### 添加你自己的函数

键位只能调用**显式注册过的适配器**。扩展点只有一个文件：`lib/user.ahk`。

```ahk
RegisterUserAdapters(registry, app) {
    SayHello := (args) => app.reporter.Info(args[1] . " called with " . args[2])
    registry.Register("MyFunction", SayHello, 2, 2, "My function", "User")
}
```

然后直接在 `[Keymap]` 里写：

```ini
alt_y=MyFunction(test, 123)
```

约定：

- 适配器名是标识符，参数个数由注册时的 `min`/`max` 校验；
- 需要 AHK 内置函数（`Run`、`SendInput` 等）时，在 `user.ahk` 里用同样方式注册；
- `app` 暴露 `config`、`reporter`、`window`、`managed`、`translate`、`python`、`input` 等服务；
- `lib/` 和 `script/` 的变化会被监控并提示重载；`user.ahk` 的改动需要重启脚本。

### 命名窗口 (`[Switch]`)

每个条目定义如何匹配一个应用窗口：

```ini
[Switch]
; 简单程序（exe 在 PATH 中；匹配条件自动取 ahk_exe notepad.exe）
NotePad=notepad.exe
Taskmgr=C:\Windows\System32\taskmgr.exe

; 需要精确匹配（exe + class，避免找错窗口）
Edge=msedge.exe ahk_exe msedge.exe ahk_class Chrome_WidgetWin_1
Terminal=WindowsTerminal.exe ahk_exe WindowsTerminal.exe ahk_class CASCADIA_HOSTING_WINDOW_CLASS
VSCode=Code.exe ahk_exe Code.exe ahk_class Chrome_WidgetWin_1

; 完整路径 + 精确匹配（推荐写法，最稳妥）
DOpus=C:\Program Files\GPSoftware\Directory Opus\dopus.exe ahk_exe dopus.exe ahk_class dopus.lister
```

格式：`[启动路径] [ahk_exe 进程名] [ahk_class 窗口类名]`，三段都可省略（至少要有一段，否则条目无效）：

- `启动路径`：用于启动程序（支持完整路径或 PATH 中的名称）；省略时从 `ahk_exe` 推断；
- `ahk_exe`：精确匹配进程名（如 `msedge.exe`）；
- `ahk_class`：精确匹配窗口类名（防止匹配到不可见窗口）；
- 只写 `notepad.exe` 这类简单值时，启动路径就是它，匹配条件自动变成 `ahk_exe notepad.exe`。

用 设置 → 窗口标签页 → **选择窗口** 按钮，点一下目标窗口就能自动填入全部三项，不用手写。

### 应用级覆盖 (`[Keymap_appname]`)

不同应用里同一个按键做不同的事：

```ini
[Keymap]
t=TranslateSelected                ; 默认：翻译

[Keymap_firefox]
t=Send(^{t})                       ; Firefox 里：新建标签页
w=Send(^{w})                       ; 关闭标签页

[Keymap_windowsterminal]
t=Send(^+{t})                      ; Terminal 里：新建标签页

[Keymap_code]
t=Send(^+{p})                      ; VS Code（Code.exe）里：命令面板
```

段名是 `Keymap_` + 进程名（去掉 `.exe`，小写）。覆盖的键会替换基础键位，未覆盖的键继续使用 `[Keymap]`。

### Python 脚本

> **注意：** Python 集成是可选功能，不配置不影响其他功能。目前用于 `TestPython` 和 `lib/user.ahk` 里的自定义适配器。

```ini
[Basic]
Python=C:\path\to\python.exe       ; 可选，不填则不启用 Python 功能
```

```ini
[Keymap]
alt_w=CheckWeather
```

```ahk
; 在 lib/user.ahk 中
RegisterUserAdapters(registry, app) {
    CheckWeather := (args) => app.reporter.Info(app.python.Run("import requests`nr = requests.get('https://wttr.in/Beijing?format=3')`nprint(r.text)").Value)
    registry.Register("CheckWeather", CheckWeather, 0, 0, "Weather", "User")
}
```

按 `Caps+Alt+S` 验证 Python 环境是否正常。`app.python.Run` 返回 `Result`：失败时看 `outcome.Failure`（未配置 / 超时 / 非零退出码），可交给 `app.ReportFailure(outcome.Failure, "python")` 显示成非模态提示。

## 系统托盘

右键托盘图标；双击默认打开 **设置...**。

- **设置...** — 打开设置编辑器
- **后台托管（2/3）** — 子菜单显示每个条目的状态（● 运行 / ○ 停止 / … 进行中 / ! 错误），点击条目启停；顶部有 **打开后台托管面板...**，底部有 **全部启动 / 全部停止**
- **暂停 Capslock2 / 恢复 Capslock2** — 暂停/恢复键盘层；暂停后再次按 `Caps+Esc` 或点此菜单恢复。暂停期间普通 Caps 键恢复为原生 CapsLock 行为（只切换大小写，不恢复层）
- **重载脚本** — 完整重载脚本与配置（改了 `lib/*.ahk` 后用这个）
- **诊断...** — 健康自检：版本/AHK、配置路径与只读状态、钩子/修饰层/暂停/锁定、键位告警、开机启动、前台进程与提权、后台托管明细、最近警告/错误；可一键复制、打开日志或配置目录
- **更多** — 低频入口：
  - **重载配置** — 只重读 `Settings.ini`
  - **打开文件夹** — 配置文件夹 / 脚本文件夹 / 错误日志
  - **消息级别** — 调试（全部）/ 普通 / 仅警告 / 禁用（单选）
  - **选项** — 全屏时禁用 / 开机启动 / 以管理员身份运行 / 代理设置...
  - **关于 Capslock2...** — 版本、配置/脚本路径、GitHub
- **退出 Capslock2** — 退出应用（会清理热键/定时器）

托盘图标灰色表示已暂停；悬停显示运行状态、配置路径（过长时中间省略）、当前修饰层、钩子状态和后台托管运行数。

## 文件结构

发布包（release zip）内容：

```
capslock2.ahk             入口文件（运行时指令、钩子、App().Start()）
Settings.ini.example      默认配置样例
README.md / README-EN.md / FAQ.md / CHANGELOG.md / LICENSE
assets/                   横幅、示意图、截图、社交预览
lib/
  bootstrap.ahk           include 顺序
  user.ahk                自定义适配器扩展点
  core/                   纯逻辑：schema、键位解析、路径、结果/日志
  platform/               窗口、HTTP、剪贴板/进程/代理、InputHook、自启
  services/               配置、键位、Caps 状态机、Managed、翻译、Python
  ui/                     通知、托盘、设置、诊断、Managed 面板、翻译弹窗
  app/                    组合根、TaskHost、热键绑定、内置适配器
  vendor/json.ahk         JSON 解析（cocobelgica/AutoHotkey-JSON）
icon/
  capslock2.ico           托盘图标（黄色闪电 — 运行中）
  capslock2-suspend.ico   托盘图标（灰色闪电 — 已暂停）
```

用户配置在 `%LOCALAPPDATA%\Capslock2\Settings.ini`（可用 `--config` 指定），不在包内；仓库另有 `tests/`、`tools/`、`docs/`，不随发布包分发。

## 开发

```powershell
# 语法检查 + 单元/集成测试 + 结构闸门
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1
```

架构说明见 [docs/architecture.md](https://github.com/matrix1001/Capslock2/blob/main/docs/architecture.md)；`lib/user.ahk` 是唯一的用户适配器扩展点。发布包包含运行所需的 `capslock2.ahk`、`lib/`、`icon/`、`assets/`、README/README-EN、FAQ、CHANGELOG、LICENSE 和 `Settings.ini.example`，不含测试与构建脚本。

## 下载与发布

- 最新版：[GitHub Releases](https://github.com/matrix1001/Capslock2/releases/latest)
- 问题反馈：[GitHub Issues](https://github.com/matrix1001/Capslock2/issues)
- 每个 release 提供 `Capslock2-v3.1.0.zip` 和 `SHA256SUMS.txt`；zip 内含脚本、`lib/`、图标、示意图、截图与文档，需要先安装 AutoHotkey v2.0.33+。
- 发布流程：开发分支上准备 → 测试通过 → `main` 上一个 release 提交 → tag → push。仓库不附带 exe。

## 环境要求

- Windows 10 1809 或更高
- [AutoHotkey v2.0.33+](https://www.autohotkey.com/)（测试基线 2.0.33；2.1 未验证）
- Python 3.x（可选 —— 用于 `TestPython`/自定义 Python 适配器）

## 许可

MIT License。可自由使用、修改、分发，包括商业用途；保留版权和许可声明即可。

`lib/vendor/json.ahk` 来自 [cocobelgica/AutoHotkey-JSON](https://github.com/cocobelgica/AutoHotkey-JSON)，遵循其原始许可。
