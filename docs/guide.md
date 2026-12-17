# Capslock2 使用指南

> [README](../README.md) · [English guide](guide-en.md) · [FAQ](../FAQ.md)

这里是 README 的完整手册：工作原理、设置、默认键位、配置参考、AI、翻译、后台托管、系统托盘，以及开发与发布说明。想快速了解或看界面动图，请回到 [README](../README.md)；常见问题见 [FAQ](../FAQ.md)。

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

## 设置界面

右键托盘图标 → **设置...**，打开 6 标签页编辑器：

| 标签页 | 功能 |
|--------|------|
| **基础** | 管理员模式、开机启动、全屏时禁用、**监控脚本变更 / 监控配置变更**、**界面语言**、**紧急退出键**、Python 路径（浏览）/ 超时、代理模式、消息级别、Caps 短按、双击锁定层与间隔 |
| **键位** | 按键 → 函数列表：增删改、查找；键位层新建 / **从窗口** / 重命名 / 删除 |
| **窗口** | `[Switch]` 命名窗口：**选择窗口** 自动填名称和匹配串，编辑 / 删除 / **测试** |
| **后台托管** | `[Managed.*]`：添加 / 编辑 / 删除，类型、进程 / 计划任务 / 服务、启动/停止命令、打开界面、打开面板 |
| **翻译** | 源语言 / 目标语言 / MyMemory Key / **缓存条数** |
| **AI** | 启用开关、BaseUrl、模型、API Key、超时与长度上限、**最多轮数**、**测试连接 / 清空缓存 / 清空提示词历史**、**动作列表**（添加 / 编辑 / 删除 / 排序；提示词、模型、输出上限、温度和置顶可改；输入窗也可直接存为动作） |

键位编辑对话框支持 **按键捕获**、适配器下拉与参数提示；保存前会校验：重复键、未知适配器、参数个数不符、窗口重名/非法名称/空匹配、后台托管条目缺字段都会被拦下。设置窗口底部状态栏可复制，键位/托管对话框内也会显示可复制的错误文本。

设置窗口、子对话框、键位编辑窗、诊断、托管面板、关于窗口、系统代理编辑窗和“保存为动作”小窗使用统一的深色外观：标题栏通过 DWM 深色属性处理，原生控件使用 Windows 深色主题。设置流程和首次运行中的确认/输入提示改为自定义深色对话框（Enter/Esc、owner 居中），不再弹出系统 MsgBox/InputBox；缺少原生深色控件支持的系统会回退到深色背景。

**导出... / 导入...**：导出包含未保存的修改；导入先解析配置文件、列出警告，确认后覆盖并保留 `.bak`。关闭窗口有未保存确认；配置文件在窗口打开期间被外部修改时，保存前会提示。**重载** 丢弃编辑并从磁盘读取，在原位置刷新窗口；设置窗会按光标所在屏幕打开并在本次运行内记住位置，Esc 可关闭，子对话框可按 Esc 取消、在单行输入框按 Enter 确认。

