# Capslock2 User Guide

> [README](../README-EN.md) · [中文指南](guide.md) · [FAQ](../FAQ.md) (Chinese)

This is the detailed companion to the README: how it works, settings, the full keymap, configuration reference, AI, translation, Managed services, system tray, comparison, and development/release notes. For the quick tour and feature GIFs, go back to the [README](../README-EN.md); troubleshooting is in the [FAQ](../FAQ.md).

## How it works

Caps is not a key but a state machine: holding it enters the layer, releasing it decides a short press, and a double tap latches the layer. Inside the layer each key resolves to exactly one action by current app and modifier prefix, then runs a registered adapter.

```mermaid
flowchart LR
    cap["Caps held"] --> hook["InputHook capture"]
    hook --> state{"State machine<br/>Idle / Held / Latched"}
    state -->|"key in layer"| layer["Resolve layer<br/>Caps / +Alt / +Win<br/>+ per-app override"]
    layer --> adapter["Adapter"]
    adapter --> effect["Cursor · Windows · Translation · Python · Managed"]
    state -->|"Caps released"| press{"Short press < 250ms?"}
    press -->|"yes"| short["ShortPress (toggle CapsLock by default)"]
    press -->|"double tap"| latch["Latched layer<br/>Esc or tap Caps to leave"]
```

## Settings GUI

Right-click the tray icon → **Settings...** to open the settings window (a left navigation rail with a content area):

| Section | Contents |
|-----|----------|
| **Basic** | Admin mode, auto-start, disable in fullscreen, **Watch script changes (script edition only) / Watch config changes**, **UI language**, **UI theme (Dark / Light)**, **Panic key**, Python path (Browse) / timeout, proxy mode, message level, Caps short press, double-tap latch/threshold |
| **Keymap** | Key → function list: add/edit/delete, find; layers New / **From window** / Rename / Delete |
| **Window** | `[Switch]` named windows: **Pick window** auto-fills the name and match; Edit / Delete / **Test** |
| **Managed** | `[Managed.*]`: Add / Edit / Delete, kind, process / task / service, Start/Stop commands, Open UI, Open panel |
| **Translate** | Source/target language, MyMemory key, **cache entries** |
| **AI** | Enable switch, BaseUrl, model, API key, timeout, size limits and **max turns**, **Test connection / Clear cache / Clear prompt history**, **action list** (add / edit / delete / reorder; prompts, model, output limit, temperature and pinning are editable; actions can also be saved from the prompt window) |
| **Launcher** | Tabs for Text snippets, Custom commands, File search and Clipboard history: add/edit/delete, read-only IDs, base-layer shortcut assignment/clearing, `Enabled`/`Dirs`/`Exclude`, index status and rebuild, `Enabled`/`Limit`, pause/resume, clear history/favorites and a favorites count |

The **keymap edit dialog** supports **Capture key** and an adapter picker with arity/help. Before saving, Capslock2 validates: duplicate keys, unknown adapters, wrong argument counts, duplicate/invalid/empty window entries and incomplete Managed entries are all blocked. A status line at the bottom shows save and validation results; the Keymap/Managed dialogs still show copyable error text.

The Settings window, its child dialogs, the keymap editor, Diagnostics, the Managed panel, About, the system-proxy editor and the save-prompt-as-action dialog share a dark or light appearance: title bars and native controls follow the selected theme. Settings confirmations and text inputs—including the first-run prompt—are custom dialogs (Enter/Esc, centred on the owner) instead of system MsgBox/InputBox.

**Save and More**: the bottom bar keeps only **Save** and **More**; the More menu provides **Reload / Import... / Export... / Restore last config...**. Before every save the previous `Settings.ini` is written to `.bak`; **Restore last config** swaps that pre-save snapshot back in (the current file is saved first as a timestamped `.before-restore-*` copy). Export includes unsaved edits; Import parses the file, lists warnings, asks before replacing the active config, and keeps a backup. Closing asks about unsaved changes; if `Settings.ini` changed on disk while the window was open, Save warns before overwriting. **Reload** discards the edits and refreshes the window in place from disk. The settings window opens on the monitor under the pointer and remembers its position for the rest of the run; Esc closes it, and child dialogs cancel with Esc and confirm with Enter from single-line fields.

**Config comparison page**: the last page in the Settings sidebar manually compares the saved configuration with the `Settings.ini.example` shipped beside the program. Differences are grouped as “New in example”, “Differs from example” and “Only in your config”; the first two are shown by default, and custom entries that exist only in your config appear when “Show settings only in my config” is enabled. The search field filters by setting path, current value and example value; space-separated keywords must all match and combine with the custom-only checkbox. The comparison uses effective values—a key that is absent from your file but whose schema default already matches the example is not reported. Sensitive and runtime-state keys (`ApiKey`, `MyMemoryKey`, `PromptHistory`, and launcher Pinned/Recent/Position) are excluded. The example is reference only and never edits configuration automatically. Select a row with an example value and choose **Restore example value**; after confirmation only that one key is written and saved, then the settings reload on the same page. If other pages have unsaved edits, the comparison still uses the saved configuration, a warning appears at the bottom and the restore button is disabled; if the file changed externally, reload first. If the example file is missing, it says it should sit next to the program.

