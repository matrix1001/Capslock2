# AGENTS.md

Capslock2 turns CapsLock into a configurable modifier layer on Windows: cursor, window switching, translation, Python and managed apps. It is a single AutoHotkey v2 process; every binding comes from `Settings.ini`, and keymap strings resolve to registered adapters.

This file is the working agreement for agents and contributors. `docs/architecture.md` is the current design record; history lives in git.

## Requirements and commands

AutoHotkey **v2.0.33+** (CI pins 2.0.33). Source runs interpret directly; release builds additionally compile a portable EXE with Ahk2Exe.

```powershell
# Syntax check (exit 0 = ok)
& "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe" /validate .\capslock2.ahk

# Safe suite (run after every edit): /validate + 45 unit tests + 4 structural gates = 50 checks.
# Fails on any "==> Warning:" line. This default never shows desktop windows or changes the clipboard.
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1

# Completion-only full suite: adds the 8 tests under tests\desktop (overlays, modal dialogs,
# visible popups, clipboard changes) for 58 checks. Use only when the work session is finished.
powershell -NoProfile -ExecutionPolicy Bypass -File tests\run-tests.ps1 -IncludeDesktop

# Script zip + standalone EXE (runs the complete suite incl. desktop checks unless -SkipTests; -SkipExe for script only).
# First EXE build fetches the pinned Ahk2Exe through tools/get-ahk2exe.ps1. Never tags or pushes.
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build-release.ps1 -Version 3.5.1

# Local performance baseline (hermetic App + hidden launcher + small index fixture).
powershell -NoProfile -ExecutionPolicy Bypass -File tools\performance-baseline.ps1
```

- **Entry point:** `capslock2.ahk` — directives, hooks, `#Include lib\bootstrap.ahk`, `App().Start()`.
- **Config:** `--config <path>` or `%LOCALAPPDATA%\Capslock2\Settings.ini`; there is no launch-directory fallback. `--safe-mode` skips hooks/hotkeys/`user.ahk`/autostart changes but keeps the panic hotkey.
- **Python:** `[Basic] Python=` and `[Basic] PythonTimeout=`.

## Hard rule: AHK must never pop a dialog

A modal error box steals focus and blocks the desktop. This applies to probes, tests and the product.

1. Ad-hoc scripts must route errors away from dialogs: include `tests\lib\harness.ahk` (its `OnError` writes `<script>.result.txt` and exits 2), or install an `OnError` that logs and exits non-zero. Always launch with `/ErrorStdOut`.
2. No `MsgBox`, `InputBox`, `FileSelect`, or visible `Gui` in probes. Write output to stdout or a file.
3. Launch the GUI-subsystem exe so the shell waits: `cmd /c ""<AutoHotkey64.exe>" /ErrorStdOut "<script>""`. A bare `& exe` call does not wait.
4. Guard file APIs: `FileDelete`/`FileMove` on a missing target throw. Bound every run with a timeout and kill a hung process instead of leaving a dialog on screen.
5. Temporary probes and scratch files belong in `temp/` (gitignored); never commit them, and clean up when done.
6. Product code: runtime errors go through `App._OnError` → `Reporter.Error`, which writes `%LOCALAPPDATA%\Capslock2\error.log` and shows a deduplicated, non-modal toast. Diagnostics must stay copyable and must not fail when one probe throws.

## Repository map

`lib/bootstrap.ahk` is the only include-order source: `core → platform → services → ui → app`, then `lib/user.ahk`.

| Layer | Role |
|---|---|
| `core/` | Pure logic: `Result`/`Failure`, schema, keymap parsing, registry, paths, JSON |
| `platform/` | Windows/AHK side effects: clipboard, process, window, WinHTTP, InputHook, autostart |
| `services/` | Config store/watcher, local UI state, keymap, Caps state machine, input facade, managed, translate, AI, AI write-back, update check, upgrade advice, Python, launcher search/app catalog |
| `ui/` | `strings*`, tray, settings model/GUI and dialogs, diagnostics, about, managed panel, result popup, AI Markdown/RTF chat popup, AI action menu, Caps launcher |
| `app/` | `TaskHost`, `HotkeyBinder`, built-in adapters, `App` composition root |

Contracts worth preserving:

