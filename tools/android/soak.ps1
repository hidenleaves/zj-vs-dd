#Requires -Version 7.2
# This starts an unattended local CPU match loop on an installed debug APK.
param(
    [Parameter(Mandatory)][string]$Serial,
    [string]$Adb = "$PSScriptRoot/../../../toolchain/sdk/platform-tools/adb.exe",
    [string]$OutDir = "$PSScriptRoot/../../../logs/soak-$(Get-Date -Format yyyyMMdd-HHmmss)"
)
$ErrorActionPreference='Stop'
$app='org.zjvsdd.mobile.debug'
$target=@('-s',$Serial)
if ((& $Adb @target get-state) -ne 'device') { throw 'Connect an authorized test device.' }
if (!(& $Adb @target shell dumpsys package $app | Select-String 'versionCode=([89]|\d{2,})\s')) { throw 'Install V0.6 debug or later.' }
New-Item -ItemType Directory -Path $OutDir | Out-Null
& $Adb @target shell am force-stop $app
& $Adb @target shell run-as $app touch files/qa_soak_once
if ($LASTEXITCODE) { throw 'Cannot arm local debug session.' }
& $Adb @target shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p $app
$gamePid=(& $Adb @target shell pidof $app)
if (!$gamePid) { throw 'No game process' }
$seen=[Collections.Generic.HashSet[string]]::new()
$clock=[Diagnostics.Stopwatch]::StartNew()
$progress=0
for ($i=0; $clock.Elapsed.TotalMinutes -lt 65; $i++) {
    Start-Sleep -Seconds 15
    $events=& $Adb @target logcat -d "--pid=$gamePid" -s godot
    foreach ($line in $events) {
        if ($line -notmatch 'SOAK|ERROR|WARNING|MOBILE_DISPLAY' -or !$seen.Add($line)) { continue }
        Add-Content "$OutDir/events.txt" $line
        if ($line -match 'SOAK COMPLETE ms=(\d+)' -and [long]$Matches[1] -ge 1800000) { Write-Output $line; return }
        if ($line -match 'SOAK (match=|elapsed_ms=)') { $progress=$clock.Elapsed.TotalSeconds }
        if ($line -match 'SCRIPT ERROR|SOAK (ticket failure|missing)') { throw $line }
    }
    if ((& $Adb @target shell pidof $app) -ne $gamePid) { throw 'Game exited before completion.' }
    if ($clock.Elapsed.TotalSeconds-$progress -gt 90) { throw 'No progress. Check focus, pause and engine logs.' }
    $mem=(& $Adb @target shell dumpsys meminfo $app | Select-String 'TOTAL PSS:').Line
    $battery=(& $Adb @target shell dumpsys battery | Select-String 'temperature|level|USB powered') -join ' '
    $thermal=(& $Adb @target shell dumpsys thermalservice | Select-String 'Thermal Status:' | Select-Object -First 1).Line
    "$i $($clock.Elapsed) $mem $battery $thermal" | Add-Content "$OutDir/monitor.txt"
    $layer=(& $Adb @target shell dumpsys SurfaceFlinger --list | Where-Object { $_ -match '^SurfaceView.*org\.zjvsdd\.mobile\.debug.*BLAST' } | Select-Object -Last 1)
    if ($layer) { & $Adb @target shell "dumpsys SurfaceFlinger --latency '$layer'" > "$OutDir/frames$i.txt" }
}
throw 'Timed out before 30 active minutes.'