> With `SettingMonitor=1` (default), a hand-edited `Settings.ini` reloads in about a second. Saving from the settings window normalizes the INI by schema, so comments and ordering are not preserved (see [FAQ](../FAQ.md#ini-normalization)).

> **Pick window**: a dim overlay covers the screen and the window under the pointer gets a blue outline, with its title and process name shown under the hint. Clicking picks it (the click never reaches the target) and opens the edit dialog with **name + full path + `ahk_exe` + `ahk_class`** pre-filled. Esc or right-click cancels. The settings window stays visible.

### Three common workflows

1. **Add a window switch**: Settings → Window → Pick window → confirm name/match → OK → Save; then Keymap → Add, choose the `Window` adapter and use the entry name as its argument (see [Named Windows](#named-windows)).
2. **Change keys for one app**: Settings → Keymap → From window → click the target window, then add bindings in the new/selected `[Keymap_<process>]` layer (see [App-specific overrides](#app-overrides)).
3. **Add a Managed entry**: Settings → Managed → Add → choose the kind and fill the fields → OK → Save; then start/stop it from the tray or panel (see [Managed services](#managed)).

<a id="managed"></a>

## Managed services

The tray **Managed** submenu and **Managed Panel** observe and start/stop background units; the panel has **Start All / Stop All** and ●/○/…/!/– status markers.

The recommended way to add an entry is the GUI: Settings → **Managed** → **Add** → choose the kind and fill the fields → **OK** → **Save**. Each entry is a `[Managed.<name>]` section in `Settings.ini`.

<details>
<summary><b>Hand-written [Managed.*] (batch/version control)</b></summary>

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

- `process`: observe by process name, stop by terminating it; requires `Process` + `StartCommand`, with optional `StopCommand`. The Syncthing example above uses it; Syncthing's Task is only the logon launcher, and `StopCommand` uses `taskkill /T` to end its monitor child too;
- `task`: still supported when the task action is itself the process, observed/controlled through Task Scheduler;
- `service`: status queries need no admin; when Capslock2 is not elevated, start/stop **prompts UAC** (the app itself stays non-elevated); when it is already elevated the command runs directly;
- the section name is the display name; a GUI save writes sections alphabetically (hand-edited INI files keep their order);
- optional `OpenUI` opens the web UI from the panel.

## Translation Popup

Select text and press `Caps+T`; a dark popup appears: drag it, **Copy** copies the translation, and long results scroll inside the box. While a request is running, `Esc` or ✕ cancels it and closes the popup; after it finishes, `Esc` or ✕ closes it.

Uses [MyMemory](https://mymemory.translated.net/) — free, no API key required. One request is capped at **500 UTF-8 bytes** (~160 Chinese characters) and longer selections are rejected before sending. The default pair is `en → zh-CN`; change it under Settings → Translate. The text is sent over HTTPS; do not translate sensitive text.

Repeating the same selection hits an in-memory cache instead of the network (Settings → Translate → **Cache entries**; `[Trans] CacheSize=50`, range 0–500, set `0` to disable; the cache never touches the disk and is cleared on exit).

Classic Win32 `Edit` controls are read with native messages (no clipboard use); other apps fall back to the clipboard. Password fields are refused and never sent to the translation service. Troubleshooting: [FAQ.md](../FAQ.md) (Chinese).

## AI Actions (DeepSeek / compatible endpoints)

Select text and press `Caps+S` to open the action menu near the cursor: a top row with an `AI` chip and the title **Actions**, and a fixed **Enter a prompt…** row plus keyboard hints at the bottom. Pick an action (or select it with `↑`/`↓` and press `Enter`) to send the selection. Seven actions are seeded: **translate, translate to English, explain, summarize, polish, reply, review**. The menu does not take focus, so reading the selection after the click still works.
- **General assistant**: type a question in the launcher and press `Ctrl+Enter` to ask it directly; when no local result matches, the `Ask AI: query` candidate row sends the question on `Enter`. The assistant never reads the selection, supports follow-ups, stop, failure recovery and the turn cap, uses the current model settings with a built-in general-purpose system prompt, and does not read or write the response cache. Closing clears it. The old default `Caps+B` is no longer part of new configs' default keymap, but the `AiAssistant` adapter can still be bound manually.

- **Prompts are editable**: each action's `Prompt` is the system prompt. An empty value means the built-in localized default (Chinese UI → Chinese, English UI → English). Prompts may contain `{{app}}`, `{{window}}`, `{{clipboard}}`, replaced when the action starts with the source app's process name, window title and clipboard text; a value is read only when its placeholder is present and is clipped by `[AI] MaxInputChars`, and follow-ups reuse the same values.
- **Context visibility and confirmation**: the result window shows a summary of the context substituted for this conversation below the source (app, window title and a clipboard preview). If an action prompt uses `{{clipboard}}` and the clipboard is nonempty, a confirmation window shows the action and context before sending; cancelling sends nothing, and cache hits do not ask again. No context is read or summarized when no placeholder is used.
- **Defaults do not read context**: the seven seeded actions and the assistant prompts contain no `{{app}}` / `{{window}}` / `{{clipboard}}`, so by default no extra context is read or summarized. To try it, edit an action prompt to include a placeholder, or enter a temporary prompt with a placeholder from the `Caps+S` menu's **Enter a prompt…** row.
- **Custom overlays are draggable**: the translation result, AI result/assistant, prompt input and action menu can be moved by holding the header area (title text, the AI chip, etc.); the close, copy and action buttons in the header keep their own actions.
- **Stable result windows**: the AI result window animates the frame, transcript, composer and footer when content changes; after regenerating/retrying, pressing Enter to send, pressing Esc to cancel or focusing the composer, the window keeps its current position instead of moving with later height changes.
- **Per-action options and pinning**: the action editor in Settings → AI can set a **Model**, **Max tokens** and **Temperature** for that action; blank falls back to the global values. **Pin to top of menu** puts the action first in the Caps+S menu with a `★`; the other actions keep file order.
- **Scrolling and one-off prompts**: when there are more than 9 actions the menu scrolls with the mouse wheel and shows a thin position bar. The fixed **Enter a prompt…** row at the bottom opens an input window for a one-off custom prompt. The window shows a title and the note that the text will be sent as the system prompt; Enter sends, Shift+Enter inserts a newline, Esc cancels. The selection is read first, so the input window taking focus does not lose it. Custom prompts can use the same placeholders.
- **Result window**: shows the whole conversation—source, every follow-up and every answer. The top row has the `AI` chip, action name and a “Round n/m” badge; the second row has **Regenerate**, **Copy answer** (the latest final answer) and **Copy all** (the full conversation), or **Retry** on failure. A compact flat composer matching the launcher sits at the bottom: a `Caps` chip plus the typed text, with no Send/Close/Clear button. Enter sends and Shift+Enter starts a newline; while the result window is shown, `Ctrl+Enter` moves focus into the composer, and the composer shows a scrollbar once its text exceeds one line. Long source text is collapsed by default; use **Expand source** / **Collapse source** in the header row to switch. Collapsing only affects display—Copy all still includes the full source. The transcript scrolls and its text can be selected; the footer shows the current shortcut hint and “Conversation stays in memory”.
- **Paste to original window**: once an answer is ready, the second row also offers **Paste to original window** (`Ctrl+Shift+Enter`). It sends only the latest final answer as plain text to the window that owned the AI session: it verifies the original window and process, checks permissions, activates it, sends the paste and then restores the previous clipboard. A successful paste closes the result window. If the source disappeared or changed, has higher privileges, cannot be activated or the paste fails, nothing is written back: the answer is copied to the clipboard with an explanation, and the result window stays open. If the original selection is gone, the text goes to the current caret; replacing the exact source is not guaranteed. Launcher-embedded chat has no such action, and the shortcut is inactive while the composer has focus.
- **Markdown rendering**: final AI answers show common Markdown as rich text: headings, bold/italic/strikethrough, inline code, fenced code blocks, ordered/unordered lists, quotes, rules, GFM pipe tables and `http(s)` links (shown with their text and full URL). Tables support `:` alignment, a shaded header, subtle cell borders and inline formatting inside cells; columns are sized from their content and long cells wrap. A table wider than five columns, or one that cannot fit the window, falls back to a verbatim monospace block. Images show only their alt text and URL and are never fetched; raw HTML is not executed. Only AI answers are rendered; source, follow-up and error blocks stay plain text. **Copy answer** / **Copy all** still copy the original Markdown returned by the model, with code-block indentation and blank lines preserved.
- **Follow-up conversation**: after an answer, type the next instruction in the result window's inline composer and press Enter. The request resends the source, earlier answers and the new instruction, and the transcript updates in place and scrolls to the new answer. The conversation is kept in memory only; closing the window or switching actions ends it. You can type while a request is in flight; there is no Send/Stop button, and pressing Esc cancels the current request (the initial request closes the window; a follow-up or regeneration returns to the previous answer, keeping the draft). A failed round keeps the transcript visible and offers **Retry**; typing new content and sending instead discards the failed round and continues (an initial failure uses the new text as the source). At the `[AI] MaxTurns` cap (default 5, range 1–20, including the first round, Settings → AI) the composer shows “Limit reached”. Follow-ups are not added to prompt history and cannot be saved as actions.
- **Prompt history**: `Ctrl+↑`/`Ctrl+↓` in the prompt window walks the last 10 submitted custom prompts. The history is stored in `[AI] PromptHistory` (single-line JSON); Settings → AI shows the count and can clear it. Only one-off prompts are recorded; follow-ups are not.
- **Save as action**: the prompt window's **Save as action** button opens a small form with a prefilled label and an editable action ID. The action is enabled immediately and appears in the menu; the current prompt is not sent.
- **Actions can be added or removed**: Settings → AI → Add, or **Save as action** from the prompt window; the list order is the file order, and the Caps+S menu shows pinned actions first. Action names (the `AiAction` argument) allow letters, digits, `_` and `-`, up to 32 characters.
- **Test connection and cache**: Settings → AI → **Test connection** sends a minimal request using the current form values (BaseUrl, model, API key, timeout) and the proxy mode currently selected on the Basic tab; you do not need to save or enable AI first. **Clear cache** empties the in-memory AI answer cache. The cache only covers the first round; follow-ups and regeneration neither read nor write it. Web-enabled rounds bypass the cache too.
- **Transient failures retry once**: timeouts, network errors and HTTP 408/425/429/5xx keep the busy view and retry automatically after about a second; only a second failure shows the error and Retry button. Other 4xx responses, parameter, context-length and parse failures are not retried. A timeout is retried too, so the worst-case wait can approach twice the configured timeout; Esc cancels a pending retry.
- **Disabled by default**: the first enable asks for confirmation. The API key is stored in plain text in `Settings.ini` and exported with the config, so clear it before sharing.
- **OpenAI-compatible**: `BaseUrl` may be `https://api.deepseek.com` (default), `https://api.openai.com/v1`, a self-hosted gateway, or a local model at `http://127.0.0.1:11434/v1` (Ollama) / `http://127.0.0.1:1234/v1` (LM Studio). Local addresses need no key. The default model is `deepseek-flash`; the official endpoint explicitly disables thinking (`thinking: {type: "disabled"}`) and maps the retired `deepseek-chat`/`deepseek-reasoner` names to `deepseek-flash`. Third-party services use their own model names and are not sent DeepSeek-specific fields.
- **Web search**: on by default (`[AI] WebSearch=1`; Settings → AI → **Web on** changes the initial state for new conversations). The **Web: on/off** button in the chat title temporarily toggles only the current conversation; a new conversation reads the config again. It is locked while generating, and follow-ups, retries and regeneration keep the current state. When on, the request declares the `deepseek_web_search` and `deepseek_read_url` server tools; DeepSeek's server decides whether to search or read links in the message. Thinking stays disabled, so this is ordinary web search. The footer shows a brief searching/reading state and cited sources appear in a separate **Sources** area after the answer; titles and URLs are de-duplicated and never enter Copy answer or Copy all. Follow-ups carry `server_tool_calls` back verbatim and web-enabled rounds bypass the cache. The toggle and tools are available only with the official `api.deepseek.com` endpoint and model `deepseek-flash`; third-party compatible services receive no DeepSeek tool fields. With no local launcher results and web support available, two AI candidates appear: the configured default mode first (marked default) and the opposite mode second; `Ctrl+Enter` sends with the default mode.
- **Streaming output**: answers appear as they are generated by default (`[AI] Stream=1`; turn it off with **Stream output** in Settings → AI). A “Generating…” placeholder appears until the first text arrives; partial text then follows at the bottom and is replaced by rendered Markdown when complete. During a stream the transcript area keeps a fixed height instead of resizing for every character, then returns to its content-sized height when the answer finishes or fails. A server that ignores `stream` and returns regular JSON falls back to the old parser; a gateway that rejects streaming with HTTP 400/404/405/415/422/501 is retried once without streaming. Error results include a short provider message when one is returned; `Stream=0` always uses non-streaming. `Esc` cancels an in-flight stream immediately, including its connection and retries. Each input (selection or follow-up) is capped at 4000 characters and output at 800 tokens by default (Settings → AI).
- **Direction is per action**: `Translate` always targets Chinese and `TranslateEn` always English; duplicate an action to change the language.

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
; PromptHistory is maintained by the prompt window (max 10, JSON); normally no need to edit

[AI.Action.Translate]
Enabled=1
; Empty Label/Prompt means the built-in default; a value overrides it

[AI.Action.todo]
Enabled=1
Label=To-do
Prompt=Extract every to-do item from the content below, grouped by owner and due date. Output only the list.
; Optional per-action options (blank/omitted = global); Favorite=1 pins it to the menu front
; Favorite=1
; Model=deepseek-v4-pro
; MaxTokens=1200
; Temperature=0.2
```

The default binding is `s=AiMenu` (action menu); the assistant is reached from the launcher instead and no longer occupies `b` by default (you can still bind `b=AiAssistant` manually). Bind a single action with `y=AiAction(todo)`. The order of the `[AI.Action.<name>]` sections in the file is the menu order for non-pinned actions; pinned actions come first.

## Caps Launcher

Press `Caps+Space` to open the **Caps launcher**. The panel releases the Caps layer so the search field gets focus and accepts IME input; use `↑`/`↓` or `PageUp`/`PageDown` to select, `Enter` to run, `Ctrl+K` for additional actions on the current item, and `Esc` to close and return focus to the source window. The tray menu also has **Caps launcher...**. The panel opens horizontally centered on the source window's display. Without a saved position, the search field's vertical center is aligned with the work-area center and the panel shifts up only when the maximum result list would overflow; it shrinks to fit when only a few results are visible.

With an empty query the Home view shows pinned items, recent items and open windows in that order. If there are no pinned or recent items yet, a Common commands suggestion group appears first. Typing switches to one unified, relevance-sorted result list. Sources include:

- **Applications**: user/common Start-menu and desktop shortcuts, UWP/MSIX and registered apps from `shell:AppsFolder`, with duplicate sources merged by target and App Paths aliases added. Matching covers display names, shortcut names, exe names, aliases, light typo tolerance and English word initials.
- **Windows**: all visible top-level windows plus `[Switch]` named windows and quick-window slots `1..5`. Named/quick identities become aliases on an existing window row. For a running application, `Enter` switches to its most recent same-process window; **Open new window** is available under `Ctrl+K`.
- **Capslock2 commands**: Settings, Diagnostics, Managed panel, open config/script folder, error log, reload config/script, suspend/resume, rebuild file index, pause/resume clipboard recording, disable in fullscreen, run at startup, About and more.
- **AI actions**: every enabled `[AI.Action.*]`, the AI assistant and the temporary-prompt entry. Running an AI action on selected text closes the launcher, restores the source window and then uses the existing selection capture path.
- **Managed entries**: shown with their state and started/stopped accordingly; `Ctrl+K` can open the managed UI or the Managed panel.
- **Effective keymap for the foreground app**: base plus app-overridden bindings, with the key chord and adapter help; Enter executes the same binding (the launcher's own `Palette` binding is omitted).
- **Text snippets, custom commands, file names and clipboard history**: enabled snippets/commands, indexed file and folder names, and local clipboard history entries also participate in search; see the extended bullets below for their configuration and actions.
- A URL or an existing filesystem path typed into the box becomes a direct open result.

Typing also brings local tool results to the top of the search list:

- **RMB uppercase**: a plain amount (commas, optional `¥`/`￥` and a trailing 元-mark are accepted, up to about 999.9 billion, more than two decimals are rounded to cents) immediately shows the financial uppercase form, for example `1234.56` → `壹仟贰佰叁拾肆元伍角陆分`. Explicit forms `大写 1234.56` and `rmb 1234.56` also work. `Enter` copies the uppercase amount; `Ctrl+K` can additionally copy it with the 人民币 prefix.
- **Calculator**: expressions such as `2+3*4`, `(2+3)*4`, `sqrt(2)`, `round(3.14159,2)` and `50%*200` show the result first and copy it on `Enter`. Operators `+ - * / ^`, parentheses, postfix percent and functions `sqrt`, `abs`, `round`, `floor`, `ceil`, `min`, `max`, `sin`, `cos`, `tan`, `log`, `ln`, `exp` and `pow` are supported; no script code is evaluated.
- **Unit conversion**: `10 km to mi`, `30 c to f`, `5 gb to mb`, `1 in to cm` and Chinese forms such as `10公里转英里` convert using `to`, `in`, `->`, `→`, `转` or `换成` as the separator. Length, mass, temperature, data size (base 1024) and time are supported; no online exchange rates.
- **Web search**: only an explicit prefix produces a search item: `g query` (Google), `b query` (Bing), `bd query` (Baidu), or `gh query` (GitHub); `Enter` opens the URL in the default browser. Ordinary local queries are never sent to the web automatically. Templates live in `[WebSearch]` under `g`/`b`/`bd`/`gh`; a URL must be `http(s)` and contain a `{}` placeholder, and an empty value disables that prefix.
- **Text snippets**: configure `Label`, `Alias` (comma-separated), `Text` and `Enabled` under `[Snippet.<name>]`; in `Text`, `\n`, `\t` and `\\` mean newline, tab and backslash, and `{{date}}`, `{{time}}`, `{{datetime}}` and `{{clipboard}}` placeholders are expanded. Date/time formats are customizable, for example `{{date:yyyy-MM-dd}}`, `{{time:HH:mm:ss}}` and `{{datetime:yyyy-MM-dd HH:mm}}`. After selecting a snippet by label or alias, `Enter` restores the source window and pastes the expanded text; `Ctrl+K` can copy it instead. You can also add, edit and delete snippets in **Settings → Launcher → Text snippets**; an ID cannot be changed after creation.
- **File search**: `[FileSearch]` has `Enabled=1` by default; with an empty `Dirs` value it indexes Desktop, Documents and Downloads, or accepts semicolon- or pipe-separated folders with environment variables such as `%USERPROFILE%`. Only file/folder names and their parent paths are indexed; file contents are never read. Up to roughly 30,000 items are kept in memory, hidden/system items, directory reparse points and inaccessible folders are skipped, and the index rebuilds after about five minutes. `Exclude` skips common development folders such as `node_modules`, `target` and `build` by directory name (or by absolute path prefix); change or clear it in **Settings → Launcher → File search**. Search supports the `ext:pdf,docx` and `in:Downloads` filters (case-insensitive; quote values that contain spaces); filters only narrow file results while other words still search all categories. Files and folders use their real Windows icons, and files opened during this run get a ranking boost in later searches. Scanning is chunked in the background and keeps the previous index searchable until the rebuild finishes; the launcher footer says when it is showing the previous snapshot. `Enter` opens a file or folder; `Ctrl+K` can reveal its location or copy the path.
- **Clipboard history**: enabled by default (`[ClipboardHistory]`, `Enabled=1`, `Limit=100`, allowed range 5–500). Only plain text is stored, never images or file lists. Content marked with Windows' sensitive-clipboard opt-out formats (used by some password managers) is not recorded, but not every app sets them; a single text longer than 100,000 characters is skipped. History is kept separately in `%LOCALAPPDATA%\Capslock2\clipboard-history.json`, not in `Settings.ini`. Copied text is searchable; entering `剪贴板`, `clipboard` or `cb` lists recent history. `Enter` copies an entry back to the clipboard without auto-pasting; `Ctrl+K` offers Favorite / Remove favorite, Copy text, Paste into source window and Delete this entry. Favorites are stored separately from ordinary history, do not use its limit, are not evicted, survive Clear clipboard history, and get search priority. Search for Clear clipboard history to clear non-favorite history; Pause/resume clipboard recording pauses new entries for this run only while existing history remains searchable. The same switches, limit and actions are in **Settings → Launcher → Clipboard history**.
- **Custom commands**: declare `Label`, comma-separated `Alias`, `Program` (a program name or full path without surrounding quotes), `Arguments` (appended verbatim; quoting is yours), optional `WorkingDir`, `RunAsAdmin` and `Enabled` under `[LauncherCommand.<name>]`. Before launch, `Arguments` expands `{{date:format}}`, `{{time:format}}`, `{{datetime:format}}` and `{{clipboard}}` once; add quotes yourself for values with spaces, for example `"{{clipboard}}"`. Arguments are never composed through `cmd.exe`, and this is not an AHK script or plugin runner; `RunAsAdmin=1` uses the Windows elevation prompt. Selecting a result restores the source window and starts the program, and custom commands support pinning and recent use. Manage them in **Settings → Launcher → Custom commands**; an ID cannot be changed after creation.
- **Direct shortcuts**: write `Snippet(Mail)` or `LauncherCommand(OpenDocs)` in `[Keymap]` (the ID is the section suffix, case-insensitive; quote it if it contains spaces, e.g. `Snippet("My Mail")`). You can also choose **Settings → Launcher**, select the entry and click Set shortcut to capture a chord, or Clear shortcut. This manages only base-layer `[Keymap]` bindings for that entry: setting another chord replaces the old one, a chord already used by another action is rejected with a conflict message, and app-specific `[Keymap_<app>]` overrides are untouched. They paste the snippet or run the command directly without opening the launcher; a missing or disabled target produces a non-modal notice. No default shortcuts are added. Pinned items can be run by current pin order with `PalettePin(1)`, `PalettePin(2)`, … (moving a pinned item up/down changes the slot target).

Built-in Chinese commands and seeded AI actions have pinyin-initial aliases (for example `sz` for Settings and `zj` for Summarize). `Ctrl+K` also offers Pin to Home, Move pinned item up/down, Run as administrator, Open file location, window always-on-top/minimize/maximize or restore/move to display N/close/copy title and similar safe actions; clipboard entries can be favorited/unfavorited. The action page identifies its parent item and the search field stays editable to filter actions; `Esc` or clicking the action-page header returns and restores the original query, selection and scroll position. When a result is reached through an alias, initials or a near spelling, its subtitle adds a short source hint such as “via …” or “initials match”.

Home groups results under **Pinned**, **Recent**, and **Open windows**; once a query is entered the list becomes unified and flat again. Moving the pointer selects a row, right-click opens its actions, and a thin scrollbar appears when there are more rows than fit. The input field is just the Caps chip and the typed text: it has no clear or close buttons. Press Esc to close it. Drag the empty strip at the top or the Caps chip to move the window; the manual position is remembered. Search for **Reset launcher position** or choose the same-name tray item to forget it and restore automatic centering on the source window's display. Pinned and recent IDs are stored as JSON in `[Palette]` `Pinned` and `Recent`; only a manual drag stores screen coordinates as `[x, y]` in `Position`. No search text, window titles or temporary window handles are saved; clipboard history is stored separately in the local data file and not in `Settings.ini`. The Settings window has a new Launcher tab that manages snippets, custom commands, file search and clipboard history. For safety, Exit, Relaunch as administrator and Stop all managed entries are not in the ordinary results. A plugin market is not part of this version.

The launcher's result rows use `[Palette] Renderer=auto` by default: normally they use a single self-drawn canvas (the search box is still a native Edit, the result area is one painted child control with no per-row child controls, and selection changes invalidate only the affected rows). When Windows reports a screen reader running, the launcher automatically switches to the old per-control renderer so assistive technology can read each row. Set `Renderer=canvas` to force the self-drawn renderer or `Renderer=classic` to force the per-control renderer; reload the script after editing.

When AI is enabled and a launcher query has no local results, an `Ask AI: query` candidate row appears. Pressing `Enter` on it sends the original query as the assistant's first user message; pressing `Ctrl+Enter` in the launcher does the same and also works when local results exist. Sending does not read the selection, clipboard, or active-window context; the candidate row is absent while AI is disabled. The conversation stays in the same window: on submit the search input keeps its on-screen rectangle (position, width and border), the results and footer hide, and the chat title, toolbar and transcript grow upward; the search input and chat composer are the same native Edit control, switched in place and kept centered vertically for both search text and follow-ups. In both modes the field is only the Caps chip and the typed text, with no send, clear or close button; in chat Enter sends and Shift+Enter inserts a newline. Without a saved position the search field is centered vertically in the work area; if a saved position is too high, the transcript is capped and scrolled internally first; if the remaining space still cannot fit the chat title and input bar, the window is moved down into the work area and the input no longer keeps its original screen position. Pressing `Esc` in chat closes the whole panel directly instead of returning to search. While generating, `Esc` still cancels the current request first; if a confirmed answer remains, the chat stays open and a further `Esc` closes it.

> The default bindings are `space=Palette` and `alt_space=WindowToggleOnTop`. Existing configs are not migrated automatically: add `space=Palette` under `[Keymap]` to enable the launcher, and if you had `space=WindowToggleOnTop`, change it to `alt_space=WindowToggleOnTop` to keep always-on-top on the old physical chord.

## Default Keymap

> All keys below are in the Caps layer: `Alt+1` means hold Caps and press Alt+1; `Esc` alone means `Caps+Esc`.

### Navigation

| Keys | Action |
|------|--------|
| `h` `j` `k` `l` | Cursor ← ↓ ↑ → |
| `i` `o` | Home / End |
| `u` `p` | Page Up / Down |
| `left` `right` | Previous / Next virtual desktop |

### Window Management

| Keys | Action |
|------|--------|
| `1`–`5` | Switch to quick-bound window |
| `Alt`+`1`–`5` | Bind current window to digit |
| `tab` | Cycle between same-app windows (e.g. multiple VS Code instances) |
| `g` | Close active window |
| `Alt`+`Space` | Toggle always-on-top |

Quick-window bindings last only until Capslock2 restarts; use `Alt`+`1..5` again after a restart.

### Features

| Keys | Action |
|------|--------|
| `space` | Open Caps launcher |
| `x` | Start a screenshot (new configs; old configs can add `x=Screenshot` manually) |
| `t` | Translate selected text |
| `s` | AI action menu (enable AI first) |
| `c` / `v` | Copy / Paste (Ctrl+Ins / Shift+Ins) |
| `up` / `down` / `wheel` | Volume control |

### System

| Keys | Action |
|------|--------|
| `Alt`+`R` | Full script/config reload |
| `Alt`+`P` | Toggle system proxy |
| `Alt`+`S` | Test Python integration |
| `Esc` | Suspend / Resume Capslock2 |
| `Caps+/` | Open the current app's shortcut reference (new configs; old configs can add `slash=KeyHelp` through the upgrade recommendation) |

While latched, `Caps+Esc` only unlocks; press it again after unlocking to suspend, or use the tray menu.

New configs bind `x=Screenshot`, so `Caps+x` starts a screenshot; old configs are unchanged and can add it manually in `[Keymap]`. Screenshot shortcuts: after selecting an area, press `O` for OCR or `A` for AI; the toolbar buttons also show `OCR (O)` and `AI (A)`. Press `F1` for all screenshot shortcuts (including `Tab` window snapping, `C` color pick, `Enter` / `Ctrl+C` copy and `Ctrl+S` save); `Esc` closes the help first. In the OCR result card, `Ctrl+Shift+C` copies all text, `Ctrl+Enter` asks AI, and `Esc` returns to the selection; `Ctrl+C` inside the text box still copies the selected text. The result card shows these shortcuts in a hint row.

Tap CapsLock without triggering a binding (<250ms) to toggle the actual CapsLock state. Settings → Basic → **Caps short press** offers three presets (Toggle CapsLock / Toggle input method / Esc); anything else needs a manual INI edit with the same syntax as `[Keymap]` (an existing custom value is kept as an extra entry):

```ini
[Basic]
ShortPress=ToggleCapsLock        ; default: toggle CapsLock
; ShortPress=Send(^{Space})      ; switch IME
; ShortPress=Send({Esc})
```

Double-tap CapsLock (two taps within 300ms) to enter the **latched modifier layer**: `[Keymap]` bindings fire without holding Caps; press `Esc` or press Caps again to leave (while latched, releasing Caps without pressing another key unlocks it even after a short hold). Settings → Basic has **Double-tap to lock the layer** and **Double-tap (ms)** (the `DoubleTapLatch` / `DoubleTapMs` keys). Latching does not replay a custom short-press action; the default `ToggleCapsLock` is replayed once so CapsLock state stays unchanged.

Hold Caps for about 0.3 seconds (250ms, the short-press boundary) to show the Caps status strip above the taskbar on the active window's display. It shows the current `BASE / ALT / WIN` layer, whether the layer is latched, app-specific overrides, and **every** effective binding in the current layer with concise labels (wrapped onto multiple lines with a total count; `Window(...)` shows just the target app/entry name). A quick tap never flashes it; double-tap latching shows the full strip first and shrinks it after about 2.8 seconds to a persistent small badge (for example `Caps · BASE · latched`) that stays until unlocking or suspending. The strip never activates, passes mouse clicks through, stays out of Alt+Tab, and hides while Settings, the screenshot UI, the shortcut reference, fullscreen or suspension is active. Toggle it from tray **More → Options → Show Caps layer HUD** or **Settings → Basic → Show Caps layer HUD** (the `[Basic] ShowCapsHud` setting, on by default); the tray tooltip updates live with Caps state. While the HUD is visible, pressing an unbound key briefly shows “Not bound in this layer: X”, independent of the Info toast level.

Press `Caps+/` (or use tray **Shortcuts...**, Settings → Keymap → **Shortcuts**, or launcher command **Shortcuts…**) to open the shortcut reference. A legend at the top explains holding Caps, entering Alt/Win layers, latching/unlocking, and that unbound keys are not passed through. It reads the effective bindings for the current foreground app, groups them by BASE/ALT/WIN with readable descriptions, shows empty layers as well as app-specific overrides, and lists invalid bindings as warnings. It supports keyword filtering and copying the current list; selecting a row and pressing **Edit in Settings** opens the matching config layer and its edit dialog. Opening from Settings keeps the last external app as context. Opening the reference releases a held or latched Caps layer so its search box receives normal typing.

## Configuration

### Config file location

`Settings.ini` is resolved in this order:

1. `--config "<path>"` (or `--config=<path>`) — pinned in a shortcut, most reliable
2. `%LOCALAPPDATA%\Capslock2\Settings.ini` — default location, created on first run

Config is never written next to the script, so machine-specific settings stay out of the Git checkout. The default location is fixed, so `--config` is only needed when you want a different path. An existing Startup shortcut is not silently retargeted by a one-off launch without `--config`; to switch configs, launch once with `--config`.

Launch flags: `--config <path>`, `--no-autostart`, `--safe-mode`. `--safe-mode` installs no input hooks, skips `user.ahk`, and leaves auto-start alone; it keeps only the tray, Settings, Diagnostics and the emergency exit hotkey, which is what you want when the config is broken or the Caps hook misbehaves. The panic hotkey defaults to `Ctrl+Alt+Shift+Esc`: Settings → Basic → Panic key offers `Ctrl+Alt+Shift+Esc` (default), `Ctrl+Alt+Esc`, `Ctrl+Shift+Esc` and Off; a custom chord can still be set with `[Basic] PanicHotkey` (empty disables it). The panic hotkey stays active in safe mode.

UI language: Settings → Basic → UI language (Follow Windows / Chinese / English). Saving asks whether to Reload Script immediately; you can also edit `[Basic] Language` and choose tray → **Reload Script**. English covers the tray, Settings, dialogs, Diagnostics, About, Managed panel, translation popup and notifications; INI keys, adapter names and raw Win32/COM errors stay as-is. Adapter help is translated at startup, so a language change **requires Reload Script** to update it.

UI theme: Settings → Basic → UI theme offers Dark or Light, backed by `[Basic] Theme=dark|light` (default `dark`). Saving asks whether to reload the script; colours are read when windows are created, so a full change requires Reload Script. The light palette covers Settings, launcher overlays, dialogs, Diagnostics, the Managed panel, result windows and notifications.

With `SettingMonitor=1` (default), hand-edited `Settings.ini` changes reload in about a second; with `ScriptMonitor=1`, changes under `lib/` prompt for a Reload Script. Both can be turned off in Settings → Basic.

Screenshot OCR is configured under `[OCR]`: `Engine=local|cloud` (`local` by default, on-device only and never uploaded; `cloud` supports only official DeepSeek OCR) and `Language=auto|zh-Hans-CN|en-US` (`auto` follows the UI language by default). In the settings window it is under **Settings → Translate → Screenshot OCR**. Local-only mode sends no network request; a cloud failure falls back to on-device OCR and the result card states why.

Admin mode: Settings → Basic → **Run as administrator**; saving needs a restart and the next launch asks for UAC (cancelling continues non-elevated). Proxy mode: Settings → Basic → **Proxy mode** (Off / System / Force) only affects Capslock2's own translation and AI requests, not the system proxy; see the [FAQ](../FAQ.md#proxy-mode).

An explicit shortcut:

```
Target:       C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe
Arguments:    "D:\path\to\capslock2.ahk" --config "D:\config\capslock2\Settings.ini"
```

<a id="named-windows"></a>

### Named Windows (`[Switch]`)

Define "which window belongs to this name" first, then bind the name. The recommended path is the GUI:

1. Settings → **Window** → **Pick window**.
2. The settings window stays visible and a dim overlay covers the screen; click the target window to select it (Esc or right-click cancels).
3. The dialog pre-fills:
   - **Name**: derived from the process name; editable;
   - **Match**: full path + `ahk_exe` + `ahk_class`;
   - the window title is shown at the top so you can confirm the target.
4. **OK** → **Save**; select the row and click **Test** to verify it activates/launches.
5. Go to **Keymap** → **Add**, choose the `Window` adapter and use the entry name as the argument; or write `y=Window(VSCode)`.

Adding an entry does not bind a key; `[Switch]` only defines how to find the window. `Caps+y` runs `Window(entry)` from `[Keymap]`.

<details>
<summary><b>Hand-written [Switch] (batch/version control)</b></summary>

Format: `[LaunchPath] [ahk_exe ProcessName] [ahk_class WindowClass]`; all three parts are optional (but at least one is required, otherwise the entry is invalid; saving rejects an empty match).

```ini
[Switch]
; Simple app (exe in PATH; the match becomes ahk_exe notepad.exe)
NotePad=notepad.exe
Taskmgr=C:\Windows\System32\taskmgr.exe

; Precise matching (exe + class, avoids phantom windows)
Edge=msedge.exe ahk_exe msedge.exe ahk_class Chrome_WidgetWin_1
Terminal=WindowsTerminal.exe ahk_exe WindowsTerminal.exe ahk_class CASCADIA_HOSTING_WINDOW_CLASS
VSCode=Code.exe ahk_exe Code.exe ahk_class Chrome_WidgetWin_1

; Full path + precise matching (recommended)
DOpus=C:\Program Files\GPSoftware\Directory Opus\dopus.exe ahk_exe dopus.exe ahk_class dopus.lister
```

- `LaunchPath` — used to start the app (full path or PATH-accessible name); inferred from `ahk_exe` when omitted;
- `ahk_exe` — exact process name for window matching;
- `ahk_class` — exact window class (prevents matching invisible windows); with only `ahk_class` the entry can match/activate but has no launch path;
- a simple value such as `notepad.exe` uses itself as the launch path and matches `ahk_exe notepad.exe`;
- whether an example like `msedge.exe` / `Code.exe` can be launched depends on PATH and the installation; **Pick window** fills a full path, which is the most reliable.

</details>

### Keymap (`[Keymap]`)

The recommended path is the Settings → **Keymap** list and edit dialog: **Add/Edit** supports key capture, an adapter picker and argument hints. The INI form below is for batch edits and version control.

Format: `key=FunctionName` or `key=FunctionName(args)`. When both Alt and Win are held, the Alt layer wins. Supports these patterns:

```ini
[Keymap]
; --- Send keystrokes (AHK built-in Send) ---
h=Send({Left})                     ; single key: cursor left
f=Send("^+{Esc}")                  ; combo: Ctrl+Shift+Esc (Task Manager)

; --- Launch an app (defined in [Switch], called through Window) ---
n=Window(NotePad)                  ; launch/activate/minimize the NotePad [Switch] entry
; Run is not a built-in adapter; register it in lib/user.ahk if needed

; --- Capslock2 built-in functions ---
t=TranslateSelected                ; translate selected text
g=WindowKill                       ; close active window
space=Palette                      ; open the Caps launcher
alt_space=WindowToggleOnTop        ; toggle always-on-top
tab=SameWindowSwitch               ; cycle same-app windows
esc=ToggleSuspend                  ; suspend/resume
alt_p=ToggleProxy                  ; toggle system proxy
alt_r=ReloadScript                 ; reload script/config

; --- Window switching ---
e=Window(DOpus)                    ; launch/activate/minimize the DOpus [Switch] entry
r=Window(Terminal)                 ; launch/activate/minimize Terminal

; --- Quick windows ---
; Bindings last until Capslock2 restarts
1=QWindow(1)                       ; switch to window bound to digit 1
alt_1=QWindowBind(1)               ; bind current window to digit 1

; --- Managed services ---
alt_m=ManagedPanel                  ; open the Managed panel
alt_t=ToggleManaged(Syncthing)         ; start/stop one Managed entry

; --- Custom functions ---
alt_w=CheckWeather                 ; your own function (no args)
alt_n=MyFunction(hello, 42)        ; your own function (with args)
```

> `Send` in the default config uses `{Blind}` to preserve Alt/Win state; do the same when writing `alt_`/`win_` layers. The default config has no `win_*` bindings, so Caps+Win enters an empty WIN layer; add one (for example `win_e=Send({Blind}#{e})`) before it has an action.

> Example: define `Edge` under `[Switch]`, then use `a=Window(Edge)`. Saving auto-reloads by default; press `Caps+a` to launch, switch to or minimize Edge.

### Built-in Functions

| Function | Description | Example |
|----------|-------------|---------|
| `Window(name)` | Launch / activate / minimize named window | `e=Window(VSCode)` |
| `QWindow(idx)` | Switch to / minimize the quick-bound window (this run only) | `1=QWindow(1)` |
| `QWindowBind(idx)` | Bind current window to digit (this run only) | `alt_1=QWindowBind(1)` |
| `WindowKill()` | Close the active window | `g=WindowKill` |
| `Palette()` | Open the Caps launcher | `space=Palette` |
| `WindowToggleOnTop()` | Toggle always-on-top | `alt_space=WindowToggleOnTop` |
| `SameWindowSwitch()` | Cycle windows of same exe+class | `tab=SameWindowSwitch` |
| `TranslateSelected()` | Translate selected text (MyMemory API) | `t=TranslateSelected` |
| `AiMenu()` | Open the AI action menu (enable AI first) | `s=AiMenu` |
| `AiAssistant([initial text[, "send"]])` | Open the AI assistant (no selection needed); an initial text prefills the composer, and a second `send` argument sends it immediately. It is no longer in the default keymap; bind it manually | manual `b=AiAssistant` |
| `AiAction(name)` | Run one AI action; `name` is the `[AI.Action.<name>]` section | `y=AiAction(todo)` |
| `AiCustomPrompt()` | Open the temporary-prompt input and run AI (AI must be enabled) | `y=AiCustomPrompt` |
| `ToggleCapsLock()` | Toggle CapsLock (the default short-press action) | `alt_c=ToggleCapsLock` |
| `ToggleProxy()` | Toggle system proxy on/off | `alt_p=ToggleProxy` |
| `ToggleSuspend()` | Suspend / resume Capslock2 | `esc=ToggleSuspend` |
| `ReloadScript()` | Full script + config reload (restarts the process) | `alt_r=ReloadScript` |
| `ToggleManaged(name)` | Start/stop a `[Managed.<name>]` entry | `alt_t=ToggleManaged(Syncthing)` |
| `ManagedPanel()` | Open the Managed status panel | `alt_m=ManagedPanel` |
| `ManagedStatus(name)` | Notify the current state | `ManagedStatus(Syncthing)` |
| `ShowDiagnostics()` | Open the diagnostics panel | `alt_d=ShowDiagnostics` |
| `Snippet(ID)` | Paste a `[Snippet.<ID>]` text snippet directly (without opening the launcher) | `alt_m=Snippet(Mail)` |
| `LauncherCommand(ID)` | Run a `[LauncherCommand.<ID>]` custom command directly | `alt_d=LauncherCommand(OpenDocs)` |
| `PalettePin(N)` | Run the Nth currently available pinned item (moving pins changes the slot target) | `alt_1=PalettePin(1)` |
| `Send(keys)` | Send keystrokes (the only built-in AHK function adapter) | `h=Send({Left})` |
| `TestPython()` | Run the Python smoke test; custom adapters use `app.python.Run(code)` | `alt_s=TestPython` |

### Adding Your Own Functions

Keymap strings can only call **explicitly registered adapters**. The extension point is `lib/user.ahk`.

```ahk
RegisterUserAdapters(registry, app) {
    SayHello := (args) => app.reporter.Info(args[1] . " called with " . args[2])
    registry.Register("MyFunction", SayHello, 2, 2, "My function", "User")
}
```

Then use it in `[Keymap]`:

```ini
alt_y=MyFunction(test, 123)
```

Rules:

- adapter names are identifiers; argument counts are checked against `min`/`max`;
- register AHK built-ins (`Run`, `SendInput`, ...) the same way if you need them;
- `app` exposes `config`, `reporter`, `window`, `managed`, `translate`, `python`, `input`;
- changes under `lib/` are monitored and prompt a reload; `user.ahk` changes need a Reload Script.

<a id="app-overrides"></a>

### App-Specific Overrides (`[Keymap_<app>]`)

The recommended path is the GUI: Settings → **Keymap** → **From window** → click the target window. Capslock2 creates/selects a `[Keymap_<process>]` layer using the process name; add bindings in the list. If the layer already exists it is selected, not overwritten.

Same key, different behavior per application, can also be written by hand:

<details>
<summary><b>Hand-written [Keymap_&lt;app&gt;] (batch/version control)</b></summary>

```ini
[Keymap]
t=TranslateSelected                ; default: translate

[Keymap_firefox]
t=Send(^{t})                       ; Firefox: new tab
w=Send(^{w})                       ; close tab

[Keymap_windowsterminal]
t=Send(^+{t})                      ; Terminal: new tab

[Keymap_code]
t=Send(^+{p})                      ; VS Code (Code.exe): command palette
```

Section name is `Keymap_` + process name (without `.exe`, lowercase). Overridden keys replace the base; unmapped keys fall through to `[Keymap]`.

</details>

### Python Scripts

> **Note:** Python integration is optional — everything else works without it. It is used by `TestPython` and by custom adapters in `lib/user.ahk`.

Recommended: Settings → Basic → **Python path** (with a **Browse...** button) and **Timeout** (1–300 seconds) on the same page. Or edit it by hand:

```ini
[Basic]
Python=C:\path\to\python.exe       ; optional, leave blank to skip Python support
PythonTimeout=10                   ; optional, default 10 seconds
```

```ini
[Keymap]
alt_w=CheckWeather
```

```ahk
; In lib/user.ahk
RegisterUserAdapters(registry, app) {
    CheckWeather := (args) => app.reporter.Info(app.python.Run("import requests`nr = requests.get('https://wttr.in/Beijing?format=3')`nprint(r.text)").Value)
    registry.Register("CheckWeather", CheckWeather, 0, 0, "Weather", "User")
}
```

Press `Caps+Alt+S` to verify your Python setup. `app.python.Run` returns a `Result`: on failure inspect `outcome.Failure` (`not configured`, timeout, non-zero exit code) and pass it to `app.ReportFailure(outcome.Failure, "python")` for a non-modal notice.

## System Tray

Right-click the tray icon; double-click opens **Settings...** by default.

- **Settings...** — open the settings editor
- **Managed (2/3)** — submenu with per-entry status (● running / ○ stopped / … pending / ! error / – disabled); click to start/stop. **Open Managed Panel...** is at the top and **Start All / Stop All** at the bottom
- **Suspend Capslock2 / Resume Capslock2** — pause/resume the layer; press `Caps+Esc` again or use this menu to resume (while latched, `Caps+Esc` only unlocks; unlock first). While suspended, a plain Caps press behaves like native CapsLock (toggles capitalization, does not resume the layer)
- **Reload Script** — full script + config reload (use after editing `lib/*.ahk`)
- **Diagnostics...** — health panel: version/AHK, config path and read-only state, hook/latch/suspend/latched state, keymap advisories, autostart, foreground process and elevation, Managed entries, the latest AI failure summary for this run (time/action/model/stream and web/round/stage/retries/error digest, without prompt or key), recent warnings/errors; copy button plus open-log and open-config-folder shortcuts
- **More** — low-frequency entries:
  - **Reload Config** — re-read `Settings.ini` only
  - **Open Folder** — config folder / script folder / error log
  - **Message level** — Debug (all) / Normal / Warnings only / Off (radio)
  - **Options** — Disable in fullscreen / Run at login / Run as administrator / Proxy settings...
  - **About Capslock2...** — version, config/script paths, GitHub, manual **Check for updates** and **Download update** (network only when clicked)
- **Exit Capslock2** — quit the app (unbinds hotkeys/timers)

Tray icon turns gray when suspended. Hover shows status, config path (middle-ellipsized when long), current modifier layer, hook status and background-managed running count.

## Safety and privacy

- The Caps layer works only while Caps is held or latched; it is disabled in fullscreen by default (uncheck Settings → Basic → Disable in fullscreen to use it there). Unbound **keyboard** keys are blocked, and classic `Edit` selection is read without touching the clipboard; classic `Edit` password fields are refused.
- Translation sends the selected text to MyMemory over HTTPS; with AI enabled, AI actions send the selection to the service `[AI] BaseUrl` points to (DeepSeek by default), and each follow-up resends the source, earlier answers and the new instruction. If an action prompt explicitly contains `{{app}}`, `{{window}}` or `{{clipboard}}`, the corresponding app name, window title or clipboard text is also sent; each is read only when its placeholder appears and is clipped by `[AI] MaxInputChars`. Both only run on an explicit key press, password fields are refused, and Capslock2 has no telemetry and never uploads settings or keystrokes. Prompt history, action definitions and settings stay in the local `Settings.ini`; a follow-up conversation is kept in memory for the open result popup only and is never written to the config. Actions whose prompt uses `{{clipboard}}` with nonempty clip text ask for confirmation before sending, showing the action and context; the result window also displays a summary of the context that was substituted.
- Screenshot uploads happen only after two explicit actions: clicking the screenshot toolbar's `OCR`, or starting an AI chat from a screenshot/OCR card and pressing Send on a question. OCR defaults to offline Windows OCR with an independently chosen language in **Settings → Translate → Screenshot OCR**. Only when the user explicitly selects DeepSeek cloud OCR, BaseUrl is the official `https://api.deepseek.com` endpoint, and an `[AI] ApiKey` is configured does it send the cropped selection to the official `/v1/tools/ocr` endpoint for up to 30 seconds. Cloud failure or timeout falls back to offline Windows OCR and the result states why. For AI started from the toolbar, the first question sends the current composed selection image (annotations included) as image input; from an OCR card, `Ask AI` sends the edited OCR text only, with no image. Neither path uploads automatically, and temporary PNGs and local OCR helper scripts are deleted afterwards. The OCR result is shown in an editable card and is not copied automatically; the screenshot stays open after the card closes until the user exits explicitly.
- A query is sent off-machine only when you explicitly enter a launcher web-search prefix (default `g`/`b`/`bd`/`gh`) and press Enter; the browser then sends it to that search provider. `[WebSearch]` can disable or change the URLs, a custom `http://` template may be unencrypted, and the browser/provider have their own policies. Capslock2's proxy setting does not govern the browser's later request; ordinary local queries do not use the network.
- Only clicking **Check for updates** in About Capslock2 contacts the GitHub Releases API (using `[Basic] Proxy`); if a release is newer, **Download update** only opens this repository's release page in the browser. There is no startup check, automatic download or replacement, and no telemetry.
- Elevated windows require running Capslock2 as administrator (Windows UIPI); enable Settings → Basic → Run as administrator, save and restart (the next launch asks for UAC), otherwise the Caps layer is unavailable there.
- Clipboard history is enabled by default; it records plain text only and stores it in plaintext locally in `%LOCALAPPDATA%\Capslock2\clipboard-history.json` (not in `Settings.ini`, never uploaded). Content marked with Windows' sensitive-clipboard opt-out formats (`ExcludeClipboardContentFromMonitorProcessing` or `CanIncludeInClipboardHistory=0`) is not recorded, but not every app sets those formats; copied passwords, one-time codes or tokens can still be recorded, so pause or turn recording off before sensitive operations. Set `[ClipboardHistory] Enabled=0` to turn it off or change `Limit` to adjust the entry count.

## Comparison with other tools

<details>
<summary><b>Expand comparison (as of 2026-12)</b></summary>

| | Capslock2 | [capslock+](https://github.com/wo52616111/capslock-plus) | [CapsLockX](https://github.com/snolab/CapsLockX) | [Capslock-Plus-Lite](https://github.com/Ori-Replication/Capslock-Plus-Lite-AHK2) |
|---|---|---|---|---|
| **Form** | Single AutoHotkey v2 process, Windows 10/11 | AutoHotkey (repo now points to Capslox) | Rust 2.0, cross-platform | Lightweight AutoHotkey v2 text-editing clone |
| **Key source** | `Settings.ini` + left-nav GUI | functions/naming convention in the script | config file | hardcoded script |
| **Modifier layers** | Caps / Caps+Alt / Caps+Win | single Caps layer | multiple trigger clusters (layer count unverified) | single layer (text editing) |
| **GUI settings** | ✅ Left navigation + two window pickers | — | — | — |
| **Per-app overrides** | ✅ `[Keymap_app]` | — | — | — |
| **Translation** | ✅ MyMemory + native selection | ✅ Youdao | — | — |
| **Python / Managed / Diagnostics** | ✅ | — | — | — |
| **Platforms** | Windows 10/11 | Windows | Windows / macOS / Linux | Windows |
| **Dependencies** | AutoHotkey v2 | AutoHotkey | native binaries (Rust, no runtime) | AutoHotkey v2 |

> `—` = not mentioned in the project's public docs, not proof it is absent. Only verifiable items are listed; check each repository for the current state. Capslock2 also has precise window matching, dark notifications/translation popup, proxy toggle, CapsLock stuck-key self-check and file-change monitors; those are not compared row by row.

</details>

> Comparison data comes from each project's public documentation (as of 2026-12); it is for orientation only and may lag behind their latest releases.

## File Structure

Script-edition release zip contents:

```
capslock2.ahk             Entry point (runtime directives, hooks, App().Start())
Settings.ini.example      Default config sample
README.md / README-EN.md / FAQ.md / CHANGELOG.md / LICENSE
assets/                   Banner, feature GIFs, social preview
docs/
  guide.md                Chinese user guide
  guide-en.md             Complete user guide (this file)
  architecture.md         Architecture and maintenance boundaries
lib/
  bootstrap.ahk           Include order
  user.ahk                Custom adapter extension point
  core/                   Pure logic: schema, keymap parsing, paths, result/log
  platform/               Windows, HTTP, clipboard/process/proxy, InputHook, autostart
  services/               Config, keymap, Caps state machine, Managed, translate, AI, Python
  ui/                     Notifications, tray, settings, diagnostics, panel, result popup, AI menu
  app/                    Composition root, TaskHost, hotkey binder, built-in adapters
  vendor/json.ahk         JSON parser (cocobelgica/AutoHotkey-JSON)
icon/
  capslock2.ico           Tray icon (yellow lightning — active)
  capslock2-suspend.ico   Tray icon (gray lightning — suspended)
```

The standalone `Capslock2-v<version>.exe` is the Ahk2Exe-compiled single-file edition: it embeds the AutoHotkey runtime and both tray icons, can be moved on its own, needs neither `lib/` nor `icon/`, and requires no AutoHotkey installation. There is no editable `user.ahk`; the tray's Reload Script restarts the EXE, and script-change monitoring does not apply.

The user config lives at `%LOCALAPPDATA%\Capslock2\Settings.ini` (or `--config`), is shared by both editions and is not in the zip; the repository also has `tests/` and `tools/`, which are not shipped in the release.

## Development

```powershell
# Safe regression after each edit: syntax check + unit/integration tests + structural gates
# (does not show desktop windows or replace the clipboard)
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1

# Completion-only full regression: adds tests\desktop (screenshot overlays, modal dialogs
# and tests that replace the clipboard). Make sure you are not copying, calling or presenting.
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1 -IncludeDesktop
```

Architecture: [architecture.md](architecture.md). `lib/user.ahk` is the only user adapter extension point. The script-edition release zip contains the runtime (`capslock2.ahk`, `lib/`, `icon/`, `assets/`), `docs/`, README/README-EN, FAQ, CHANGELOG, LICENSE and `Settings.ini.example`; tests and build scripts are not included, so `tools\managed-task-smoke.ps1` only exists in the repository:

```powershell
# Build the script zip + standalone EXE (downloads a pinned Ahk2Exe; -SkipExe skips the EXE)
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-release.ps1 -Version 3.5.1
```

On the first build, `tools/get-ahk2exe.ps1` downloads the official Ahk2Exe to `.tools/ahk2exe` (uses `gh` or a network connection); offline builds can pass `-Ahk2ExePath` for an existing compiler and `-BaseExe` for the AutoHotkey 64-bit base.

```powershell
# Scheduled-task smoke test (repository, normal terminal)
powershell -File tools\managed-task-smoke.ps1
```

## Download and releases

- Latest: [GitHub Releases](https://github.com/matrix1001/Capslock2/releases/latest)
- Issues and feedback: [GitHub Issues](https://github.com/matrix1001/Capslock2/issues)
- Each release ships a standalone `Capslock2-v<version>.exe`, the script edition `Capslock2-v<version>.zip`, and `SHA256SUMS.txt`. The EXE runs without installing AutoHotkey; the zip contains `capslock2.ahk`, `lib/`, icons, feature GIFs and docs, and requires AutoHotkey v2.0.33+.
- Release flow: prepare on the development branch, test, add one release commit on `main` (keeping existing release history), tag, push.
