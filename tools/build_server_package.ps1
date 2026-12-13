param(
    [string]$GodotBin = $env:GODOT_BIN,
    [string]$Stage = '',
    [string]$Zip = ''
)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
if (-not $GodotBin) {
    $GodotBin = 'C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe'
}
if (-not (Test-Path -LiteralPath $GodotBin)) {
    throw 'Godot not found. Pass -GodotBin or set GODOT_BIN.'
}
$godotDir = Split-Path $GodotBin -Parent
$mainExe = Join-Path $godotDir 'Godot_v4.8-stable_win64.exe'
if (-not (Test-Path -LiteralPath $mainExe)) {
    throw "Godot main executable not found: $mainExe"
}
$stamp = Get-Date -Format 'yyyyMMdd'
if (-not $Stage) {
    $Stage = Join-Path ([Environment]::GetFolderPath('Desktop')) "zj-vs-dd-server-$stamp"
}
if (-not $Zip) {
    $Zip = "$Stage.zip"
}
if (Test-Path -LiteralPath $Stage) {
    Remove-Item -LiteralPath $Stage -Recurse -Force
}
New-Item -ItemType Directory -Path $Stage | Out-Null
$app = Join-Path $Stage 'app'
New-Item -ItemType Directory -Path $app | Out-Null

$exclude = @(
    (Join-Path $project '.git'),
    (Join-Path $project '.godot'),
    (Join-Path $project 'artifacts'),
    (Join-Path $project '.claude'),
    (Join-Path $project 'server'),
    (Join-Path $project 'tests'),
    (Join-Path $project 'docs\screenshots')
)
$robo = @($project, $app, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP', '/XD')
$robo += $exclude
$robo += '/XF'
$robo += @('start-claude.cmd', '*.log')
& robocopy @robo | Out-Null
if ($LASTEXITCODE -ge 8) {
    throw "robocopy failed with exit code $LASTEXITCODE"
}
if (-not (Test-Path -LiteralPath (Join-Path $app 'project.godot'))) {
    throw 'project.godot was not copied into the server package.'
}

$godotOut = Join-Path $Stage 'Godot'
New-Item -ItemType Directory -Path $godotOut | Out-Null
Copy-Item -LiteralPath $mainExe -Destination $godotOut
Copy-Item -LiteralPath $GodotBin -Destination $godotOut
Copy-Item -LiteralPath (Join-Path $project 'server\GODOT-LICENSE.txt') -Destination (Join-Path $godotOut 'LICENSE.txt')

foreach ($name in @('run-server.cmd', 'install-autostart.ps1', 'uninstall-autostart.ps1', 'README.md')) {
    Copy-Item -LiteralPath (Join-Path $project "server\$name") -Destination $Stage
}
New-Item -ItemType Directory -Path (Join-Path $Stage 'logs') | Out-Null
$buildInfo = @(
    "built: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
    'project: zj vs dd 0.2.0',
    'godot: 4.8.stable',
    'server flag: --server --port 24760 --panel 8080 --panel-bind 127.0.0.1'
)
Set-Content -LiteralPath (Join-Path $Stage 'BUILD.txt') -Value $buildInfo -Encoding UTF8

if (Test-Path -LiteralPath $Zip) {
    Remove-Item -LiteralPath $Zip -Force
}
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [System.IO.Compression.ZipFile]::Open($Zip, [System.IO.Compression.ZipArchiveMode]::Create)
if ($null -eq $archive) {
    throw "Could not create $Zip"
}
$base = (Resolve-Path -LiteralPath $Stage).Path
$files = Get-ChildItem -LiteralPath $Stage -Recurse -File
foreach ($file in $files) {
    $relative = $file.FullName.Substring($base.Length + 1).Replace('\', '/')
    $entry = $archive.CreateEntry($relative, [System.IO.Compression.CompressionLevel]::Optimal)
    $target = $entry.Open()
    $source = [System.IO.File]::OpenRead($file.FullName)
    try {
        $source.CopyTo($target)
    } finally {
        $source.Dispose()
        $target.Dispose()
    }
}
$archive.Dispose()

$size = [math]::Round((Get-Item -LiteralPath $Zip).Length / 1MB, 1)
$hash = (Get-FileHash -LiteralPath $Zip -Algorithm SHA256).Hash
Write-Output "SERVER_PACKAGE_OK"
Write-Output "STAGE=$Stage"
Write-Output "ZIP=$Zip"
Write-Output "FILES=$($files.Count)"
Write-Output "SIZE_MB=$size"
Write-Output "SHA256=$hash"
