# Runs the GUT test suite headless. Extra arguments are passed to GUT,
# e.g.  powershell -File tools/run_tests.ps1 -gselect=test_car_spec.gd
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot

$godot = $env:GODOT
if (-not $godot) { $godot = [Environment]::GetEnvironmentVariable("GODOT", "User") }
if (-not $godot) { $godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $godot) { Write-Error "Godot not found: set GODOT to the Godot console exe or put godot on PATH"; exit 2 }

# Import first so class_name scripts and resources are registered.
& $godot --headless --path $root --import | Out-Null

& $godot --headless --path $root -s addons/gut/gut_cmdln.gd `
    -gdir=res://tests/unit -ginclude_subdirs -gexit @args
exit $LASTEXITCODE
