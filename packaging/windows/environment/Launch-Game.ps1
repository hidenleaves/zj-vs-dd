param(
    [switch]$SelfTest,
    [switch]$NoDialog,
    [string]$GameExeOverride = '',
    [string]$GamePckOverride = '',
    [string]$StateDirOverride = '',
    [string[]]$AdditionalArguments = @()
)

$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$appRoot = Split-Path -Parent $scriptDir
$gameExe = if ($GameExeOverride) { $GameExeOverride } else { Join-Path $appRoot 'versus.exe' }
$gamePck = if ($GamePckOverride) { $GamePckOverride } else { Join-Path $appRoot 'versus.pck' }

if ($StateDirOverride) {
    $stateDir = $StateDirOverride
} elseif ($env:LOCALAPPDATA) {
    $stateDir = Join-Path $env:LOCALAPPDATA 'zj-vs-dd'
} else {
    $stateDir = Join-Path $env:TEMP 'zj-vs-dd'
}
$logDir = Join-Path $stateDir 'logs'
$modeFile = Join-Path $stateDir 'renderer.txt'
New-Item -ItemType Directory -Force -Path $stateDir, $logDir | Out-Null

function Show-LauncherMessage {
    param(
        [string]$Message,
        [string]$Title = 'zj vs dd',
        [string]$Icon = 'Error'
    )
    if ($NoDialog) {
        Write-Output "[$Title] $Message"
    } else {
        Add-Type -AssemblyName System.Windows.Forms
        [System.Windows.Forms.MessageBox]::Show(
            $Message,
            $Title,
            [System.Windows.Forms.MessageBoxButtons]::OK,
            [System.Windows.Forms.MessageBoxIcon]::$Icon
        ) | Out-Null
    }
}

function Get-EnvironmentSnapshot {
    $snapshot = [ordered]@{
        timestamp = (Get-Date).ToString('o')
        app_root = $appRoot
        windows = [System.Environment]::OSVersion.VersionString
        windows_build = [System.Environment]::OSVersion.Version.Build
        os_64_bit = [System.Environment]::Is64BitOperatingSystem
        process_64_bit = [System.Environment]::Is64BitProcess
        powershell = $PSVersionTable.PSVersion.ToString()
        game_exe = $gameExe
        game_exe_exists = Test-Path -LiteralPath $gameExe
        game_pck = $gamePck
        game_pck_exists = Test-Path -LiteralPath $gamePck
        preferred_mode = if (Test-Path -LiteralPath $modeFile) { (Get-Content -LiteralPath $modeFile -Raw).Trim() } else { '' }
        d3dcompiler_47 = Test-Path -LiteralPath (Join-Path $env:SystemRoot 'System32\d3dcompiler_47.dll')
        gpu = @()
    }
    try {
        $snapshot.gpu = @(
            Get-CimInstance Win32_VideoController -ErrorAction Stop |
                Select-Object Name, DriverVersion, DriverDate, AdapterRAM
        )
    } catch {
        $snapshot.gpu_error = $_.Exception.Message
    }
    return $snapshot
}

function Get-PreferredMode {
    if (Test-Path -LiteralPath $modeFile) {
        $stored = (Get-Content -LiteralPath $modeFile -Raw).Trim().ToLowerInvariant()
        if ($stored -in @('opengl3', 'angle')) {
            return $stored
        }
    }
    return 'opengl3'
}

function Save-PreferredMode {
    param([string]$Mode)
    Set-Content -LiteralPath $modeFile -Value $Mode -Encoding ascii
}

function Quote-ProcessArgument {
    param([string]$Value)
    if ($Value -match '[\s"]') {
        return '"' + $Value.Replace('"', '\"') + '"'
    }
    return $Value
}

