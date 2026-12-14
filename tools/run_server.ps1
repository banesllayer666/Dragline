# Runs the friends server headless on this PC.
#   powershell -NoProfile -File tools/run_server.ps1 -Key <group key> [-Port 7777]
param([Parameter(Mandatory = $true)][string]$Key, [int]$Port = 7777)
$root = Split-Path -Parent $PSScriptRoot
$godot = $env:GODOT
if (-not $godot) { $godot = [Environment]::GetEnvironmentVariable("GODOT", "User") }
if (-not $godot) { $godot = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $godot) { Write-Error "Godot not found: set GODOT to the Godot console exe or put godot on PATH"; exit 2 }
& $godot --headless --path $root -s res://src/net/server_main.gd -- --key $Key --port $Port
exit $LASTEXITCODE
