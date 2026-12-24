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

右键托盘图标 → **设置...**，打开设置窗口（左侧分类导航，右侧内容区）：

| 分类 | 功能 |
|--------|------|
| **基础** | 管理员模式、开机启动、全屏时禁用、**监控脚本变更（仅脚本版）/ 监控配置变更**、**界面语言**、**界面主题（深色/浅色）**、**紧急退出键**、Python 路径（浏览）/ 超时、代理模式、消息级别、Caps 短按、双击锁定层与间隔 |
| **键位** | 按键 → 函数列表：增删改、查找；键位层新建 / **从窗口** / 重命名 / 删除 |
| **窗口** | `[Switch]` 命名窗口：**选择窗口** 自动填名称和匹配串，编辑 / 删除 / **测试** |
| **后台托管** | `[Managed.*]`：添加 / 编辑 / 删除，类型、进程 / 计划任务 / 服务、启动/停止命令、打开界面、打开面板 |
| **翻译** | 源语言 / 目标语言 / MyMemory Key / **缓存条数** |
| **AI** | 启用开关、BaseUrl、模型、API Key、超时与长度上限、**最多轮数**、**测试连接 / 清空缓存 / 清空提示词历史**、**动作列表**（添加 / 编辑 / 删除 / 排序；提示词、模型、输出上限、温度和置顶可改；输入窗也可直接存为动作） |
| **启动器** | 顶部小页签切换文本片段、自定义命令、文件搜索、剪贴板历史：增删改、ID 只读、基础层快捷键设置/清除、`Enabled`/`Dirs`/`Exclude`、索引状态与重建、`Enabled`/`Limit`、暂停/恢复、清空历史/收藏；显示收藏数量 |

键位编辑对话框支持 **按键捕获**、适配器下拉与参数提示；保存前会校验：重复键、未知适配器、参数个数不符、窗口重名/非法名称/空匹配、后台托管条目缺字段都会被拦下。设置窗口底部状态行显示保存和校验结果；键位/托管对话框内仍会显示可复制的错误文本。

设置窗口、子对话框、键位编辑窗、诊断、托管面板、关于窗口、系统代理编辑窗和“保存为动作”小窗使用统一的深色或浅色外观：标题栏和原生控件随主题切换。设置流程和首次运行中的确认/输入提示改为自定义对话框（Enter/Esc、owner 居中），不再弹出系统 MsgBox/InputBox。

**保存与更多**：窗口底部固定只保留“保存”和“更多”两个按钮；“更多”菜单提供“重载 / 导入... / 导出... / 恢复上次配置...”。每次保存前会把上一份 `Settings.ini` 写为 `.bak`；**恢复上次配置** 可把这一个保存前快照换回来（当前文件会先另存为带时间戳的 `.before-restore-*` 副本）。导出包含未保存的修改；导入先解析配置文件、列出警告，确认后覆盖并保留备份。关闭窗口有未保存确认；配置文件在窗口打开期间被外部修改时，保存前会提示。**重载** 丢弃编辑并从磁盘读取，在原位置刷新窗口；设置窗会按光标所在屏幕打开并在本次运行内记住位置，Esc 可关闭，子对话框可按 Esc 取消、在单行输入框按 Enter 确认。

**配置对比页**：设置侧栏最后一页“配置对比”手动比较当前已保存的配置与随程序发布的 `Settings.ini.example`。页面按“示例新增 / 与示例不同 / 仅你的配置”列出差异；默认显示前两类，勾选“显示仅我的配置项”才显示只存在于自己配置里的自定义项。搜索框按配置项、当前值和示例值过滤，多个空格分隔的关键词需要同时匹配，并与“显示仅我的配置项”叠加生效。只比较生效值：例如示例里有而当前没写、但 schema 默认值已经相同的键不会提示；`ApiKey`、`MyMemoryKey`、`PromptHistory`、Launcher 的固定/最近/位置等敏感或运行状态项不参与比较。示例只是参考，不会自动改配置。选中某个有示例值的差异项后可按“恢复为示例值”，确认后只改这一个键并保存，随后在同一页重载设置。若其他页有未保存修改，对比仍基于已保存的配置，页面底部会提示且恢复按钮暂时禁用；配置被外部修改时需先重载。若示例文件缺失，会提示它应与程序放在同一目录。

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
- **通用小助手**：在启动器里输入问题后按 `Ctrl+Enter` 直接提问；没有本地结果时也可选择“问 AI：查询”候选行，按 `Enter` 直接发送。小助手不依赖选中文本，支持多轮对话、停止、失败恢复与轮数上限，使用当前模型设置和内置的通用助手提示词，不写缓存；关闭即清空。旧版本默认的 `Caps+B` 不再写入新配置的默认键位，`AiAssistant` 适配器仍可手动绑定。

