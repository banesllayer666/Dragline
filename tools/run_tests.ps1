# Runs the GUT test suite headless.
#   powershell -NoProfile -File tools/run_tests.ps1                         # whole suite
#   powershell -NoProfile -File tools/run_tests.ps1 -Select test_car_spec.gd # one script
#   ... -Select test_car_sim.gd -Test test_rev_limiter_holds                 # one test
param([string]$Select = "", [string]$Test = "")
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
# One test folder per checkout, so two branches (git worktrees) can be tested at the same time.
$testDirName = "redline_garage_tests_" + ((Split-Path -Leaf $root) -replace "[^A-Za-z0-9]", "_")

$godot = $env:GODOT
if (-not $godot) { $godot = [Environment]::GetEnvironmentVariable("GODOT", "User") }
if (-not $godot) { $godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $godot) { Write-Error "Godot not found: set GODOT to the Godot console exe or put godot on PATH"; exit 2 }

# Tests get their own user:// folder so they can never touch a player's real save or settings.
$override = Join-Path $root "override.cfg"
if ((Test-Path $override) -and -not (Select-String -Path $override -Pattern "redline_garage_tests" -Quiet)) {
    Write-Error "override.cfg already exists and isn't the test runner's - move it away first"; exit 2
}
# One run at a time in a checkout: the first to finish takes the override away, and the other would go on in the player's
# real save folder (that has happened).
$lock = [System.Threading.Mutex]::new($false, "Local\$testDirName")
$mine = $false
try { $mine = $lock.WaitOne(0) } catch [System.Threading.AbandonedMutexException] { $mine = $true }
if (-not $mine) { Write-Output "run_tests: another run is going on in $root - wait for it"; exit 3 }
# Every run starts from an empty test folder (no state carried over from the last run).
$testUserDir = Join-Path $env:APPDATA $testDirName
if (Test-Path $testUserDir) { Remove-Item -Recurse -Force $testUserDir -ErrorAction SilentlyContinue }
Set-Content -Path $override -Encoding ascii -Value "[application]`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=`"$testDirName`"`n"
try {
# Import first so class_name scripts and resources are registered.
& $godot --headless --path $root --import 2>&1 | Out-Null

$gutArgs = @("-gdir=res://tests/unit", "-ginclude_subdirs", "-gexit", "-gpre_run_script=res://tests/helpers/pre_run.gd")
if ($Select) { $gutArgs += "-gselect=$Select" }
if ($Test) { $gutArgs += "-gunit_test_name=$Test" }
$out = & $godot --headless --path $root -s addons/gut/gut_cmdln.gd @gutArgs 2>&1 | ForEach-Object { "$_" }
$code = $LASTEXITCODE
} finally {
    Remove-Item -Path $override -ErrorAction SilentlyContinue
    $lock.ReleaseMutex()
}
$out | Write-Output
# GUT skips scripts that fail to parse and can still exit 0: treat any script error as a failure.
if ($out -match "SCRIPT ERROR|Parse Error|Failed to load script|Could not find script matching") {
    Write-Output "run_tests: script errors found -> FAIL"
    if ($code -eq 0) { $code = 1 }
}
exit $code
