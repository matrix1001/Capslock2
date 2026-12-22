; Single include-order source. Every file is included exactly once, lower layers
; first.
#Include vendor\json.ahk

#Include core\result.ahk
#Include core\version.ahk
#Include core\text.ahk
#Include core\reporter.ahk
#Include core\paths.ahk
#Include core\schema.ahk
#Include core\keymap.ahk
#Include core\registry.ahk
#Include core\layers.ahk
#Include core\json.ahk

#Include platform\autostart.ahk
#Include platform\window.ahk
#Include platform\system.ahk
#Include platform\screen_image.ahk
#Include platform\http.ahk
#Include platform\hook.ahk

#Include services\config_store.ahk
#Include services\config_compare.ahk
#Include services\config_watcher.ahk
#Include services\ui_state.ahk
#Include services\upgrade_advice.ahk
#Include services\keymap.ahk
#Include services\caps.ahk
#Include services\input.ahk
#Include services\managed.ahk
#Include services\translate.ahk
#Include services\ai.ahk
#Include services\ocr.ahk
#Include services\ai_apply.ahk
#Include services\update_checker.ahk
#Include services\python.ahk
#Include services\launcher.ahk
#Include services\launcher_tools.ahk
#Include services\launcher_snippets.ahk
#Include services\launcher_actions.ahk
#Include services\launcher_shortcuts.ahk
#Include services\launcher_file_index.ahk
#Include services\clipboard_history.ahk

#Include ui\strings.ahk
#Include ui\strings_settings.ahk
#Include ui\strings_panels.ahk
#Include ui\strings_app.ahk
#Include ui\strings_services.ahk
#Include ui\ui_theme.ahk
#Include ui\ui_placement.ahk
#Include ui\ui_text.ahk
#Include ui\ui_motion.ahk
#Include ui\ui_dark.ahk
#Include ui\screenshot_pin.ahk
#Include ui\screenshot_overlay.ahk
#Include ui\notify.ahk
#Include ui\result_popup.ahk
#Include ui\markdown_rtf.ahk
#Include ui\ai_chat_popup.ahk
#Include ui\prompt_input.ahk
#Include ui\action_menu.ahk
#Include ui\launcher.ahk
#Include ui\diagnostics.ahk
#Include ui\about.ahk
#Include ui\managed_panel.ahk
#Include ui\settings_model.ahk
#Include ui\keymap_dialog.ahk
#Include ui\settings_gui.ahk
#Include ui\tray.ahk

#Include app\tasks.ahk
#Include app\hotkeys.ahk
#Include app\adapters.ahk
#Include app\app.ahk

#Include user.ahk
