# UI 视觉规范

这份规范描述 Capslock2 实际界面的共用视觉语言。README 的功能动图是风格示意，不是逐像素录屏；实现时保留同一套色彩角色、控件形状和层级，而不是复制示意图里的水印、注释和演示键帽。

## Token 来源

所有界面颜色、圆角和尺寸以 `lib/ui/ui_theme.ahk` 的 `UiTheme` 为唯一来源。不要在窗口里新增独立的十六进制色板。主题切换后 `UiTheme.Apply(theme)` 会同时切换深色和浅色值。

| 角色 | 深色 | 浅色 | 用法 |
|---|---|---|---|
| `Brand` / `OnBrand` | `F9CE1D` / `1C1C1C` | 同左 | 品牌填充：`Caps` 键帽、选区手柄、标注预览 |
| `BrandText` | `F9CE1D` | `8A6500` | 品牌色文字（如设置侧栏字样），保证在 `Bg` 上可读 |
| `Bg` | `282828` | `F3F3F3` | 窗口表面 |
| `ControlBg` | `1F1F1F` | `FFFFFF` | 输入框、列表内底 |
| `GhostBg` / `GhostText` | `2F2F2F` / `D0D0D0` | `E7E7E7` / `333333` | 中性按钮、次级操作 |
| `Accent` / `OnAccent` | `4A90D9` / `0A1929` | `0067C0` / `FFFFFF` | 选中、主操作、AI / 信息强调 |
| `Hover` | `304F73` | `DCEBFA` | 悬浮 / 选中背景 |
| `BadgeBg` / `BadgeText` | `313A45` / `C0CBD8` | `005A9E` / `FFFFFF` | 中性徽标（非 Caps、非 AI 键帽） |
| `Divider` / `CardBorder` | `3E3E3E` / `3A3A3A` | `DADADA` / `D0D0D0` | 分隔线、卡片和控件边界 |
| `TextPrimary` / `TextSecondary` / `TextMuted` | `FFFFFF` / `C0C0C0` / `A6A6A6` | `1A1A1A` / `3C3C3C` / `5D5D5D` | 三级文字 |

颜色对比由 `tests/unit/ui-contrast-test.ahk` 守住：正文/品牌文字在对应背景上必须 ≥ 4.5:1。`Brand` 只用于填充（搭配 `OnBrand`）；需要在深/浅背景上作为文字时改用 `BrandText`。

## 品牌与强调色角色

- **黄 = 按键 / 品牌**：Logo/托盘图标、Launcher 与 AI 输入栏的 `Caps` 键帽、截图选区手柄与标注预览使用 `Brand`。
- **蓝 = 选中 / 信息 / AI / 主操作**：选中行、AI 徽标、主按钮（如设置“保存”、对话框默认按钮）使用 `Accent`。
- **蓝灰 = 中性徽标**：轮次、状态等非品牌标签使用 `BadgeBg`，不要染成品牌黄。
- 中性按钮保持安静：`GhostBg` 底、`GhostText` 字、`Divider` 边；主按钮用 `Accent` / `OnAccent`。不要把所有按钮都做成主按钮。

## 共享控件皮肤（`UiSkin`）

`lib/ui/ui_skin.ahk` 给原生 `Button` / `CheckBox` 增加统一绘制，同时保留原生 HWND、控件类、键盘、焦点、默认按钮、禁用状态和辅助技术行为。

- 在 `UiDark.Apply(gui)` 中自动给使用该主题的窗口注册皮肤；`UiSkin` 也可单独用于截图/OCR 的遮罩窗口。
- 普通按钮为中性圆角按钮；`BS_DEFPUSHBUTTON`（AutoHotkey 的 `Default`）自动成为主按钮。没有默认样式但需要主操作角色时，调用 `UiSkin.SetRole(ctrl, "primary")`，不要改控件样式。
- 复选框为 16px 圆角框（按 DPI 缩放），支持未选 / 选中 / 不确定态、禁用与焦点边。
- 保留系统 `Edit` / `DropDownList` 的文本输入、IME 和下拉绘制，只通过 `UiDark` 统一下底色与配色；不要用自绘替代它们，除非同时补齐键盘与无障碍回归。
- 新控件必须在 `UiDark.Apply`（或显式 `UiSkin.Apply`）之前创建，创建后不要重复安装皮肤。

## 列表与设置窗口

- 设置中的 `ListView` 不使用 `Grid` 扩展样式（白网格线在深色主题下过亮）；列分隔和表头由系统深色主题 + `UiDark` 表头绘制完成。
- `UiDark` 会隐藏 `ListView` 的横向滚动条：设置页的固定列宽总和不大于控件宽度。纵向滚动条保留给长列表。新增列时要保证列宽总和仍小于列表宽度。
- 设置窗口的外壳继续使用 `UiTheme` 的 `Bg` / `Divider` / `CardBorder` 与 `Font*`；侧栏品牌字样使用 `BrandText` 并加粗。
- “启动器”页的 4 个子页签是可聚焦的共享皮肤按钮；`_launcherSectionSelect` 只是 `{Value}` 状态对象，不创建原生 `Tab3`。新增子页时同步维护 `_launcherTabButtons` 与 `UiSkin.SetRole`。不要把隐藏的原生 Tab 控件当作纯状态载体：AutoHotkey 会让它接管随后创建的兄弟控件，隐藏时会连带整页消失。
- 截图遮罩（选区框、工具条、标注条、OCR 结果卡）使用 `UiTheme.Bg` / `Accent` / `GhostBg` / 主题文字，按钮一律走 `UiSkin`；不要在那里直接写十六进制颜色。全屏冻结画面的黑底和遮罩黑属于图像语义，可保留。

- Caps HUD 使用 `UiTheme.Bg`、`Divider`、`Brand` 竖条和 `TextPrimary` / `TextSecondary`，没有可点击控件，并带 `WS_EX_NOACTIVATE | WS_EX_TRANSPARENT` 的点击穿透样式；锁定时收缩为同一深色表面的单行徽标。键位速查是 `ListView` 窗口（层 / 按键 / 功能三列）加顶部层模型图例、搜索框、复制/在设置中编辑/关闭按钮，均走共享主题和 `UiSkin`，警告与说明文字用 `TextMuted`。截图快捷键帮助沿用同一套 `Bg`、边框与 `TextPrimary`，同样不抢焦点。

## 新增 / 修改 UI 的自检

1. 颜色/圆角先查 `UiTheme`；没有合适 token 就补一个，并同时补深/浅值及 `ui-contrast-test.ahk` 的对比检查。
2. 原生 `Button`、`CheckBox` 使用共享皮肤；不要用不可聚焦的 `Text` 冒充按钮，除非像 AI 按钮那样已有键盘路径与测试。
3. 设置页保持布局边界测试（`tests/unit/launcher-test.ahk` 的 `AssertSettingsPageLayout`）通过，并在 100% 与 200% DPI、中文与英文、深色与浅色下看截图。
4. 更新 `CHANGELOG.md` 的当前版本段，编辑过程中跑 `tests\run-tests.ps1` 的安全回归；完成时再跑 `tests\run-tests.ps1 -IncludeDesktop`（会显示截图 overlay/对话框并临时改写剪贴板）。
