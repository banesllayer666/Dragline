# Plays whole careers by themselves and prints how they went (tools/campaign_play.gd says what can be asked).
#   powershell -NoProfile -File tools/campaign.ps1 decent,good,greedy 1,2,3 normal 400 [out.json]
$root = Split-Path -Parent $PSScriptRoot
$godot = $env:GODOT
if (-not $godot) { $godot = [Environment]::GetEnvironmentVariable("GODOT", "User") }
if (-not $godot) { $godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $godot) { Write-Error "Godot not found: set GODOT to the Godot console exe"; exit 2 }
$override = Join-Path $root "override.cfg"
if (Test-Path $override) { Write-Error "override.cfg exists - tests or a preview are running"; exit 2 }
$dir = "redline_garage_campaign_" + ((Split-Path -Leaf $root) -replace "[^A-Za-z0-9]", "_")
$user = Join-Path $env:APPDATA $dir
if (Test-Path $user) { Remove-Item -Recurse -Force $user }
Set-Content -Path $override -Encoding ascii -Value "[application]`nconfig/use_custom_user_dir=true`nconfig/custom_user_dir_name=`"$dir`"`n"
try { & $godot --headless --path $root -s tools/campaign.gd -- @args } finally { Remove-Item -Path $override -ErrorAction SilentlyContinue }
