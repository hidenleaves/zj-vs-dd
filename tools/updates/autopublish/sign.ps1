#Requires -Version 7.2
# No password arguments or persistent environment changes. Run in a child pwsh.
param(
    [string]$SignDir, [string]$Unsigned, [string]$Destination,
    [string]$Previous, [string]$Python, [string]$Toolchain,
    [string]$Certificate, [string]$Version, [int]$Code, [string]$Rules,
    [string]$Packager
)
$ErrorActionPreference='Stop'
$secure=ConvertTo-SecureString ((Get-Content -Raw -LiteralPath "$SignDir/pass.dpapi").Trim())
try {
    $env:ZJDD_SIGN_PASSWORD=[Net.NetworkCredential]::new('', $secure).Password
    $apk=Join-Path $Destination "ZJ-VS-DD-$Version.apk"
    & "$Toolchain/jdk/bin/java.exe" -jar "$Toolchain/sdk/build-tools/36.1.0/lib/apksigner.jar" sign --ks "$SignDir/android.p12" --ks-pass env:ZJDD_SIGN_PASSWORD --key-pass env:ZJDD_SIGN_PASSWORD --out $apk $Unsigned
    if ($LASTEXITCODE) {throw "APK signing failed"}
    $params=@('--toolchain',$Toolchain,'--out',"$Destination/release",'--previous',$Previous,
        '--sequence',$Code,'--android-build',$Code,'--version',$Version,'--rules',$Rules,
        '--mandatory','--announcement',"$Version 安卓更新，联机前请完成安装。可用时优先下载差分补丁。",
        '--key',"$SignDir/update.pem",'--android-release',$apk,'--android-package','org.zjvsdd.mobile',
        '--android-cert',$Certificate)
    & $Python -B $Packager @params
    if ($LASTEXITCODE) {throw "Archive and patch verification failed"}
} finally {
    $env:ZJDD_SIGN_PASSWORD=$null
    $secure.Dispose()
}