> 手改 `Settings.ini` 后，默认 `SettingMonitor=1` 会在约 1 秒内自动重载；用设置窗口保存会按 schema 规范化，注释和顺序不保留（见 [FAQ](../FAQ.md#ini-normalization)）。

> **选择窗口**：点击后出现全屏暗色遮罩，鼠标指向的窗口会被蓝色细框高亮，提示窗第二行显示窗口标题和进程名。左键选择（该点击不会传给目标窗口）会打开编辑对话框，自动填入 **名称 + 完整路径 + `ahk_exe` + `ahk_class`**；Esc 或右键取消。设置窗口保持可见。

### 三个常用流程

1. **添加窗口切换**：设置 → 窗口 → 选择窗口 → 确认名称/匹配 → 确定 → 保存；再到 键位 → 添加，适配器选 `Window`，参数填条目名（详见 [命名窗口](#named-windows)）。
2. **给某个应用单独改键**：设置 → 键位 → 从窗口 → 点目标窗口 → 在新建/选中的 `[Keymap_<进程>]` 层里添加绑定（详见 [应用级覆盖](#app-overrides)）。
3. **添加后台托管**：设置 → 后台托管 → 添加 → 选择类型并填写字段 → 确定 → 保存；之后在托盘或面板里启停（详见 [后台托管](#managed)）。

<a id="managed"></a>

## 后台托管（Managed）

托盘 **后台托管** 子菜单和 **后台托管面板** 可以查看/启停后台程序，无需再记命令行；面板支持 **全部启动 / 全部停止**，状态用 ●/○/…/!/– 标记。

添加条目推荐用 GUI：设置 → **后台托管** → **添加** → 选择类型并填写字段 → **确定** → **保存**。每个条目对应 `Settings.ini` 里的一个 `[Managed.<名称>]` 段。

<details>
<summary><b>手写 [Managed.*]（批量/版本管理）</b></summary>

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

</details>

- `process`：按进程名观测，停止时结束进程；需要 `Process` + `StartCommand`，可选 `StopCommand`。上面的 Syncthing 示例用这个；Syncthing 的 Task 只负责登录启动，`StopCommand` 用 `taskkill /T` 连 monitor 子进程一起结束；
- `task`：仍支持“任务动作本身就是一个进程”的场景，通过 Task Scheduler 观测/启停；
- `service`：状态查询不需要管理员；Capslock2 未提权时，启停会**弹出 UAC**（不在后台整体提权），已以管理员运行时直接执行；
- 条目名就是显示名；GUI 保存后按字母序写入 INI（手改 INI 时以文件顺序为准）；
- `OpenUI` 可选，面板里可一键打开 Web UI。

## 翻译弹窗

选中文本按 `Caps+T`，弹出暗色浮窗：可拖动，**复制** 一键复制译文，译文过长可在框内滚动；翻译中按 `Esc` 或 ✕ 会取消当前请求并关闭，完成后再按 `Esc` 或 ✕ 关闭。

使用 [MyMemory](https://mymemory.translated.net/)（免费、无需 API Key）：单次最多 **500 个 UTF-8 字节**（约 160 个汉字），超出会提示过长；默认语言对是 `en → zh-CN`，可在设置 → 翻译里改。文本通过 HTTPS 发往 MyMemory，请勿翻译敏感内容。

重复翻译同一段内容会命中内存缓存，不再发请求（设置 → 翻译 → **缓存条数**；对应 `[Trans] CacheSize=50`，范围 0–500，设为 `0` 关闭；缓存只在内存里，退出即清）。

取词优先走标准 Windows `Edit` 的原生消息（不占用剪贴板）；其他应用回退剪贴板；标准 `Edit` 密码框直接拒绝取词并提示“密码框不支持取词”。遇到问题见 [FAQ.md](../FAQ.md)。

## AI 动作（DeepSeek / 兼容接口）

选中文本后按 `Caps+S`，动作菜单出现在光标附近：顶部有 `AI` 标记和“动作”标题，底部固定 **输入提示词…** 行与键盘提示。点一项（或用 `↑`/`↓` 选择后按 `Enter`）就会把选中文本发给模型；默认有 **翻译、译成英文、解释、总结、润色、回复、审查** 七项。菜单不会抢焦点，所以点完动作再取词仍然有效。
- **通用小助手**：按 `Caps+B`（默认 `b=AiAssistant`）打开一个不依赖选中文本的对话窗口，打开后直接聚焦输入区；支持多轮对话、停止、失败恢复与轮数上限，使用当前模型设置和内置的通用助手提示词，不写缓存。关闭即清空。

- **提示词可改**：每个动作的 `Prompt` 就是发给模型的系统提示词；留空表示使用内置的本地化默认值（中文界面中文、英文界面英文）。提示词里可写 `{{app}}`、`{{window}}`、`{{clipboard}}`，发起动作时分别替换为来源应用的进程名、窗口标题和剪贴板文本；只有写了对应占位符才会读取，值按 `[AI] MaxInputChars` 截断，之后的追问沿用同一值。
- **上下文可见与确认**：结果窗会在原文下方显示本次带入的上下文摘要（应用、窗口标题、剪贴板预览）；动作提示词含 `{{clipboard}}` 且剪贴板非空时，发送前会弹出确认窗口展示动作和上下文，取消则不发送；命中缓存时不会重复确认。没有使用占位符就没有摘要。
- **默认动作不读上下文**：默认七项动作和小助手的提示词都不含 `{{app}}` / `{{window}}` / `{{clipboard}}`，所以默认不会读取额外上下文，也不会出现上下文摘要。想试摘要，可编辑某个动作的提示词加入占位符，或在 `Caps+S` 菜单的“输入提示词…”里写一个含占位符的临时提示词。
- **自绘浮窗可拖动**：翻译结果窗、AI 结果窗/小助手、输入提示词窗和动作菜单都可以按住顶部标题区域（标题文字、左上角 AI 标记等）拖动；标题行里的关闭、复制、执行等按钮仍然只执行原动作。
- **结果窗不跳动**：AI 结果窗在回答到达、重新生成、收起/展开原文或发送追问时，窗口高度和底部输入区会平滑变化；点击重新生成/重试、发送、停止或聚焦输入区后，窗口固定在当前位置，后续内容变化不再挪动标题栏。
- **动作级参数与置顶**：设置 → AI 的动作编辑可单独填 **模型**、**最大输出** 和 **温度**，留空使用全局值；勾选 **置顶到菜单** 后，该动作在 Caps+S 菜单里排在前面并标上 `★`，其余动作仍按文件顺序显示。
- **滚动与临时提示词**：动作多于 9 个时用鼠标滚轮滚动，右侧细条显示位置；菜单底部固定一行 **输入提示词…**，点它弹出输入窗，可以为这一次临时写一条 prompt。输入窗顶部显示标题与“将作为系统提示词发送给模型”的说明，支持 Enter 发送、Shift+Enter 换行、Esc 取消；选中文本会先被读出，不会因为输入窗抢焦点而丢失。自定义提示词也可使用这些占位符。
- **结果窗**：显示整段对话（原文、每轮追问和每轮回答）。顶部是 `AI` 标记、动作名和“第 n/m 轮”；第二行是 **重新生成**、**复制回答**（最近一条最终回答）和 **复制全部**（完整对话），失败时左侧变为 **重试**。底部固定一个内联聊天输入区（“输入追问…” + **发送**），支持 Enter 发送、Shift+Enter 换行；结果窗显示期间可按 `Ctrl+Enter` 把焦点放进输入区，输入内容超过两行时出现滚动条。原文较长时默认折叠，可通过标题行的 **展开原文** /**收起原文** 切换；折叠只影响显示，复制全部仍包含完整原文。对话区文字可滚动并可用鼠标选择；页脚提示当前操作，并标明“会话仅保留在内存”。
- **多轮追问**：回答后直接在结果窗底部的输入区写后续指令，按 Enter 或点 **发送**。发送时会把原文、之前的回答和追问一起发给模型；结果窗原地显示整段对话并滚动到最新回答。整段会话只保存在内存中，关闭结果窗或切换动作即结束。生成中仍可先在输入区打字，发送按钮会变成 **停止**；按 `Esc` 或点停止会取消当前请求（首轮请求直接关闭结果窗，追问或重新生成则回到上一轮回答，输入区草稿保留）。失败时结果窗保留对话并提供 **重试**；也可以直接输入新内容发送，这会丢弃失败轮次并继续对话（首轮失败时新内容会替换原文）。达到 `[AI] MaxTurns` 上限（默认 5，范围 1–20，含第一轮，可在设置 → AI 修改）后输入区显示“已达上限”。追问不会写入提示词历史，也不能保存为动作。
- **提示词历史**：输入窗里按 `Ctrl+↑`/`Ctrl+↓` 翻阅最近 10 条手动提交过的提示词；历史保存在 `[AI] PromptHistory`（单行 JSON），设置 → AI 会显示条数并可清空。只记录临时提示词，不记录追问。
- **保存为动作**：输入窗里的“保存为动作”会弹出标签和可改的动作 ID 小窗；保存后动作立即启用并出现在菜单里，当前提示词不会自动发送。
- **动作可增删**：设置 → AI → 添加，或从输入窗“保存为动作”；设置里的列表顺序是文件顺序，Caps+S 菜单会先显示置顶动作。动作名称（也就是 `AiAction` 的参数）只能用字母、数字、`_`、`-`，最长 32 个字符。
- **测试连接与缓存**：设置 → AI 的“测试连接”会用当前表单里的 BaseUrl、模型、API Key、超时，以及设置窗“基础”页当前选择的代理模式发一次极小请求，不需要先保存或先启用 AI；**清空缓存** 会清空内存中的 AI 回答缓存。缓存只覆盖第一轮，追问和重新生成不读写缓存。
- **瞬时失败自动重试**：请求超时、网络错误，或服务器返回 HTTP 408 / 425 / 429 / 5xx 时，结果窗保持“正在生成…”并在约 1 秒后自动重试一次；第二次仍失败才显示错误并保留“重试”。其他 4xx、参数、上下文过长和解析错误不重试。超时也会重试一次，因此最坏等待时间接近单次超时的两倍；等待重试期间可以按 Esc 或“停止”取消。
- **默认关闭**：第一次启用会确认一次。API Key 以明文保存在 `Settings.ini` 里，导出配置会带上它，分享前记得清空。
- **兼容 OpenAI 协议**：`BaseUrl` 可以填 `https://api.deepseek.com`（默认）、`https://api.openai.com/v1`、自建网关，或本机模型 `http://127.0.0.1:11434/v1`（Ollama）、`http://127.0.0.1:1234/v1`（LM Studio）。本机地址不需要 Key。
- **没有流式输出**：请求完成才显示结果。生成期间结果窗保留当前对话，在对话区显示占位，并在底部显示动态的“正在生成…”提示；`Esc` 可以取消。每条输入（选区或追问）上限默认 4000 字符，输出 800 tokens，可在设置 → AI 调整。
- **翻译方向由动作决定**：`Translate` 固定译成中文，`TranslateEn` 固定译成英文；想换语言就复制一个动作改提示词。

```ini
[AI]
Enabled=1
BaseUrl=https://api.deepseek.com
Model=deepseek-chat
ApiKey=sk-...
Timeout=60
MaxInputChars=4000
MaxTokens=800
MaxTurns=5
CacheSize=20
; PromptHistory 由输入窗自动维护（最多 10 条，JSON）；通常不用手改

[AI.Action.Translate]
Enabled=1
; Label= 和 Prompt= 留空就用内置默认；写了就覆盖

[AI.Action.todo]
Enabled=1
Label=提待办
Prompt=请从以下内容里提取所有待办事项，按负责人和截止时间整理成列表，只输出列表。
; 可选：动作级参数（留空/省略用全局值）；Favorite=1 置顶到菜单前面
; Model=deepseek-reasoner
; MaxTokens=1200
; Temperature=0.2
```

默认键位是 `s=AiMenu`（动作菜单）和 `b=AiAssistant`（小助手）；想直接绑单个动作，写 `x=AiAction(todo)`。动作定义在 `[AI.Action.<名称>]` 段里；段在文件中的先后顺序决定菜单顺序，置顶动作会先显示。

## 默认键位

> 下表都是 Caps 层组合键：`Alt+1` 表示按住 Caps 再按 Alt+1；单独写 `Esc` 表示 `Caps+Esc`。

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

快速窗口的绑定只在本次运行有效；重启后需要重新用 `Alt`+`1..5` 绑定。

### 功能

| 按键 | 功能 |
|------|------|
| `t` | 翻译选中文本 |
| `s` | AI 动作菜单（需先启用 AI） |
| `b` | AI 小助手（需先启用 AI） |
| `c` / `v` | 复制 / 粘贴（Ctrl+Ins / Shift+Ins） |
| `up` / `down` / `滚轮` | 音量控制 |

### 系统

| 按键 | 功能 |
|------|------|
| `Alt`+`R` | 完整重载脚本/配置 |
| `Alt`+`P` | 系统代理开关 |
| `Alt`+`S` | 测试 Python 集成 |
| `Esc` | 暂停/恢复 Capslock2 |

锁定态下 `Caps+Esc` 只解锁，不暂停；要暂停请解锁后再按一次，或用托盘菜单。

短按 CapsLock（<250ms，且没有触发任何绑定）默认切换大小写状态。设置 → 基础 → **Caps 短按** 提供“切换 CapsLock / 切换输入法 / Esc”三个预设；其他动作仍需手改 INI，写法和 `[Keymap]` 一样（当前自定义值会保留在下拉里）：

```ini
[Basic]
ShortPress=ToggleCapsLock        ; 默认：切换大小写
; ShortPress=Send(^{Space})      ; 切换输入法
; ShortPress=Send({Esc})
```

双击 CapsLock（两次短按，间隔在 300ms 内）进入**修饰层锁定**：不用按住 Caps 也能直接触发 `[Keymap]` 绑定，`Esc` 或再点一下 Caps 退出。设置 → 基础 可勾选/取消 **双击 Caps 锁定层**，并在 **双击间隔 (ms)** 里调整判定窗口（对应 `DoubleTapLatch` / `DoubleTapMs`）。双击进入锁定状态时不会重复执行自定义短按动作；默认 `ToggleCapsLock` 会自动补一次，保持 CapsLock 状态不变。

## 配置

### 配置文件位置

`Settings.ini` 按下面的顺序解析：

1. `--config "<路径>"`（或 `--config=<路径>`）——在快捷方式里显式指定，最可靠
2. `%LOCALAPPDATA%\Capslock2\Settings.ini`——默认位置，首次运行自动生成

程序不会把配置写进脚本所在目录，避免机器相关的设置混进 Git 仓库。默认位置已经固定，只有想换位置时才需要 `--config`。已有 Startup 快捷方式不会因为一次“无参数启动”而被悄悄改指向默认配置；要切换配置，请用 `--config` 启动一次。

启动参数：`--config <路径>`、`--no-autostart`、`--safe-mode`。`--safe-mode` 不安装输入钩子和热键、不加载 `user.ahk`、不改开机自启，只保留托盘、设置和诊断；配置损坏或 Caps 钩子异常时用它启动。紧急退出键默认 `Ctrl+Alt+Shift+Esc`：设置 → 基础 → 紧急退出键可选 `Ctrl+Alt+Shift+Esc`（默认）/ `Ctrl+Alt+Esc` / `Ctrl+Shift+Esc` / 禁用；自定义组合仍可改 `[Basic] PanicHotkey`（留空禁用）。安全模式下紧急退出键仍然有效。

界面语言：设置 → 基础 → 界面语言（跟随系统 / 中文 / English），保存后会询问是否立即重载脚本；也可以直接改 `[Basic] Language`，再从托盘 → **重载脚本**。英文覆盖托盘、设置、对话框、诊断、关于、托管面板、翻译浮窗和通知；INI 键名、适配器名和底层 Win32/COM 错误保持原文。适配器帮助文本在启动时注册，切换语言后**必须重载脚本**才会更新。

`SettingMonitor=1`（默认）时，手改 `Settings.ini` 会在约 1 秒内自动重载；`ScriptMonitor=1` 时，`lib/` 的改动会提示重载脚本。两者都可以在 设置 → 基础 关闭。

管理员模式：设置 → 基础 → **以管理员身份运行**；保存后需重启，启动时会请求 UAC，取消则继续普通权限。代理模式：设置 → 基础 → **代理模式**（不使用 / 系统 / 强制），只影响 Capslock2 自己发出的翻译和 AI 请求，不会改系统代理，三档含义见 [FAQ](../FAQ.md#proxy-mode)。

一个显式指定的快捷方式示例：

```
Target:       C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe
Arguments:    "D:\path\to\capslock2.ahk" --config "D:\config\capslock2\Settings.ini"
```

<a id="named-windows"></a>

### 命名窗口 (`[Switch]`)

先定义“按名字能找到/启动哪个窗口”，再把名字绑到按键。推荐用 GUI：

1. 设置 → **窗口** → **选择窗口**。
2. 设置窗口会隐藏；点目标窗口（`Esc`、右键或 15 秒超时取消）。
3. 对话框自动填入：
   - **名称**：默认取进程名，可改；
   - **匹配**：完整路径 + `ahk_exe` + `ahk_class`；
   - 顶部显示窗口标题，确认没点错。
4. **确定** → **保存**；选中条目点 **测试**，确认能激活/启动。
5. 到 **键位** → **添加**，适配器选 `Window`，参数填条目名；或者手写 `x=Window(VSCode)`。

添加后不会自动绑键；`[Switch]` 只负责“怎么找到窗口”，按 `Caps+x` 触发的是 `[Keymap]` 里的 `Window(条目名)`。

<details>
<summary><b>手写 [Switch]（批量/版本管理）</b></summary>

格式：`[启动路径] [ahk_exe 进程名] [ahk_class 窗口类名]`；三段都可省略，但至少要有一段，否则条目无效（保存时会拒绝空匹配）。

```ini
[Switch]
; 简单程序（exe 在 PATH 中；匹配条件自动取 ahk_exe notepad.exe）
NotePad=notepad.exe
Taskmgr=C:\Windows\System32\taskmgr.exe

; 精确匹配（exe + class，避免找错窗口）
Edge=msedge.exe ahk_exe msedge.exe ahk_class Chrome_WidgetWin_1
Terminal=WindowsTerminal.exe ahk_exe WindowsTerminal.exe ahk_class CASCADIA_HOSTING_WINDOW_CLASS
VSCode=Code.exe ahk_exe Code.exe ahk_class Chrome_WidgetWin_1

; 完整路径 + 精确匹配（推荐写法，最稳妥）
DOpus=C:\Program Files\GPSoftware\Directory Opus\dopus.exe ahk_exe dopus.exe ahk_class dopus.lister
```

- `启动路径`：用于启动程序（完整路径或 PATH 中的名称）；省略时从 `ahk_exe` 推断；
- `ahk_exe`：精确匹配进程名（如 `msedge.exe`）；
- `ahk_class`：精确匹配窗口类名（防止匹配到不可见窗口）；只写 `ahk_class` 时能匹配/激活，但没有启动路径；
- 只写 `notepad.exe` 这类简单值时，启动路径就是它，匹配条件自动变成 `ahk_exe notepad.exe`；
- 示例里的 `msedge.exe` / `Code.exe` 能不能直接启动取决于 PATH 和安装方式；用 **选择窗口** 会填完整路径，最稳。

</details>

### 键位 (`[Keymap]`)

推荐用 设置 → **键位** 的列表和编辑对话框：**添加/编辑** 支持按键捕获、适配器下拉与参数提示；下面的 INI 写法适合批量/版本管理。

键位格式：`按键=函数名` 或 `按键=函数名(参数)`。同时按住 Alt 和 Win 时按 Alt 层处理。支持以下几种写法：

```ini
[Keymap]
; --- 发送按键（AHK 内置 Send）---
h=Send({Left})                     ; 单键：光标左移
f=Send("^+{Esc}")                  ; 组合键：Ctrl+Shift+Esc（任务管理器）
x=Send("^{x}")                     ; 剪切

; --- 启动程序（通过 [Switch] 定义 + Window 适配器）---
n=Window(NotePad)                  ; 启动/激活/最小化 [Switch] 里的 NotePad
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
e=Window(DOpus)                    ; 启动/激活/最小化 [Switch] 里的 DOpus
r=Window(Terminal)                 ; 启动/激活/最小化 Terminal
a=Window(Edge)                     ; 启动/激活/最小化 Edge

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

> 默认配置的 `Send` 带有 `{Blind}`（保留 Alt/Win 状态）；手写 `alt_`/`win_` 层时建议照做。

> 例：`a=Window(Edge)` 需先在 `[Switch]` 定义 `Edge`。保存后默认会自动重载，按 `Caps+a` 启动、切换或最小化。

### 内置函数参考

| 函数 | 说明 | 示例 |
|------|------|------|
| `Window(name)` | 启动/激活/最小化命名窗口 | `e=Window(VSCode)` |
| `QWindow(idx)` | 切换/最小化数字键绑定的窗口（本次运行有效） | `1=QWindow(1)` |
| `QWindowBind(idx)` | 绑定当前窗口到数字键（本次运行有效） | `alt_1=QWindowBind(1)` |
| `WindowKill()` | 关闭当前活动窗口 | `g=WindowKill` |
| `WindowToggleOnTop()` | 切换窗口置顶状态 | `space=WindowToggleOnTop` |
| `SameWindowSwitch()` | 同应用多窗口间循环（如多个 VS Code、多个记事本） | `tab=SameWindowSwitch` |
| `TranslateSelected()` | 翻译选中文本（MyMemory API） | `t=TranslateSelected` |
| `AiMenu()` | 打开 AI 动作菜单（需先启用 AI） | `s=AiMenu` |
| `AiAssistant()` | 打开 AI 小助手（无需选区） | `b=AiAssistant` |
| `AiAction(name)` | 直接执行一个 AI 动作，`name` 是 `[AI.Action.<名称>]` 的名称 | `x=AiAction(todo)` |
| `ToggleCapsLock()` | 切换 CapsLock 状态（短按默认动作） | `alt_c=ToggleCapsLock` |
| `ToggleProxy()` | 开关系统代理 | `alt_p=ToggleProxy` |
| `ToggleSuspend()` | 暂停/恢复 Capslock2 | `esc=ToggleSuspend` |
| `ReloadScript()` | 完整重载脚本与配置（重启进程） | `alt_r=ReloadScript` |
| `ToggleManaged(name)` | 启动/停止 `[Managed.<名称>]` 中的条目 | `alt_t=ToggleManaged(Syncthing)` |
| `ManagedPanel()` | 打开后台托管状态面板 | `alt_m=ManagedPanel` |
| `ManagedStatus(name)` | 通知当前状态 | `ManagedStatus(Syncthing)` |
| `ShowDiagnostics()` | 打开诊断面板 | `alt_d=ShowDiagnostics` |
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
- `lib/` 的变化会被监控并提示重载；`user.ahk` 的改动需要重载脚本。

<a id="app-overrides"></a>

### 应用级覆盖 (`[Keymap_<app>]`)

推荐用 GUI：设置 → **键位** → **从窗口** → 点目标窗口；Capslock2 会按进程名创建/选中 `[Keymap_<进程名>]` 层，再在列表里添加绑定。已存在同名层时直接切换，不会覆盖。

不同应用里同一个按键做不同的事，也可以手写：

<details>
<summary><b>手写 [Keymap_&lt;app&gt;]（批量/版本管理）</b></summary>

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

</details>

### Python 脚本

> **注意：** Python 集成是可选功能，不配置不影响其他功能。目前用于 `TestPython` 和 `lib/user.ahk` 里的自定义适配器。

推荐用 GUI：设置 → 基础 → **Python 路径**（可点“浏览...”选择 `python.exe`），超时在同一页设置（1–300 秒）。也可以手改：

```ini
[Basic]
Python=C:\path\to\python.exe       ; 可选，不填则不启用 Python 功能
PythonTimeout=10                   ; 可选，默认 10 秒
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
- **后台托管（2/3）** — 子菜单显示每个条目的状态（● 运行 / ○ 停止 / … 进行中 / ! 错误 / – 禁用），点击条目启停；顶部有 **打开后台托管面板...**，底部有 **全部启动 / 全部停止**
- **暂停 Capslock2 / 恢复 Capslock2** — 暂停/恢复键盘层；暂停后再次按 `Caps+Esc` 或点此菜单恢复（锁定态下 `Caps+Esc` 只解锁，要先解锁）。暂停期间普通 Caps 键恢复为原生 CapsLock 行为（只切换大小写，不恢复层）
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

## 安全与隐私

- Caps 层只在按住 Caps 或处于锁定态时生效；默认全屏时整体禁用（取消勾选 设置 → 基础 → 全屏时禁用 即可在全屏使用）。未绑定的**键盘键**会被拦截，不会误触前台应用；标准 `Edit` 取词不占用剪贴板，标准 `Edit` 密码框拒绝取词。
- 翻译会把选中文本通过 HTTPS 发往 MyMemory；启用 AI 后，AI 动作会把选中文本发往 `[AI] BaseUrl` 指向的服务（默认 DeepSeek），继续追问时原文、之前的回答和追问内容会一起再次发送。两者都只在按键触发时发送，密码框拒绝取词；Capslock2 没有遥测，不上传配置或按键记录。提示词历史、动作定义和设置只保存在本机 `Settings.ini`；多轮对话只在当前结果窗内保留，不写入配置。若动作提示词里显式写了 `{{app}}`、`{{window}}` 或 `{{clipboard}}`，对应的应用名、窗口标题或剪贴板文本也会发送；它们只在占位符存在时读取，并按 `[AI] MaxInputChars` 截断。 若动作提示词用了 `{{clipboard}}` 且剪贴板非空，发送前会先弹出确认框展示动作和上下文；结果窗里也会显示本次带入的上下文摘要。
- 管理员权限窗口需要 Capslock2 也以管理员运行（Windows UIPI）；勾选 设置 → 基础 → 以管理员身份运行 后保存并重启（启动时请求 UAC），否则 Caps 层在这些窗口里不可用。

## 和其他工具对比

<details>
<summary><b>展开对比表（截至 2026-12）</b></summary>

| | Capslock2 | [capslock+](https://github.com/wo52616111/capslock-plus) | [CapsLockX](https://github.com/snolab/CapsLockX) | [Capslock-Plus-Lite](https://github.com/Ori-Replication/Capslock-Plus-Lite-AHK2) |
|---|---|---|---|---|
| **形态** | AutoHotkey v2 单进程，Windows 10/11 | AutoHotkey（仓库已标注由 Capslox 接棒） | Rust 跨平台 2.0 | AutoHotkey v2 轻量文本编辑复刻 |
| **键位来源** | `Settings.ini` + 6 标签页 GUI | 脚本内函数/命名约定 | 配置文件 | 脚本硬编码 |
| **修饰层** | Caps / Caps+Alt / Caps+Win | Caps 单层 | 多触发簇（层数未核实） | 单层（文本编辑复刻） |
| **GUI 设置** | ✅ 6 标签页 + 两个窗口选择器 | — | — | — |
| **应用级覆盖** | ✅ `[Keymap_app]` | — | — | — |
| **翻译** | ✅ MyMemory + 原生取词 | ✅ 有道 | — | — |
| **Python / 托管 / 诊断** | ✅ | — | — | — |
| **平台** | Windows 10/11 | Windows | Windows / macOS / Linux | Windows |
| **额外依赖** | AutoHotkey v2 | AutoHotkey | 原生二进制（Rust，无需运行时） | AutoHotkey v2 |

> `—` = 对方公开文档未提及，不代表一定没有；本表只列可核实项，以各自仓库为准。Capslock2 另有窗口精确匹配、暗色通知/翻译浮窗、代理开关、CapsLock 防卡死自检和文件变更监控，未逐项对比。

</details>

> 对比信息来自各项目公开资料（截至 2026-12），仅供选型参考，以各自最新版本为准。

## 文件结构

发布包（release zip）内容：

```
capslock2.ahk             入口文件（运行时指令、钩子、App().Start()）
Settings.ini.example      默认配置样例
README.md / README-EN.md / FAQ.md / CHANGELOG.md / LICENSE
assets/                   横幅、功能 GIF、社交预览
docs/
  guide.md                完整使用指南
  guide-en.md             English user guide
  architecture.md         架构与维护边界
lib/
  bootstrap.ahk           include 顺序
  user.ahk                自定义适配器扩展点
  core/                   纯逻辑：schema、键位解析、路径、结果/日志
  platform/               窗口、HTTP、剪贴板/进程/代理、InputHook、自启
  services/               配置、键位、Caps 状态机、Managed、翻译、AI、Python
  ui/                     通知、托盘、设置、诊断、Managed 面板、结果浮窗、AI 动作菜单
  app/                    组合根、TaskHost、热键绑定、内置适配器
  vendor/json.ahk         JSON 解析（cocobelgica/AutoHotkey-JSON）
icon/
  capslock2.ico           托盘图标（黄色闪电 — 运行中）
  capslock2-suspend.ico   托盘图标（灰色闪电 — 已暂停）
```

用户配置在 `%LOCALAPPDATA%\Capslock2\Settings.ini`（可用 `--config` 指定），不在包内；仓库另有 `tests/` 和 `tools/`，不随发布包分发。

## 开发

```powershell
# 语法检查 + 单元/集成测试 + 结构闸门
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1
```

架构说明见 [architecture.md](architecture.md)；`lib/user.ahk` 是唯一的用户适配器扩展点。发布包包含运行所需的 `capslock2.ahk`、`lib/`、`icon/`、`assets/`、`docs/`、README/README-EN、FAQ、CHANGELOG、LICENSE 和 `Settings.ini.example`，不含测试与构建脚本，因此 `tools\managed-task-smoke.ps1` 只在仓库内可用：

```powershell
# 计划任务 smoke test（仓库内，普通终端）
powershell -File tools\managed-task-smoke.ps1
```

## 下载与发布

- 最新版：[GitHub Releases](https://github.com/matrix1001/Capslock2/releases/latest)
- 问题反馈：[GitHub Issues](https://github.com/matrix1001/Capslock2/issues)
- 每个 release 提供 `Capslock2-v<版本>.zip` 和 `SHA256SUMS.txt`；zip 内含脚本、`lib/`、图标、功能 GIF 与文档，需要先安装 AutoHotkey v2.0.33+。
- 发布流程：开发分支上准备 → 测试通过 → `main` 上新增一个 release 提交（保留已有 release 历史）→ tag → push。仓库不附带 exe。
