@echo off
setlocal
set "GODOT=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe"
pushd "%~dp0" || exit /b 1
"%GODOT%" --headless --path . --import || goto failed
"%GODOT%" --headless --path . --export-release "Windows Desktop" SiftDIK.exe || goto failed
popd
exit /b 0

:failed
popd
echo Build failed. Close SiftDIK.exe and check the Godot path and export templates.
pause
exit /b 1
