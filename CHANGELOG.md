# Changelog

## v3.1.0 (2026-12-10)

### Added

- `Diagnostics...` health panel: config, hooks, layer, Managed entries, recent warnings/errors, copy button.
- `[Basic] ShortPress=` — configurable Caps short-press action (`ToggleCapsLock`, `Send(^{Space})`, `Send({Esc})`).
- Double-tap Caps enters a latched layer (`DoubleTapLatch`, `DoubleTapMs`).
- Settings editor: `[Keymap_<app>]` layers, import/export with `.bak`, validation against the adapter registry.
- Adapter registry: keymap strings must resolve to a registered adapter; `lib/user.ahk` is the single extension point.
- Managed `onChanged` callback and a bounded process/service runner.
- Tray menu reorganized: Settings / Managed / Suspend / Reload Script / Diagnostics / More / Exit; double-click opens Settings. Managed submenu shows live status markers, Open Managed Panel, Start All and Stop All; low-frequency tools and options moved under More.
- About Capslock2 window with version, AHK version, config/script paths and GitHub link; `AppVersion` is now a single constant.
- Managed service exposes `Counts()`, `StartAll()` and `StopAll()` for the tray/panel.
- Warning channel: `[WARN]`/`[ERROR]` entries in `%LOCALAPPDATA%\Capslock2\error.log`, deduplicated non-modal toasts, Diagnostics shows both.
- Config `[Meta] Version=2` with one-time migration (backup written first).
- Unit/integration test harness (`tests/`), warning-capturing runner and a Windows CI workflow.
- `Settings.ini.example`, `tools/build-release.ps1` and a local release zip.
- Settings editor: "Press key" capture, adapter picker with arity/help, inline validation, find, and app-layer add/rename/delete/from-window.
- Basic tab: Python browse button, editable double-tap threshold, restart hint for Admin.
- Tray tooltip shows the current layer/latch state; Diagnostics can open the config folder.
- Test runner structural gates, App-level reload integration test, real service/task mapping tests and config edge matrix.
- Managed panel: Start All/Stop All and ●/○/…/! status markers.
- Startup notification with the resolved config path (also after reload).
- `--safe-mode` (no input hooks/hotkeys, no `user.ahk`, no autostart changes) and `[Basic] PanicHotkey` (default `Ctrl+Alt+Shift+Esc`) for recovery when the Caps hook or config is broken.
- Input-hook suppression now covers NumPad, PrintScreen/Pause/Apps/ScrollLock, media/volume/browser/launch keys and F13–F24; bindings on keys the hook cannot suppress produce a load-time advisory.
- Translation requests are asynchronous: the Caps layer stays responsive while MyMemory responds, with a "Translating..." state, a 12s deadline, cancellation on a new request, and a 500-UTF-8-byte cap.
- Diagnostics now shows uptime, last reload, config warning count, user-adapter status, autostart state, foreground process/elevation, keymap disabled/advisory counts and safe mode.
- Settings editor: first-run prompt with a 30-second guide, autostart consent and PowerToys/CapsLockX/Scancode Map conflict detection; a **Managed** tab for `[Managed.*]` entries (kind, process/task/service, Start/Stop commands, Open UI); Export now includes unsaved edits and Import previews validation warnings before replacing the file.
- `[Basic] Language=auto|zh|en`: the whole UI is translatable; `auto` (default) follows the Windows UI language. English coverage includes the tray, Settings, Keymap/Switch/Managed dialogs, Diagnostics, About, Managed panel, translate popup and notifications. INI keys and adapter names stay English; switching the language needs **Reload Script** because adapter help is translated at registration.
- Settings now exposes the UI language picker (follow Windows / Chinese / English) on the Basic tab, the emergency exit hotkey as presets (default `Ctrl+Alt+Shift+Esc`, two alternates, disabled) and the translation cache size on the Translation tab; a language change offers an immediate Reload Script from the status message. A custom `PanicHotkey` value in the INI is kept as an extra entry, so saving the window never silently replaces it.
- Translation results are cached in memory, so re-selecting the same text skips the MyMemory request instead of spending quota again.
- Managed actions from the tray and panel go through `App` commands (`managedStart`/`managedStop`/`managedToggle`/`managedOpenUI`), so expected failures are reported uniformly.
- README now has Chinese and English UI screenshots and illustrative GIFs, a 30-second quick start and a dedicated [FAQ.md](FAQ.md) for UIPI/conflicts/translation limits/safe mode/logs; the release zip includes both.

