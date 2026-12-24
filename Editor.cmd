@echo off
setlocal
set "GODOT=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=D:\Godot_v4.8\Godot_v4.8-stable_win64.exe"
start "" "%GODOT%" --editor --path "%~dp0."
