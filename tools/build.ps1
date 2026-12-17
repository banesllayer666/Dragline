# Builds the game for friends (one Windows exe, zipped) and the friends server (a Linux
# program for Intel/AMD, and a game pack that runs with Godot on anything, e.g. ARM), and checks the result.
#   powershell -NoProfile -File tools/build.ps1
# Needs the Godot export templates of the same version (Editor > Manage Export Templates).
param([switch]$NoRun)  # -NoRun: only build; the packaged game isn't started for its self-test
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
$godot = $env:GODOT
if (-not $godot) { $godot = [Environment]::GetEnvironmentVariable("GODOT", "User") }
if (-not $godot) { Write-Error "Set GODOT to the Godot console exe"; exit 2 }
if (Test-Path (Join-Path $root "override.cfg")) { Write-Error "Tests are running here (override.cfg) - build when they are done"; exit 2 }
$version = (Select-String -Path (Join-Path $root "project.godot") -Pattern 'config/version="(.*)"').Matches[0].Groups[1].Value
$win = Join-Path $root "export\windows"
$srv = Join-Path $root "export\server"
New-Item -ItemType Directory -Force $win, $srv | Out-Null
Set-Content -Path (Join-Path $root "export\.gdignore") -Value ""  # or Godot packs what it built into the next build
$exe = Join-Path $win "RedlineGarage.exe"
$bin = Join-Path $srv "redline-garage-server.x86_64"
$pck = Join-Path $root "export\RedlineGarage-$version-server.pck"
$web = Join-Path $root "export\web"  # the browser version, its files named after the version so no browser keeps an old one
$tag = "redline-" + ($version -replace "\.", "")
Remove-Item $web -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $web | Out-Null
Remove-Item $exe, $bin, $pck -ErrorAction SilentlyContinue

& $godot --headless --path $root --import 2>&1 | Out-Null
foreach ($p in @(@("Windows", $exe), @("Linux server", $bin), @("Web", (Join-Path $web "$tag.html")))) {
    $log = & $godot --headless --path $root --export-release $p[0] $p[1] 2>&1 | ForEach-Object { "$_" }
    if (-not (Test-Path $p[1])) { $log | Select-Object -Last 15 | Write-Output; Write-Output "build: $($p[0]) FAILED"; exit 1 }
}
$log = & $godot --headless --path $root --export-pack "Linux server" $pck 2>&1 | ForEach-Object { "$_" }
if (-not (Test-Path $pck)) { $log | Select-Object -Last 15 | Write-Output; Write-Output "build: server pack FAILED"; exit 1 }
Move-Item (Join-Path $web "$tag.html") (Join-Path $web "index.html")
Copy-Item (Join-Path $root "web\player.js") (Join-Path $web "$tag.player.js")
Copy-Item (Join-Path $root "web\app.webmanifest") $web
# The packaged game checks its own content (files only found by listing folders are easy to lose).
if (-not $NoRun) {
$t = Start-Process -FilePath $exe -ArgumentList "--headless", "--", "--selftest" -PassThru -Wait -WindowStyle Hidden
if ($t.ExitCode -ne 0) { Write-Output "build: self-test FAILED ($($t.ExitCode))"; exit 1 }
} else { Write-Output "build: self-test skipped (-NoRun)" }
$zip = Join-Path $root "export\RedlineGarage-$version-windows.zip"
# A virus scanner may hold the new exe for a while: try for up to a minute.
Remove-Item $zip -ErrorAction SilentlyContinue
for ($i = 0; $i -lt 30 -and -not (Test-Path $zip); $i++) {
    try { Compress-Archive -Path $exe -DestinationPath $zip -ErrorAction Stop } catch { Remove-Item $zip -ErrorAction SilentlyContinue; Start-Sleep 2 }
}
if (-not (Test-Path $zip)) { Write-Output "build: could not zip $exe (in use?)"; exit 1 }
Write-Output "build: OK  $zip  ($([math]::Round((Get-Item $zip).Length / 1MB)) MB)"
Write-Output "build: OK  $bin"
Write-Output "build: OK  $pck"
Write-Output "build: OK  $web"