### Changed

- Runtime requirement is now **AutoHotkey v2.0.33+** (tested/installed 2.0.33).
- `--config` is the only way to pin a config; the launch-directory fallback was removed.
- `lib/` is now split into `core/`, `platform/`, `services/`, `ui/`, `app/`.
- `Engine.Instance` and global adapter functions are gone; hotkeys are registered dynamically.
- All timers go through `TaskHost`; all slow process/service waits are bounded.
- Managed failures are classified (`access_denied`, `not_found`, `disabled`, `timeout`, `cancelled`, ...).
- JSON is still vendored (`lib/vendor/json.ahk`), now behind `Json.Parse`/`Json.Stringify`.
- `QWindow`/`QWindowBind` bindings are explicitly session-only (documented in both READMEs and the adapter notices).
- Double-tapping into the latched layer no longer replays a custom short-press action; `ToggleCapsLock` is replayed once so CapsLock state stays unchanged.
- Python scripts are invoked through `call` so a non-zero interpreter exit code is reported as a failure with the captured output.
- Settings window: closing with unsaved changes asks first, X destroys the window instead of hiding it, Save warns when `Settings.ini` changed on disk, **Reload** reopens from disk, and the status bar is a copyable multi-line field.
- UI text is bilingual: Chinese remains the source language (and the translation key), English is a full table, and `[Basic] Language=auto` picks the language from Windows. Tray, Settings tabs/labels/buttons/status, Keymap/Switch/Managed dialogs, Diagnostics, About, Managed panel, translate popup, first-run prompt and common notifications are covered. INI keys and adapter names stay English; low-level Win32/COM error text is passed through unchanged.
- Selection now has a native fast path for classic Win32 `Edit` controls (`EM_GETSEL` + `WM_GETTEXT`): Caps+T reads the selection without touching the clipboard. Password fields are refused with a specific “密码框不支持取词” notice, and all other controls still use the clipboard fallback.
- The translation popup now positions itself on the monitor under the cursor and stays inside that monitor's work area; it prefers the space above the cursor and flips below when needed.
- Startup shows one “Capslock2 已启动” notice with the current config path again; the duplicate English debug “Capslock2 started” toast stays removed.
- The project is now **MIT licensed** (previously MIT with a no-commercial-use Commons Clause); `lib/vendor/json.ahk` keeps its original license.
- Unbound keys inside a capturing Caps layer no longer leak into the foreground app: the hook swallows every non-modifier key, and any key without a binding in the current layer shows a one-time “按键 X 没有绑定” notice. There is no unbound pass-through, including keys bound only in another alt_/win_ layer.
- Latch `Caps+Esc` is documented and tested as unlock-only; suspending remains the non-latched `Caps+Esc` action.
- Pick Window / From Win can be cancelled with Esc or right-click and times out after 15 seconds.

### Removed

- Legacy `Settings.ini` in the launch directory.
- Any `lib/*.ahk` extension via manual `#Include`; use `lib/user.ahk`.
- Global AHK built-ins other than `Send` as keymap targets (register extras in `user.ahk`).
- Fourth modifier plane and its migration keys.

### Fixed

