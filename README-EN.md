<p align="center">
  <img src="assets/banner-en.png" width="100%" alt="Capslock2 — Turn CapsLock into your second keyboard">
</p>

<p align="center">
  <a href="https://github.com/matrix1001/Capslock2/releases/latest"><b>Download latest</b></a>
  · <a href="#quickstart">Quick start</a>
  · <a href="#shortcuts">Shortcuts</a>
  · <a href="#launcher">Launcher</a>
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

## Why Capslock2?

Hold CapsLock and it becomes a **modifier layer**: move the caret, switch windows and translate text without leaving the home row. `Caps+Space` puts a launcher, local tools and file search in one input field; `Caps+S` and `Ctrl+Enter` bring in AI. Release Caps and it is a plain CapsLock again by default (the short-press action is configurable).

Unlike most AHK keymap scripts, Capslock2 has **zero hardcoded hotkeys**. One line in `Settings.ini` is one binding, and the Settings editor—with a left navigation rail and dark/light themes—lets you change keys and manage launcher content without touching code.

- **Shortcuts and windows**: `Caps+h/j/k/l` moves the caret; `Caps+Alt+1..5` binds the current window and `Caps+1..5` jumps back; `Caps+Tab` cycles windows of the same app; `Caps+t` translates selected text. All three planes—Caps / Caps+Alt / Caps+Win—are configurable.
- **Caps+Space launcher**: search apps, files, windows, commands, text snippets and clipboard history; calculate, convert units, format Chinese RMB amounts and run explicit web searches.
- **AI inside the Caps layer**: `Caps+S` runs an AI action on selected text; type a question in the launcher and press `Ctrl+Enter` to open the chat in the same window. Multi-turn follow-ups and Markdown-rich answers are included.
- **Make it yours**: per-app overrides, named windows, Python scripts, custom functions and Managed services are managed in Settings.
- **Safety and delivery**: unbound keys in an active Caps layer are swallowed so they do not reach the foreground app. There is a portable EXE or script edition, no background service, and a Chinese/English UI.

<a id="quickstart"></a>
## Quick Start

