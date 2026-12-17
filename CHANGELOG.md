# Changelog

## v3.2.0 (2026-12-17)

### Added

- **AI actions**: `Caps+S` opens a non-activating action menu; the selected text is sent to an OpenAI-compatible endpoint and the answer appears in the result popup. Seven actions are seeded (translate, translate to English, explain, summarize, polish, reply, review) and can be added, removed, renamed and reordered.
- `[AI]` section with DeepSeek defaults (`BaseUrl`, `Model`, `ApiKey`, `Timeout`, `MaxInputChars`, `MaxTokens`, `MaxTurns`, `CacheSize`); disabled until explicitly enabled in Settings → AI.
- Dynamic `[AI.Action.<name>]` sections (`Enabled`, `Label`, `Prompt`, optional `Model`, `MaxTokens`, `Temperature`, `Favorite`); the menu shows pinned actions first and the rest in file order, and an empty `Prompt` uses the localized built-in default.
- `AiMenu`, `AiAssistant` and `AiAction(name)` adapters; the default keymap now binds `s=AiMenu` and `b=AiAssistant`.
- Settings: new **AI** tab (endpoint, key, limits, action list) and a one-time confirmation when AI is first enabled.
- `HttpClient.Post`/`BeginPost`, and `Json.Stringify`/`Json.Quote`.
- AI answers are cached in memory (`[AI] CacheSize`); a truncated answer (`finish_reason=length`) is labelled.
- The result popup is DPI-aware, so long answers are no longer clipped at 200% scaling.
- The AI action menu highlights the row under the pointer (filled background plus a 3px left indicator) and makes the whole row clickable; only the affected rows repaint on a hover change, so moving the mouse does not flicker; the busy popup updates in place when the answer arrives instead of closing and reopening.
- The AI action menu scrolls with the mouse wheel (a thin position bar appears when rows are hidden) and keeps the `输入提示词…` row fixed at the bottom. That row opens a focused prompt window for a one-off custom prompt; the selection is captured before the window takes focus. Enter sends, Shift+Enter inserts a newline and Esc cancels.
- The custom-prompt window now keeps the last 10 submitted prompts in `[AI] PromptHistory` (single-line JSON): `Ctrl+↑`/`Ctrl+↓` walks the history, and Settings → AI shows the count and can clear it. The same window can **save the current prompt as an action** with a prefilled label and editable action ID; the action is enabled immediately and the prompt is not sent. The AI result popup gained **Regenerate**, which reuses the original selection and action while bypassing the memory cache; Esc still cancels an in-flight request.
- Multi-turn AI follow-ups: the result window keeps the whole conversation (source, every follow-up and every answer) and offers follow-ups through an inline composer at the bottom. A follow-up resends the full history, is not written to `[AI] PromptHistory` and cannot be saved as an action; the conversation stays in memory until the window closes or another action starts. `[AI] MaxTurns` (default 5, range 1–20, Settings → AI → **Max turns**) caps a conversation; at the cap the composer shows “Limit reached”. Failed rounds stay in the transcript with **Retry**; Esc during a follow-up or regeneration cancels only that request and restores the previous answer.
- Caps+S interface redesign: the action menu and prompt dialog share an `AI` chip/title header and a compact keyboard-hint footer; the prompt dialog shows a subtitle and an accented **Send** button. AI results moved to a dedicated rich-text `AiChatPopup` with an action name, round badge, a toolbar for **Regenerate** / **Retry** / **Copy answer** / **Copy all**, a collapse toggle for long source text, and a compact inline chat composer at the bottom for follow-ups. The whole conversation stays visible while generating, on failure and at the turn cap; the composer supports Enter send, Shift+Enter newline, and shows “Limit reached” at the cap.
- AI result window keyboard and recovery flow: while the result window is shown, `Ctrl+Enter` focuses the inline composer and the footer hint switches with focus; during generation the send button becomes **Stop**; after a failed round, new input can be sent to discard the failed round and continue (an initial failure is replaced by the new text), while **Retry** still resends the failed request unchanged; the composer shows an error-specific hint and gets a vertical scrollbar once its text exceeds two lines.
- AI action context and per-action controls: prompts accept explicit `{{app}}`, `{{window}}` and `{{clipboard}}` placeholders (each value is read only when its placeholder is present and is clipped by `MaxInputChars`); each action can override the model, max output tokens and temperature, and can be pinned to the top of the Caps+S menu with a ★. The Settings action editor exposes and validates these fields.
- Dedicated general AI assistant: the default `b=AiAssistant` binding opens an empty chat, focuses its composer, never reads the selection, uses a built-in general-purpose system prompt and does not use the response cache; it reuses the follow-up, stop, failure-recovery and turn-cap flow and labels user messages as “You”.
- Context transparency: the result window shows a `context` block summarizing the app, window title and clipboard values used by the prompt. A nonempty `{{clipboard}}` context that misses the cache requires a source-owned confirmation before sending; cancelling sends nothing, and a cache hit does not prompt.
- Transient AI failures retry once: timeouts, network errors and HTTP 408/425/429/5xx are retried after about a second; only a second failure shows the error and the existing Retry button. Retries keep the resolved prompt/context and can be cancelled with Stop/Esc.
- Borderless overlay dragging: the translation result, AI result/assistant, prompt input and action menu now use their header region to start the native window move on mouse-down; the old click-time drag handlers were removed. Result popups rebase their height anchor after a manual move so later content changes keep the new position.
- Settings → AI can **test the connection** with the values currently in the form (without saving or enabling AI), clear the AI memory cache, and clear the prompt history. Test results and failures appear in the Settings status area; the request runs asynchronously and is cancelled when the window closes.
- The Settings window and its child dialogs, the keymap editor, Diagnostics, the Managed panel, About, the system-proxy editor and the prompt-save dialog now use a shared dark appearance: DWM dark title bars plus Win32/uxtheme control themes and ListView colours, with a dark-background fallback. ListView column headers are custom-drawn with light text so they stay readable on Windows 11 23H2. Confirmations and text inputs in Settings flows (including the first-run prompt) are custom dark modal dialogs instead of system MsgBox/InputBox.
- UI smoothness pass: overlays fade in briefly, the result popup keeps a fixed width and animates its height around a stable anchor (real GDI text measurement instead of a character-count guess), toasts stack up to three and slide/fade in and out, and the action menu supports keyboard navigation (arrows, Home/End, PageUp/PageDown, Enter) without taking focus.
- Settings child dialogs are owned by and centred on the Settings window. Picking a window is now a dim click-through overlay with a hint instead of hiding the Settings window; the target window never receives the selection click.
- Settings finish and picker feedback: the Settings window opens on the monitor under the pointer and remembers its position for the rest of the run; Reload rebuilds it in place at the same position without a close/reopen flash; Esc closes it and child dialogs (Esc cancels, Enter confirms from single-line fields, the first field gets focus). The window picker outlines the window under the pointer and shows its title and process name.
- Detail polish: hovering a toast pauses its countdown and clicking it dismisses early; the custom-prompt window fades in like the other overlays; the action menu footer carries the keyboard hint; Managed-panel refreshes edit rows in place and Diagnostics keeps its first visible line.
- `tests/unit/ui-kit-test.ahk` checks UiText measurement, UiPlacement monitor lookup/owner centring, UiDark COLORREF conversion and the easing endpoints (full suite: 39 checks).

