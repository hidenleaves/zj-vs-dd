param([string]$GodotBin=$env:GODOT_BIN, [switch]$Render,[switch]$Series,[switch]$Team,[switch]$Shenbaiye,[switch]$Moqianji,[switch]$Bond,[string]$LogDirectory)
$ErrorActionPreference='Stop'
if ($Shenbaiye -and -not $Team) {throw '-Shenbaiye requires -Team.'}
if ($Bond -and ($Team -or $Moqianji -or $Shenbaiye)) {throw 'Use -Bond alone or with -Series.'}
$project=Split-Path $PSScriptRoot -Parent
$dir=if ($LogDirectory) {[IO.Path]::GetFullPath($LogDirectory)} else {Join-Path $project 'artifacts'}
if ($Shenbaiye) {$dir=Join-Path $dir ('direct-shenbaiye-' + [Guid]::NewGuid().ToString('N'))}
New-Item -ItemType Directory -Force -Path $dir | Out-Null
if ($Moqianji) {$dir=Join-Path $dir ('direct-moqianji-' + [Guid]::NewGuid().ToString('N'))}
if ($Moqianji) {New-Item -ItemType Directory -Force -Path $dir | Out-Null}
$peers=@()
$test=if($Team){'test_team_direct'}else{'test_online'}
$reports=@()
$replayTag=[Guid]::NewGuid().ToString('N')
try {
    foreach ($role in @('host','guest')){
        $file=Join-Path $dir "net-$role.log"
        $reports+=$file
        $display=if ($Render) {'--position 3000,0 --resolution 1280x720 --audio-driver Dummy'} else {'--headless'}
        $options='{0} --path "{1}" --log-file "{2}" --script res://tests/{5}.gd -- {3} --loopback-test --replays={4}' -f $display,$project,$file,$role,$replayTag,$test
        if ($LogDirectory) {$options+=' --test-output "'+$dir+'"'}
        if ($Bond) {$options+=' --bond'}
        if ($Series) {$options+=' --series'}
        if ($Shenbaiye) {$options+=' --shenbaiye'}
        if ($Moqianji) {$options+=' --moqianji'}
        $peers+=Start-Process -FilePath $GodotBin -WindowStyle Hidden -PassThru -ArgumentList $options
        if ($role -eq 'host'){Start-Sleep -Milliseconds 1150}
    }
    $last=''
    $failed=$false
    foreach ($peer in $peers){
        if (-not $peer.WaitForExit($(if($Team){175000}else{95000}))){throw 'Direct duel timed out'}
        if ($peer.ExitCode -ne 0){$failed=$true}
    }
    foreach ($report in $reports){
        $t=Get-Content -LiteralPath $report
        if ($Bond) {
            $gates=@($t | Where-Object {$_ -match '^BOND_GATE '})
            if ($gates.Count -ne 1 -or $gates[0] -cne 'BOND_GATE protocol=44 bond=sword locked=420 fight=421 silent_tail=true moved=true') {$failed=$true}
            $gates
        }
        $t|Where-Object {$_ -match '^(SYNC|TWO_RECORDINGS|ONLINE_OK|TEAM_DIRECT_OK|FAIL|ERROR:|SCRIPT ERROR:)'}|Select-Object -First 12
        $sync=($t|Where-Object {$_ -match '^SYNC '})|Select-Object -First 1
        $complete=if ($Team){$t -match '^TEAM_DIRECT_OK'}else{($t -match '^TWO_RECORDINGS') -and ($t -match '^ONLINE_OK')}
        if (-not $sync -or ($last -and $last -ne $sync) -or -not $complete -or ($t -match '^\s*(FAIL |ERROR:|SCRIPT ERROR:)')){$failed=$true}
        $last=$sync
    }
    if ($failed){throw 'Direct duel endpoints did not both pass with identical results'}
}finally{
    foreach ($peer in $peers){
        if ($peer -and -not $peer.HasExited){Stop-Process -Id $peer.Id -Force -Confirm:$false}
    }
}
