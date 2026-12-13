param(
    [switch]$NoOpen
)

$ErrorActionPreference = 'Continue'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$appRoot = Split-Path -Parent $scriptDir
$projectRoot = Split-Path -Parent (Split-Path -Parent $appRoot)
$sourceCheckout = (Test-Path -LiteralPath (Join-Path $projectRoot 'project.godot')) -and
    -not (Test-Path -LiteralPath (Join-Path $appRoot 'versus.exe'))
$stateDir = if ($env:LOCALAPPDATA) {
    Join-Path $env:LOCALAPPDATA 'zj-vs-dd'
} else {
    Join-Path $env:TEMP 'zj-vs-dd'
}
New-Item -ItemType Directory -Force -Path $stateDir | Out-Null
$report = Join-Path $stateDir 'environment-report.txt'
$lines = [System.Collections.Generic.List[string]]::new()

function Add-ReportLine {
    param([string]$Line = '')
    $lines.Add($Line)
}

Add-ReportLine 'zj vs dd environment diagnostics'
Add-ReportLine "Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Add-ReportLine "Application directory: $appRoot"
Add-ReportLine "Runtime status: $(if ($sourceCheckout) { 'source checkout; runtime files are intentionally absent' } else { 'extracted game package' })"
Add-ReportLine "System version: $([System.Environment]::OSVersion.VersionString)"
Add-ReportLine "Windows build: $([System.Environment]::OSVersion.Version.Build)"
Add-ReportLine "64-bit OS: $([System.Environment]::Is64BitOperatingSystem)"
Add-ReportLine "PowerShell: $($PSVersionTable.PSVersion)"
Add-ReportLine "D3DCompiler 47: $(Test-Path -LiteralPath (Join-Path $env:SystemRoot 'System32\d3dcompiler_47.dll'))"
Add-ReportLine ''
Add-ReportLine 'Graphics adapters:'
try {
    Get-CimInstance Win32_VideoController -ErrorAction Stop |
        ForEach-Object {
            Add-ReportLine "- $($_.Name) | Driver $($_.DriverVersion) | $($_.DriverDate)"
        }
} catch {
    Add-ReportLine "- Query failed: $($_.Exception.Message)"
}
Add-ReportLine ''
Add-ReportLine 'Files:'
foreach ($name in @('versus.exe', 'versus.pck', 'environment\Launch-Game.ps1')) {
    $path = Join-Path $appRoot $name
    if (Test-Path -LiteralPath $path) {
        $hash = if ($name -eq 'versus.pck') { (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash } else { '' }
        Add-ReportLine "- $name | $((Get-Item -LiteralPath $path).Length) bytes | $hash"
    } else {
        Add-ReportLine "- $name | missing"
    }
}
if ($sourceCheckout) {
    Add-ReportLine ''
    Add-ReportLine 'This is the source repository, not the extracted player package.'
    Add-ReportLine "Project root: $projectRoot"
    Add-ReportLine 'Run the game or download launcher from the project root. It downloads the complete release package to the Desktop.'
}
Add-ReportLine ''
Add-ReportLine 'Security products:'
try {
    Get-CimInstance -Namespace 'root/SecurityCenter2' -ClassName AntiVirusProduct -ErrorAction Stop |
        ForEach-Object { Add-ReportLine "- $($_.displayName) | $($_.productState)" }
} catch {
    Add-ReportLine '- Unavailable'
}
Add-ReportLine ''
Add-ReportLine 'Recent launch logs:'
$logDir = Join-Path $stateDir 'logs'
if (Test-Path -LiteralPath $logDir) {
    Get-ChildItem -LiteralPath $logDir -Filter '*.log' |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 6 |
        ForEach-Object {
            Add-ReportLine "- $($_.Name) | $($_.Length) bytes | $($_.LastWriteTime)"
        }
} else {
    Add-ReportLine '- None'
}

$lines | Set-Content -LiteralPath $report -Encoding utf8
if ($sourceCheckout) {
    Write-Host 'Source checkout detected. Runtime files are expected in the downloaded complete package.' -ForegroundColor Yellow
    Write-Host "Open the launcher from: $projectRoot" -ForegroundColor Yellow
}
if (-not $NoOpen) {
    Start-Process -FilePath notepad.exe -ArgumentList "`"$report`""
}
exit 0
