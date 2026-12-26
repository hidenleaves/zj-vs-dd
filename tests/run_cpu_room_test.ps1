param(
    [string]$GodotBin = $env:GODOT_BIN,
    [ValidateSet('enet', 'ws')]
    [string]$Transport = 'enet',
    [int]$Level = 0,
    [switch]$Team,
    [switch]$Moqianji,
    [switch]$Perch
)
$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
if (-not $GodotBin) {
    $GodotBin = 'C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe'
}
if (-not (Test-Path -LiteralPath $GodotBin)) {
    throw 'Godot not found. Pass -GodotBin or set GODOT_BIN.'
}
$art = Join-Path $project 'artifacts'
New-Item -ItemType Directory -Force -Path $art | Out-Null
$serverLog = Join-Path $art 'cpu_server.log'
$clientLog = Join-Path $art 'cpu_client.log'
foreach ($file in @($serverLog, $clientLog)) {
    Remove-Item -LiteralPath $file -ErrorAction SilentlyContinue
}

$serverPort = 32481
$panelPort = 32482
$clientHost = if ($Transport -eq 'ws') { 'ws://127.0.0.1' } else { '127.0.0.1' }
$serverArgs = '--headless --path "{0}" --log-file "{1}" -- --server --bind 127.0.0.1 --port {2} --panel {3} --panel-bind 127.0.0.1 --transport {4}' -f $project, $serverLog, $serverPort, $panelPort, $Transport
$server = Start-Process -FilePath $GodotBin -ArgumentList $serverArgs -PassThru -WindowStyle Hidden
$client = $null
try {
    $ready = $false
    $end = (Get-Date).AddSeconds(20)
    while ((Get-Date) -lt $end) {
        if (Test-Path -LiteralPath $serverLog) {
            $text = Get-Content -LiteralPath $serverLog -Raw
            if ($text -match 'SERVER_READY') { $ready = $true; break }
        }
        Start-Sleep -Milliseconds 200
    }
    if (-not $ready) { throw 'server did not print SERVER_READY within 20s' }

    $cArgs = '--headless --path "{0}" --log-file "{1}" --script res://tests/test_cpu_room_client.gd -- --host {3} --port {2} --level {4}' -f $project, $clientLog, $serverPort, $clientHost, $Level
    if ($Team) { $cArgs += " --team" }
    if ($Moqianji) { $cArgs += " --moqianji" }
    if ($Perch) { $cArgs += " --perch" }
    $client = Start-Process -FilePath $GodotBin -ArgumentList $cArgs -PassThru -WindowStyle Hidden
    $cDone = $client.WaitForExit(150000)
    if (-not $cDone) { Stop-Process -Id $client.Id -Force -Confirm:$false -ErrorAction SilentlyContinue }
    $cExit = if ($cDone) { $client.ExitCode } else { -1 }

    $cText = if (Test-Path -LiteralPath $clientLog) { Get-Content -LiteralPath $clientLog -Raw } else { '' }
    $cOk = $cText -match 'CPU_CLIENT_OK'
    $cResult = ($cText -split "\r?\n" | Where-Object { $_ -match '^CPU_CLIENT_RESULT ' } | Select-Object -Last 1)
    $serverText = if (Test-Path -LiteralPath $serverLog) { Get-Content -LiteralPath $serverLog -Raw } else { '' }
    $serverErrors = @(($serverText -split "\r?\n") | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })
    $clientErrors = @(($cText -split "\r?\n") | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })

    $problems = New-Object System.Collections.Generic.List[string]
    if (-not $cDone) { $problems.Add('cpu client did not exit in 150s') }
    if (-not $cOk) { $problems.Add('cpu client did not print CPU_CLIENT_OK') }
    if ($cDone -and $cExit -ne 0) { $problems.Add("cpu client exit code $cExit") }
    if (-not $cResult) { $problems.Add('cpu client has no CPU_CLIENT_RESULT') }
    if ($serverText -notmatch 'ROOM_CPU') { $problems.Add('server did not log ROOM_CPU') }
    if ($serverText -notmatch 'ROUND_OVER') { $problems.Add('server did not log ROUND_OVER') }
    if ($serverText -notmatch 'ROOM_CLOSE') { $problems.Add('server did not log ROOM_CLOSE after host left') }
    foreach ($line in $serverErrors) { $problems.Add("server log: $line") }
    foreach ($line in $clientErrors) { $problems.Add("client log: $line") }

    if ($Moqianji) { $cArgs += " --moqianji" }
    if ($Perch) { $cText -split "\r?\n" | Where-Object { $_ -match "^CPU_LEDGE" } }
    Write-Output "CPU_CLIENT_RESULT $cResult"
    if ($problems.Count -gt 0) {
        foreach ($problem in $problems) { Write-Output "PROBLEM $problem" }
        Write-Output 'CPU_ROOM_TEST_FAILED'
        exit 1
    }
    Write-Output 'CPU_ROOM_TEST_OK'
} finally {
    foreach ($process in @($client, $server)) {
        if ($process -ne $null -and -not $process.HasExited) {
            Stop-Process -Id $process.Id -Force -Confirm:$false -ErrorAction SilentlyContinue
        }
    }
}
