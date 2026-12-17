#Requires AutoHotkey v2.0.33+
; Warnings go to stdout (tests fail on them); errors are handled by App.OnError.
#Warn All, StdOut
#SingleInstance Force
SendMode("Input")
A_MenuMaskKey := "vkE8"
; AHK normally sleeps 100ms/20ms after window and control operations; overlay
; animations and fast dialog switching need those to be immediate.
SetWinDelay(-1)
SetControlDelay(-1)
InstallKeybdHook
InstallMouseHook
SetWorkingDir(A_ScriptDir)

#Include lib\bootstrap.ahk

SetCapsLockState("AlwaysOff")
instance := App()
instance.Start()