### Changed

- `TranslatePopup` is now `ResultPopup` for translation (optional scrollbar, user-dismiss callback, same dark style). AI results moved to a dedicated `AiChatPopup` RichEdit window with a header toolbar, source folding, copy actions and view-model rendering.
- The translation `ResultPopup` no longer carries the unused AI follow-up/regenerate toolbar controls and callbacks; those actions exist only in `AiChatPopup`.
- **Regenerate** now replays only the current round with the full history; it bypasses the cache and no longer writes the regenerated answer back into it. The cache remains first-round only.
- `PromptDialog` remains the custom-prompt window and keeps its options (title, save-as-action visibility, prompt-history recording, close callback, prefill and focus target). Follow-ups now use the inline composer instead and are not written to `[AI] PromptHistory`.
- Focusing the inline composer releases the Caps layer and suspends the result window's global Esc (Edit messages handle Esc so IME/editing keys work normally); closing the result window while it was active returns focus to the source window.
- AI cache keys now include the effective model, max output tokens and temperature. The Caps+S action menu lists pinned actions first; the Settings action list continues to show file order.
- The default keymap adds `b=AiAssistant`; existing configs keep their keymap and must add the binding themselves. The AI settings hint now mentions both defaults.
- Pre-conversation AI errors (an unknown action or a configuration with no actions) are reported as warning toasts instead of reusing the result window.
- `Settings.ini` is parsed as UTF-8 in file order instead of through `IniRead`.
- The settings window has six tabs.
- Removed the v1→v2 config migration. `[Meta] Version` now only protects against a newer config; old configs load as-is and save with the current schema.
- README is now a concise feature overview with a bilingual GIF gallery; the detailed settings, keymap, configuration, AI and development reference moved to `docs/guide.md` and `docs/guide-en.md`, which now ship with the release zip.

