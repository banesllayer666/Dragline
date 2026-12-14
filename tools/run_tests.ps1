# Runs the GUT test suite headless.
#   powershell -NoProfile -File tools/run_tests.ps1                         # whole suite
#   powershell -NoProfile -File tools/run_tests.ps1 -Select test_car_spec.gd # one script
#   ... -Select test_car_sim.gd -Test test_rev_limiter_holds                 # one test
param([string]$Select = "", [string]$Test = "")
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot

$godot = $env:GODOT
if (-not $godot) { $godot = [Environment]::GetEnvironmentVariable("GODOT", "User") }
if (-not $godot) { $godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $godot) { Write-Error "Godot not found: set GODOT to the Godot console exe or put godot on PATH"; exit 2 }

# Import first so class_name scripts and resources are registered.
& $godot --headless --path $root --import 2>&1 | Out-Null

$gutArgs = @("-gdir=res://tests/unit", "-ginclude_subdirs", "-gexit")
if ($Select) { $gutArgs += "-gselect=$Select" }
if ($Test) { $gutArgs += "-gunit_test_name=$Test" }
$out = & $godot --headless --path $root -s addons/gut/gut_cmdln.gd @gutArgs 2>&1 | ForEach-Object { "$_" }
$code = $LASTEXITCODE
$out | Write-Output
# GUT skips scripts that fail to parse and can still exit 0: treat any script error as a failure.
if ($out -match "SCRIPT ERROR|Parse Error|Failed to load script|Could not find script matching") {
    Write-Output "run_tests: script errors found -> FAIL"
    if ($code -eq 0) { $code = 1 }
}
exit $code
