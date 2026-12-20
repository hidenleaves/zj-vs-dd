param([string]$GodotBin=$env:GODOT_BIN, [switch]$Render)
$ErrorActionPreference='Stop'
$project=Split-Path $PSScriptRoot -Parent
$dir=Join-Path $project 'artifacts'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$peers=@()
$reports=@()
$replayTag=[Guid]::NewGuid().ToString('N')
try {
    foreach ($role in @('host','guest')){
        $file=Join-Path $dir "net-$role.log"
        $reports+=$file
        $display=if ($Render) {'--position 3000,0 --resolution 1280x720 --audio-driver Dummy'} else {'--headless'}
        $options='{0} --path "{1}" --log-file "{2}" --script res://tests/test_online.gd -- {3} --loopback-test --replays={4}' -f $display,$project,$file,$role,$replayTag
        $peers+=Start-Process -FilePath $GodotBin -WindowStyle Hidden -PassThru -ArgumentList $options
        if ($role -eq 'host'){Start-Sleep -Milliseconds 1150}
    }
    $last=''
    $failed=$false
    foreach ($peer in $peers){
        if (-not $peer.WaitForExit(95000)){throw 'Direct duel timed out'}
        if ($peer.ExitCode -ne 0){$failed=$true}
    }
    foreach ($report in $reports){
        $t=Get-Content -LiteralPath $report
        $t|Where-Object {$_ -match '^(SYNC|TWO_RECORDINGS|ONLINE_OK|FAIL|ERROR:|SCRIPT ERROR:)'}|Select-Object -First 12
        $sync=($t|Where-Object {$_ -match '^SYNC '})|Select-Object -First 1
        if (-not $sync -or ($last -and $last -ne $sync) -or -not ($t -match '^TWO_RECORDINGS') -or -not ($t -match '^ONLINE_OK') -or ($t -match '^\s*(FAIL |ERROR:|SCRIPT ERROR:)')){$failed=$true}
        $last=$sync
    }
    if ($failed){throw 'Direct duel endpoints did not both pass with identical results'}
}finally{
    foreach ($peer in $peers){
        if ($peer -and -not $peer.HasExited){Stop-Process -Id $peer.Id -Force -Confirm:$false}
    }
}
