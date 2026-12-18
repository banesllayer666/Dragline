# Pictures of the game's screens, without a window and away from the real saves (see tools/preview.gd).
#   powershell -NoProfile -File tools/preview.ps1 race wangan kanzai_raijin kanzai_gale C:/tmp/race.png
$root = Split-Path -Parent $PSScriptRoot
$godot = $env:GODOT
if (-not $godot) { $godot = [Environment]::GetEnvironmentVariable("GODOT", "User") }
if (-not $godot) { $godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $godot) { Write-Error "Godot not found: set GODOT to the Godot console exe"; exit 2 }
$override = Join-Path $root "override.cfg"
if (Test-Path $override) { Write-Error "override.cfg exists - tests or another preview are running"; exit 2 }
$dir = "redline_garage_preview_" + (Split-Path -Leaf $root)  # one per copy of the project, so two can draw at once
$user = Join-Path $env:APPDATA $dir
if (Test-Path $user) { Remove-Item -Recurse -Force $user }
Set-Content -Path $override -Encoding ascii -Value "[application]`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=`"$dir`"`n"
try { & $godot --headless --path $root -s tools/preview.gd -- @args } finally { Remove-Item -Path $override -ErrorAction SilentlyContinue }