- Default Caps short press failed because `CapsController` lacked `ToggleCapsLock`.
- Script-change monitoring threw `Too many parameters passed to function`; callbacks are now invoked explicitly.
- Managed Panel lost the selected row on every one-second refresh.
- `ProcessService.WaitForExit` misreported an already-exited process as a timeout after stop.
- MyMemory HTTP 429 is classified as `api_limit` instead of a generic HTTP failure.
- Unknown config sections are now warned about and preserved.
- Settings status text still referenced the old read-only field, so save/export notices could throw.
- Keymap dialog split into `lib/ui/keymap_dialog.ahk`; settings_gui is back under 550 lines.
- Diagnostics crashed when recent warnings existed because Notifier stored objects while the panel indexed them as Maps.
- The Basic tab saved the DropDownList index (`ShortPress=1`) instead of the adapter string, which disabled the short press and produced an invalid-adapter warning.
- `Caps+Esc` could suspend but not resume: the tray now has Suspend/Resume and pressing `Caps+Esc` again resumes; a plain Caps press while suspended now behaves like native CapsLock instead of resuming.
- Settings read `DropDownList.Value` (the 1-based index) instead of `.Text` for Proxy, MsgLevel, keymap layers and adapter help, which forced `Proxy=force`, reset MsgLevel to Normal and wrote `[2]` sections.
- Default `Caps+r`/`Caps+s` no longer pass through when they have no binding; every key without a current-layer binding is swallowed with a one-time notice.
- A failed/empty config read could be treated as a new install and overwrite the user config and `.bak`; non-empty unreadable configs are now read-only, and backups rotate.
- `[switch]`/`[meta]` (and `[Switch]`/`[Meta]`) are normalized case-insensitively; `[meta] Version=3` is no longer downgraded.
- Cancelling the Admin UAC prompt no longer exits the running instance; `--restarted` prevents a relaunch loop.
- The InputHook now has a generation guard, `InProgress` health check, watchdog restart and Diagnostics fields.
- `SameProcessSwitch` cycles through all windows instead of toggling two, and `SplitSwitchEntry` no longer misreads `ahk_` in a launch path.
- Python output is read as UTF-8 (`PYTHONIOENCODING`/`chcp 65001`); Managed cancellation is classified correctly and Start All skips Disabled entries.
- A one-off launch without `--config` no longer retargets an existing Startup shortcut to the default config (which could make `[Managed.*]` entries appear empty); only an explicit `--config` launch retargets it.
- Legacy `ShortPress=1/2/3` values (saved by the old settings GUI) are migrated to `ToggleCapsLock`/`Send(^{Space})`/`Send({Esc})` on load.
- `Reload Script` (tray or `Caps+Alt+R`) relaunches with the same explicit `--config` path instead of losing it and falling back to the default config; startup now always shows the resolved config path.
- Clipboard selection capture restores the previous clipboard in a `finally` block and falls back to `Ctrl+C` outside consoles.
- Translation no longer blocks the AHK thread/hook for up to 45s; slow or failed requests end with a timeout/network warning instead of a frozen Caps layer.
- Closing the Settings window with X no longer leaves a hidden GUI behind; reopening creates a fresh window.
- `WheelUp`/`WheelDown` bindings no longer trigger a false "key cannot be suppressed" advisory; they are served by hotkeys, not the InputHook.
- The translation popup sizes mixed Chinese/Latin text with a CJK-aware character width, so long lines are no longer clipped.
- The stuck-key safety timer now belongs to `CapsController`, so it pauses while suspended and restarts on resume instead of firing against a suspended layer.
- `ConfigWatcher` no longer reads the config and rescans `lib/` twice per second; each timer now does half the work.
- Settings → Basic: the Proxy and message-level drop-downs store the selected index, so switching the UI language while the window is open no longer rewrites them as `force`/`Normal`.
- Import is refused when the active config is read-only (newer version or unreadable) and aborts when the pre-import backup cannot be written; a failed migration backup now leaves the config untouched and read-only instead of overwriting the only copy.
- Managed: reloading the config while an action is in flight keeps that entry locked (no second process) and the result lands in the reloaded entry; `sc.exe` exit codes are mapped to access denied/not found/disabled instead of a generic "failed to start: stopped".
- Key names are normalized like the hook's names, so `Escape`, `-`, `=` (and prefixed forms such as `alt_=`) bind and suppress as expected instead of never firing and producing a false advisory.
- Text capture restores the clipboard without throwing when another process holds it; hotkey registration failures and the resume notice are translated.
- Settings detects external `Settings.ini` edits by comparing file content instead of a cached timestamp, so the warning also works with `SettingMonitor=0` and for same-second rewrites; a tray write while the window is open is still reported because saving the window would overwrite it.
- The Windows tab rejects duplicate names (case-insensitive) and names containing `=` or line breaks before saving, instead of silently collapsing two rows into one INI entry.
- Reload Script and Run as administrator keep an explicit `--no-autostart` and only pass `--config` when the path was pinned, so relaunching as admin no longer pins the default config.
- `TestPython`/`PythonService.Run` reads at most `maxOutput + 1` characters from the output file before truncating, so a runaway print loop no longer spikes memory.
- Selection capture falls back to the clipboard for classic `Edit` documents longer than 65535 characters, where 16-bit `EM_GETSEL` offsets would otherwise return the wrong slice.
- `[Basic] PanicHotkey` now follows **Reload Config**: the new key is registered before the old one is released, an invalid value keeps the working key and reports an error, and an empty value disables the emergency exit.
- Settings → Basic: longer English labels no longer wrap and overlap; the labels are `Double-tap (ms)`, `Python path` and `Panic key`.
