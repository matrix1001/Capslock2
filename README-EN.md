<p align="center">
  <img src="assets/banner-en.png" width="100%" alt="Capslock2 — Turn CapsLock into your second keyboard">
</p>

<p align="center">
  <a href="https://github.com/matrix1001/Capslock2/releases/latest"><b>Download latest</b></a>
  · <a href="#quick-start">Quick start</a>
  · <a href="#ui-preview">UI preview</a>
  · <a href="#how-it-works">How it works</a>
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

Hold CapsLock and it becomes a **modifier layer**: move the cursor, switch windows, translate selected text, run Python, and manage background apps without leaving the home row. Release Caps and it is a plain CapsLock again by default (the short-press action is configurable).

Unlike most AHK keymap scripts, Capslock2 has **zero hardcoded hotkeys**. One line in `Settings.ini` is one binding, and the 5-tab editor lets you change keys without touching code.

- **One key, three shortcut planes**: Caps / Caps+Alt / Caps+Win.
- **No unbound-key leakage**: while Caps is held, a keyboard key with no binding in the current layer is swallowed with a one-time notice.
- **Key-function separation with app overrides**: the same key can do different things per application; the GUI includes a window picker.
- **More than shortcuts**: translation (with an in-memory cache), window switching, Python, managed processes and diagnostics in the same tray app.
- **Bilingual UI**: follow the Windows language, or switch in Settings; INI keys and adapter names stay English.
- **Lightweight and auditable**: pure AutoHotkey v2, no exe, no installer, no background service.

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

## UI Preview

<p align="center">
  <img src="assets/demo-en.gif" width="80%" alt="Illustration: Caps+h/j/k/l move the caret in text, Caps+Alt+1..5 binds a window, Caps+1..5 switches back, Caps+t translates the selection">
</p>

<p align="center"><sub>Illustration (not a screen recording): caret · window bind/switch · translation</sub></p>

<p align="center">
  <img src="assets/screenshots/settings-en.png" width="48%" alt="Capslock2 settings (English)">
  <img src="assets/screenshots/managed.png" width="48%" alt="Capslock2 managed panel">
</p>
<p align="center">
  <img src="assets/screenshots/translate.png" width="60%" alt="Capslock2 translation popup">
</p>

<p align="center"><sub>Settings editor (English) · Managed panel · Translation popup (the latter two show the Chinese UI)</sub></p>

## Comparison with other tools

<details>
<summary><b>Expand comparison (as of 2026-12)</b></summary>

