#Requires -Version 7.2
<#
Publish a signed Android release to JD through an existing, host-key-checked SSH connection.
Only release.json, release.json.sig and the signed manifest's missing blocks are sent.
#>
param(
  [Parameter(Mandatory)][string]$Release,
  [Parameter(Mandatory)][string]$IdentityFile,
  [Parameter(Mandatory)][string]$PublicKey,
  [string]$Python="python"
)
$ErrorActionPreference="Stop"
$Release=(Resolve-Path -LiteralPath $Release).Path
& $Python -B "$PSScriptRoot/verify-release.py" "$Release" "$PublicKey"
if ($LASTEXITCODE) {throw "Invalid local distribution"}
$plan=Get-Content -Raw -LiteralPath "$Release/release.json" | ConvertFrom-Json
$seq=[int]$plan.sequence
if ($seq -le 0 -or $plan.sequence -ne $seq){throw "Invalid sequence"}
$dest="root@117.72.147.114"
$opts=@("-o","BatchMode=yes","-o","StrictHostKeyChecking=yes","-o","ConnectTimeout=10","-i",$IdentityFile)
$existing= & ssh @opts -p 443 $dest "cd /var/lib/zjdd-android/chunks && ls -1"
if ($LASTEXITCODE){throw "No connection to mirror"}
$paths=@('release.json','release.json.sig')
foreach ($digest in $plan.platforms.android.chunks.sha256){
    if ($digest -cnotmatch '^[0-9a-f]{64}$'){throw "Unexpected block name"}
    if ($digest -notin $existing -and "chunks/$digest" -notin $paths){$paths+="chunks/$digest"}
}
Write-Output "New blocks: $($paths.Count-2)"
$id=[guid]::NewGuid().ToString("N")
$name="upload-$seq-$id.tar"
$tar=Join-Path ([IO.Path]::GetTempPath()) $name
try {
    if ($paths.Count -gt 420){throw "Too many blocks for this Windows tar command"}
    & tar.exe -cf $tar -C $Release $paths
    if ($LASTEXITCODE){throw "Archive failed"}
    $sha=(Get-FileHash -LiteralPath $tar -Algorithm SHA256).Hash.ToLower()
    & scp @opts -P 443 $tar "$($dest):/opt/zjdd-android/$name"
    if ($LASTEXITCODE){throw "Upload interrupted"}
    & ssh @opts -p 443 $dest "/opt/zjdd-android/activate-upload.sh $seq $id $sha"
    if ($LASTEXITCODE){throw "Mirror did not confirm activation"}
    $served= & curl.exe --fail --silent --show-error --max-time 15 "https://117.72.147.114:18443/android/release.json"
    if ($LASTEXITCODE -or ($served|ConvertFrom-Json).platforms.android.sha256 -ne $plan.platforms.android.sha256){throw "Verify active endpoint"}
    Write-Output "Active Android $($plan.version) sequence $seq"
} finally {
    if(Test-Path -LiteralPath $tar){Remove-Item -LiteralPath $tar}
}
