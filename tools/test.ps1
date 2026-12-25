param([string]$Godot = "$HOME\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64_console.exe")
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot
foreach ($test in Get-ChildItem "$root/tests/test_*.gd") {
    $output = & $Godot --path $root --headless --audio-driver Dummy --fixed-fps 60 --quit-after 1800 --script "res://tests/$($test.Name)" 2>&1
    $output
    if ($LASTEXITCODE -ne 0 -or $output -match "ERROR:|were leaked|still in use at exit" -or !($output -match "^PASS ")) {
        throw "Failed $($test.Name)"
    }
}