- `App` builds and owns the graph (`Notifier` → `ConfigStore` → `TaskHost` → platform → services → registry → UI). `ReloadConfig` re-reads config and reconfigures notifier/translate/AI/strings; it does not rebuild services.
- `TaskHost` is the only `SetTimer` caller; `HotkeyBinder` is the only `Hotkey`/`HotIf` caller.
- UI receives a command `Map` (`reload`, `reloadScript`, `settings`, `diagnostics`, `managedPanel`, `managedStartAll`, `managedStopAll`, `toggleFullScreen`, `toggleStartup`, `setMsgLevel`, `about`, ...) and never references `App`.
- Services return `Result{Ok, Value, Failure}`; `App.ReportFailure` maps failure codes to Info/Warn/Error.
- `AiApplyService` sends an explicit paste-back to the recorded source HWND/PID only; it restores the clipboard, never writes into embedded launcher chat, and the adapter falls back to copy with a warning. `UpdateChecker` is explicit-only and never polls at startup. `UpgradeAdvice` recommends two independent changes: the old default `space=WindowToggleOnTop` swap when `alt_space` is free, and adding `slash=KeyHelp` when no `/` or `slash` binding exists. Conflicts are reported per change and never overwritten; `ApplyKeymap` re-checks and applies only the safe changes.
- Caps HUD (`ui/caps_hud.ahk`) and the shortcut reference (`ui/key_help.ahk`) share the read-only `KeyHelpModel`; `CapsController` notifies only actual state/layer changes through the optional `onStateChange`, and `App` coalesces UI refreshes through `caps.uiRefresh`. An optional `onUnbound` callback feeds `CapsHudUi.ShowUnbound` only while the HUD is visible. HUD timing uses named TaskHost timers (250ms hold aligned with the short-press threshold, 2800ms shrink, 250ms fullscreen guard, 2200ms unbound notice) and never activates or intercepts the mouse; `[Basic] ShowCapsHud=1` by default and is exposed in Settings → Basic as well as the tray. New configs include `slash=KeyHelp` (`Caps+/`) and `x=Screenshot`; upgrade advice recommends `slash=KeyHelp` for existing configs only when its slot is free and never overwrites custom bindings. `KeyHelpUi` keeps the last external window as settings-entry context, shows empty layers, and delegates “Edit in Settings” through a callback; the launcher reuses `KeyHelpModel.Describe` for keymap results. The one-time first-run guide uses `_FirstRunGuideText()`; screenshot F1 help lives inside the non-activating screenshot overlay. Native CapsLock suppression sends `vk07` with `SendEvent` (not `SendInput`) so the keyboard hook stays installed during auto-repeat; a clean Caps press in a latched layer unlocks even after a long hold, and the blocked `*LWin`/`*RWin` hotkeys forward both edges so the WIN layer still switches.

### Config

Schema defaults/types live in `ConfigSchema`; `Get("Basic", "DoubleTapMs")` returns a typed value and unknown keys throw. `[Basic] ShowCapsHud=1` (default on) controls the Caps layer HUD. `[OCR] Engine=local|cloud` defaults to `local` (never uploads); `[OCR] Language=auto|zh-Hans-CN|en-US` is independent of the UI language. `[Meta] Version=2` only protects against a newer program's config (read-only + warning); there is no migration. The store validates and saves atomically (`.tmp` + `FileMove`); an existing zero-byte config is read-only (only a missing file initializes defaults); unknown keys/sections are preserved and warned about; comments and ordering are not preserved. `ConfigWatcher` polls the config and `lib/` and emits callbacks only.

### Keymap and adapters

`Keymap.Parse` accepts `Name` / `Name(args)` and reports `{Code, Pos, Message}` failures. `KeymapService` parses every `[Keymap]`/`[Keymap_*]` at load; invalid entries are disabled with a warning, valid ones become `Binding`s in pre-merged per-app maps. `AdapterRegistry` stores `{Name, Fn, MinArgs, MaxArgs, Help, Group}`; names are case-insensitive, and unknown adapters/arity/duplicate keys block saving. `Send` is the only built-in AHK function registered; anything else belongs in `lib/user.ahk`. New configs bind `slash=KeyHelp`; the `KeyHelp` adapter opens the shortcut reference.

### Input

`HookHost` owns the InputHook, `vk/sc` normalization, the `+S` suppression set and the generation guard. `CapsController` is the state machine (`Idle`/`Held`/`Latched` + suspended): 250ms short press, double-tap latch (`DoubleTapMs`), Esc priority in the latch, Alt/Win prefixes, stuck-key recovery, fullscreen suppression, wheel dispatch, plus a 500ms safety timer (`StartSafety`/`StopSafety`, paused while suspended). It exposes optional `onStateChange` (state/layer changes only) and `onUnbound` callbacks. `InputService` is the facade used by the binder.

