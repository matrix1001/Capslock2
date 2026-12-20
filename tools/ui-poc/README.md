# Capslock2 UI 原型与预研

这个目录是 UI 专项的静态设计原型，**不参与 Capslock2 运行时，也不打包进发布产物**。

- `settings-preview.html`：纯 HTML/CSS 的“设置 → 启动器”布局，演示左侧分类导航、页内分段页签、卡片分组、表格、焦点环和状态标签。
- `settings-preview.png`：用本机 Edge（158.0.4370.61）`--headless=new` 渲染得到的截图。

## 本机预研结果

- 系统：Windows 11 build 22631。
- 本机已安装 WebView2 Runtime：`159.0.4402.55`（位于 `C:\Program Files (x86)\Microsoft\EdgeWebView\Application`）。微软的 [WebView2 Runtime 分发文档](https://learn.microsoft.com/en-us/microsoft-edge/webview2/concepts/evergreen-vs-fixed-version)说明 Evergreen Runtime 随 Windows 11 提供、并已分发到符合条件的 Windows 10 设备，但应用仍应处理运行时缺失或版本差异。
- 静态 HTML 原型约 7.6 KB；使用全新临时 Edge profile 首次无头渲染约 3 秒（包含冷启动、创建 profile 和截图，**不是嵌入 WebView2 的启动耗时**），截图 1200×820、约 49 KB。
- 本原型证明了布局和视觉 token 在 CSS 下很容易实现；它没有证明 AHK 侧的嵌入、IME、焦点回传、无边框窗口和打包成本。

## 取舍

值得学习的地方：

- CSS 变量统一颜色、字号、间距、圆角，修改一处即可全局响应。
- Flex/Grid 减少绝对坐标和手工换行。
- 表格、卡片、分段页签等可以做成可复用组件。
- 焦点态、hover、响应式宽度和系统字体更容易控制。

需要评估的成本：

- WebView2 Runtime 虽已普及，但仍需检测和降级；如打包 Fixed Version 会增加体积。
- AHK 与网页之间需要异步桥接，配置校验/保存需要重新映射。
- 搜索框的 IME、全局快捷键、焦点和选词流程要逐项回归；启动器热路径不适合先动。
- WebView2 会增加进程和内存占用，当前单个 AHK 进程的轻量定位会改变。

## 当前建议

保留启动器的原生绘制和原生 Edit；设置窗口先完成原生侧导航/分段页签/卡片信息层级。若继续评估 WebView2，只对设置窗口做嵌入 PoC，并实测启动耗时、内存、IME、焦点、打包体积后再决定是否迁移。

## 结果行自绘：交互原型

`launcher-row-prototype.ahk` 是独立 GDI 双缓冲实验台，不接入运行路径，也不进入发布包。它保留：

- 顶栏原生搜索 **Edit**（Placeholder、过滤、无匹配、清空恢复），结果区为单 HWND、0 个结果行子控件。
- 31 行真实感数据、8 行视口、中英文长标题、固定标记、真实 HICON，1.0–2.0 几何比例自检通过。
- 鼠标 hover/单击/双击/右键动作页/滚轮/可滚动条，键盘导航与 F2 深/浅主题，IME 组合保护。
- 默认无参数运行会离屏自检并用 `PostMessageW` / `SendMessageW` 驱动交互；`--interactive` 可手动打开。

原型截图（200% DPI，1200×980）：

- `launcher-row-prototype.png`：深色列表（原生搜索框、选中项、hover 项、HICON）。
- `launcher-row-prototype-actions.png`、`launcher-row-prototype-light.png`、`launcher-row-prototype-100.png`：动作页、浅色、100% 比例。

## 正式 LauncherUi 接入结果

正式启动器默认 `[Palette] Renderer=auto`：没有屏幕阅读器时使用单画布自绘结果区；Windows 报告有屏幕阅读器运行时自动回退旧的逐控件渲染。也可显式写 `canvas` 或 `classic`，修改后重载脚本生效。

- 结果区域是一个 `Text` 子控件，其 WndProc 由 `SetWindowLongPtr` 接管；`WM_PAINT` 用内存 DC + `BitBlt`，`WM_ERASEBKGND` 返回非零，`WM_LBUTTONDOWN` 直接用点击坐标命中行。
- `_RenderCanvas` 比较每个 slot 的 `StateKey`、副标题和图标状态，只对变化行 `InvalidateRect`；`GetUpdateRect` 让真正绘制只覆盖脏行（选择切换时通常 1–2 行）。
- 每窗口缓存 HICON，关闭时 `DestroyIcon`；窗口销毁时恢复原 WndProc 并释放回调。
- 搜索框仍是原生 Edit；IME、动作页以及文件/剪贴板/AI/固定项等执行逻辑全部沿用原代码。
- `launcher-real-ab.ahk` 会在同一进程依次运行 `classic` 与 `canvas`：把同一批 8 条结果注入真实 `LauncherUi`（离屏），保存 `launcher-real-classic.png`、`launcher-real-canvas.png`；追加 `--theme=light` 则保存 `launcher-real-classic-light.png`、`launcher-real-canvas-light.png`。`launcher-real-action-hover.png` 是动作页中悬停返回栏的高亮状态（左侧强调条 + hover 背景，不改变键盘选中的动作）。`launcher-real-ai-fallback.png` 是无本地结果且 AI 启用时的“问 AI：查询”候选行。结果区域自绘画布的徽标也使用 `RoundRect` 圆角，和 classic 的徽标圆角一致。以下较旧的搜索/动作/fallback 截图（`launcher-real-classic*.png`、`launcher-real-canvas*.png`、`launcher-real-action-hover.png`、`launcher-real-ai-fallback.png`）是在扁平输入栏之前拍的，输入框右侧仍可见旧版 ×；当前界面以 `launcher-real-chat.png` 和 `ai-result-composer.png` 为准。
- `launcher-chat-shot.ahk` 用真实 `LauncherUi` 与真实 `AiChatPopup` 演示同窗交接（AI 回答由本地视图桩提供，不联网），保存 `launcher-real-search.png`（搜索态）与 `launcher-real-chat.png`（聊天态）；它还检查输入框屏幕顶部在展开前后保持不变以及聊天中按 Esc 会直接关闭窗口。搜索框和聊天 composer 复用同一个原生 `Edit`（同一 HWND、同一屏幕矩形）；嵌入聊天继续使用同一个边框、底色和 Caps 键帽，输入栏只有 Caps 徽标和文字，没有发送、关闭或清除按钮（Enter 发送，Esc 关闭/取消）。`UiText.CenterEditText` 让两者文字和光标都垂直居中。该聊天截图用 `capture-window.ps1 -Screen` 取屏幕实际合成，因为 `PrintWindow` 在这种共享扁平输入栏下会漏画部分兄弟控件。`launcher-real-chat-morph-frames.png` 是较早的 3000ms 慢速过渡逐帧接触表（不是实际 260ms 时长；为了抓帧临时改慢 `UiTheme.MorphMs`）：窗口每帧都是最终 `1200×1043` 尺寸，只通过窗口 region 的上边界向上揭示，黑色是 PrintWindow 对裁切外面的占位，不是屏幕实际颜色。
- `ai-result-composer.png`：独立 `AiChatPopup` 结果窗（非启动器内嵌）的扁平输入栏截图，由 `ai-result-shot.ahk` 生成（示例查询“autohotkey 是什么”）：左侧 `Caps` 徽标 + 输入文字，无发送/关闭/清除按钮，单行可见、文字与光标垂直居中，与启动器输入栏使用同一套视觉规则；独立结果窗仍有自己窗口的原生 `Edit`。

200% DPI、600 逻辑宽度、同 8 条结果的实测（多次运行有波动）：

| 指标 | classic | canvas |
|---|---:|---:|
| 启动器窗口子控件数 | 73 | **18** |
| 100 次整窗重绘（7 次运行中位数） | 8.1 ms | **6.1 ms** |
| 选择切换一次（7 次运行中位数） | 1.5 ms | **1.3 ms** |
| 单独绘制结果画布 | — | 约 3.5–5.6 ms（整块），1.0–1.4 ms（脏行） |

整窗重绘单次范围仍有波动（classic 约 6.8–10.0 ms，canvas 约 4.5–7.5 ms，偶有更高异常值），所以不能保证每次新渲染器都更快；中位数和脏行重绘都指向更低成本。300 轮 hover/选择压力在原型中单独运行：300 次绘制完成，GDI 对象 −2～0、User 对象 −1～0、HICON 缓存 4 个，无增长。`launcher-row-prototype.metrics.txt` 与 `launcher-real-ab.txt` 为运行时产物，不提交。

正式接入后仍需人工确认：真实中文输入法组合输入；以及大量重复打开/关闭的现实桌面压力（单元测试已做 30 次连续 Show/Close 并检查 GDI/User 句柄与回调释放）。`Renderer=auto` 在 Windows 报告有屏幕阅读器运行时自动走 classic，其余情况走 canvas；`canvas`/`classic` 也可显式指定。本轮评估决定长期保留 classic：它是辅助技术的自动回退，也是显示异常的兼容开关；在未具备逐行 UIA provider 并通过读屏实测前不删除。

## 原生浅色主题截图

- `settings-light-basic.png`
- `settings-light-launcher.png`

均为 Windows 11 200% DPI 下 `PrintWindow` 离屏截图（1546×1071），验证了标题栏、导航、输入框、分段页签、ListView 与卡片框在浅色主题下的配色。深色路径保持为默认。
