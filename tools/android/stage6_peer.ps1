param(
 [ValidateRange(0,999999)][int]$Code=0,
 [ValidateRange(1024,65535)][int]$Port=36541,
 [switch]$Team,[switch]$Hold,[switch]$Idle,
 [Parameter(Mandatory)][string]$Godot
)
$ErrorActionPreference='Stop'
if ($Code -ne 0 -and $Code -lt 100000){throw 'Use 0 to host or a six-digit room number'}
$root=(Resolve-Path "$PSScriptRoot/../../..").Path
$role=if($Code){'guest'}else{'host'}
$dir="$root/logs/stage6-pc/$Port-$role-$PID"
$old=$env:APPDATA
$oldLocal=$env:LOCALAPPDATA
try {
 $env:APPDATA="$dir/profile"
 $env:LOCALAPPDATA="$dir/local"
 New-Item -ItemType Directory -Path $env:APPDATA,$env:LOCALAPPDATA -Force | Out-Null
 $opts=@("$Code","$Port")
 if ($Team){$opts+='--team'}
 if ($Hold){$opts+='--hold'}
 if ($Idle){$opts+='--idle'}
 Write-Output "PC_LOG $dir/peer.log"
 & $Godot --headless --max-fps 60 --path "$PSScriptRoot/../.." --log-file "$dir/peer.log" --script "$PSScriptRoot/stage6_peer.gd" -- @opts
 $status=$LASTEXITCODE
} finally {
 $env:APPDATA=$old
 $env:LOCALAPPDATA=$oldLocal
}
exit $status
