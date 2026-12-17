<p align="center">
  <img src="assets/banner-en.png" width="100%" alt="Capslock2 — Turn CapsLock into your second keyboard">
</p>

<p align="center">
  <a href="https://github.com/matrix1001/Capslock2/releases/latest"><b>Download latest</b></a>
  · <a href="#quick-start">Quick start</a>
  · <a href="#ui-preview">UI preview</a>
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

Hold CapsLock and it becomes a **modifier layer**: move the caret, switch windows, translate selected text or call AI without leaving the home row. Release Caps and it is a plain CapsLock again by default (the short-press action is configurable).

Unlike most AHK keymap scripts, Capslock2 has **zero hardcoded hotkeys**. One line in `Settings.ini` is one binding, and the 6-tab editor lets you change keys without touching code.

- **AI inside the Caps layer**: `Caps+S` opens the AI action menu and `Caps+B` the general assistant, with multi-turn follow-ups, context confirmation and custom prompts.
- **One key, three shortcut planes**: Caps / Caps+Alt / Caps+Win — navigation, windows and everyday actions stay on the home row.
- **Make it yours**: per-app overrides, named windows, Python scripts, custom functions and Managed services.
- **No unbound-key leakage**: unbound keys in the active layer are swallowed with a one-time notice instead of reaching the app.
- **Lightweight, bilingual, auditable**: pure AutoHotkey v2, no exe, no installer, no background service; Chinese and English UI.

## UI Preview

<p align="center"><sub>Short illustrated GIFs (not screen recordings); each clip shows one feature. Click for full size.</sub></p>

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
  <a href="assets/gifs/ai-actions-en.gif"><img src="assets/gifs/ai-actions-en.gif" width="48%" alt="Caps+s opens the AI action menu and selects Summarize"></a>
  <a href="assets/gifs/ai-assistant-en.gif"><img src="assets/gifs/ai-assistant-en.gif" width="48%" alt="Caps+b opens the AI assistant and asks a question"></a>
</p>
<p align="center"><sub>AI action menu · AI assistant</sub></p>
<p align="center">
  <a href="assets/gifs/ai-followup-en.gif"><img src="assets/gifs/ai-followup-en.gif" width="48%" alt="Continuing in the result window starts round 2"></a>
  <a href="assets/gifs/custom-prompt-en.gif"><img src="assets/gifs/custom-prompt-en.gif" width="48%" alt="Caps+s opens a prompt for a one-off custom prompt"></a>
</p>
<p align="center"><sub>Multi-turn follow-up · custom prompt</sub></p>
<p align="center">
  <a href="assets/gifs/double-tap-en.gif"><img src="assets/gifs/double-tap-en.gif" width="48%" alt="Double-tap Caps to latch, move the caret without holding Caps, Esc unlocks"></a>
  <a href="assets/gifs/managed-en.gif"><img src="assets/gifs/managed-en.gif" width="48%" alt="Managed panel starts and stops an entry"></a>
</p>
<p align="center"><sub>Double-tap Caps to latch · managed panel</sub></p>

> The named-window GIF uses the example binding `a=Window(Edge)`; `Caps+a` is not a default key. The defaults are `Caps+Alt+1..5` to bind and `Caps+1..5` to switch ([named windows](docs/guide-en.md#named-windows)).

## Quick Start

1. Install [AutoHotkey v2.0.33+](https://www.autohotkey.com/):
   ```powershell
   winget install AutoHotkey.AutoHotkey
   ```
2. Download the latest `Capslock2-*.zip` from [Releases](https://github.com/matrix1001/Capslock2/releases/latest) and unzip it.
3. Double-click `capslock2.ahk`; a yellow lightning icon appears in the tray.

Three things to try first:

- Hold Caps and press `h/j/k/l` — move the cursor ← ↓ ↑ →
- Hold Caps and press `Alt+1` to bind the active window; later hold Caps and press `1` to jump back (`2..5` work the same; bindings last until Capslock2 restarts)
- Select text and press `Caps+t` — translate

Once AI is enabled (Settings → AI), try:

- Select text and press `Caps+s` — AI action menu
- Press `Caps+b` — open the AI assistant (no selection needed)

`Settings.ini` is auto-generated with sensible defaults; `Settings.ini.example` in the repository is the same starting point. The first run shows a short guide, checks for common conflicts (PowerToys Keyboard Manager, CapsLockX, Scancode Map) and asks whether Capslock2 should start with Windows.

> Prefer source? `git clone https://github.com/matrix1001/Capslock2` and double-click `capslock2.ahk`. Troubleshooting: [FAQ.md](FAQ.md) (Chinese).

## Release notes

**3.2.0** adds the AI action menu, general assistant, multi-turn follow-ups, context confirmation, result-window polish and automatic retries for transient failures. See [CHANGELOG.md](CHANGELOG.md) for the full changelog.

> Upgrading from 3.1.x: existing `Settings.ini` files do not receive the new keys automatically; add `s=AiMenu` and/or `b=AiAssistant` under `[Keymap]`, then enable AI in Settings → AI (it is off by default).

## Safety and privacy

- The Caps layer is active while Caps is held or latched; unbound keyboard keys are blocked. Classic `Edit` selection never touches the clipboard, and password fields are refused.
- Selected text goes to MyMemory for translation and to your configured `[AI] BaseUrl` for AI; both send only when you press a shortcut, and there is no telemetry. `{{app}}`, `{{window}}` and `{{clipboard}}` are read only when a prompt explicitly asks for them; nonempty clipboard text requires confirmation before sending.
- See the [user guide](docs/guide-en.md) for the full privacy notes, API-key storage and elevated-window limits.

## Documentation

- [User guide](docs/guide-en.md): settings, default keymap, configuration reference, AI, translation, Managed services, custom functions and development notes
- [中文使用指南](docs/guide.md)
- [FAQ](FAQ.md) · [Architecture](docs/architecture.md) · [Changelog](CHANGELOG.md)
- [GitHub Releases](https://github.com/matrix1001/Capslock2/releases/latest) · [Issues](https://github.com/matrix1001/Capslock2/issues)

## Requirements

- Windows 10 1809 or later
- [AutoHotkey v2.0.33+](https://www.autohotkey.com/) (tested against 2.0.33; 2.1 is untested)
- Python 3.x (optional — for `TestPython`/custom Python adapters)

## License

MIT License. Free to use, modify and redistribute, including commercially; keep the copyright and permission notice.

`lib/vendor/json.ahk` is from [cocobelgica/AutoHotkey-JSON](https://github.com/cocobelgica/AutoHotkey-JSON) and follows its original license.
