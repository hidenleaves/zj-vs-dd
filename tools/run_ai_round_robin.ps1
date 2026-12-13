param(
    [string]$GodotBin = $env:GODOT_BIN,
    [int]$Matches = 1000,
    [int]$Workers = 0,
    [int]$MaxFrames = 7200,
    [ValidateSet('mirror','cross','all')]
    [string]$Mode = 'mirror',
    [switch]$DisableAdvancedMaster,
    [string]$OutputRoot = ''
)

$ErrorActionPreference = 'Stop'
$project = Split-Path $PSScriptRoot -Parent
if (-not $GodotBin) {
    $GodotBin = 'C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe'
}
if (-not (Test-Path -LiteralPath $GodotBin)) {
    throw "Godot console executable not found: $GodotBin"
}
$logical = [Environment]::ProcessorCount
if ($Workers -le 0) {
    $Workers = [math]::Min([math]::Max(1, $logical), 16)
}
$Workers = [math]::Min([math]::Max(10, $Workers), $Matches * 10)
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if (-not $OutputRoot) {
    $OutputRoot = 'C:\Users\admin\Documents\Codex\2026-12-13\du\outputs'
}
$runDir = Join-Path $OutputRoot "ai-round-robin-$stamp"
$shardDir = Join-Path $runDir 'shards'
$logDir = Join-Path $runDir 'logs'
New-Item -ItemType Directory -Force -Path $shardDir, $logDir | Out-Null

$pairs = @(
    @(0,1), @(0,2), @(0,3), @(0,4),
    @(1,2), @(1,3), @(1,4),
    @(2,3), @(2,4),
    @(3,4)
)
$lanesForPair = @{}
for ($pairIndex = 0; $pairIndex -lt $pairs.Count; $pairIndex++) {
    $lanes = 0
    for ($worker = $pairIndex; $worker -lt $Workers; $worker += $pairs.Count) {
        $lanes++
    }
    $lanesForPair[$pairIndex] = [math]::Max(1, $lanes)
}

Write-Output "AI_ROUND_ROBIN_START workers=$Workers logical=$logical matches_per_pair=$Matches mode=$Mode total_matches=$($Matches * 10)"
$started = Get-Date
$processes = @()
for ($worker = 0; $worker -lt $Workers; $worker++) {
    $pairIndex = $worker % $pairs.Count
    $lane = [math]::Floor($worker / $pairs.Count)
    $laneCount = $lanesForPair[$pairIndex]
    $left = $pairs[$pairIndex][0]
    $right = $pairs[$pairIndex][1]
    $shard = Join-Path $shardDir ("pair-{0}-{1}-shard-{2}-of-{3}.json" -f $left,$right,$lane,$laneCount)
    $stdout = Join-Path $logDir ("worker-{0}.log" -f $worker)
    $stderr = Join-Path $logDir ("worker-{0}.err" -f $worker)
    $args = @(
        '--headless',
        '--audio-driver', 'Dummy',
        '--script', 'res://tests/benchmark_ai_shard.gd',
        '--',
        "--left=$left",
        "--right=$right",
        "--shard=$lane",
        "--shards=$laneCount",
        "--matches=$Matches",
        "--max-frames=$MaxFrames",
        "--mode=$Mode",
        "--advanced-master=$([int](-not $DisableAdvancedMaster))",
        "--out=$shard"
    )
    $processes += Start-Process -FilePath $GodotBin `
        -ArgumentList $args `
        -WorkingDirectory $project `
        -WindowStyle Hidden `
        -RedirectStandardOutput $stdout `
        -RedirectStandardError $stderr `
        -PassThru
}

$remaining = $processes.Count
foreach ($process in $processes) {
    [void]$process.WaitForExit()
    $remaining--
    if ($process.ExitCode -ne 0) {
        Write-Warning "AI worker $($process.Id) exited $($process.ExitCode)"
    }
    Write-Output "AI_WORKER_DONE remaining=$remaining pid=$($process.Id) exit=$($process.ExitCode)"
}
$elapsed = (Get-Date) - $started

$pairResults = @{}
foreach ($file in Get-ChildItem -LiteralPath $shardDir -Filter '*.json') {
    $data = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json
    $key = "{0}-{1}" -f $data.left,$data.right
    if (-not $pairResults.ContainsKey($key)) {
        $pairResults[$key] = [ordered]@{
            left = [int]$data.left
            right = [int]$data.right
            matches = 0
            left_wins = 0
            right_wins = 0
            draws = 0
            timeouts = 0
            total_frames = 0
            elapsed_ms = 0
            role_pairs = @{}
        }
    }
    $entry = $pairResults[$key]
    $entry.matches += [int]$data.matches
    $entry.left_wins += [int]$data.left_wins
    $entry.right_wins += [int]$data.right_wins
    $entry.draws += [int]$data.draws
    $entry.timeouts += [int]$data.timeouts
    $entry.total_frames += [int]$data.total_frames
    $entry.elapsed_ms = [math]::Max([int]$entry.elapsed_ms,[int]$data.elapsed_ms)
    foreach ($roleProperty in $data.role_pairs.PSObject.Properties) {
        $roleKey = $roleProperty.Name
        if (-not $entry.role_pairs.ContainsKey($roleKey)) {
            $entry.role_pairs[$roleKey] = [ordered]@{
                matches = 0
                left_wins = 0
                right_wins = 0
                draws = 0
                timeouts = 0
            }
        }
        $roleEntry = $entry.role_pairs[$roleKey]
        $roleData = $roleProperty.Value
        $roleEntry.matches += [int]$roleData.matches
        $roleEntry.left_wins += [int]$roleData.left_wins
        $roleEntry.right_wins += [int]$roleData.right_wins
        $roleEntry.draws += [int]$roleData.draws
        $roleEntry.timeouts += [int]$roleData.timeouts
    }
}

