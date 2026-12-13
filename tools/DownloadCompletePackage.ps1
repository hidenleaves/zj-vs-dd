param(
    [string]$DesktopOverride = '',
    [switch]$NoLaunch
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$projectFile = Join-Path $project 'project.godot'
$projectText = Get-Content -LiteralPath $projectFile -Raw
$match = [regex]::Match($projectText, '(?m)^config/version="([^"]+)"')
if (-not $match.Success) {
    throw 'Cannot read the client version from project.godot.'
}
$version = $match.Groups[1].Value
$assetName = "zj-vs-dd-$version-win64.zip"
$url = "https://github.com/hidenleaves/zj-vs-dd/releases/latest/download/$assetName"
$desktop = if ($DesktopOverride) { $DesktopOverride } else { [Environment]::GetFolderPath('Desktop') }
if (-not $desktop) {
    $desktop = $project
}
$packageDir = Join-Path $desktop "zj-vs-dd-$version"
$zipPath = Join-Path $desktop $assetName
$partialPath = "$zipPath.partial"

Write-Host "Downloading $assetName" -ForegroundColor Cyan
Write-Host $url
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $partialPath
Move-Item -LiteralPath $partialPath -Destination $zipPath -Force

Write-Host "Extracting to $packageDir" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $packageDir | Out-Null
Expand-Archive -LiteralPath $zipPath -DestinationPath $packageDir -Force
$gameExe = Join-Path $packageDir 'versus.exe'
$gamePck = Join-Path $packageDir 'versus.pck'
$launcher = Join-Path $packageDir 'launch-game.cmd'
if (-not (Test-Path -LiteralPath $gameExe) -or
    -not (Test-Path -LiteralPath $gamePck) -or
    -not (Test-Path -LiteralPath $launcher)) {
    throw 'The downloaded package is incomplete.'
}

Write-Host "Starting zj vs dd $version" -ForegroundColor Green
if (-not $NoLaunch) {
    Start-Process -FilePath $launcher -WorkingDirectory $packageDir
}
exit 0
