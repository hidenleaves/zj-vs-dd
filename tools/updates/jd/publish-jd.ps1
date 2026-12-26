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
$apk=$plan.platforms.android
if ($plan.assets) {
    $format= & ssh @opts -p 443 $dest "/opt/zjdd-android/activate-upload.sh --assets-format"
    if ($LASTEXITCODE -or "$format" -ne "1"){throw "Install the media-aware mirror.py and activate-upload.sh before publishing"}
}
if ($apk.deltas) {
    $format= & ssh @opts -p 443 $dest "/opt/zjdd-android/activate-upload.sh --delta-format"
    if ($LASTEXITCODE -or "$format" -ne "1"){throw "Install the delta-aware mirror.py and activate-upload.sh before publishing"}
}
$existing= & ssh @opts -p 443 $dest "cd /var/lib/zjdd-android/chunks && ls -1"
if ($LASTEXITCODE){throw "No connection to mirror"}
$paths=@('release.json','release.json.sig')
$seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($digest in $existing){$null=$seen.Add($digest)}
foreach ($artifact in @($apk)+@($apk.deltas)+@($plan.assets)){
    if ($null -eq $artifact){continue}
    foreach ($digest in $artifact.chunks.sha256){
        if ($digest -cnotmatch '^[0-9a-f]{64}$'){throw "Unexpected block name"}
        if ($seen.Add($digest)){$paths+="chunks/$digest"}
    }
}
Write-Output "New blocks: $($paths.Count-2)"
$id=[guid]::NewGuid().ToString("N")
$name="upload-$seq-$id.tar"
$tar=Join-Path ([IO.Path]::GetTempPath()) $name
try {
    # Pass a UTF-8 file list to avoid the Windows command-line length limit.
    [IO.File]::WriteAllText("$tar.list", ($paths -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
    & tar.exe -cf $tar -C $Release -T "$tar.list"
    if ($LASTEXITCODE){throw "Archive failed"}
    $sha=(Get-FileHash -LiteralPath $tar -Algorithm SHA256).Hash.ToLower()
    & scp @opts -P 443 $tar "$($dest):/opt/zjdd-android/$name"
    if ($LASTEXITCODE){throw "Upload interrupted"}
    & ssh @opts -p 443 $dest "/opt/zjdd-android/activate-upload.sh $seq $id $sha"
    if ($LASTEXITCODE){throw "Mirror did not confirm activation"}
    foreach ($file in 'release.json','release.json.sig') {
        & curl.exe --fail --silent --show-error --max-time 15 --output "$tar.check" "https://117.72.147.114:18443/android/$file"
        if ($LASTEXITCODE -or (Get-FileHash -LiteralPath "$tar.check").Hash -ne (Get-FileHash -LiteralPath "$Release/$file").Hash){throw "Verify active $file"}
    }
    Write-Output "Active Android $($plan.version) sequence $seq"
} finally {
    foreach ($tmp in $tar,"$tar.list","$tar.check"){
        if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp}
    }
}