| | Capslock2 | [capslock+](https://github.com/wo52616111/capslock-plus) | [CapsLockX](https://github.com/snolab/CapsLockX) | [Capslock-Plus-Lite](https://github.com/Ori-Replication/Capslock-Plus-Lite-AHK2) |
|---|---|---|---|---|
| **Form** | Single AutoHotkey v2 process, Windows 10/11 | AutoHotkey (repo now points to Capslox) | Rust 2.0, cross-platform | Lightweight AutoHotkey v2 text-editing clone |
| **Key source** | `Settings.ini` + 5-tab GUI | functions/naming convention in the script | config file | hardcoded script |
| **Modifier layers** | Caps / Caps+Alt / Caps+Win | single Caps layer | multiple trigger clusters (layer count unverified) | single layer (text editing) |
| **GUI settings** | ✅ 5 tabs + window picker | — | — | — |
| **Per-app overrides** | ✅ `[Keymap_app]` | — | — | — |
| **Translation** | ✅ MyMemory + native selection | ✅ Youdao | — | — |
| **Python / Managed / Diagnostics** | ✅ | — | — | — |
| **Platforms** | Windows 10/11 | Windows | Windows / macOS / Linux | Windows |
| **Dependencies** | AutoHotkey v2 | AutoHotkey | native binaries (Rust, no runtime) | AutoHotkey v2 |

> `—` = not mentioned in the project's public docs, not proof it is absent. Only verifiable items are listed; check each repository for the current state. Capslock2 also has precise window matching, dark notifications/translation popup, proxy toggle, CapsLock stuck-key self-check and file-change monitors; those are not compared row by row.

</details>

> Comparison data comes from each project's public documentation (as of 2026-12); it is for orientation only and may lag behind their latest releases.

## Quick Start

1. Install [AutoHotkey v2.0.33+](https://www.autohotkey.com/):
   ```powershell
   winget install AutoHotkey.AutoHotkey
   ```
2. Download `Capslock2-v3.1.0.zip` from [Releases](https://github.com/matrix1001/Capslock2/releases/latest) and unzip it.
3. Double-click `capslock2.ahk`; a yellow lightning icon appears in the tray.

Try these first:

- Hold Caps and press `h/j/k/l` — move the cursor ← ↓ ↑ →
- Hold Caps and press `1..5` — jump to quick windows
- Select text and press `Caps+t` — translate

`Settings.ini` is auto-generated with sensible defaults; `Settings.ini.example` in the repository is the same starting point. The first run asks whether Capslock2 should start with Windows and shows a short guide.

> Prefer source? `git clone https://github.com/matrix1001/Capslock2` and double-click `capslock2.ahk`. Troubleshooting: [FAQ.md](FAQ.md) (Chinese).

## What's new in 3.1.0

- **Bilingual UI**: tray, Settings, dialogs, Diagnostics, About, Managed panel and translation popup can run in Chinese or English; switch it in Settings.
- **More reliable Caps layer**: unbound keys no longer leak; password fields are refused; `Caps+Esc` suspend/resume.
- **Selection and translation**: classic `Edit` selection is read natively without the clipboard; translation is async with an in-memory cache; the popup follows the cursor.
- **Configurable and diagnosable**: 5-tab editor (with UI language, panic key and cache size), import/export, Managed panel, diagnostics snapshot and safe mode. Full details in [CHANGELOG.md](CHANGELOG.md).

## Safety and privacy

- The Caps layer works only while Caps is held or latched; fullscreen apps can be excluded. Unbound **keyboard** keys are blocked, and classic `Edit` selection is read without touching the clipboard; classic `Edit` password fields are refused.
- Translation sends the selected text to MyMemory over HTTPS; do not translate sensitive text. Capslock2 has no telemetry and never uploads settings or keystrokes.
- Elevated windows require running Capslock2 as administrator (Windows UIPI); otherwise the Caps layer is unavailable there.


## Settings GUI

Right-click the tray icon → **Settings...** to open the 5-tab editor:

| Tab | Contents |
|-----|----------|
| **Basic** | Admin mode, auto-start, fullscreen disable, **UI language**, **Panic key**, Python path/timeout, proxy mode, message level, short-press action, double-tap latch/threshold |
| **Keymap** | Key → function list: add/edit/delete, find, `[Keymap_<app>]` app layers (new / from window / rename / delete) |
| **Window** | `[Switch]` named windows with the **Pick window** tool |
| **Managed** | Edit `[Managed.*]` entries: process / task / service, Start/Stop commands, Open UI |
| **Translate** | Source/target language, MyMemory key, **cache entries** |

The edit dialog supports **Capture key**, an adapter picker with arity/help, and inline validation before saving: duplicate keys, unknown adapters, wrong argument counts, duplicate/invalid window names and incomplete Managed entries are shown in a copyable status bar and block the save.

**Export... / Import...**: Export includes unsaved edits; Import validates the file, lists warnings, asks before replacing the active config, and keeps a `.bak`. Closing asks about unsaved changes; if `Settings.ini` changed on disk while the window was open, Save warns before overwriting. **Reload** discards the edits and reopens from disk.

> **Pick window**: the GUI hides, click a window and `path + ahk_exe + ahk_class` are filled in; Esc, right-click or a 15s timeout cancels.

## Managed services

The tray **Managed** submenu and **Managed Panel** observe and start/stop background units; the panel has **Start All / Stop All** and ●/○/…/! status markers. For scheduled tasks, run `powershell -File tools\managed-task-smoke.ps1` (in the repository) in a normal terminal. Each entry declares one owner in `Settings.ini`:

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

- `process`: observe by process name, stop by terminating it; the Syncthing example above uses it. Syncthing's Task is only the logon launcher; `StopCommand` uses `taskkill /T` to end its monitor child too;
- `task`: still supported when the task action is itself the process, observed/controlled through Task Scheduler;
- `service`: status queries need no admin; when Capslock2 is not elevated, start/stop **prompts UAC** (the app itself stays non-elevated); when it is already elevated the command runs directly;
- the section name is the display name; a GUI save writes sections alphabetically (hand-edited INI files keep their order);
- optional `OpenUI` opens the web UI from the panel.

## Translation Popup

Select text and press `Caps+T`; a dark popup appears: drag it, **Copy** copies the translation, `Esc` or ✕ closes it, and long results scroll inside the box.

Uses [MyMemory](https://mymemory.translated.net/) — free, no API key required. One request is capped at **500 UTF-8 bytes** (~160 Chinese characters) and longer selections are rejected before sending. The default pair is `en → zh-CN`; change it under Settings → Translate. The text is sent over HTTPS; do not translate sensitive text.

Repeating the same selection hits an in-memory cache instead of the network (`[Trans] CacheSize=50`, range 0–500, set `0` to disable; the cache never touches the disk and is cleared on exit).

Classic Win32 `Edit` controls are read with native messages (no clipboard use); other apps fall back to the clipboard. Password fields are refused and never sent to the translation service. Troubleshooting: [FAQ.md](FAQ.md) (Chinese).

## Default Keymap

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
| `space` | Toggle always-on-top |

### Features

| Keys | Action |
|------|--------|
| `t` | Translate selected text |
| `c` / `v` | Copy / Paste (Ctrl+Ins / Shift+Ins) |
| `up` / `down` / `wheel` | Volume control |

### System

| Keys | Action |
|------|--------|
| `Alt`+`R` | Full script/config reload |
| `Alt`+`P` | Toggle system proxy |
| `Alt`+`S` | Test Python integration |
| `Esc` | Suspend / Resume Capslock2 |

Tap CapsLock without triggering a binding (<250ms) to toggle the actual CapsLock state. The action is configurable, with the same syntax as `[Keymap]`:

```ini
[Basic]
ShortPress=ToggleCapsLock        ; default: toggle CapsLock
; ShortPress=Send(^{Space})      ; switch IME
; ShortPress=Send({Esc})
```

Double-tap CapsLock (two taps within 300ms) to enter the **latched modifier layer**: `[Keymap]` bindings fire without holding Caps; press `Esc` or tap Caps again to leave. Disable with `DoubleTapLatch=0`, tune the window with `DoubleTapMs=300`. Latching does not replay a custom short-press action; the default `ToggleCapsLock` is replayed once so CapsLock state stays unchanged.

## Configuration

### Config file location

`Settings.ini` is resolved in this order:

1. `--config "<path>"` (or `--config=<path>`) — pinned in a shortcut, most reliable
2. `%LOCALAPPDATA%\Capslock2\Settings.ini` — default location, created on first run

Config is never written next to the script, so machine-specific settings stay out of the Git checkout. The old "Settings.ini in the launch directory" fallback was removed; pin the path with `--config`. An existing Startup shortcut is not silently retargeted by a one-off launch without `--config`; to switch configs, launch once with `--config`.

Launch flags: `--config <path>`, `--no-autostart`, `--safe-mode`. `--safe-mode` installs no input hooks or hotkeys, skips `user.ahk`, and leaves auto-start alone; it keeps only the tray, Settings and Diagnostics, which is what you want when the config is broken or the Caps hook misbehaves. The panic hotkey defaults to `Ctrl+Alt+Shift+Esc`: Settings → Basic → Panic key offers the default, `Ctrl+Alt+Esc`, `Ctrl+Shift+Esc` and Off; a custom chord can still be set with `[Basic] PanicHotkey` (empty disables it). The panic hotkey stays active in safe mode.

UI language: Settings → Basic → UI language (Follow Windows / Chinese / English). Saving asks whether to Reload Script immediately; you can also edit `[Basic] Language` and reload from the tray. English covers the tray, Settings, dialogs, Diagnostics, About, Managed panel, translation popup and notifications; INI keys, adapter names and raw Win32/COM errors stay as-is. Adapter help is translated at startup, so a language change **requires Reload Script** to update it.

An explicit shortcut:

```
Target:       C:\Program Files\AutoHotkey\v2\AutoHotkey64.exe
Arguments:    "D:\path\to\capslock2.ahk" --config "D:\config\capslock2\Settings.ini"
```

### Keymap (`[Keymap]`)

Format: `key=FunctionName` or `key=FunctionName(args)`. When both Alt and Win are held, the Alt layer wins. Supports these patterns:

```ini
[Keymap]
; --- Send keystrokes (AHK built-in Send) ---
h=Send({Left})                     ; single key: cursor left
q=Send("^+{Esc}")                  ; combo: Ctrl+Shift+Esc (Task Manager)

; --- Launch an app (defined in [Switch], called through Window) ---
n=Window(NotePad)                  ; launch/activate the NotePad [Switch] entry
; Run is not a built-in adapter; register it in lib/user.ahk if needed

; --- Capslock2 built-in functions ---
t=TranslateSelected                ; translate selected text
g=WindowKill                       ; close active window
space=WindowToggleOnTop            ; toggle always-on-top
tab=SameWindowSwitch               ; cycle same-app windows
esc=ToggleSuspend                  ; suspend/resume
alt_p=ToggleProxy                  ; toggle system proxy
alt_r=ReloadScript                 ; reload script/config

; --- Window switching ---
e=Window(DOpus)                    ; launch/activate the DOpus [Switch] entry
r=Window(Terminal)                 ; launch/activate Terminal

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

<p align="center">
  <img src="assets/demo-config.gif" width="72%" alt="Illustration: a=Window(Edge) in Settings.ini maps to Caps+a switching to Edge">
</p>

<p align="center"><sub>Illustration: add a line <code>a=Window(Edge)</code> under <code>[Keymap]</code> in <code>Settings.ini</code> (<code>Edge</code> is defined under <code>[Switch]</code>, see below), let the config reload, then press <code>Caps+a</code> to switch to Edge.</sub></p>

### Built-in Functions

| Function | Description | Example |
|----------|-------------|---------|
| `Window(name)` | Launch / activate / minimize named window | `e=Window(VSCode)` |
| `QWindow(idx)` | Switch to quick-bound window (this run only) | `1=QWindow(1)` |
| `QWindowBind(idx)` | Bind current window to digit (this run only) | `alt_1=QWindowBind(1)` |
| `WindowKill()` | Close the active window | `g=WindowKill` |
| `WindowToggleOnTop()` | Toggle always-on-top | `space=WindowToggleOnTop` |
| `SameWindowSwitch()` | Cycle windows of same exe+class | `tab=SameWindowSwitch` |
| `TranslateSelected()` | Translate selected text (MyMemory API) | `t=TranslateSelected` |
| `ToggleProxy()` | Toggle system proxy on/off | `alt_p=ToggleProxy` |
| `ToggleSuspend()` | Suspend / resume Capslock2 | `esc=ToggleSuspend` |
| `ReloadScript()` | Full script + config reload (restarts the process) | `alt_r=ReloadScript` |
| `ToggleManaged(name)` | Start/stop a `[Managed]` entry | `alt_t=ToggleManaged(Syncthing)` |
| `ManagedPanel()` | Open the Managed status panel | `alt_m=ManagedPanel` |
| `ManagedStatus(name)` | Notify the current state | `ManagedStatus(Syncthing)` |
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
- changes under `lib/` and `script/` are monitored and prompt a reload; `user.ahk` changes need a restart.

### Named Windows (`[Switch]`)

Each entry defines how to match an application window:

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

Format: `[LaunchPath] [ahk_exe ProcessName] [ahk_class WindowClass]`; all three parts are optional (but at least one is required, otherwise the entry is invalid):

- `LaunchPath` — used to start the app (full path or PATH-accessible name); inferred from `ahk_exe` when omitted;
- `ahk_exe` — exact process name for window matching;
- `ahk_class` — exact window class (prevents matching invisible windows);
- a simple value such as `notepad.exe` uses itself as the launch path and matches `ahk_exe notepad.exe`.

Use Settings → Window tab → **Pick window** — click any window to auto-fill all three fields.

### App-Specific Overrides (`[Keymap_appname]`)

Same key, different behavior per application:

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

### Python Scripts

> **Note:** Python integration is optional — everything else works without it. It is used by `TestPython` and by custom adapters in `lib/user.ahk`.

```ini
[Basic]
Python=C:\path\to\python.exe       ; optional, leave blank to skip Python support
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
- **Managed (2/3)** — submenu with per-entry status (● running / ○ stopped / … pending / ! error); click to start/stop. **Open Managed Panel...** is at the top and **Start All / Stop All** at the bottom
- **Suspend Capslock2 / Resume Capslock2** — pause/resume the layer; press `Caps+Esc` again or use this menu to resume. While suspended, a plain Caps press behaves like native CapsLock (toggles capitalization, does not resume the layer)
- **Reload Script** — full script + config reload (use after editing `lib/*.ahk`)
- **Diagnostics...** — health panel: version/AHK, config path and read-only state, hook/latch/suspend/latched state, keymap advisories, autostart, foreground process and elevation, Managed entries, recent warnings/errors; copy button plus open-log and open-config-folder shortcuts
- **More** — low-frequency entries:
  - **Reload Config** — re-read `Settings.ini` only
  - **Open Folder** — config folder / script folder / error log
  - **Message level** — Debug (all) / Normal / Warnings only / Off (radio)
  - **Options** — Disable in fullscreen / Run at login / Run as administrator / Proxy settings...
  - **About Capslock2...** — version, config/script paths, GitHub
- **Exit Capslock2** — quit the app (unbinds hotkeys/timers)

Tray icon turns gray when suspended. Hover shows status, config path (middle-ellipsized when long), current modifier layer, hook status and background-managed running count.

## File Structure

Release zip contents:

```
capslock2.ahk             Entry point (runtime directives, hooks, App().Start())
Settings.ini.example      Default config sample
README.md / README-EN.md / FAQ.md / CHANGELOG.md / LICENSE
assets/                   Banner, illustrations, screenshots, social preview
lib/
  bootstrap.ahk           Include order
  user.ahk                Custom adapter extension point
  core/                   Pure logic: schema, keymap parsing, paths, result/log
  platform/               Windows, HTTP, clipboard/process/proxy, InputHook, autostart
  services/               Config, keymap, Caps state machine, Managed, translate, Python
  ui/                     Notifications, tray, settings, diagnostics, panel, popup
  app/                    Composition root, TaskHost, hotkey binder, built-in adapters
  vendor/json.ahk         JSON parser (cocobelgica/AutoHotkey-JSON)
icon/
  capslock2.ico           Tray icon (yellow lightning — active)
  capslock2-suspend.ico   Tray icon (gray lightning — suspended)
```

The user config lives at `%LOCALAPPDATA%\Capslock2\Settings.ini` (or `--config`), not in the zip; the repository also has `tests/`, `tools/` and `docs/`, which are not shipped in the release.

## Development

```powershell
# Syntax check + unit/integration tests + structural gates
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1
```

Architecture: [docs/architecture.md](https://github.com/matrix1001/Capslock2/blob/main/docs/architecture.md). `lib/user.ahk` is the only user adapter extension point. The release zip contains the runtime (`capslock2.ahk`, `lib/`, `icon/`, `assets/`), README/README-EN, FAQ, CHANGELOG, LICENSE and `Settings.ini.example`; tests and build scripts are not included.

## Download and releases

- Latest: [GitHub Releases](https://github.com/matrix1001/Capslock2/releases/latest)
- Issues and feedback: [GitHub Issues](https://github.com/matrix1001/Capslock2/issues)
- Each release ships `Capslock2-v3.1.0.zip` plus `SHA256SUMS.txt`; the zip contains the script, `lib/`, icons, illustrations, screenshots and docs, and requires AutoHotkey v2.0.33+.
- Release flow: prepare on the development branch, test, create one release commit on `main`, tag, push. No exe is bundled.

## Requirements

- Windows 10 1809 or later
- [AutoHotkey v2.0.33+](https://www.autohotkey.com/) (tested against 2.0.33; 2.1 is untested)
- Python 3.x (optional — for `TestPython`/custom Python adapters)

## License

MIT License. Free to use, modify and redistribute, including commercially; keep the copyright and permission notice.

`lib/vendor/json.ahk` is from [cocobelgica/AutoHotkey-JSON](https://github.com/cocobelgica/AutoHotkey-JSON) and follows its original license.
