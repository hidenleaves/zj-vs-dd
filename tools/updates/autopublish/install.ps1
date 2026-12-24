#Requires -Version 7.2
param(
    [Parameter(Mandatory)][string]$Config,
    [Parameter(Mandatory)][int]$Sequence,
    [string]$HomeDir="$HOME/AppData/Local/ZJDD-AutoPublish",
    [switch]$CheckCredentials,
    [switch]$RegisterOnly
)
$ErrorActionPreference='Stop'
$taskName='ZJDD-Android-Delta-Push'
$Config=(Resolve-Path -LiteralPath $Config).Path
$cfg=Get-Content -LiteralPath $Config -Raw | ConvertFrom-Json
$python=$cfg.python
if ($CheckCredentials) {
    $password=ConvertTo-SecureString ((Get-Content -Raw -LiteralPath "$($cfg.sign)/pass.dpapi").Trim())
    try {
        $env:ZJDD_SIGN_PASSWORD=[Net.NetworkCredential]::new('', $password).Password
        & $python -B "$PSScriptRoot/install.py" $Config $HomeDir $Sequence --check-credentials
        if ($LASTEXITCODE) {throw 'Local signing credentials do not match'}
    } finally {
        $env:ZJDD_SIGN_PASSWORD=$null
        $password.Dispose()
    }
    return
}
if (Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue) {throw 'The updater is already registered'}
if (!$RegisterOnly) {
    & $python -B "$PSScriptRoot/install.py" $Config $HomeDir $Sequence
    if ($LASTEXITCODE) {throw 'Local installation failed'}
}
$worker=Join-Path $HomeDir 'tools/updates/autopublish/worker.py'
if (!(Test-Path -LiteralPath $worker -PathType Leaf)) {throw 'Missing installed worker'}
$pythonw=Join-Path (Split-Path -Parent $python) 'pythonw.exe'
if (!(Test-Path -LiteralPath $pythonw -PathType Leaf)) {throw 'Missing windowless Python interpreter'}
$action=New-ScheduledTaskAction -Execute $pythonw -Argument ('-E -s -B "{0}" "{1}"' -f $worker,$HomeDir) -WorkingDirectory $HomeDir
$trigger=New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 2)
$user=New-ScheduledTaskPrincipal -UserId ([System.Security.Principal.WindowsIdentity]::GetCurrent().Name) -LogonType Interactive -RunLevel Limited
$settings=New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1)
Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Principal $user -Settings $settings -Description 'Publish signed ZJ VS DD Android deltas after verified local Git pushes. No pushes, no release.' | Select-Object TaskName,State
