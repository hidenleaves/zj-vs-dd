param(
    [ValidateSet('2772x1272','2460x1080','1920x1080','2160x1080','2400x1080','2520x1080','2560x1600')]
    [string]$Size = '2772x1272',
    [ValidateRange(0.25,1.0)]
    [double]$Scale = 0.5,
    [string]$GodotBin = $env:GODOT_BIN,
    [switch]$Verify
)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
if (-not $GodotBin) {
    $GodotBin = 'C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe'
}
if (-not (Test-Path -LiteralPath $GodotBin -PathType Leaf)) {
    throw 'Set GODOT_BIN to the Godot 4.8 stable console executable.'
}
if (-not (Test-Path -LiteralPath (Join-Path $project '.godot/uid_cache.bin'))) {
    & (Join-Path $PSScriptRoot 'start.ps1') -GodotBin $GodotBin -ImportOnly
    if ($LASTEXITCODE -ne 0) { throw 'Project import failed.' }
}
$width, $height = $Size.Split('x')
$resolution = '{0}x{1}' -f [Math]::Round([int]$width*$Scale), [Math]::Round([int]$height*$Scale)
$dir = Join-Path $project 'artifacts'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$options = @('--path', $project, '--windowed', '--resolution', $resolution,
    '--log-file', (Join-Path $dir "mobile-preview-$Size.log"))
if ($Verify) {
    $options += @('--script','res://tests/test_mobile_display.gd','--audio-driver','Dummy')
}
Write-Host "Desktop aspect preview $Size at $resolution. Android input and performance require device testing."
& $GodotBin @options '--' '--mobile-preview'
exit $LASTEXITCODE