$levels = 5
$matrix = New-Object 'object[,]' $levels,$levels
$levelWins = New-Object int[] $levels
$levelLosses = New-Object int[] $levels
$levelDraws = New-Object int[] $levels
$levelTimeouts = New-Object int[] $levels
foreach ($entry in $pairResults.Values) {
    $matrix[$entry.left,$entry.right] = [pscustomobject]@{
        matches = $entry.matches
        left_win_rate = [math]::Round($entry.left_wins / [double]$entry.matches, 4)
        right_win_rate = [math]::Round($entry.right_wins / [double]$entry.matches, 4)
        draw_rate = [math]::Round($entry.draws / [double]$entry.matches, 4)
        timeout_rate = [math]::Round($entry.timeouts / [double]$entry.matches, 4)
        timeouts = $entry.timeouts
    }
    $matrix[$entry.right,$entry.left] = [pscustomobject]@{
        matches = $entry.matches
        left_win_rate = [math]::Round($entry.right_wins / [double]$entry.matches, 4)
        right_win_rate = [math]::Round($entry.left_wins / [double]$entry.matches, 4)
        draw_rate = [math]::Round($entry.draws / [double]$entry.matches, 4)
        timeout_rate = [math]::Round($entry.timeouts / [double]$entry.matches, 4)
        timeouts = $entry.timeouts
    }
    $levelWins[$entry.left] += $entry.left_wins
    $levelLosses[$entry.left] += $entry.right_wins
    $levelDraws[$entry.left] += $entry.draws
    $levelWins[$entry.right] += $entry.right_wins
    $levelLosses[$entry.right] += $entry.left_wins
    $levelDraws[$entry.right] += $entry.draws
    $levelTimeouts[$entry.left] += $entry.timeouts
    $levelTimeouts[$entry.right] += $entry.timeouts
}

$names = @('简单','普通','困难','专家','大师')
$summary = [ordered]@{
    generated_at = (Get-Date).ToString('o')
    workers = $Workers
    logical_processors = $logical
    mode = $Mode
    matches_per_pair = $Matches
    total_matches = $Matches * 10
    wall_seconds = [math]::Round($elapsed.TotalSeconds, 2)
    pairs = @($pairResults.Values)
    level_totals = @(
        for ($level = 0; $level -lt $levels; $level++) {
            [ordered]@{
                level = $level
                name = $names[$level]
                wins = $levelWins[$level]
                losses = $levelLosses[$level]
                draws = $levelDraws[$level]
                timeouts = $levelTimeouts[$level]
                win_rate = [math]::Round($levelWins[$level] / [double]($levelWins[$level] + $levelLosses[$level] + $levelDraws[$level] + $levelTimeouts[$level]), 4)
            }
        }
    )
    matrix = $matrix
}
$jsonPath = Join-Path $runDir 'ai_round_robin.json'
$summary | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $jsonPath -Encoding utf8

$lines = [System.Collections.Generic.List[string]]::new()
$lines.Add("AI round robin: $Matches matches per pair, $($Matches * 10) total, mode $Mode")
$lines.Add("Workers: $Workers / logical processors: $logical")
$lines.Add("Wall time: $([math]::Round($elapsed.TotalSeconds,2)) seconds")
$lines.Add('')
$lines.Add('Level total rates:')
for ($level = 0; $level -lt $levels; $level++) {
    $rate = [math]::Round($levelWins[$level] / [double]($levelWins[$level] + $levelLosses[$level] + $levelDraws[$level] + $levelTimeouts[$level]) * 100, 2)
    $lines.Add(("{0}  W{1} L{2} D{3} T{4}  {5}%" -f $names[$level],$levelWins[$level],$levelLosses[$level],$levelDraws[$level],$levelTimeouts[$level],$rate))
}
$lines.Add('')
$lines.Add('Pair results, row win rate vs column:')
$lines.Add('         简单    普通    困难    专家    大师')
for ($row = 0; $row -lt $levels; $row++) {
    $cells = @()
    for ($column = 0; $column -lt $levels; $column++) {
        if ($row -eq $column) {
            $cells += '   -  '
        } else {
            $cells += ('{0,6:F1}%' -f ($matrix[$row,$column].left_win_rate * 100))
        }
    }
    $lines.Add(("{0}  {1}" -f $names[$row],($cells -join ' ')))
}
$textPath = Join-Path $runDir 'ai_round_robin.txt'
$lines | Set-Content -LiteralPath $textPath -Encoding utf8
Write-Output "AI_ROUND_ROBIN_OK"
Write-Output "JSON=$jsonPath"
Write-Output "TEXT=$textPath"
$lines
