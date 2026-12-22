<p align="center">
  <img src="assets/banner-en.png" width="100%" alt="CapsLock2 — An all-in-one productivity tool built around CapsLock">
</p>

<p align="center">
  <a href="https://github.com/matrix1001/Capslock2/releases/latest"><b>Download latest</b></a>
  · <a href="#quickstart">Quick start</a>
  · <a href="#overview">Overview</a>
  · <a href="#shortcuts">Shortcuts</a>
  · <a href="#launcher">Launcher</a>
  · <a href="#screenshot">Screenshots &amp; OCR</a>
  · <a href="#ai">AI</a>
  · <a href="docs/guide-en.md">User guide</a>
  · <a href="FAQ.md">FAQ</a>
  · <a href="README.md">中文文档</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/AutoHotkey-v2.0.33%2B-blue" alt="AutoHotkey v2.0.33+">
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4" alt="Windows 10/11">
  <img src="https://img.shields.io/badge/License-MIT-green" alt="MIT License">
  <a href="https://github.com/matrix1001/Capslock2/actions/workflows/tests.yml"><img src="https://github.com/matrix1001/Capslock2/actions/workflows/tests.yml/badge.svg" alt="tests"></a>
</p>

---

## An all-in-one productivity tool built around CapsLock

Capslock2 is a Windows productivity tool built around CapsLock: it brings shortcuts and window management, launcher and search, AI chat, and screenshots with OCR into one keyboard workflow.

<a id="quickstart"></a>
## Quick Start

