#Requires -Version 7.2
<#
.SYNOPSIS
Read-only check for an Android release workstation or a signed ARM64 APK.
.EXAMPLE
./tools/android/check-release.ps1
.EXAMPLE
./tools/android/check-release.ps1 -Apk $apk -Package $appId -VersionCode $code -VersionName $version -CertificateSha256 $approvedPublicFingerprint
.NOTES
Without -Apk this checks local non-Gradle export prerequisites only. It never
opens a keystore or inspects signing credentials. For an externally signed APK,
supply the independently approved certificate fingerprint (not the APK hash).
The APK check is separate so a QA computer needs no release template or key.
https://developer.android.com/tools/apksigner
#>
[CmdletBinding(DefaultParameterSetName='Preflight')]
param(
    [string]$Toolchain = (Join-Path $PSScriptRoot '../../../toolchain'),
    [Parameter(Mandatory,ParameterSetName='Verify')][string]$Apk,
    [Parameter(Mandatory,ParameterSetName='Verify')][string]$Package,
    [Parameter(Mandatory,ParameterSetName='Verify')][ValidateRange(1,2100000000)][int]$VersionCode,
    [Parameter(Mandatory,ParameterSetName='Verify')][string]$VersionName,
    [Parameter(Mandatory,ParameterSetName='Verify')][string]$CertificateSha256
)
$ErrorActionPreference='Stop'
$project=(Resolve-Path -LiteralPath "$PSScriptRoot/../..").Path
$java="$Toolchain/jdk/bin/java.exe"
$tools="$Toolchain/sdk/build-tools/36.1.0"
$signer="$tools/lib/apksigner.jar"
$aapt="$tools/aapt.exe"
$missing=@($java,$aapt,$signer | Where-Object { !(Test-Path -LiteralPath $_ -PathType Leaf) })
if ($PSCmdlet.ParameterSetName -eq 'Preflight') {
    $template="$Toolchain/android_release.apk"
    if (!(Test-Path -LiteralPath $template -PathType Leaf)) { $missing+=$template }
    $presets=Get-Content -LiteralPath "$project/export_presets.cfg" -Raw
    $android=@($presets -split '(?m)(?=^\[preset\.\d+\]\s*$)' | Where-Object {
        $_ -match '(?m)^platform="Android"\s*$' -and $_ -match '(?m)^name="Android Release"\s*$'
    })
    if ($android.Count -ne 1) { $missing+='one Android Release preset' }
    elseif ($android[0] -notmatch '(?m)^gradle_build/use_gradle_build=false\s*$' -or
            $android[0] -notmatch '(?m)^package/unique_name="[\w.]+(?<!\.debug)"\s*$' -or
            $android[0] -notmatch '(?m)^version/code=[1-9]\d*\s*$' -or
            $android[0] -notmatch '(?m)^version/name="[^"]+"\s*$' -or
            $android[0] -match '(?m)^version/name="[^"]*-(dev|debug)') {
        $missing+='distinct release package, version and non-Gradle settings'
    }
    if ($missing) { throw "RELEASE_NOT_READY: $($missing -join ', ')" }
    Write-Output 'RELEASE_PREREQUISITES_OK (template and preset present only; no signing verified)'
    return
}
if ($missing) { throw "Missing verification tools: $($missing -join ', ')" }
$apkPath=(Resolve-Path -LiteralPath $Apk).Path
if ([IO.Path]::GetExtension($apkPath) -ne '.apk') { throw 'Expected an APK.' }
$badging=& $aapt dump badging $apkPath
if ($LASTEXITCODE -or !$badging) { throw 'Unable to read Android package metadata.' }
if ($badging -match '^application-debuggable' -or $badging -match "^package: name='[^']+\.debug'") {
    throw 'Rejected a debug package.'
}
if ($badging[0] -cnotmatch "^package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'") {
    throw 'Missing APK identity.'
}
if ($Matches[1] -cne $Package -or $Matches[2] -ne "$VersionCode" -or $Matches[3] -cne $VersionName -or
    $VersionName -match '-(dev|debug)') { throw 'APK identity does not match the approved release.' }
if (!($badging -match "^native-code:\s+'arm64-v8a'\s*$")) { throw 'Expected ARM64-only APK.' }
foreach ($permission in 'INTERNET','VIBRATE') {
    if (!($badging -match "^uses-permission: name='android\.permission\.$permission'")) { throw "Missing $permission" }
}
$pin=$CertificateSha256 -replace '[:\s]',''
if ($pin -notmatch '^[0-9A-Fa-f]{64}$') { throw 'Expected a SHA-256 public certificate fingerprint.' }
$report=& $java -jar $signer verify --verbose --print-certs $apkPath
if ($LASTEXITCODE -or !($report -match '^Verified using v[23] scheme .*: true$')) { throw 'APK signature verification failed.' }
$certs=@($report -match '^Signer #\d+ certificate SHA-256 digest:')
if ($certs.Count -ne 1 -or $certs[0] -notmatch "^Signer #1 certificate SHA-256 digest:\s*$pin\s*$" -or
    $report -match '^Signer #\d+ certificate DN:.*Android Debug') { throw 'Unapproved APK signer.' }
$archive=[IO.Compression.ZipFile]::OpenRead($apkPath)
try {
    foreach ($entry in $archive.Entries) {
        if ($entry.FullName -match '(^|/)(export_credentials\.cfg|key(store)?\.properties)$|\.(pem|key|keystore|jks|pfx|p12|dpapi)$') {
            throw 'APK contains a sensitive file name.'
        }
    }
    foreach ($file in 'assets/characters/equipped_weapons.json','assets/characters/combat_green_atlas.json',
        'assets/characters/combat_green_contact.json','assets/characters/combat_green_fx_atlas.json',
        'resources/ai/xuanling_pso_champion.json','tools/xuanling_params_schema.json') {
        $entry=$archive.GetEntry("assets/$file")
        if (!$entry) { throw "Missing resource: $file" }
        $stream=$entry.Open()
        try { $actual=(Get-FileHash -InputStream $stream -Algorithm SHA256).Hash }
        finally { $stream.Dispose() }
        if ($actual -ne (Get-FileHash -LiteralPath "$project/$file" -Algorithm SHA256).Hash) {
            throw "Resource mismatch: $file"
        }
    }
} finally { $archive.Dispose() }
Write-Output "RELEASE_APK_OK $Package $VersionName ($VersionCode) SHA256=$((Get-FileHash -LiteralPath $apkPath -Algorithm SHA256).Hash)"
