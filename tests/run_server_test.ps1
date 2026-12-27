param(
    [string]$GodotBin = $env:GODOT_BIN,
    [ValidateSet('enet', 'ws')]
    [string]$Transport = 'enet',
    [switch]$Team,
    [switch]$Series,
    [switch]$Finisher,
    [switch]$Card,
    [switch]$Yanchi,
    [switch]$Shenbaiye,
    [switch]$Moqianji,
    [switch]$GuardStep,
    [switch]$YanchiCard,
    [switch]$EarlyKO,
    [switch]$Bond,
    [string]$LogDirectory
)
$ErrorActionPreference = 'Stop'
if ($EarlyKO -and -not $YanchiCard) { throw '-EarlyKO requires -YanchiCard.' }
if ($Bond -and ($Finisher -or $Card -or $Team -or $GuardStep -or $Yanchi -or $YanchiCard -or $Shenbaiye -or $Moqianji)) {
    throw 'Use -Bond alone or with -Series.'
}
if ($Shenbaiye -and ($Finisher -or $Card -or $GuardStep -or $Yanchi -or $YanchiCard)) {
    throw 'Use -Shenbaiye alone or with -Team.'
}
if (@($Finisher, $Card, $Team, $GuardStep, $Yanchi, $YanchiCard | Where-Object { $_ }).Count -gt 1) {
    throw 'Run -YanchiCard, -Yanchi, -Card, -Finisher, -Team and -GuardStep as separate matches.'
}
$project = Split-Path $PSScriptRoot -Parent
if (-not $GodotBin) {
    $GodotBin = 'C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe'
}
if (-not (Test-Path -LiteralPath $GodotBin)) {
    throw 'Godot not found. Pass -GodotBin or set GODOT_BIN.'
}
$art = if ($LogDirectory) { [IO.Path]::GetFullPath($LogDirectory) } else { Join-Path $project 'artifacts' }
New-Item -ItemType Directory -Force -Path $art | Out-Null
if ($Yanchi -or $YanchiCard -or $Shenbaiye -or $Moqianji) {
    $prefix = if ($Moqianji) { 'moqianji-' } elseif ($Shenbaiye) { 'shenbaiye-' } else { 'yanchi-' }
    $art = Join-Path $art ($prefix + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $art | Out-Null
}
$serverLog = Join-Path $art 'server.log'
$clientALog = Join-Path $art 'server_client_a.log'
$clientBLog = Join-Path $art 'server_client_b.log'
foreach ($file in @($serverLog, $clientALog, $clientBLog)) {
    Remove-Item -LiteralPath $file -ErrorAction SilentlyContinue
}
$codeFile = "test_room_$([guid]::NewGuid().ToString('N')).txt"

$serverPort = 32477
$panelPort = 32478
$clientHost = if ($Transport -eq 'ws') { 'ws://127.0.0.1' } else { '127.0.0.1' }
$serverArgs = '--headless --path "{0}" --log-file "{1}" -- --server --bind 127.0.0.1 --port {2} --panel {3} --panel-bind 127.0.0.1 --transport {4}' -f $project, $serverLog, $serverPort, $panelPort, $Transport
$server = Start-Process -FilePath $GodotBin -ArgumentList $serverArgs -PassThru -WindowStyle Hidden
$clientA = $null
$clientB = $null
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
    if (-not $ready) {
        throw 'server did not print SERVER_READY within 20s'
    }

    $aArgs = '--headless --path "{0}" --log-file "{1}" --script res://tests/test_server_client.gd -- --client a --host {3} --port {2} --codefile {4}' -f $project, $clientALog, $serverPort, $clientHost, $codeFile
    $bArgs = '--headless --path "{0}" --log-file "{1}" --script res://tests/test_server_client.gd -- --client b --host {3} --port {2} --codefile {4}' -f $project, $clientBLog, $serverPort, $clientHost, $codeFile
    if ($LogDirectory) {
        $aArgs += ' --test-output "' + $art + '"'
        $bArgs += ' --test-output "' + $art + '"'
    }
    if ($Bond) {
        $aArgs += " --bond"
        $bArgs += " --bond"
    }
    if ($Series) { $aArgs += " --series"; $bArgs += " --series" }
    if ($Team) {
        $aArgs += " --team-flow"
        $bArgs += " --team-flow"
    }
    if ($Finisher) {
        $aArgs += " --finisher"
        $bArgs += " --finisher"
    }
    if ($Card) {
        $aArgs += " --card"
        $bArgs += " --card"
    }
    if ($Moqianji) {
        $aArgs += " --moqianji"
        $bArgs += " --moqianji"
    }
    if ($Yanchi) {
        $aArgs += " --yanchi"
        $bArgs += " --yanchi"
    }
    if ($Shenbaiye) {
        $aArgs += " --shenbaiye"
        $bArgs += " --shenbaiye"
    }
    if ($YanchiCard) {
        $aArgs += " --yanchi-card"
        $bArgs += " --yanchi-card"
        if ($EarlyKO) {
            $aArgs += " --early-ko"
            $bArgs += " --early-ko"
        }
    }
    if ($GuardStep) {
        $aArgs += " --guard-step"
        $bArgs += " --guard-step"
    }
    $clientA = Start-Process -FilePath $GodotBin -ArgumentList $aArgs -PassThru -WindowStyle Hidden
    Start-Sleep -Milliseconds 900
    $clientB = Start-Process -FilePath $GodotBin -ArgumentList $bArgs -PassThru -WindowStyle Hidden

    $aDone = $clientA.WaitForExit(120000)
    $bDone = $clientB.WaitForExit(120000)
    if (-not $aDone) { Stop-Process -Id $clientA.Id -Force -Confirm:$false -ErrorAction SilentlyContinue }
    if (-not $bDone) { Stop-Process -Id $clientB.Id -Force -Confirm:$false -ErrorAction SilentlyContinue }
    $aExit = if ($aDone) { $clientA.ExitCode } else { -1 }
    $bExit = if ($bDone) { $clientB.ExitCode } else { -1 }

    $aText = if (Test-Path -LiteralPath $clientALog) { Get-Content -LiteralPath $clientALog -Raw } else { '' }
    $bText = if (Test-Path -LiteralPath $clientBLog) { Get-Content -LiteralPath $clientBLog -Raw } else { '' }
    $aOk = $aText -match 'SERVER_CLIENT_OK role=a'
    $bOk = $bText -match 'SERVER_CLIENT_OK role=b'
    $aResult = ($aText -split "\r?\n" | Where-Object { $_ -match '^CLIENT_RESULT ' } | Select-Object -Last 1)
    $bResult = ($bText -split "\r?\n" | Where-Object { $_ -match '^CLIENT_RESULT ' } | Select-Object -Last 1)
    if ($aResult) { $aResult = $aResult -replace 'role=\S+', 'role=X' }
    if ($bResult) { $bResult = $bResult -replace 'role=\S+', 'role=X' }

    $panelOk = $false
    $panelHtmlOk = $false
    $panelName = ''
    try {
        $json = Invoke-WebRequest -Uri "http://127.0.0.1:$panelPort/status.json" -UseBasicParsing -TimeoutSec 5
        $data = $json.Content | ConvertFrom-Json
        $panelOk = ($json.StatusCode -eq 200) -and ($null -ne $data.rooms) -and ($null -ne $data.online)
        $panelName = [string]$data.name
        $page = Invoke-WebRequest -Uri "http://127.0.0.1:$panelPort/" -UseBasicParsing -TimeoutSec 5
        $panelHtmlOk = ($page.StatusCode -eq 200) -and ($page.Content -match '房间服务器')
    } catch {
        $panelOk = $false
        $panelHtmlOk = $false
    }

    $serverText = if (Test-Path -LiteralPath $serverLog) { Get-Content -LiteralPath $serverLog -Raw } else { '' }
    $serverErrors = @(($serverText -split "\r?\n") | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })
    $roundOver = $serverText -match 'ROUND_OVER'
    $peerHello = $serverText -match 'PEER_HELLO'

    $problems = New-Object System.Collections.Generic.List[string]
    if (-not $aDone) { $problems.Add('client A did not exit in 120s') }
    if (-not $bDone) { $problems.Add('client B did not exit in 120s') }
    if (-not $aOk) { $problems.Add('client A did not print SERVER_CLIENT_OK') }
    if (-not $bOk) { $problems.Add('client B did not print SERVER_CLIENT_OK') }
    if ($aDone -and $aExit -ne 0) { $problems.Add("client A exit code $aExit") }
    if ($bDone -and $bExit -ne 0) { $problems.Add("client B exit code $bExit") }
    if (-not $aResult) { $problems.Add('client A has no CLIENT_RESULT') }
    if (-not $bResult) { $problems.Add('client B has no CLIENT_RESULT') }
    if ($aResult -and $bResult -and $aResult -ne $bResult) {
        $problems.Add("client results differ:`n  A: $aResult`n  B: $bResult")
    }
    if ($Bond) {
        $expectedGate = 'BOND_GATE protocol=42 bond=tea locked=420 fight=421 silent_tail=true moved=true'
        $aGates = @($aText -split "\r?\n" | Where-Object { $_ -match '^BOND_GATE ' })
        $bGates = @($bText -split "\r?\n" | Where-Object { $_ -match '^BOND_GATE ' })
        if ($aGates.Count -ne 1 -or $bGates.Count -ne 1 -or $aGates[0] -cne $expectedGate -or $bGates[0] -cne $expectedGate) {
            $problems.Add("bond gate failed: A=$aGates B=$bGates")
        } else {
            Write-Output "BOTH_CLIENTS $expectedGate"
        }
    }
    if ($YanchiCard) {
        $aHits = @($aText -split "\r?\n" | Where-Object { $_ -match '^ROOM_SPEAR ' })
        $bHits = @($bText -split "\r?\n" | Where-Object { $_ -match '^ROOM_SPEAR ' })
        if ($aHits.Count -ne 8 -or $bHits.Count -ne 8 -or
            ($aHits -join "`n") -ne ($bHits -join "`n")) {
            $problems.Add("spear contacts missing or out of sync: A=$aHits B=$bHits")
        } else {
            foreach ($hit in $aHits) { Write-Output "BOTH_CLIENTS $hit" }
        }
    }
    if ($Card -or $YanchiCard) {
        $aCard = @($aText -split "\r?\n" | Where-Object { $_ -match '^ROOM_CARD ' })
        $bCard = @($bText -split "\r?\n" | Where-Object { $_ -match '^ROOM_CARD ' })
        if ($aCard.Count -ne 1 -or $bCard.Count -ne 1 -or $aCard[0] -ne $bCard[0] -or
            $aCard[0] -notmatch '^ROOM_CARD frame=[1-9]\d* tick=[1-9]\d* shown=180$') {
            $problems.Add("finisher card missing or out of sync: A=$aCard B=$bCard")
        } else {
            Write-Output "BOTH_CLIENTS $($aCard[0])"
        }
    }
    if ($GuardStep) {
        $aStep = @($aText -split "\r?\n" | Where-Object { $_ -match '^ROOM_GUARD_STEP ' })
        $bStep = @($bText -split "\r?\n" | Where-Object { $_ -match '^ROOM_GUARD_STEP ' })
        if ($aStep.Count -ne 1 -or $bStep.Count -ne 1 -or $aStep[0] -ne $bStep[0] -or
            $aStep[0] -notmatch '^ROOM_GUARD_STEP parry=[1-9]\d* frame=[1-9]\d* tick=[1-9]\d* side=1 direction=-1 digest=-?\d+$') {
            $problems.Add("guard step missing or out of sync: A=$aStep B=$bStep")
        } else {
            Write-Output "BOTH_CLIENTS $($aStep[0])"
        }
    }
    if (-not $panelOk) { $problems.Add('panel /status.json check failed') }
    if (-not $panelHtmlOk) { $problems.Add('panel / html check failed') }
    if (-not $roundOver) { $problems.Add('server did not log ROUND_OVER') }
    if (-not $peerHello) { $problems.Add('server did not log PEER_HELLO') }
    foreach ($line in $serverErrors) { $problems.Add("server log: $line") }
    $aErrors = @(($aText -split "\r?\n") | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })
    $bErrors = @(($bText -split "\r?\n") | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })
    foreach ($line in $aErrors) { $problems.Add("client A log: $line") }
    foreach ($line in $bErrors) { $problems.Add("client B log: $line") }

    Write-Output "CLIENT_A_RESULT $aResult"
    Write-Output "CLIENT_B_RESULT $bResult"
    Write-Output "PANEL name=$panelName json=$panelOk html=$panelHtmlOk"
    if ($problems.Count -gt 0) {
        foreach ($problem in $problems) { Write-Output "PROBLEM $problem" }
        Write-Output 'SERVER_TEST_FAILED'
        exit 1
    }
    Write-Output 'SERVER_TEST_OK'
} finally {
    foreach ($process in @($clientA, $clientB, $server)) {
        if ($process -ne $null -and -not $process.HasExited) {
            Stop-Process -Id $process.Id -Force -Confirm:$false -ErrorAction SilentlyContinue
        }
    }
}