function Start-EngineAttempt {
    param(
        [string]$Mode,
        [int]$Index
    )
    $driver = if ($Mode -eq 'angle') { 'opengl3_angle' } else { 'opengl3' }
    $stamp = (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + "-" + $PID
    $engineLog = Join-Path $logDir ("engine-$stamp-$Index-$Mode.log")
    $stdoutLog = Join-Path $logDir ("stdout-$stamp-$Index-$Mode.log")
    $stderrLog = Join-Path $logDir ("stderr-$stamp-$Index-$Mode.log")
    $arguments = @(
        '--rendering-method', 'gl_compatibility',
        '--rendering-driver', $driver,
        '--log-file', $engineLog
    )
    if ($AdditionalArguments.Count -gt 0) {
        $arguments += $AdditionalArguments
    }
    $argumentLine = ($arguments | ForEach-Object { Quote-ProcessArgument $_ }) -join ' '
    $process = Start-Process -FilePath $gameExe `
        -ArgumentList $argumentLine `
        -WorkingDirectory $appRoot `
        -RedirectStandardOutput $stdoutLog `
        -RedirectStandardError $stderrLog `
        -PassThru

    $exitedEarly = $process.WaitForExit(6000)
    if (-not $exitedEarly) {
        Save-PreferredMode $Mode
        return [pscustomobject]@{
            success = $true
            mode = $Mode
            exit_code = $null
            log = $engineLog
        }
    }

    [void]$process.WaitForExit()
    $process.Refresh()
    $exitCode = $process.ExitCode
    $failureText = ''
    foreach ($candidate in @($engineLog, $stderrLog, $stdoutLog)) {
        if (Test-Path -LiteralPath $candidate) {
            $failureText += Get-Content -LiteralPath $candidate -Raw -ErrorAction SilentlyContinue
        }
    }
    $hasFailure = ($null -ne $exitCode -and $exitCode -ne 0) -or
        $failureText -match '(?im)^ERROR:|SCRIPT ERROR|Failed to initialize'
    if (-not $hasFailure) {
        Save-PreferredMode $Mode
    }
    return [pscustomobject]@{
        success = (-not $hasFailure)
        mode = $Mode
        exit_code = $exitCode
        log = $engineLog
    }
}

$snapshot = Get-EnvironmentSnapshot
if ($SelfTest) {
    $snapshot | ConvertTo-Json -Depth 5
    exit 0
}

if (-not $snapshot.game_exe_exists) {
    Show-LauncherMessage "versus.exe is missing. Extract the complete package before launching.`n`nPath: $gameExe"
    exit 2
}
if (-not $snapshot.game_pck_exists) {
    Show-LauncherMessage "versus.pck is missing. The update may be incomplete. Extract the complete package again.`n`nPath: $gamePck"
    exit 3
}
if (-not $snapshot.os_64_bit) {
    Show-LauncherMessage "This game requires 64-bit Windows 10 or 11. The current system is 32-bit."
    exit 4
}
if ([System.Environment]::OSVersion.Version.Build -lt 17763) {
    Show-LauncherMessage "This Windows version is too old. Windows 10 or 11 64-bit is required.`n`nCurrent version: $($snapshot.windows)"
    exit 5
}

$preferred = Get-PreferredMode
$modes = if ($preferred -eq 'angle') { @('angle', 'opengl3') } else { @('opengl3', 'angle') }
$failures = @()
$index = 0
foreach ($mode in $modes) {
    $index += 1
    try {
        $result = Start-EngineAttempt -Mode $mode -Index $index
        if ($result.success) {
            exit 0
        }
        $failures += $result
    } catch {
        $failures += [pscustomobject]@{
            success = $false
            mode = $mode
            exit_code = -1
            log = $_.Exception.Message
        }
    }
}

$diagnosis = Join-Path $stateDir 'environment-report.txt'
$failureLines = @(
    'zj vs dd launch failed',
    "System: $($snapshot.windows)",
    "64-bit OS: $($snapshot.os_64_bit)",
    "Preferred mode: $preferred",
    '',
    'Launch attempts:'
)
foreach ($failure in $failures) {
    $failureLines += "Mode=$($failure.mode) ExitCode=$($failure.exit_code) Log=$($failure.log)"
}
$failureLines += ''
$failureLines += 'Update the graphics driver, then run the environment diagnostics launcher.'
$failureLines += "Report path: $diagnosis"
Set-Content -LiteralPath $diagnosis -Value $failureLines -Encoding utf8
Show-LauncherMessage ($failureLines -join "`n")
exit 6