1. Download the latest `Capslock2-*.exe` from [Releases](https://github.com/matrix1001/Capslock2/releases/latest) and double-click it (**no AutoHotkey installation needed**).
2. A yellow lightning icon appears in the tray.

> Script edition: download `Capslock2-*.zip`, install [AutoHotkey v2.0.33+](https://www.autohotkey.com/), then double-click `capslock2.ahk`. Use it when you want to edit `lib/user.ahk`, the source, or use script-change monitoring.

Three things to try first:

- Hold Caps and press `h/j/k/l` — move the cursor ← ↓ ↑ →
- Hold Caps and press `Alt+1` to bind the active window; later hold Caps and press `1` to jump back (`2..5` work the same; bindings last until Capslock2 restarts)
- Select text and press `Caps+t` — translate

Once AI is configured: select text and press `Caps+S` for the AI action menu, or type a question in the launcher and press `Ctrl+Enter` to ask AI directly.

`Settings.ini` is auto-generated with sensible defaults; `Settings.ini.example` in the repository is the same starting point. The first run shows a short guide, checks for common conflicts (PowerToys Keyboard Manager, CapsLockX, Scancode Map) and asks whether Capslock2 should start with Windows.

> Prefer source? `git clone https://github.com/matrix1001/Capslock2` and double-click `capslock2.ahk`. Troubleshooting: [FAQ.md](FAQ.md) (Chinese).

<a id="shortcuts"></a>
## Core shortcuts and windows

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

File search is on by default: it indexes **names and parent paths** under Desktop, Documents and Downloads in the background, never file contents; `ext:` and `in:` filters can be combined. Change directories, exclusions or disable it in **Settings → Launcher → File search**. Text snippets, custom commands and clipboard history are managed under **Settings → Launcher** too. See the [User guide](docs/guide-en.md) for the full search scope, configuration and `Ctrl+K` actions.

<a id="ai"></a>
## AI inside the Caps layer

Enable AI by adding an API key and turning it on in **Settings → AI** (off by default). Once enabled, the same Caps layer gains two entry points: an AI action for selected text, and a same-window chat from the launcher.

<p align="center">
  <a href="assets/gifs/caps-s-ai-en.gif"><img src="assets/gifs/caps-s-ai-en.gif" width="48%" alt="Caps+S: select a sentence, open the action menu, choose Summarize, read the answer in the result window"></a>
  <a href="assets/gifs/caps-space-ai-en.gif"><img src="assets/gifs/caps-space-ai-en.gif" width="48%" alt="Typing what is autohotkey in Caps+Space shows the Ask AI row; Ctrl+Enter expands the AI answer in the same window"></a>
</p>
<p align="center"><sub><b>Caps+S</b>: select text → action menu → Summarize　·　<b>Caps+Space</b>: type a question → <code>Ctrl+Enter</code> → answer in the same window</sub></p>

- **Caps+S**: choose Translate, Explain, Summarize, Polish and more in the action menu, or enter a one-off prompt at the bottom. The result opens in a standalone result window with multi-turn follow-ups and Markdown rendering; configure actions and prompts in **Settings → AI**.
- **Same-window chat**: type a question in the launcher and press `Ctrl+Enter`; an “Ask AI: query” row also appears when there are no local results. The search field and composer are the same native `Edit`: the field stays put while chat expands upward in the same window.
- The field is always just the `Caps` badge plus text—no Send, Stop, Close or Clear buttons. `Enter` sends, `Shift+Enter` inserts a newline, and `Esc` cancels or closes.

<a id="extend"></a>
## Customize and extend

- **Edit in Settings**: key capture, conflict checks, import/export and dark/light themes; manage keybindings, named windows, AI actions and launcher entries.
- **Per-app overrides**: `[Keymap_<app>]` defines different bindings for a program; `[Switch]` stores named windows.
- **Script extensions**: write custom functions in `lib/user.ahk`, use the built-in Python adapter, or manage processes, scheduled tasks and services with Managed.

See the [User guide](docs/guide-en.md) for configuration reference and examples.

## Release notes

**3.3.0** brings the AI assistant into the same Caps launcher window, unifies the search, embedded chat and standalone result composer with a flat `Caps` input bar, and adds app search, file search, clipboard history, text snippets and local tools to the launcher. It also brings the light theme, self-drawn result rows, the no-Send-button composer, the portable EXE and quality fixes. See [CHANGELOG.md](CHANGELOG.md) for the full changelog.

> Upgrading from 3.2.0: existing `Settings.ini` files keep working. If you previously saved a launcher position, use **Reset launcher position** in the tray menu to clear it and get the new centered default.

## Safety and privacy

- The Caps layer is active only while Caps is held or latched; unbound keys are swallowed. Selected-text capture from a standard `Edit` does not use the clipboard, and password fields are refused.
- Translation text goes to MyMemory and AI text goes to your configured `[AI] BaseUrl`; both are sent only when a shortcut triggers them. There is no telemetry. `{{app}}`, `{{window}}` and `{{clipboard}}` are read only when a prompt explicitly asks for them, and a nonempty clipboard is confirmed before sending.
- Only an explicit launcher web-search prefix (`g`/`b`/`bd`/`gh` by default) followed by Enter hands the query to the browser. Disable or change it under `[WebSearch]`; a custom `http://` template is as secure as its URL. Ordinary local search never goes online.
- Clipboard history stores plain text only in the local plaintext file `%LOCALAPPDATA%\Capslock2\clipboard-history.json`, not in `Settings.ini`, and never uploads it. Change the limit or disable it under `[ClipboardHistory]`. Copied passwords, codes and tokens are recorded too—turn recording off before sensitive work.
- Full details (including API key local storage and elevated-window limits) are in the [User guide](docs/guide-en.md).

## Documentation

- [User guide](docs/guide-en.md): Settings, default keys, configuration reference, AI, translation, Managed, custom functions and development notes
- [使用指南](docs/guide.md) (Chinese)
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