### UI and language

- `[Basic] Language=auto|zh|en`; `auto` follows the Windows UI language.
- Chinese text is the translation key: `Strings.T("设置...")` returns the English mapping or the source text. Tables live in `lib/ui/strings.ahk` plus `strings_settings/panels/app/services.ahk`, merged by `Strings._English()`.
- `tests/unit/strings-test.ahk` requires that every `T()` literal in `lib/` has an English entry, values are non-empty, and modules do not disagree on the same key.
- First-run/upgrade text comes from `App._FirstRunGuideText()` and `App._UpgradeHighlightsText()`. A local `%LOCALAPPDATA%\Capslock2\ui-state.txt` stores only the last-seen version; it is not `Settings.ini` and never touches config comments.
- Do not translate INI keys, adapter names, RegEx patterns, raw Win32/COM error text or paths.
- Adapter help is translated at registration, so changing the language needs **Reload Script**.

## Testing

- Unit tests live in `tests/unit/` and use `tests/lib/harness.ahk` + `assert.ahk`; fakes cover clock/hook/keymap/window/tasks/process/HTTP. The harness includes the string tables so every test can call `Strings.T`. Tests that show desktop windows, take focus, draw a screenshot overlay, or replace the shared clipboard live in `tests/desktop/` and are excluded from the default regression; run them with `-IncludeDesktop` only at completion (see `tests/desktop/README.md`).
- `/validate` after every edit; the runner fails on `==> Warning:`.
- Performance is measured by `tools/performance-baseline.ps1`; see `docs/performance.md`. It is a local trend baseline, not a cross-machine release gate.
- Real keyboard behaviour (Caps prefix, key-up, Alt/Win, latch, suspend/resume) cannot be automated because InputHook ignores synthetic input; verify it manually before a release using the smoke list in `docs/architecture.md`.
- Class names and global variables share a namespace: avoid locals named `result`, `text`, `binding`, `map`, `type`, `clock`, `reporter`, `entry` where a class/function has that name. `#Warn All, StdOut` reports these as `LocalSameAsGlobal`.
- Source files are UTF-8 without BOM. Do not round-trip them through Windows PowerShell 5.1 `Get-Content`/`Set-Content` (it decodes them as ANSI); use an editor or `[IO.File]::ReadAllText`/`WriteAllText`.

## Privacy and safety

- Translation sends the selected text to MyMemory over HTTPS and caps requests at 500 UTF-8 bytes. Classic `Edit` controls are read with native messages (no clipboard); password fields are refused. Other apps fall back to the clipboard.
- There is no telemetry. Do not add network calls beyond the documented translation, AI, explicit launcher web-search and explicit About → Check for updates paths without updating README/FAQ and the privacy note. Update checks contact the GitHub Releases API only after a click; they never poll at startup or download automatically. The launcher web-search prefix only opens the user's browser with the encoded query; the browser's subsequent request is governed by the user's browser and provider settings.
- Clipboard history is local-only plain text in `%LOCALAPPDATA%\Capslock2\clipboard-history.json` (default on, configurable limit), separate from `Settings.ini`; it never invokes any network path. It must honour Windows' `ExcludeClipboardContentFromMonitorProcessing` and `CanIncludeInClipboardHistory=0` opt-out formats. Temporary clipboard use during selected-text capture and launcher paste must call `ClipboardService.SuppressHistory` so internal operations do not pollute the history.
- AI prompts may contain explicit `{{app}}`, `{{window}}` and `{{clipboard}}` placeholders; only those requested values are read and sent, and they are clipped by `[AI] MaxInputChars`. An action can override `Model`, `MaxTokens` and `Temperature`. Prompts with a nonempty `{{clipboard}}` show a source-owned pre-send confirmation (cache hits skip it), and the result window displays a context summary; the general `AiAssistant` entry does not read a selection.
- Capslock2 stays a plain AHK script; releases also ship an Ahk2Exe-compiled portable EXE. No installer and no background service; keep it that way unless a release decision says otherwise.

## Change policy

- Keep the safe suite green (50/50) after edits and run `/validate` after edits. At completion, run the full `-IncludeDesktop` suite (58/58).
- Do not push, move tags or publish a release unless explicitly asked. `main` keeps the release history: each release adds one commit on top of the previous `main`, built from the `dev` tree; never publish development history. Do not rewrite existing `main` history.
- Do not rename user-visible INI keys or adapter names without a CHANGELOG entry and a deliberate schema/version decision.
