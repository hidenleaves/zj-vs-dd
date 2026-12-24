param(
    [string]$GodotBin = $env:GODOT_BIN,
    [switch]$Editor,
    [switch]$LocalDuel,
    [switch]$ImportOnly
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
# Godot resolves the GUI font before it runs the first project scan. Import
# just that font in a disposable project with the same res:// path first.
# This leaves the user's project.godot and override.cfg untouched.
function Initialize-ProjectFont {
    $font = 'assets/fonts/NotoSansSC-VF.ttf'
    $source = Join-Path $project $font
    $remap = Get-Content -Raw -Encoding UTF8 -LiteralPath ($source + '.import')
    if ($remap -notmatch '(?m)^path="res://\.godot/imported/(NotoSansSC-VF\.ttf-[a-f0-9]+\.fontdata)"') {
        throw 'Missing NotoSansSC import destination. Check the font import configuration.'
    }
    $leaf = $Matches[1]
    $cache = [IO.Directory]::CreateDirectory((Join-Path $project '.godot/imported')).FullName
    $target = Join-Path $cache $leaf
    if (Test-Path -LiteralPath $target -PathType Leaf) { return }
    $tempRoot = (Resolve-Path -LiteralPath ([IO.Path]::GetTempPath())).ProviderPath
    $stage = Join-Path $tempRoot ('zjdd-font-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $stage -ErrorAction Stop | Out-Null
    try {
        Set-Content -LiteralPath (Join-Path $stage 'project.godot') -Encoding ascii -Value 'config_version=5'
        [IO.Directory]::CreateDirectory((Join-Path $stage 'assets/fonts')) | Out-Null
        Copy-Item -LiteralPath $source, ($source + '.import') -Destination (Join-Path $stage 'assets/fonts')
        $fontLog = Join-Path $project 'artifacts/import-font.log'
        & $GodotBin --headless --path $stage --import --log-file $fontLog
        if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $fontLog -Pattern '^\s*(SCRIPT ERROR|ERROR):')) {
            throw 'Godot font import failed. See artifacts/import-font.log.'
        }
        $prepared = Join-Path (Join-Path $stage '.godot/imported') $leaf
        if (-not (Test-Path -LiteralPath $target)) { [IO.File]::Copy($prepared, $target, $false) }
    } finally {
        $actual = (Resolve-Path -LiteralPath $stage).ProviderPath
        if ($actual -eq $stage -and (Split-Path -Parent $actual) -eq $tempRoot.TrimEnd('\') -and
                (Split-Path -Leaf $actual) -match '^zjdd-font-[a-f0-9]{32}$' -and
                -not ((Get-Item -LiteralPath $actual).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            Remove-Item -LiteralPath $actual -Recurse -Force
        }
    }
}
Initialize-ProjectFont
# A fresh clone needs imports and class-name registration before running.
& $GodotBin --headless --path $project --editor --import --log-file (Join-Path $project 'artifacts/import.log')
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed. See artifacts/import.log.' }
$errors = Select-String -Path (Join-Path $project 'artifacts/import.log') -Pattern '^\s*(SCRIPT ERROR|ERROR):'
if ($errors) { throw 'Godot import logged errors; see artifacts/import.log.' }
if ($ImportOnly) { exit 0 }
if ($LocalDuel) {
    & $GodotBin --path $project --log-file (Join-Path $project 'artifacts/arena.log') --script res://tools/local_duel.gd
} elseif ($Editor) {
    & $GodotBin --path $project --editor
} else {
    & $GodotBin --path $project --log-file (Join-Path $project 'artifacts/window.log')
}
exit $LASTEXITCODE