- **提示词可改**：每个动作的 `Prompt` 就是发给模型的系统提示词；留空表示使用内置的本地化默认值（中文界面中文、英文界面英文）。提示词里可写 `{{app}}`、`{{window}}`、`{{clipboard}}`，发起动作时分别替换为来源应用的进程名、窗口标题和剪贴板文本；只有写了对应占位符才会读取，值按 `[AI] MaxInputChars` 截断，之后的追问沿用同一值。
- **上下文可见与确认**：结果窗会在原文下方显示本次带入的上下文摘要（应用、窗口标题、剪贴板预览）；动作提示词含 `{{clipboard}}` 且剪贴板非空时，发送前会弹出确认窗口展示动作和上下文，取消则不发送；命中缓存时不会重复确认。没有使用占位符就没有摘要。
- **默认动作不读上下文**：默认七项动作和小助手的提示词都不含 `{{app}}` / `{{window}}` / `{{clipboard}}`，所以默认不会读取额外上下文，也不会出现上下文摘要。想试摘要，可编辑某个动作的提示词加入占位符，或在 `Caps+S` 菜单的“输入提示词…”里写一个含占位符的临时提示词。
- **自绘浮窗可拖动**：翻译结果窗、AI 结果窗/小助手、输入提示词窗和动作菜单都可以按住顶部标题区域（标题文字、左上角 AI 标记等）拖动；标题行里的关闭、复制、执行等按钮仍然只执行原动作。
- **结果窗不跳动**：AI 结果窗在回答到达、重新生成、收起/展开原文或发送追问时，窗口高度和底部输入区会平滑变化；点击重新生成/重试、按 Enter 发送、按 Esc 取消或聚焦输入区后，窗口固定在当前位置，后续内容变化不再挪动标题栏。
- **动作级参数与置顶**：设置 → AI 的动作编辑可单独填 **模型**、**最大输出** 和 **温度**，留空使用全局值；勾选 **置顶到菜单** 后，该动作在 Caps+S 菜单里排在前面并标上 `★`，其余动作仍按文件顺序显示。
- **滚动与临时提示词**：动作多于 9 个时用鼠标滚轮滚动，右侧细条显示位置；菜单底部固定一行 **输入提示词…**，点它弹出输入窗，可以为这一次临时写一条 prompt。输入窗顶部显示标题与“将作为系统提示词发送给模型”的说明，支持 Enter 发送、Shift+Enter 换行、Esc 取消；选中文本会先被读出，不会因为输入窗抢焦点而丢失。自定义提示词也可使用这些占位符。
- **结果窗**：显示整段对话（原文、每轮追问和每轮回答）。顶部是 `AI` 标记、动作名和“第 n/m 轮”；第二行是 **重新生成**、**复制回答**（最近一条最终回答）和 **复制全部**（完整对话），失败时左侧变为 **重试**。底部固定一个与启动器一致的扁平输入区（左侧 Caps 键帽和输入文字，无发送/关闭/清除按钮），支持 Enter 发送、Shift+Enter 换行；结果窗显示期间可按 `Ctrl+Enter` 把焦点放进输入区，输入内容超过一行时出现滚动条。原文较长时默认折叠，可通过标题行的 **展开原文** /**收起原文** 切换；折叠只影响显示，复制全部仍包含完整原文。对话区文字可滚动并可用鼠标选择；页脚提示当前操作，并标明“会话仅保留在内存”。独立结果窗里，`Tab` / `Shift+Tab` 可在输入区和当前可操作的按钮之间循环，焦点按钮显示 2px 外框，`Enter` / `Space` 执行当前按钮。复制回答、复制全部以及翻译结果复制会短暂显示“已复制”再恢复原标签。
- **粘贴到原窗口**：回答完成后第二行还会出现 **粘贴到原窗口**（`Ctrl+Shift+Enter`）。它只把最近一条最终回答的纯文本发回建立本次 AI 会话的来源窗口：先确认原窗口和进程仍在、权限允许，再激活原窗口、发送粘贴，最后恢复原来的剪贴板；成功后关闭结果窗。原窗口关闭或变化、权限不足、无法激活或粘贴失败时不会写回，而是复制回答到剪贴板并提示原因，结果窗保留。原选区不在了就粘贴到当前光标，并不保证替换原文；从启动器直接展开的同窗聊天没有这个按钮，输入框聚焦时快捷键也不触发。
- **Markdown 渲染**：最终 AI 回答按富文本显示常见 Markdown：标题、粗体/斜体/删除线、行内代码、围栏代码块、有序/无序列表、引用、分隔线、GFM 管道表格和 `http(s)` 链接（显示链接文字和完整 URL）。表格支持 `:` 对齐、表头底色、细边框和单元格内行内格式；列宽按内容分配，长单元格自动换行。超过 5 列或窗口太窄时，整张表回退为等宽原文块。图片只显示说明文字和 URL，不联网加载；原始 HTML 不执行。只渲染 AI 回答，原文、追问和错误保持纯文本；**复制回答** / **复制全部** 仍复制模型返回的原始 Markdown，代码块保留缩进和空行。
- **多轮追问**：回答后直接在结果窗底部的输入区写后续指令，按 Enter 发送。发送时会把原文、之前的回答和追问一起发给模型；结果窗原地显示整段对话并滚动到最新回答。整段会话只保存在内存中，关闭结果窗或切换动作即结束。生成中仍可先在输入区打字，没有发送/停止按钮；按 `Esc` 会取消当前请求（首轮请求直接关闭结果窗，追问或重新生成则回到上一轮回答，输入区草稿保留）。失败时结果窗保留对话并提供 **重试**；也可以直接输入新内容发送，这会丢弃失败轮次并继续对话（首轮失败时新内容会替换原文）。达到 `[AI] MaxTurns` 上限（默认 5，范围 1–20，含第一轮，可在设置 → AI 修改）后输入区显示“已达上限”。追问不会写入提示词历史，也不能保存为动作。
- **提示词历史**：输入窗里按 `Ctrl+↑`/`Ctrl+↓` 翻阅最近 10 条手动提交过的提示词；历史保存在 `[AI] PromptHistory`（单行 JSON），设置 → AI 会显示条数并可清空。只记录临时提示词，不记录追问。
- **保存为动作**：输入窗里的“保存为动作”会弹出标签和可改的动作 ID 小窗；保存后动作立即启用并出现在菜单里，当前提示词不会自动发送。
- **动作可增删**：设置 → AI → 添加，或从输入窗“保存为动作”；设置里的列表顺序是文件顺序，Caps+S 菜单会先显示置顶动作。动作名称（也就是 `AiAction` 的参数）只能用字母、数字、`_`、`-`，最长 32 个字符。
- **测试连接与缓存**：设置 → AI 的“测试连接”会用当前表单里的 BaseUrl、模型、API Key、超时，以及设置窗“基础”页当前选择的代理模式发一次极小请求，不需要先保存或先启用 AI；**清空缓存** 会清空内存中的 AI 回答缓存。缓存只覆盖第一轮，追问和重新生成不读写缓存；开启联网的轮次也直接绕过缓存。
- **瞬时失败自动重试**：请求超时、网络错误，或服务器返回 HTTP 408 / 425 / 429 / 5xx 时，结果窗保持“正在生成…”并在约 1 秒后自动重试一次；第二次仍失败才显示错误并保留“重试”。其他 4xx、参数、上下文过长和解析错误不重试。超时也会重试一次，因此最坏等待时间接近单次超时的两倍；等待重试期间可以按 Esc 取消。
- **默认关闭**：第一次启用会确认一次。API Key 以明文保存在 `Settings.ini` 里，导出配置会带上它，分享前记得清空。
- **兼容 OpenAI 协议**：`BaseUrl` 可以填 `https://api.deepseek.com`（默认）、`https://api.openai.com/v1`、自建网关，或本机模型 `http://127.0.0.1:11434/v1`（Ollama）、`http://127.0.0.1:1234/v1`（LM Studio）。本机地址不需要 Key。默认模型是 `deepseek-flash`；官方端点会显式关闭思考模式（`thinking: {type: "disabled"}`），并把已停用的 `deepseek-chat`/`deepseek-reasoner` 自动映射为 `deepseek-flash`。第三方服务按它自己的模型名填写，不会收到 DeepSeek 专用字段。
- **联网搜索**：默认联网（`[AI] WebSearch=1`，设置 → AI 的“默认联网”可改新会话的初始状态）。聊天标题行的“联网：开/关”只临时切换当前对话（新对话重新读取配置）；生成中不能切换，追问、重试和重新生成沿用当前状态。开启后请求会声明 `deepseek_web_search` 和 `deepseek_read_url` 两个服务端工具，由 DeepSeek 服务端决定是否搜索或读取消息里的链接；仍关闭思考模式，所以是普通联网搜索。搜索/读取时底部显示简要状态，回答完成后引用来源列在独立的“来源”区；来源标题和 URL 会去重，不进入“复制回答”或“复制全部”。追问会原样带回 `server_tool_calls`，联网轮次不读写缓存。只有官方 `api.deepseek.com` 端点且模型为 `deepseek-flash` 时显示和启用；第三方兼容服务不会收到这些工具字段。启动器没有本地结果且可用时会出现两条 AI 候选：第一条是配置的默认模式（标题标明“默认”），第二条是相反模式；`Ctrl+Enter` 直接按默认模式发送。
- **流式输出**：默认边生成边显示（`[AI] Stream=1`，设置 → AI 的“流式输出”可关闭），等待首个字之前仍显示“正在生成…”，随后增量文本会自动跟随到底，完成后换成 Markdown 显示。流式期间对话区保持固定高度，不会随着每个字反复改变窗口大小；流结束或失败后才恢复自适应高度。服务不支持流式而返回普通 JSON 时会自动按原格式解析；若网关以 400/404/405/415/422/501 拒绝流式参数，会自动改用非流式请求重发一次。失败时错误信息会带上服务端返回的原因摘要；`Stream=0` 则始终使用非流式。`Esc` 可以取消，流式生成中取消会立即中止连接和重试。每条输入（选区或追问）上限默认 4000 字符，输出 800 tokens，可在设置 → AI 调整。
- **翻译方向由动作决定**：`Translate` 固定译成中文，`TranslateEn` 固定译成英文；想换语言就复制一个动作改提示词。

```ini
[AI]
Enabled=1
BaseUrl=https://api.deepseek.com
Model=deepseek-flash
ApiKey=sk-...
Timeout=60
Stream=1
WebSearch=1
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
; Model=deepseek-v4-pro
; MaxTokens=1200
; Temperature=0.2
```

默认键位是 `s=AiMenu`（动作菜单）；小助手从启动器直接提问，不再占用默认 `b` 键（仍可手动写 `b=AiAssistant`）。想直接绑单个动作，写 `y=AiAction(todo)`。动作定义在 `[AI.Action.<名称>]` 段里；段在文件中的先后顺序决定菜单顺序，置顶动作会先显示。

## Caps 启动器

按 `Caps+Space` 打开 **Caps 启动器**。面板会暂时释放 Caps 层，搜索框直接获得焦点，可用中文输入法输入；`↑`/`↓` 或 `PageUp`/`PageDown` 选择，`Enter` 执行，`Ctrl+K` 打开当前条目的更多动作，`Esc` 关闭并把焦点还给来源窗口。也可以从托盘菜单的 **Caps 启动器...** 打开。面板在来源窗口所在显示器的水平中线附近打开；没有保存位置时，搜索输入框的垂直中心默认对准工作区中心，只有最大结果列表会超出工作区时才整体上移，结果较少时自动收缩高度。

不输入时，首页按顺序显示固定项、最近使用和已打开的窗口；如果还没有固定项和最近项，会先显示一组常用命令建议。开始输入后切换成统一的搜索列表。搜索范围包括：

- **应用**：用户/公共开始菜单和桌面快捷方式、`shell:AppsFolder` 里的 UWP/MSIX 与注册应用；按原始目标合并重复来源，并补上 App Paths 的可执行文件别名。支持显示名、快捷方式名、exe 名、别名和轻微拼写错误/英文首字母缩写。
- **窗口**：所有可见顶层窗口，以及 `[Switch]` 命名窗口和快速窗口 `1..5`。同一窗口的命名/快速窗口身份会合并成搜索别名。正在运行的应用项，`Enter` 会切到它最近的同进程窗口；在 `Ctrl+K` 中可以选择 **打开新窗口**。
- **Capslock2 命令**：设置、诊断、后台托管面板、打开配置/脚本文件夹、错误日志、重载配置/脚本、暂停/恢复、重建文件索引、暂停/恢复剪贴板记录、全屏禁用、开机启动、关于等。
- **AI 动作**：所有启用的 `[AI.Action.*]`、AI 小助手和临时提示词入口；选中文字后选择 AI 动作，会先关闭启动器并恢复来源窗口，再按原有取词流程执行。
- **后台托管**：按当前状态显示并启动/停止条目；`Ctrl+K` 里可以打开托管界面或托管面板。
- **当前应用生效键位**：基础层和应用覆盖层合并后的绑定，显示键位和动作说明，回车执行同一个绑定（启动器自身的 `Palette` 绑定不会出现）。
- **文本片段、自定义命令、文件名和剪贴板历史**：启用的片段/自定义命令、文件名索引结果和本地剪贴板历史也会参与搜索；具体配置和动作见下文“输入时”各条。
- 输入 `http(s)` URL 或一个存在的路径时，直接出现可打开的 URL/路径结果。

输入时还会在普通结果之前给出本地小工具结果：

- **人民币大写**：纯数字（可带逗号、`¥`/`￥` 或末尾“元”，最多约 9999 亿元，超过两位小数四舍五入到分）会直接出现财务大写结果，例如 `1234.56` → `壹仟贰佰叁拾肆元伍角陆分`。也可以显式输入 `大写 1234.56` 或 `rmb 1234.56`。`Enter` 复制大写结果，`Ctrl+K` 还能复制带“人民币”前缀的版本。
- **计算器**：输入 `2+3*4`、`(2+3)*4`、`sqrt(2)`、`round(3.14159,2)`、`50%*200` 等算式会在顶部显示结果并可直接复制。支持 `+ - * / ^`、括号、百分号后缀及 `sqrt`、`abs`、`round`、`floor`、`ceil`、`min`、`max`、`sin`、`cos`、`tan`、`log`、`ln`、`exp`、`pow` 等常用函数，不执行任何脚本代码。
- **单位换算**：`10 km to mi`、`30 c to f`、`5 gb to mb`、`1 in to cm`、`10公里转英里` 都会给出换算结果；`to`、`in`、`->`、`→`、`转`、`换成` 等分隔写法都可使用。支持长度、重量、温度、数据量（按 1024）和时间；不做联网汇率。
- **网页搜索**：只有显式前缀才出现搜索项：`g 关键词`（Google）、`b 关键词`（Bing）、`bd 关键词`（百度）、`gh 关键词`（GitHub）；`Enter` 用默认浏览器打开搜索，不自动把普通本地查询发到网上。模板在 `[WebSearch]` 的 `g`/`b`/`bd`/`gh` 里配置，URL 必须包含 `{}` 占位符并写成 `http(s)` 地址，留空可禁用该前缀。
- **文本片段**：在 `[Snippet.<名称>]` 中配置 `Label`、`Alias`（逗号分隔）、`Text`、`Enabled`；`Text` 中的 `\n`、`\t`、`\\` 分别表示换行、制表符和反斜杠，并支持 `{{date}}`、`{{time}}`、`{{datetime}}`、`{{clipboard}}` 占位符；日期时间可写自定义格式，例如 `{{date:yyyy-MM-dd}}`、`{{time:HH:mm:ss}}`、`{{datetime:yyyy-MM-dd HH:mm}}`。通过名称或别名搜到后，`Enter` 会恢复来源窗口并粘贴展开后的文本，`Ctrl+K` 可以只复制片段。也可以在 **设置 → 启动器 → 文本片段** 中用图形界面新增、编辑、删除；ID 创建后不能修改。
- **文件搜索**：`[FileSearch]` 的 `Enabled=1` 开启（默认开启）；`Dirs` 为空时索引桌面、文档和下载，也可以填入用 `;`（或 `|`）分隔的目录，支持 `%USERPROFILE%` 这类环境变量。只索引文件名和所在路径，不读取文件内容；最多约 3 万项，隐藏/系统项目、目录重解析点和不可访问的目录会跳过。`Exclude` 默认排除 `node_modules`、`target`、`build` 等常见开发目录（按目录名或绝对路径前缀匹配），可在 **设置 → 启动器 → 文件搜索** 中修改或清空。搜索支持 `ext:pdf,docx` 和 `in:Downloads` 过滤器（大小写不敏感，带空格的值可加引号）；过滤器只影响文件结果，其余关键词仍搜索其他类别。文件/文件夹使用真实系统图标；本次运行内打开过的文件会在后续搜索中优先。索引在后台分块建立，保存在内存中，约 5 分钟后自动重建；重建期间继续使用上一版索引，启动器底部会显示提示。文件/文件夹条目回车打开，`Ctrl+K` 可以打开所在位置或复制路径。
- **剪贴板历史**：默认开启（`[ClipboardHistory]`，`Enabled=1`、`Limit=100`，上限 5–500），只记录纯文本，不记录图片或文件列表；带 Windows 敏感剪贴板排除标记（如部分密码管理器）的内容不会记录，但并非所有应用都会设置这些标记；超过 10 万字符的单条文本不记录。历史单独保存在 `%LOCALAPPDATA%\Capslock2\clipboard-history.json`，不写进 `Settings.ini`。复制过的文本可直接搜索（输入 `剪贴板`、`clipboard` 或 `cb` 可列出最近历史）；`Enter` 把条目重新放回剪贴板、不自动粘贴，`Ctrl+K` 提供“收藏/取消收藏”“复制文本”“粘贴到来源窗口”“删除此条”。收藏条目单独保存、不占普通上限、不会被自动淘汰，清空历史时也会保留，搜索时优先显示。搜索“清空剪贴板历史”可清空未收藏的历史；“暂停/恢复剪贴板记录”只暂停本次运行的新增记录，已有历史仍可搜索。这些开关、上限和操作也在 **设置 → 启动器 → 剪贴板历史**。
- **自定义命令**：在 `[LauncherCommand.<名称>]` 中配置 `Label`、`Alias`（逗号分隔）、`Program`（程序名或完整路径，不要加引号）、`Arguments`（原样追加的参数，引号自行处理）、`WorkingDir`（可省略）、`RunAsAdmin` 和 `Enabled`。`Arguments` 会在启动前展开 `{{date:格式}}`、`{{time:格式}}`、`{{datetime:格式}}` 和 `{{clipboard}}`（只展开一次；带空格时请自行写引号，如 `"{{clipboard}}"`），不经过 `cmd.exe` 拼接，也不是可执行的 AHK 脚本/插件；`RunAsAdmin=1` 会走 Windows 提权。搜到后 `Enter` 恢复来源窗口并启动程序，支持固定/最近使用。可在 **设置 → 启动器 → 自定义命令** 中管理，ID 创建后不能修改。
- **直接触发快捷键**：在 `[Keymap]` 中写 `Snippet(Mail)` 或 `LauncherCommand(OpenDocs)`（ID 是配置段后缀，不区分大小写；含空格等字符时可用引号，如 `Snippet("My Mail")`）。也可以在 **设置 → 启动器** 选中条目后点“设置快捷键”捕获按键，或用“清除快捷键”；它只管理基础层 `[Keymap]` 中指向该条目的绑定，重复设置会替换旧绑定，按键已被其他动作占用时会提示冲突且不覆盖，应用专用 `[Keymap_<应用>]` 不受影响。按下后不打开启动器，直接粘贴片段或运行命令；找不到或已停用时给出非模态提示。不提供默认快捷键。固定项可用 `PalettePin(1)`、`PalettePin(2)`… 按当前固定顺序直接执行（上移/下移固定项会改变槽位对应关系）。

中文内置命令和预置 AI 动作带有拼音首字母别名（如 `sz` 找设置、`zj` 找总结）。`Ctrl+K` 还有“固定到首页”、固定项上移/下移、管理员运行、打开文件所在位置、窗口置顶/最小化/最大化或还原/移到显示器 N/关闭窗口/复制标题等动作；剪贴板条目可收藏/取消收藏。动作子页会标识所属条目，搜索框可继续输入来过滤动作；`Esc` 或点击动作页表头会返回，并恢复原搜索词、选中项和滚动位置。搜索时，如果结果是通过别名、缩写或近似拼写命中的，副标题会补上“别名 …”“首字母缩写”或“近似匹配”之类的来源提示。

首页按“固定 / 最近使用 / 已打开的窗口”分组显示；有搜索词时改为统一扁平列表。鼠标移动会同步高亮当前行，右键可打开动作，结果超出视口时右侧显示细滚动条。搜索输入框只保留左侧的 Caps 键帽和输入文字，没有清除或关闭按钮；按 Esc 关闭。拖动顶部空白或 Caps 键帽可以移动窗口，手动位置会被记住；搜索“恢复启动器居中”或从托盘菜单选择同名项，会清除记忆并恢复按当前窗口所在显示器自动居中。

固定项和最近使用以条目 ID 的 JSON 保存在 `[Palette]` 的 `Pinned`、`Recent` 里；只有手动拖动过窗口才会把屏幕坐标 `[x, y]` 存到 `Position`。不保存搜索词、窗口标题或临时窗口句柄；剪贴板历史单独保存在本地数据文件中，不写进 `Settings.ini`。最近使用只记录可稳定重建的条目（应用、命令、自定义命令、AI、托管、键位、命名窗口、文本片段），不保存临时窗口句柄。设置窗口新增“启动器”页，集中管理文本片段、自定义命令、文件搜索和剪贴板历史。出于避免误触的考虑，退出、以管理员身份重启、全部停止托管等命令不在普通结果里；本版不做插件市场。

启动器结果行默认使用 `[Palette] Renderer=auto`：通常由单画布自绘（搜索框仍是原生 Edit，结果区域只有一个子控件，行内不再有逐项子控件，选择变化只让变化行失效重绘）；当 Windows 报告有屏幕阅读器运行时，启动器自动使用旧的逐控件渲染，便于辅助技术读取每一行。也可以显式写 `Renderer=canvas` 强制新渲染，或写 `Renderer=classic` 强制旧的逐控件渲染；修改后重载脚本生效。

当 AI 已启用时，如果启动器查询没有任何本地结果，列表会出现一条“问 AI：查询”候选行。选中后按 `Enter` 会直接把原查询作为首条用户消息发送给小助手；在启动器里按 `Ctrl+Enter` 也有相同效果，且即使有本地结果也可使用。发送不会读取选区、剪贴板或当前窗口上下文；AI 未启用时不出现候选行。对话不会另开窗口：提交时搜索输入框的屏幕矩形原地保留（位置、宽度、边框不变），搜索结果和页脚隐藏，聊天标题、工具栏和对话区在同一窗口里向上展开；搜索用的原生输入框和聊天输入框是同一个 `Edit` 控件，在原矩形内转为聊天输入后仍可继续追问；两种模式里文字和光标都垂直居中。输入栏在两种模式下都只有 Caps 徽标和输入文字，没有发送、清除或关闭按钮；聊天里按 Enter 发送、Shift+Enter 换行。没有保存位置时，搜索输入框默认位于工作区垂直中央；如果保存的位置太靠上，会先压缩对话区高度并让它内部滚动；若剩余空间仍容不下聊天标题和输入栏，窗口会下移到工作区内，此时输入框不再保持屏幕原位。聊天中按 `Esc` 直接关闭整个面板，不再退回搜索页；生成中按 `Esc` 仍先取消当前请求（若取消后还有已确认的回答，则留在对话中，再按一次 `Esc` 关闭）。

> 默认键位是 `space=Palette`（启动器）和 `alt_space=WindowToggleOnTop`（窗口置顶）。旧配置不会自动获得新键位；如果想用启动器，在 `[Keymap]` 加上 `space=Palette`。保留原来的窗口置顶习惯时，把旧配置的 `space=WindowToggleOnTop` 改成 `alt_space=WindowToggleOnTop`。

## 默认键位

### 截图与 OCR（`Screenshot`）

新配置默认按 `Caps+x` 开始截图，也可从托盘的 **截图...** 进入；旧配置不会自动添加该键，可在 `[Keymap]` 自行写入 `x=Screenshot`（原有 `x` 绑定保持不变）。截图会冻结鼠标所在显示器并进入框选。整屏冻结图作为背景显示，拖动选区时显示 2px 强调色边框（选区内部保持原色），松开后保留边框并显示八个手柄，同时选区外部轻微压暗；拖动边或角调整大小，在选区内按住左键移动整个选区，方向键 1 像素微调，`Ctrl+方向键` 调整右边界或下边界；**复制 / 保存 / 标注 / OCR (O) / AI (A) / 贴图 / 取消** 工具条显示宽高、坐标、颜色和当前可用操作提示，并随选区定位（`O` 直接识别、`A` 直接问图）。按 `F1` 可查看当前截图会话的全部快捷键（含 `Tab` 窗口吸附、`C` 取色、`Enter` / `Ctrl+C` 复制、`Ctrl+S` 保存等），`Esc` 会先关闭帮助。`保存` 或 `Ctrl+S` 打开另存窗口并写 PNG（默认 Pictures 下 `Capslock2-时间.png`）；`复制`、`Enter`、`Ctrl+C` 可把选区写入图片剪贴板；`贴图` 把当前选区（含标注）按原位置钉在屏幕最上层并加 2px 强调色边框，不自动保存或上传，贴图窗口可左键拖动移动、滚轮缩放（边框厚度不变）、右键关闭，可同时保留多张；`OCR` 默认使用不联网的 Windows 本机 OCR（识别语言在 **设置 → 翻译 → 截图 OCR** 独立选择，默认跟随界面语言）；只有显式选择“DeepSeek 云端 OCR”、`[AI] BaseUrl` 为官方 `https://api.deepseek.com` 且配置了 `[AI] ApiKey` 时，才把当前选区的裁剪图上传到官方 `/v1/tools/ocr`（最长等待 30 秒），失败或超时时回退 Windows 本机 OCR 并在结果卡标明原因；识别时提示“正在识别文字… · Esc 取消识别”，Esc 或“取消”只中止识别并回到当前选区。成功后不自动复制、不退出截图，而是在原选区旁打开可编辑的 OCR 结果卡：可以查看原图、修改文字，再点 `复制全文` 或 `复制所选`；关闭结果卡不修改剪贴板。复制成功只回到截图工具条，仍可继续保存、标注、贴图，或按 Esc 退出截图；结果卡打开时暂停普通截图快捷键：可继续按 `Esc` 返回选区、`Ctrl+Shift+C` 复制全文、`Ctrl+Enter` 问 AI（文本框内 `Ctrl+C` 仍复制所选），底部会显示快捷键提示；工具条和选区手柄隐藏，关闭后恢复。未识别到文字时不打开结果卡，保留截图并提示。工具条的 `AI (A)` 或直接按 `A` 会把当前选区合成图（含标注）作为图片上下文打开现有 AI 对话框；OCR 结果卡上的 `问 AI` 或 `Ctrl+Enter` 则把编辑后的 OCR 文本作为纯文本上下文打开同一个对话框。两者都只显示上下文、不自动提问；输入问题并发送后才会发往 `[AI] BaseUrl`（图片输入需要当前模型/服务支持）。AI 对话期间截图选区、标注和 OCR 编辑内容保留、截图快捷键暂停，关闭 AI 后回到进入前的工具条或 OCR 结果卡。截图来源的 AI 对话不显示“粘贴到原窗口”，流式回答、多轮追问、重新生成和复制能力沿用现有 AI 对话窗。本机 OCR 使用系统语言包，中文界面用 `zh-Hans-CN`、英文界面用 `en-US`，临时 PNG 与辅助脚本写系统临时目录并在完成后删除；没有标注时 `Backspace` 清除当前选区但不退出截图；普通选区模式 `Esc` 或右键取消整个截图。也可按 `C` 复制光标处颜色。除通过 `OCR` 识别或从截图发起 AI 提问的上述联网/临时文件流程外，截图会话只读取当前显示器，不写文件、不联网，也不进入文本剪贴板历史。

截图扩展：拖动选区、移动选区或拖边角调整大小时，在光标旁显示最近邻放大镜（其他时候隐藏，松手后立即消失）；放大镜按真实坐标和放大倍数显示当前选区的 2px 蓝色框线，不再另画十字准线；箭头拖动时预览箭头形状，其他形状显示琥珀色区域。按 `Tab` 会选中光标下的窗口边界，重复按可在重叠窗口间循环，检测失败时仍可手动框选。选区后点“标注”进入标注模式：可选矩形、箭头、文字或模糊（当前工具按钮为蓝底白字高亮），在选区内拖动绘制（文字工具点击后输入），拖动过程中显示琥珀色半透明预览框，松开后显示正式标注；`Backspace` 或“撤销”撤销上一笔（没有可撤销标注时按钮灰显），“完成标注”回到选区工具条，提示行显示“可继续标注”，按钮仍保持“标注”。有标注后选区会锁定，不能移动、缩放、方向键微调或重新框选；在标注模式撤销全部标注后才会解锁。标注拖动中 `Esc` 或右键只取消当前这一笔；标注模式静止时 `Esc` 或右键退出回选区工具条。复制或保存会包含合成后的标注。截图会话不自动上传或保存。

选区只覆盖鼠标所在显示器；受保护窗口/DRM 画面可能抓到黑色，混合 DPI 多屏交互仍需人工验证。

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
| `Alt`+`Space` | 窗口置顶开关 |

快速窗口的绑定只在本次运行有效；重启后需要重新用 `Alt`+`1..5` 绑定。

### 功能

| 按键 | 功能 |
|------|------|
| `space` | 打开 Caps 启动器 |
| `x` | 截图（新配置默认；旧配置可手动添加 `x=Screenshot`） |
| `t` | 翻译选中文本 |
| `s` | AI 动作菜单（需先启用 AI） |
| `c` / `v` | 复制 / 粘贴（Ctrl+Ins / Shift+Ins） |
| `up` / `down` / `滚轮` | 音量控制 |

### 系统

| 按键 | 功能 |
|------|------|
| `Alt`+`R` | 完整重载脚本/配置 |
| `Alt`+`P` | 系统代理开关 |
| `Alt`+`S` | 测试 Python 集成 |
| `Esc` | 暂停/恢复 Capslock2 |
| `Caps+/` | 打开当前应用的键位速查（新配置默认；旧配置可在推荐键位中加入 `slash=KeyHelp`） |

锁定态下 `Caps+Esc` 只解锁，不暂停；要暂停请解锁后再按一次，或用托盘菜单。

短按 CapsLock（<250ms，且没有触发任何绑定）默认切换大小写状态。设置 → 基础 → **Caps 短按** 提供“切换 CapsLock / 切换输入法 / Esc”三个预设；其他动作仍需手改 INI，写法和 `[Keymap]` 一样（当前自定义值会保留在下拉里）：

```ini
[Basic]
ShortPress=ToggleCapsLock        ; 默认：切换大小写
; ShortPress=Send(^{Space})      ; 切换输入法
; ShortPress=Send({Esc})
```

双击 CapsLock（两次短按，间隔在 300ms 内）进入**修饰层锁定**：不用按住 Caps 也能直接触发 `[Keymap]` 绑定，`Esc` 或再点一下 Caps 退出（再按 Caps 时只要没有同时按其他键，按住片刻后松开也算解锁）。设置 → 基础 可勾选/取消 **双击 Caps 锁定层**，并在 **双击间隔 (ms)** 里调整判定窗口（对应 `DoubleTapLatch` / `DoubleTapMs`）。双击进入锁定状态时不会重复执行自定义短按动作；默认 `ToggleCapsLock` 会自动补一次，保持 CapsLock 状态不变。

按住 Caps 约 0.3 秒（250ms，短按阈值之后立即显示）后，活动窗口所在显示器任务栏上方会出现 Caps 状态条：显示当前 `BASE / ALT / WIN` 层、是否锁定、应用专用覆盖，以及当前层的**全部**生效按键和简短说明（自动换行，并显示共 N 项；`Window(...)` 直接显示目标应用/条目名）。轻按不会闪现；双击锁定先显示完整提示条，约 2.8 秒后收缩成持续可见的小徽标（如 `Caps · BASE · 已锁定`），解锁或暂停后消失。状态条不抢焦点、不拦截鼠标、不出现在 Alt+Tab；设置、截图、键位速查打开时或全屏/暂停状态下隐藏。**设置 → 基础 → 显示 Caps 状态提示** 或托盘 **更多 → 选项 → 显示 Caps 状态提示** 都可以切换（对应 `[Basic] ShowCapsHud`，默认开启），托盘 tooltip 会随状态实时更新。HUD 可见时按到当前层未绑定的键，会短暂显示“当前层未绑定：X”，不依赖消息级别中的 Info toast。

按 `Caps+/`（或托盘 **键位速查...**、设置 → 键位 → **键位速查**、启动器命令 **键位速查…**）打开键位速查窗口。窗口顶部有层模型图例：按住 Caps 进入基础层 (BASE)，按住 Caps 时再按 Alt/Win 进入对应层，双击 Caps 锁定、Esc 或再按 Caps 解锁，未绑定键不传给应用。窗口读取当前前台应用实际生效的键位，按 BASE/ALT/WIN 分组显示按键和可读说明；**空层也会显示“该层暂无绑定”**。支持关键词筛选、复制当前列表；选中一行后按 **在设置中编辑** 会打开对应配置层（含应用专用层）并进入该键的编辑对话框。从设置页打开速查时沿用进入设置前的外部应用作为上下文。应用级覆盖条目会标记“应用覆盖”；应用层或基础层的失效绑定会以警告行列出，避免拼写错误被忽略。键位速查窗口的搜索框需要正常输入，打开时会释放当前 Caps 锁定/按住层。

## 配置

### 配置文件位置

`Settings.ini` 按下面的顺序解析：

1. `--config "<路径>"`（或 `--config=<路径>`）——在快捷方式里显式指定，最可靠
2. `%LOCALAPPDATA%\Capslock2\Settings.ini`——默认位置，首次运行自动生成

程序不会把配置写进脚本所在目录，避免机器相关的设置混进 Git 仓库。默认位置已经固定，只有想换位置时才需要 `--config`。已有 Startup 快捷方式不会因为一次“无参数启动”而被悄悄改指向默认配置；要切换配置，请用 `--config` 启动一次。

启动参数：`--config <路径>`、`--no-autostart`、`--safe-mode`。`--safe-mode` 不安装输入钩子、不加载 `user.ahk`、不改开机自启，只保留托盘、设置、诊断和紧急退出键；配置损坏或 Caps 钩子异常时用它启动。紧急退出键默认 `Ctrl+Alt+Shift+Esc`：设置 → 基础 → 紧急退出键可选 `Ctrl+Alt+Shift+Esc`（默认）/ `Ctrl+Alt+Esc` / `Ctrl+Shift+Esc` / 禁用；自定义组合仍可改 `[Basic] PanicHotkey`（留空禁用）。安全模式下紧急退出键仍然有效。

界面语言：设置 → 基础 → 界面语言（跟随系统 / 中文 / English），保存后会询问是否立即重载脚本；也可以直接改 `[Basic] Language`，再从托盘 → **重载脚本**。英文覆盖托盘、设置、对话框、诊断、关于、托管面板、翻译浮窗和通知；INI 键名、适配器名和底层 Win32/COM 错误保持原文。适配器帮助文本在启动时注册，切换语言后**必须重载脚本**才会更新。

界面主题：设置 → 基础 → 界面主题可选“深色”或“浅色”，对应 `[Basic] Theme=dark|light`（默认 `dark`）。保存后会询问是否重载脚本；主题色在新建窗口中读取，因此切换完整生效需要重载脚本。浅色主题覆盖设置窗口、启动器浮层、对话框、诊断、托管面板、结果窗与通知。

`SettingMonitor=1`（默认）时，手改 `Settings.ini` 会在约 1 秒内自动重载；`ScriptMonitor=1` 时，`lib/` 的改动会提示重载脚本。两者都可以在 设置 → 基础 关闭。

截图 OCR 的配置在 `[OCR]`：`Engine=local|cloud`（默认 `local`，仅本机不上传；`cloud` 仅支持官方 DeepSeek OCR）与 `Language=auto|zh-Hans-CN|en-US`（默认 `auto` 跟随界面语言）。设置窗口里的位置是 **设置 → 翻译 → 截图 OCR**；选择仅本机时不会发出任何网络请求，云端失败会回退本机并在结果卡标明。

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
2. 设置窗口保持可见，屏幕出现提示叠层；点目标窗口选择（`Esc` 或右键取消）。
3. 对话框自动填入：
   - **名称**：默认取进程名，可改；
   - **匹配**：完整路径 + `ahk_exe` + `ahk_class`；
   - 顶部显示窗口标题，确认没点错。
4. **确定** → **保存**；选中条目点 **测试**，确认能激活/启动。
5. 到 **键位** → **添加**，适配器选 `Window`，参数填条目名；或者手写 `y=Window(VSCode)`。

添加后不会自动绑键；`[Switch]` 只负责“怎么找到窗口”，按 `Caps+y` 触发的是 `[Keymap]` 里的 `Window(条目名)`。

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
y=Send("^{x}")                     ; 剪切

; --- 启动程序（通过 [Switch] 定义 + Window 适配器）---
n=Window(NotePad)                  ; 启动/激活/最小化 [Switch] 里的 NotePad
; Run 不是内置适配器；需要时在 lib/user.ahk 注册，见下文

; --- Capslock2 内置函数 ---
t=TranslateSelected                ; 翻译选中文本
g=WindowKill                       ; 关闭当前窗口
space=Palette                      ; 打开 Caps 启动器
alt_space=WindowToggleOnTop        ; 窗口置顶开关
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

> 默认配置的 `Send` 带有 `{Blind}`（保留 Alt/Win 状态）；手写 `alt_`/`win_` 层时建议照做。默认配置没有 `win_*` 绑定，Caps+Win 会进入空的 WIN 层；自行添加（如 `win_e=Send({Blind}#{e})`）后才有动作。

> 例：`a=Window(Edge)` 需先在 `[Switch]` 定义 `Edge`。保存后默认会自动重载，按 `Caps+a` 启动、切换或最小化。

### 内置函数参考

| 函数 | 说明 | 示例 |
|------|------|------|
| `Window(name)` | 启动/激活/最小化命名窗口 | `e=Window(VSCode)` |
| `QWindow(idx)` | 切换/最小化数字键绑定的窗口（本次运行有效） | `1=QWindow(1)` |
| `QWindowBind(idx)` | 绑定当前窗口到数字键（本次运行有效） | `alt_1=QWindowBind(1)` |
| `WindowKill()` | 关闭当前活动窗口 | `g=WindowKill` |
| `Palette()` | 打开 Caps 启动器 | `space=Palette` |
| `WindowToggleOnTop()` | 切换窗口置顶状态 | `alt_space=WindowToggleOnTop` |
| `SameWindowSwitch()` | 同应用多窗口间循环（如多个 VS Code、多个记事本） | `tab=SameWindowSwitch` |
| `TranslateSelected()` | 翻译选中文本（MyMemory API） | `t=TranslateSelected` |
| `AiMenu()` | 打开 AI 动作菜单（需先启用 AI） | `s=AiMenu` |
| `AiAssistant([初始文本[, "send"]])` | 打开 AI 小助手（无需选区）；传入初始文本时预填输入框，第二个参数为 `send` 时立即发送。新默认键位不再绑定它，可手动绑定 | 手动 `b=AiAssistant` |
| `AiAction(name)` | 直接执行一个 AI 动作，`name` 是 `[AI.Action.<名称>]` 的名称 | `y=AiAction(todo)` |
| `AiCustomPrompt()` | 打开临时提示词输入窗并执行 AI（需先启用 AI） | `y=AiCustomPrompt` |
| `ToggleCapsLock()` | 切换 CapsLock 状态（短按默认动作） | `alt_c=ToggleCapsLock` |
| `ToggleProxy()` | 开关系统代理 | `alt_p=ToggleProxy` |
| `ToggleSuspend()` | 暂停/恢复 Capslock2 | `esc=ToggleSuspend` |
| `ReloadScript()` | 完整重载脚本与配置（重启进程） | `alt_r=ReloadScript` |
| `ToggleManaged(name)` | 启动/停止 `[Managed.<名称>]` 中的条目 | `alt_t=ToggleManaged(Syncthing)` |
| `ManagedPanel()` | 打开后台托管状态面板 | `alt_m=ManagedPanel` |
| `ManagedStatus(name)` | 通知当前状态 | `ManagedStatus(Syncthing)` |
| `ShowDiagnostics()` | 打开诊断面板 | `alt_d=ShowDiagnostics` |
| `Snippet(ID)` | 直接粘贴 `[Snippet.<ID>]` 文本片段（不打开启动器） | `alt_m=Snippet(Mail)` |
| `LauncherCommand(ID)` | 直接运行 `[LauncherCommand.<ID>]` 自定义命令 | `alt_d=LauncherCommand(OpenDocs)` |
| `PalettePin(N)` | 执行第 N 个当前可用的固定项（顺序随固定项上移/下移变化） | `alt_1=PalettePin(1)` |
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
- **诊断...** — 健康自检：版本/AHK、配置路径与只读状态、钩子/修饰层/暂停/锁定、键位告警、开机启动、前台进程与提权、后台托管明细、最近一次 AI 失败摘要（本次运行，时间/动作/模型/流式与联网/轮次/阶段/重试/错误摘要，不含提示词或 Key）、最近警告/错误；可一键复制、打开日志或配置目录
- **更多** — 低频入口：
  - **重载配置** — 只重读 `Settings.ini`
  - **打开文件夹** — 配置文件夹 / 脚本文件夹 / 错误日志
  - **消息级别** — 调试（全部）/ 普通 / 仅警告 / 禁用（单选）
  - **选项** — 全屏时禁用 / 开机启动 / 以管理员身份运行 / 代理设置...
  - **关于 Capslock2...** — 版本、配置/脚本路径、GitHub、手动 **检查更新** 和 **下载新版**（仅点击时联网）
- **退出 Capslock2** — 退出应用（会清理热键/定时器）

托盘图标灰色表示已暂停；悬停显示运行状态、配置路径（过长时中间省略）、当前修饰层、钩子状态和后台托管运行数。

## 安全与隐私

- Caps 层只在按住 Caps 或处于锁定态时生效；默认全屏时整体禁用（取消勾选 设置 → 基础 → 全屏时禁用 即可在全屏使用）。未绑定的**键盘键**会被拦截，不会误触前台应用；标准 `Edit` 取词不占用剪贴板，标准 `Edit` 密码框拒绝取词。
- 翻译会把选中文本通过 HTTPS 发往 MyMemory；启用 AI 后，AI 动作会把选中文本发往 `[AI] BaseUrl` 指向的服务（默认 DeepSeek），继续追问时原文、之前的回答和追问内容会一起再次发送。两者都只在按键触发时发送，密码框拒绝取词；Capslock2 没有遥测，不上传配置或按键记录。提示词历史、动作定义和设置只保存在本机 `Settings.ini`；多轮对话只在当前结果窗内保留，不写入配置。若动作提示词里显式写了 `{{app}}`、`{{window}}` 或 `{{clipboard}}`，对应的应用名、窗口标题或剪贴板文本也会发送；它们只在占位符存在时读取，并按 `[AI] MaxInputChars` 截断。 若动作提示词用了 `{{clipboard}}` 且剪贴板非空，发送前会先弹出确认框展示动作和上下文；结果窗里也会显示本次带入的上下文摘要。
- 截图相关上传只在两个明确动作发生：点击截图工具条的 `OCR`，或从截图/OCR 结果卡发起 AI 并在输入框按发送。OCR 默认只使用不联网的 Windows 本机 OCR（识别语言在 **设置 → 翻译 → 截图 OCR** 独立选择）；只有显式选择“DeepSeek 云端 OCR”、`[AI] BaseUrl` 为官方 `https://api.deepseek.com` 且配置了 `[AI] ApiKey` 时，才把裁剪图发往官方 `/v1/tools/ocr`，最多等待 30 秒，失败或超时回退 Windows 本机 OCR 并在结果卡标明原因。AI 从工具条进入时把当前选区合成图（含标注）随第一条提问作为图片输入发给 AI；从 OCR 结果卡进入时只发送编辑后的 OCR 文本、不附原图。两者都不会自动发送，临时 PNG 和本机 OCR 辅助脚本用后删除。识别结果先在可编辑结果卡中显示，不自动写剪贴板；截图选区会在结果卡关闭后继续保留，直到用户明确退出。
- 只有显式输入启动器网页搜索前缀（默认 `g`/`b`/`bd`/`gh`）并回车时，查询才会经浏览器发送给对应搜索服务；`[WebSearch]` 可关闭或改 URL，自定义 `http://` 模板可能未加密，浏览器和搜索服务还有自己的数据策略。普通本地查询不联网。Capslock2 的代理设置不管理浏览器的后续请求。
- 只有在“关于 Capslock2”点击 **检查更新** 才会请求 GitHub Releases API（使用 `[Basic] Proxy` 模式）；有新版时“下载新版”只打开本仓库发布页，由浏览器下载。启动时不查询、不自动下载或替换程序，没有遥测。
- 管理员权限窗口需要 Capslock2 也以管理员运行（Windows UIPI）；勾选 设置 → 基础 → 以管理员身份运行 后保存并重启（启动时请求 UAC），否则 Caps 层在这些窗口里不可用。
- 剪贴板历史默认开启，只记录纯文本，以明文保存在本机 `%LOCALAPPDATA%\Capslock2\clipboard-history.json`（不在 `Settings.ini` 中，也不会上传）。带 Windows 敏感剪贴板排除标记（`ExcludeClipboardContentFromMonitorProcessing` 或 `CanIncludeInClipboardHistory=0`）的复制不会进入历史，但并非所有应用都会设置这些标记；复制的密码、验证码或令牌仍可能被记录，敏感操作前请暂停或关闭记录。可在 `[ClipboardHistory]` 里用 `Enabled=0` 关闭或调整 `Limit`。

## 和其他工具对比

<details>
<summary><b>展开对比表（截至 2026-12）</b></summary>

| | Capslock2 | [capslock+](https://github.com/wo52616111/capslock-plus) | [CapsLockX](https://github.com/snolab/CapsLockX) | [Capslock-Plus-Lite](https://github.com/Ori-Replication/Capslock-Plus-Lite-AHK2) |
|---|---|---|---|---|
| **形态** | AutoHotkey v2 单进程，Windows 10/11 | AutoHotkey（仓库已标注由 Capslox 接棒） | Rust 跨平台 2.0 | AutoHotkey v2 轻量文本编辑复刻 |
| **键位来源** | `Settings.ini` + 左侧导航 GUI | 脚本内函数/命名约定 | 配置文件 | 脚本硬编码 |
| **修饰层** | Caps / Caps+Alt / Caps+Win | Caps 单层 | 多触发簇（层数未核实） | 单层（文本编辑复刻） |
| **GUI 设置** | ✅ 左侧分类导航 + 两个窗口选择器 | — | — | — |
| **应用级覆盖** | ✅ `[Keymap_app]` | — | — | — |
| **翻译** | ✅ MyMemory + 原生取词 | ✅ 有道 | — | — |
| **Python / 托管 / 诊断** | ✅ | — | — | — |
| **平台** | Windows 10/11 | Windows | Windows / macOS / Linux | Windows |
| **额外依赖** | AutoHotkey v2 | AutoHotkey | 原生二进制（Rust，无需运行时） | AutoHotkey v2 |

> `—` = 对方公开文档未提及，不代表一定没有；本表只列可核实项，以各自仓库为准。Capslock2 另有窗口精确匹配、暗色通知/翻译浮窗、代理开关、CapsLock 防卡死自检和文件变更监控，未逐项对比。

</details>

> 对比信息来自各项目公开资料（截至 2026-12），仅供选型参考，以各自最新版本为准。

## 文件结构

脚本版发布包（release zip）内容：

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

独立 `Capslock2-v<版本>.exe` 是 Ahk2Exe 编译的单文件版：内嵌 AutoHotkey 运行时和两个托盘图标，可单独移动，不需要 `lib/` 或 `icon/` 文件夹，也不需要先安装 AutoHotkey。它没有可改的 `user.ahk`；托盘“重载脚本”会重启 EXE，脚本变更监控不生效，适合直接使用而不是二次开发。

用户配置在 `%LOCALAPPDATA%\Capslock2\Settings.ini`（可用 `--config` 指定），两版共用且不在包内；仓库另有 `tests/` 和 `tools/`，不随发布包分发。

## 开发

```powershell
# 每次编辑后的安全回归：语法检查 + 单元/集成测试 + 结构闸门（不显示桌面窗口、不替换剪贴板）
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1

# 完成时的完整回归：额外运行 tests\desktop 的截图 overlay、模态对话框和剪贴板测试
# 先确认你不在拷贝、通话或演示；这些用例会短暂占用桌面焦点或剪贴板
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1 -IncludeDesktop
```

架构说明见 [architecture.md](architecture.md)；`lib/user.ahk` 是唯一的用户适配器扩展点。脚本版发布包包含运行所需的 `capslock2.ahk`、`lib/`、`icon/`、`assets/`、`docs/`、README/README-EN、FAQ、CHANGELOG、LICENSE 和 `Settings.ini.example`，不含测试与构建脚本，因此 `tools\managed-task-smoke.ps1` 只在仓库内可用：

```powershell
# 构建脚本 zip + 独立 EXE（自动下载固定版本 Ahk2Exe，-SkipExe 可只打脚本 zip）
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-release.ps1 -Version 3.5.1
```

首次构建时 `tools/get-ahk2exe.ps1` 会把官方 Ahk2Exe 下载到 `.tools/ahk2exe`（需要 `gh` 或网络）；离线时可先用 `-Ahk2ExePath` 指定已有编译器，或用 `-BaseExe` 指定 AutoHotkey 64 位基座。

```powershell
# 计划任务 smoke test（仓库内，普通终端）
powershell -File tools\managed-task-smoke.ps1
```

## 下载与发布

- 最新版：[GitHub Releases](https://github.com/matrix1001/Capslock2/releases/latest)
- 问题反馈：[GitHub Issues](https://github.com/matrix1001/Capslock2/issues)
- 每个 release 提供独立 `Capslock2-v<版本>.exe`、脚本版 `Capslock2-v<版本>.zip` 和 `SHA256SUMS.txt`。EXE 可直接运行、无需安装 AutoHotkey；脚本 zip 内含 `capslock2.ahk`、`lib/`、图标、功能 GIF 与文档，需要 AutoHotkey v2.0.33+。
- 发布流程：开发分支上准备 → 测试通过 → `main` 上新增一个 release 提交（保留已有 release 历史）→ tag → push。