1. Download the latest `Capslock2-*.exe` from [Releases](https://github.com/matrix1001/Capslock2/releases/latest) and double-click it (**no AutoHotkey installation needed**).
2. A yellow lightning icon appears in the tray.

> Script edition: download `Capslock2-*.zip`, install [AutoHotkey v2.0.33+](https://www.autohotkey.com/), then double-click `capslock2.ahk`. Use it when you want to edit `lib/user.ahk`, the source, or use script-change monitoring.

Three things to try first:

- Hold Caps and press `h/j/k/l` — move the cursor ← ↓ ↑ →
- Hold Caps and press `Alt+1` to bind the active window; later hold Caps and press `1` to jump back (`2..5` work the same; bindings last until Capslock2 restarts)
- Select text and press `Caps+t` — translate

Once AI is configured: select text and press `Caps+S` for the AI action menu, or type a question in the launcher and press `Ctrl+Enter` to ask AI directly. Screenshots start from **Screenshot...** in the tray menu, or bind a key to `Screenshot`; see [Screenshots &amp; OCR](#screenshot) for what you can do with a selection.

`Settings.ini` is auto-generated with sensible defaults; `Settings.ini.example` in the repository is the same starting point. The first run shows a short guide, checks for common conflicts (PowerToys Keyboard Manager, CapsLockX, Scancode Map) and asks whether Capslock2 should start with Windows.

> Prefer source? `git clone https://github.com/matrix1001/Capslock2` and double-click `capslock2.ahk`. Troubleshooting: [FAQ.md](FAQ.md) (Chinese).

<a id="overview"></a>
## What it can do

| Area | Where to start | Highlights |
|---|---|---|
| **Caps layer** | Hold Caps, double-tap Caps to latch, or use `Caps+Alt` / `Caps+Win` | Caret and page keys, quick windows, switching windows of the same app, topmost/close, translation |
| **Launcher** | `Caps+Space` | Search apps, windows, commands, files, text snippets and clipboard history; calculate, convert units and use explicit web search; ask AI |
| **AI** | `Caps+S`, `Ctrl+Enter` in the launcher, `AI` in the screenshot toolbar, or `Ask AI` on an OCR result | Text actions, same-window chat, streaming answers, Markdown, web search, paste-back, screenshot and OCR questions |
| **Screenshots &amp; OCR** | Tray **Screenshot...**, or bind a key to `Screenshot` | Region selection, window snapping, magnifier, annotations, copy, save, pin to screen, OCR and AI vision |
| **Settings &amp; extensions** | Settings window, tray, `Settings.ini` | Key capture and conflict checks, themes and language, import/export, config comparison, Python, `lib/user.ahk`, Managed |

Unlike most AHK keymap scripts, Capslock2 has **no hardcoded hotkeys**: one line in `Settings.ini` is one binding. The Settings editor, with a left-hand navigation rail and dark/light themes, manages keybindings, launcher content, AI actions and config comparison without touching code.

<a id="shortcuts"></a>
## Caps layer: caret, windows and translation

`Caps` is not just a chord: hold it to enter the layer, release it to decide a short press, or double-tap to latch the layer (`Esc` or another Caps press unlocks). The three shortcut planes—Caps / Caps+Alt / Caps+Win—and everything in `[Keymap]` can be changed.

<p align="center"><sub>Illustrated feature clips (not screen recordings).</sub></p>

<p align="center">
  <a href="assets/gifs/cursor-en.gif"><img src="assets/gifs/cursor-en.gif" width="48%" alt="Caps + h/j/k/l move the caret"></a>
  <a href="assets/gifs/window-quick-en.gif"><img src="assets/gifs/window-quick-en.gif" width="48%" alt="Caps+Alt+1 binds the current window, then Caps+1 jumps back"></a>
</p>
<p align="center"><sub>Caret navigation · quick windows (bind / jump back)</sub></p>
<p align="center">
  <a href="assets/gifs/named-window-en.gif"><img src="assets/gifs/named-window-en.gif" width="48%" alt="Example a=Window(Edge): Caps+a launches, minimizes and switches back to Edge"></a>
  <a href="assets/gifs/translate-en.gif"><img src="assets/gifs/translate-en.gif" width="48%" alt="Caps+t translates the selected Chinese text"></a>
</p>
<p align="center"><sub>Named window (example Caps+a) · translation</sub></p>
<p align="center">
  <a href="assets/gifs/double-tap-en.gif"><img src="assets/gifs/double-tap-en.gif" width="48%" alt="Double-tap Caps to latch, move the caret without holding Caps, Esc unlocks"></a>
  <a href="assets/gifs/managed-en.gif"><img src="assets/gifs/managed-en.gif" width="48%" alt="Managed panel starts and stops an entry"></a>
</p>
<p align="center"><sub>Double-tap Caps to latch · managed panel</sub></p>

> The named-window GIF uses the example binding `a=Window(Edge)`; `Caps+a` is not a default key. The defaults are `Caps+Alt+1..5` to bind and `Caps+1..5` to switch ([named windows](docs/guide-en.md#named-windows)).

| Do this | Default shortcut |
|---|---|
| Move the caret | `Caps` + `h/j/k/l` (`i`/`o` Home/End, `u`/`p` PageUp/PageDown) |
| Bind the active window | `Caps` + `Alt` + `1..5` |
| Jump to a quick window | `Caps` + `1..5` |
| Switch between windows of the same app | `Caps` + `Tab` |
| Toggle topmost / close the active window | `Caps`+`Alt`+`Space` / `Caps`+`g` |
| Translate selected text | `Caps` + `t` |
| Open the launcher | `Caps` + `Space` |
| AI action menu | `Caps` + `s` (once AI is enabled) |

See the [User guide](docs/guide-en.md) for the complete default keymap and custom functions.

<a id="launcher"></a>
## Caps+Space launcher

<p align="center">
  <a href="assets/gifs/caps-space-launcher-en.gif"><img src="assets/gifs/caps-space-launcher-en.gif" width="70%" alt="Caps+Space launcher: typing e → ed → edge narrows the results to Microsoft Edge and shows the Enter keycap"></a>
</p>
<p align="center"><sub>Type <code>e</code> → <code>ed</code> → <code>edge</code>: results narrow to Microsoft Edge; press <code>Enter</code> to open it.</sub></p>

Type an app name, shortcut name, exe name, alias or pinyin initials—for example `edge`, `notepad` or `记事本`. A running app returns to its existing window; `Ctrl+K` can **Open a new window**, **Pin to Home** or reorder pinned entries, and `PalettePin(1)`… runs the current pinned entry directly. `Up`/`Down` or `PageUp`/`PageDown` selects, `Enter` runs and `Esc` closes.

| Caps+Space also does | Type this | After Enter |
|---|---|---|
| **File search** | `report`, `ext:pdf,docx report`, `in:Downloads` | Open the file/folder; `Ctrl+K` opens its location or copies the path |
| **Calculator** | `2+3*4`, `sqrt(2)` | Show the result at the top; Enter copies it |
| **Conversion** | `10 km to mi`, `30 c to f`, `1234.56` | Unit conversion or Chinese RMB uppercase |
| **Web search** | `g query`; also `b`, `bd`, `gh` | Search in the browser; only explicit prefixes go online |
| **Text snippets** | A snippet name or alias | Paste the expanded text, with date/time and `{{clipboard}}` support |
| **Clipboard history** | Search its content, or `剪贴板`, `clipboard`, `cb` | Copy the entry back; `Ctrl+K` favorites, pastes or deletes it |
| **Custom commands** | A command name | Launch the program; arguments support date/time and `{{clipboard}}` |
| **Windows and commands** | A window title, `Settings`, `Reload script`, effective keybindings and more | Switch windows or run the command |

File search is on by default: it indexes **names and parent paths** under Desktop, Documents and Downloads in the background, never file contents; `ext:` and `in:` filters can be combined. Change directories, exclusions or disable it in **Settings → Launcher → File search**. Text snippets, custom commands and clipboard history are managed under **Settings → Launcher** too. See the [User guide](docs/guide-en.md) for the full search scope, configuration and `Ctrl+K` actions. The launcher can also start an AI conversation directly; see [AI](#ai).

<p align="center">
  <a href="assets/gifs/launcher-tools-en.gif"><img src="assets/gifs/launcher-tools-en.gif" width="70%" alt="Caps+Space local tools: the same input field calculates 2+3*4 and converts 10 km to mi and 30 c to f"></a>
</p>
<p align="center"><sub>One input field: calculator and unit conversion; more local tools are listed above.</sub></p>

<a id="screenshot"></a>
## Screenshots &amp; OCR: from selection to AI

Start from **Screenshot...** in the tray menu, or bind a key to `Screenshot` in `[Keymap]`. CapsLock2 freezes the monitor under the pointer for region selection: dragging shows a pixel magnifier with coordinates and color, `Tab` snaps to window edges, the arrow keys nudge the selection, and edges/corners resize it.

Once an area is selected, the toolbar offers **Copy / Save / Annotate / OCR / AI / Pin to screen / Cancel**:

- **Annotate**: rectangle, arrow, text or blur; undo and return to the selection; once there are annotations, the selection is locked. `Backspace` clears the selection when there are no annotations.
- **Copy / Save / Pin to screen**: copy the composed image or save it as PNG (defaults to the Pictures folder). Pin to screen turns the selection into a topmost mini-window you can drag, zoom with the mouse wheel and close by right-clicking; several pins can stay open at once.
- **OCR**: with an `[AI] ApiKey`, CapsLock2 first sends the current selection to DeepSeek OCR; without a key, offline, on failure or timeout, it falls back to Windows OCR. The result opens in an editable card without copying or leaving the screenshot; view the original, edit the text, copy everything or the selection, or click **Ask AI** to keep asking.
- **AI**: the toolbar's `AI` opens the existing AI chat with the composed selection image (annotations included) as image context—**nothing is sent until you press Send**; after you enter a question and send it, the image is uploaded with the first question. Closing the chat returns to the screenshot toolbar.
- **Ask AI (OCR result card)**: sends only the current edited OCR text as context, with no original image.

<p align="center">
  <a href="assets/gifs/screenshot-annotate-en.gif"><img src="assets/gifs/screenshot-annotate-en.gif" width="48%" alt="Screenshot selection around a weekly progress chart; Annotate adds an arrow pointing at the tallest bar with evenly sized toolbar buttons"></a>
  <a href="assets/gifs/screenshot-ocr-en.gif"><img src="assets/gifs/screenshot-ocr-en.gif" width="48%" alt="Screenshot selection around text; OCR opens an editable OCR result card on the right"></a>
</p>
<p align="center"><sub><b>Annotate</b>: select → arrow → finish　·　<b>OCR</b>: recognize → edit → copy or Ask AI</sub></p>

<p align="center">
  <a href="assets/gifs/screenshot-ai-en.gif"><img src="assets/gifs/screenshot-ai-en.gif" width="70%" alt="After selecting the chart, the AI toolbar opens a chat with the screenshot attached and answers what the chart shows"></a>
</p>
<p align="center"><sub>Screenshot AI: the current selection is attached to the same chat as context and uploaded only when you send.</sub></p>

While the OCR result card is open, screenshot hotkeys pause except `Esc` back to the selection; the screenshot session, selection and annotations stay until you explicitly exit. AI chats started from a screenshot do not show **Paste to original window**; streaming answers, follow-up questions, regeneration and copying follow the normal AI chat. See the [Chinese user guide](docs/guide.md) for the full screenshot controls.

<a id="ai"></a>
## AI: text actions, chat and screenshot questions

Enable AI by adding an API key and turning it on in **Settings → AI** (off by default). Once enabled, AI is available in four places: actions on selected text, same-window chat from the launcher, the screenshot toolbar using the current frame as image context, and an OCR result card handing the edited text to AI.

<p align="center">
  <a href="assets/gifs/caps-s-ai-en.gif"><img src="assets/gifs/caps-s-ai-en.gif" width="48%" alt="Caps+S: select a long release plan, open the action menu, choose Summarize, and read the three-bullet summary in the result window"></a>
  <a href="assets/gifs/caps-space-ai-en.gif"><img src="assets/gifs/caps-space-ai-en.gif" width="48%" alt="Typing what is autohotkey in Caps+Space shows the Ask AI row; Ctrl+Enter expands the AI answer in the same window"></a>
</p>
<p align="center"><sub><b>Caps+S</b>: select text → action menu → Summarize　·　<b>Caps+Space</b>: type a question → <code>Ctrl+Enter</code> → answer in the same window</sub></p>

- **Caps+S text actions**: choose Translate, Explain, Summarize, Polish and more in the action menu, or enter a one-off prompt at the bottom. The result opens in a standalone result window with multi-turn follow-ups, streaming answers and Markdown rendering; configure actions and prompts in **Settings → AI**.
- **Paste back to the original window**: after an answer is ready, press `Ctrl+Shift+Enter` or click **Paste to original window** to send the latest final answer as plain text to the source window; if it cannot, the answer is copied with an explanation and the result window stays open. AI chats started from a screenshot do not show this action.
- **Same-window chat**: type a question in the launcher and press `Ctrl+Enter`; with no local results you get two AI candidates—the default mode and the opposite mode (for example web on by default and a no-web alternative). The search field and composer are the same native `Edit`: the field stays put while chat expands upward in the same window.
- **Web search**: official DeepSeek `deepseek-flash` uses web search by default; the **Web** button in the chat title temporarily toggles the current conversation, and citations appear below the answer rather than in copied text. Other compatible endpoints are not sent the web-tool fields.
- **Screenshot questions**: the screenshot toolbar's `AI` uses the composed selection image as image context; the OCR card's `Ask AI` uses the edited OCR text as plain-text context. Neither sends anything until you do; see [Screenshots &amp; OCR](#screenshot).
- The field is always just the `Caps` badge plus text—no Send, Stop, Close or Clear buttons. `Enter` sends, `Shift+Enter` inserts a newline, and `Esc` cancels or closes.

<a id="extend"></a>
## Settings, keymap and extensions

The **Settings window** uses a left-hand navigation rail with these pages: Basic, Keymap, Window, Managed, Translate, AI, Launcher and Compare config.

- **Visual configuration**: key capture, conflict checks, import/export, reload and current-config backup; the UI supports dark/light themes and Chinese/English.
- **Compare config**: compares the saved configuration with the bundled `Settings.ini.example`, grouped into new-in-example entries, differing values and your own custom entries. Restore one selected item to its example value without touching anything else.
- **Per-app overrides**: `[Keymap_<app>]` defines different bindings for a program; `[Switch]` stores named windows. Named windows let you launch, minimize or switch back to a window by name.
- **Script extensions**: write custom functions in `lib/user.ahk`, use the built-in Python adapter, or manage processes, scheduled tasks and services with Managed.
- **System integration**: the tray menu provides pause, reload, diagnostics and check-for-updates; the first run shows a short guide, and version upgrades show highlights.

<p align="center">
  <a href="assets/gifs/config-compare-en.gif"><img src="assets/gifs/config-compare-en.gif" width="70%" alt="The Compare config page selects a Theme value that differs from the example, asks for confirmation and restores only that item"></a>
</p>
<p align="center"><sub>Compare config: review differences and restore only the selected item to its example value.</sub></p>

See the [User guide](docs/guide-en.md) for configuration reference and examples.

<a id="changes"></a>
## Release notes

**3.4.0 (2026-12-22)** brings the complete screenshot workflow (annotations, pinning, OCR and screenshot AI), AI paste-back to the source window, the config comparison page, a one-time first-run guide, upgrade highlights, an optional recommended keymap and manual update checks. See [CHANGELOG.md](CHANGELOG.md) for details.

**3.3.0** brings the AI assistant into the same Caps launcher window, unifies the search, embedded chat and standalone result composer with a flat `Caps` input bar, and adds app search, file search, clipboard history, text snippets and local tools to the launcher. It also brings the light theme, self-drawn result rows, the no-Send-button composer, the portable EXE and quality fixes. See [CHANGELOG.md](CHANGELOG.md) for the full changelog.

> Upgrading from 3.2.0: existing `Settings.ini` files keep working. If you previously saved a launcher position, use **Reset launcher position** in the tray menu to clear it and get the new centered default.

## Safety and privacy

- **Shortcuts and text capture**: the Caps layer is active only while Caps is held or latched; unbound keys are swallowed. Selected-text capture from a standard `Edit` does not use the clipboard, and password fields are refused.
- **Translation and AI text**: translation text goes to MyMemory and AI text goes to your configured `[AI] BaseUrl`; both are sent only when a shortcut triggers them. There is no telemetry. `{{app}}`, `{{window}}` and `{{clipboard}}` are read only when a prompt explicitly asks for them, and a nonempty clipboard is confirmed before sending. With official DeepSeek `deepseek-flash`, AI chat searches the web by default: the DeepSeek service may search or read URLs mentioned in your question, so those queries leave your machine. Turn off **Web on** in Settings → AI, or switch the current conversation to **Web: off** in its title; other compatible endpoints are not sent the web-tool fields.
- **Screenshot and OCR uploads**: clicking the screenshot toolbar's `OCR` sends the cropped selection to the DeepSeek OCR endpoint at the same BaseUrl when an `[AI] ApiKey` is configured; without a key, offline, on request failure or on timeout it switches to offline Windows OCR. OCR runs only on that click and removes its temporary image and helper script afterwards. Its result opens in an editable card and reaches the clipboard only when you click Copy; the screenshot and selection stay open until you explicitly exit. Clicking the screenshot toolbar's `AI` sends nothing by itself: only pressing Send in the AI composer uploads the composed selection image (annotations included) to `[AI] BaseUrl`; the OCR card's `Ask AI` sends only the edited OCR text and no image.
- **Launcher web search**: only an explicit web-search prefix (`g`/`b`/`bd`/`gh` by default) followed by Enter hands the query to the browser. Disable or change it under `[WebSearch]`; a custom `http://` template is as secure as its URL. Ordinary local search never goes online.
- **Update checks**: only clicking **Check for updates** in About Capslock2 contacts the GitHub Releases API; there is no startup check, automatic download or replacement.
- **Clipboard history**: stores plain text only in the local plaintext file `%LOCALAPPDATA%\Capslock2\clipboard-history.json`, not in `Settings.ini`, and never uploads it. Change the limit or disable it under `[ClipboardHistory]`. Copied passwords, codes and tokens are recorded too—turn recording off before sensitive work.
- **Launcher snapshot**: launcher app discovery keeps a local snapshot of app names, launch paths and icon sources in `%LOCALAPPDATA%\Capslock2\launcher-apps.json`. It is used only to show the previous snapshot immediately on startup and refresh in the background; it is not stored in `Settings.ini` and is never uploaded. Delete it while the launcher is closed and the next scan will recreate it.
- Full details (including API key local storage and elevated-window limits) are in the [User guide](docs/guide-en.md).

## Documentation

- [User guide](docs/guide-en.md): settings, default keys, configuration reference, AI, translation, Managed, custom functions and development notes
- [使用指南](docs/guide.md) (Chinese; includes the complete screenshots and OCR chapter)
- [FAQ](FAQ.md) · [Architecture](docs/architecture.md) · [Changelog](CHANGELOG.md)
- [GitHub Releases](https://github.com/matrix1001/Capslock2/releases/latest) · [Issues](https://github.com/matrix1001/Capslock2/issues)

## Requirements

- Windows 10 1809 or newer
- AutoHotkey v2.0.33+ (**script edition only**; the EXE needs no install; tested baseline 2.0.33, 2.1 unverified)
- Python 3.x (optional — for `TestPython` and custom Python adapters)

## License

MIT License. Use, modify and distribute freely, including commercially; keep the copyright and license notice.

`lib/vendor/json.ahk` comes from [cocobelgica/AutoHotkey-JSON](https://github.com/cocobelgica/AutoHotkey-JSON) under its original license.

The released EXE bundles the [AutoHotkey v2](https://www.autohotkey.com/) runtime under AutoHotkey's GPLv2 license.