### Fixed
- Closing the translation popup with Esc or the close button now cancels the in-flight MyMemory request; a late response no longer reopens the window.
- AI result window resizing no longer snaps: the frame, transcript, composer and footer animate together when a view changes. Regenerate/retry, send, stop/cancel, source collapse and composer focus keep the current top-left so later height changes do not move the header. Each tween frame repaints the window and its children so a moved control cannot leave stale Send-button pixels over the footer.

- The keymap tab's layer picker and New / From window / Rename / Delete row were positioned above the visible Tab page, leaving clipped button edges above the list; the row now sits below the tab header and the list is shorter to fit.
- Settings → AI's "Enable AI" checkbox was hidden behind the tab header and the model/timeout labels wrapped in Chinese; the AI page now starts below the header, fits its controls, and draws the checkbox as a narrow themed box with a separate, non-overlapping clickable caption so the label remains readable.
- The AI action dialog's "Show in menu" checkbox and the tray proxy editor's "Enable system proxy" checkbox rendered with a light checkbox and dark caption; both now use a narrow dark box with a separate clickable light caption.
- The custom-prompt window could not receive typing while the Caps layer was held or locked, because the layer's input hook suppressed every key; opening the prompt now ends the layer first.
- Toasts that arrive together no longer replace each other, and long notification text no longer stretches a single toast across the screen.
- The AI action menu and window picker only kept their temporary hotkeys on the first use after a script start: the menu's arrows/Home/End/PageUp/PageDown/Enter/wheel/Esc and the picker's mouse buttons/Esc stopped working when opened again. Disabling a hotkey and later registering a callback again does not re-enable it; temporary (and panic/regular) bindings now pass `On`.
- HTTPS requests (AI actions and translation) failed with WinHTTP `0x80072F7D` (“安全频道支持出错”); after a secure-channel failure the request is retried once with TLS 1.2 pinned as a defensive WinHTTP handshake fallback. Only secure-channel failures use this fallback.
- Non-ASCII INI values (Chinese prompts, paths) were read back as mojibake because `IniRead` decodes UTF-8 files with the ANSI code page.
- OpenAI-compatible servers reply with `Content-Type: application/json` and no charset; WinHTTP then decodes `ResponseText` as Latin-1, so Chinese answers arrived garbled. Responses are now decoded as UTF-8 bytes.
- Overlay placement now falls back to `(0, 0)`/the primary monitor when the cursor position cannot be read, instead of failing with an unassigned local variable.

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
