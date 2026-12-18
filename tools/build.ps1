# Builds the game for friends (one Windows exe, zipped) and the friends server (a Linux
# program for Intel/AMD, and a game pack that runs with Godot on anything, e.g. ARM), and checks the result.
#   powershell -NoProfile -File tools/build.ps1
#   ... -Preview    the same as a preview of the next version, beside the stable one: export\preview, with saves of its own (the folder
#                   RedlineGarage-preview), a protocol of its own ("rg-...-preview"), and marked as one in the title and the web page
# Needs the Godot export templates of the same version (Editor > Manage Export Templates).
param([switch]$NoRun, [switch]$Preview)  # -NoRun: only build; the packaged game isn't started for its self-test
$ErrorActionPreference = "Continue"
$root = Split-Path -Parent $PSScriptRoot
$godot = $env:GODOT
if (-not $godot) { $godot = [Environment]::GetEnvironmentVariable("GODOT", "User") }
if (-not $godot) { Write-Error "Set GODOT to the Godot console exe"; exit 2 }
if (Test-Path (Join-Path $root "override.cfg")) { Write-Error "Tests are running here (override.cfg) - build when they are done"; exit 2 }
$project = Join-Path $root "project.godot"
$stable = Join-Path $root "export\project.godot.stable"  # project.godot as it was, while a preview is being built
function Restore-Project {
    if (-not (Test-Path $stable)) { return }
    if ([IO.File]::ReadAllText($project).Contains("config/preview=true")) { [IO.File]::WriteAllBytes($project, [IO.File]::ReadAllBytes($stable)) }
    Remove-Item $stable
}
Restore-Project  # in case the build before this one was killed on the way
$version = (Select-String -Path (Join-Path $root "project.godot") -Pattern 'config/version="(.*)"').Matches[0].Groups[1].Value
$mark = ""; $out = Join-Path $root "export"
if ($Preview) { $mark = "-preview"; $out = Join-Path $out "preview" }
$win = Join-Path $out "windows"
$srv = Join-Path $out "server"
New-Item -ItemType Directory -Force $win, $srv | Out-Null
Set-Content -Path (Join-Path $root "export\.gdignore") -Value ""  # or Godot packs what it built into the next build
$exe = Join-Path $win "RedlineGarage$mark.exe"
$bin = Join-Path $srv "redline-garage-server.x86_64"
$pck = Join-Path $out "RedlineGarage-$version$mark-server.pck"
$web = Join-Path $out "web"  # the browser version, its files named after the version so no browser keeps an old one
$tag = "redline-" + ($version -replace "\.", "") + $mark
Remove-Item $web -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $web | Out-Null
Remove-Item $exe, $bin, $pck -ErrorAction SilentlyContinue

try {
if ($Preview) {
    $bytes = [IO.File]::ReadAllBytes($project)
    [IO.File]::WriteAllBytes($stable, $bytes)
    $text = [Text.Encoding]::UTF8.GetString($bytes)
    $line = 'config/version="' + $version + '"'
    $more = $line, 'config/preview=true', 'config/use_custom_user_dir=true', 'config/custom_user_dir_name="RedlineGarage-preview"' -join "`n"
    [IO.File]::WriteAllText($project, $text.Replace($line, $more), (New-Object Text.UTF8Encoding $false))
}
& $godot --headless --path $root --import 2>&1 | Out-Null
foreach ($p in @(@("Windows", $exe), @("Linux server", $bin), @("Web", (Join-Path $web "$tag.html")))) {
    $log = & $godot --headless --path $root --export-release $p[0] $p[1] 2>&1 | ForEach-Object { "$_" }
    if (-not (Test-Path $p[1])) { $log | Select-Object -Last 15 | Write-Output; Write-Output "build: $($p[0]) FAILED"; exit 1 }
}
$log = & $godot --headless --path $root --export-pack "Linux server" $pck 2>&1 | ForEach-Object { "$_" }
if (-not (Test-Path $pck)) { $log | Select-Object -Last 15 | Write-Output; Write-Output "build: server pack FAILED"; exit 1 }
} finally {  # also when an export failed (exit) or was stopped with Ctrl+C
    Restore-Project
}
Move-Item (Join-Path $web "$tag.html") (Join-Path $web "index.html")
if ($Preview) {
    $index = Join-Path $web "index.html"
    $page = [IO.File]::ReadAllText($index); $head = '<meta charset="utf-8">'
    if (-not $page.Contains($head)) { Write-Output "build: the web page can't be marked as a preview FAILED"; exit 1 }
    [IO.File]::WriteAllText($index, $page.Replace($head, $head + "`n" + '<meta name="redline-build" content="preview">'), (New-Object Text.UTF8Encoding $false))
}
Copy-Item (Join-Path $root "web\player.js") (Join-Path $web "$tag.player.js")
Copy-Item (Join-Path $root "web\app.webmanifest") $web
# The packaged game checks its own content (files only found by listing folders are easy to lose).
if (-not $NoRun) {
$t = Start-Process -FilePath $exe -ArgumentList "--headless", "--", "--selftest" -PassThru -Wait -WindowStyle Hidden
if ($t.ExitCode -ne 0) { Write-Output "build: self-test FAILED ($($t.ExitCode))"; exit 1 }
} else { Write-Output "build: self-test skipped (-NoRun)" }
$zip = Join-Path $out "RedlineGarage-$version$mark-windows.zip"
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
