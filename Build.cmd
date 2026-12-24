@echo off
setlocal
set "GODOT=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT%" set "GODOT=D:\Godot_v4.8\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT%" (
    echo Godot 4.8 console executable was not found. Check the paths in Build.cmd.
    exit /b 1
)
pushd "%~dp0" || exit /b 1
if not exist "audio\playlist\*.ogg" echo WARNING: audio\playlist has no songs. The match will have no music. See tools\music.py.
"%GODOT%" --headless --path . --import || goto failed
"%GODOT%" --headless --path . --export-release "Windows Desktop" SiftDIK.exe || goto failed
popd
exit /b 0

:failed
popd
echo Build failed. Close SiftDIK.exe and check the Godot path and export templates.
pause
exit /b 1
