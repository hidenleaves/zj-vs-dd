param(
    [string]$GodotBin = $env:GODOT_BIN,
    [switch]$Editor
)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
if (-not $GodotBin) {
    $GodotBin = 'C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe'
}
if (-not (Test-Path -LiteralPath $GodotBin)) {
    throw 'Godot not found. Install official Godot 4.8 stable and pass -GodotBin or set GODOT_BIN.'
}
$version = & $GodotBin --version
if ($LASTEXITCODE -ne 0 -or $version -notmatch '^4\.8\.stable\.') {
    throw "Expected Godot 4.8 stable; got: $version"
}
New-Item -ItemType Directory -Force -Path (Join-Path $project 'artifacts') | Out-Null
# A fresh clone needs imports and class-name registration before running.
& $GodotBin --headless --path $project --editor --import --log-file (Join-Path $project 'artifacts/import.log')
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed. See artifacts/import.log.' }
$errors = Select-String -Path (Join-Path $project 'artifacts/import.log') -Pattern '^\s*(SCRIPT ERROR|ERROR):'
if ($errors) { throw 'Godot import logged errors; see artifacts/import.log.' }
if ($Editor) {
    & $GodotBin --path $project --editor
} else {
    & $GodotBin --path $project --log-file (Join-Path $project 'artifacts/window.log')
}
exit $LASTEXITCODE
