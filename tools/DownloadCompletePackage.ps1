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
$downloadVersion = $version
$desktop = if ($DesktopOverride) { $DesktopOverride } else { [Environment]::GetFolderPath('Desktop') }
if (-not $desktop) {
    $desktop = $project
}
$desktop = [System.IO.Path]::GetFullPath($desktop)
$zipPath = Join-Path $desktop $assetName
$partialPath = "$zipPath.partial"

function Get-AvailablePackageDirectory {
    param([Parameter(Mandatory = $true)][string]$BasePath)

    if (-not (Test-Path -LiteralPath $BasePath)) {
        return $BasePath
    }
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    for ($attempt = 0; $attempt -lt 100; $attempt++) {
        $suffix = if ($attempt -eq 0) { $stamp } else { "$stamp-$attempt" }
        $candidate = "$BasePath-$suffix"
        if (-not (Test-Path -LiteralPath $candidate)) {
            return $candidate
        }
    }
    throw "Could not find an available package directory below $desktop."
}

function Assert-PathInsideDesktop {
    param([Parameter(Mandatory = $true)][string]$Path)

    $desktopPrefix = $desktop.TrimEnd(
        [System.IO.Path]::DirectorySeparatorChar,
        [System.IO.Path]::AltDirectorySeparatorChar
    ) + [System.IO.Path]::DirectorySeparatorChar
    $resolved = [System.IO.Path]::GetFullPath($Path)
    if (-not $resolved.StartsWith(
        $desktopPrefix,
        [System.StringComparison]::OrdinalIgnoreCase
    )) {
        throw "Refusing to modify a path outside the desktop: $resolved"
    }
    return $resolved
}

Write-Host "Downloading $assetName" -ForegroundColor Cyan
Write-Host $url
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
try {
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $partialPath
} catch {
    $status = $null
    if ($_.Exception.Response) {
        $status = [int]$_.Exception.Response.StatusCode
    }
    if ($status -ne 404) {
        throw
    }
    Write-Warning "Version $version is not published yet. Looking up the latest complete release package."
    $assetPage = Invoke-WebRequest -UseBasicParsing `
        -Headers @{ 'User-Agent' = 'zj-vs-dd-launcher' } `
        -Uri 'https://github.com/hidenleaves/zj-vs-dd/releases/expanded_assets/client-latest'
    $versions = [regex]::Matches(
        $assetPage.Content,
        'releases/download/client-latest/zj-vs-dd-([\d.]+)-win64\.zip'
    ) | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
    $downloadVersion = $versions | Sort-Object { [version]$_ } -Descending | Select-Object -First 1
    if (-not $downloadVersion) {
        throw "Version $version is not published and no complete release package was found."
    }
    $assetName = "zj-vs-dd-$downloadVersion-win64.zip"
    $zipPath = Join-Path $desktop $assetName
    $partialPath = "$zipPath.partial"
    Write-Host "Falling back to published version $downloadVersion" -ForegroundColor Yellow
    $fallbackUrl = "https://github.com/hidenleaves/zj-vs-dd/releases/download/client-latest/$assetName"
    Write-Host $fallbackUrl
    Invoke-WebRequest -UseBasicParsing -Uri $fallbackUrl -OutFile $partialPath
}
Move-Item -LiteralPath $partialPath -Destination $zipPath -Force

$basePackageDir = Join-Path $desktop "zj-vs-dd-$downloadVersion"
$stagingName = ".zj-vs-dd-$downloadVersion-extracting-$PID-$(Get-Random -Minimum 1000 -Maximum 9999)"
$stagingDir = Assert-PathInsideDesktop (Join-Path $desktop $stagingName)
Write-Host "Extracting to a private staging directory" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $stagingDir | Out-Null
try {
    Expand-Archive -LiteralPath $zipPath -DestinationPath $stagingDir -Force
} catch {
    if (Test-Path -LiteralPath $stagingDir) {
        $safeStagingDir = Assert-PathInsideDesktop $stagingDir
        Remove-Item -LiteralPath $safeStagingDir -Recurse -Force
    }
    throw
}
$stagedExe = Join-Path $stagingDir 'versus.exe'
$stagedPck = Join-Path $stagingDir 'versus.pck'
$stagedLauncher = Join-Path $stagingDir 'launch-game.cmd'
if (-not (Test-Path -LiteralPath $stagedExe) -or
    -not (Test-Path -LiteralPath $stagedPck) -or
    -not (Test-Path -LiteralPath $stagedLauncher)) {
    throw 'The downloaded package is incomplete.'
}

$packageDir = Get-AvailablePackageDirectory $basePackageDir
while ($true) {
    try {
        [System.IO.Directory]::Move($stagingDir, $packageDir)
        break
    } catch [System.IO.IOException] {
        if (-not (Test-Path -LiteralPath $packageDir)) {
            throw
        }
        $packageDir = Get-AvailablePackageDirectory $basePackageDir
    }
}
if ($packageDir -ne $basePackageDir) {
    Write-Host "An existing installation was preserved. Using $packageDir" -ForegroundColor Yellow
}
$gameExe = Join-Path $packageDir 'versus.exe'
$gamePck = Join-Path $packageDir 'versus.pck'
$launcher = Join-Path $packageDir 'launch-game.cmd'
if (-not (Test-Path -LiteralPath $gameExe) -or
    -not (Test-Path -LiteralPath $gamePck) -or
    -not (Test-Path -LiteralPath $launcher)) {
    throw 'The downloaded package is incomplete.'
}

if ($NoLaunch) {
    Write-Host "zj vs dd $downloadVersion is ready in $packageDir" -ForegroundColor Green
} else {
    Write-Host "Starting zj vs dd $downloadVersion" -ForegroundColor Green
    Start-Process -FilePath $launcher -WorkingDirectory $packageDir
}
exit 0
