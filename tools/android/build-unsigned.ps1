#Requires -Version 7.2
# Unsigned staging only. Requires the SDK/JDK profile prepared by build.ps1.
param(
    [Parameter(Mandatory)][string]$GodotBin,
    [string]$Toolchain="$PSScriptRoot/../../../toolchain",
    [string]$OutDir="$PSScriptRoot/../../../out/unsigned"
)
$ErrorActionPreference='Stop'
$project=(Resolve-Path "$PSScriptRoot/../..").Path
$Toolchain=(Resolve-Path $Toolchain).Path
$OutDir=[IO.Path]::GetFullPath($OutDir,$PWD.Path)
if ($OutDir -eq $project -or $OutDir.StartsWith($project+'\',[StringComparison]::OrdinalIgnoreCase)) { throw 'Keep outputs outside the project.' }
& "$PSScriptRoot/check-release.ps1" -Toolchain $Toolchain
$version=(Get-Content "$project/.godot-version" -Raw).Trim()
if (!((& $GodotBin --version | Select-Object -Last 1).StartsWith("$version."))) { throw 'Incorrect Godot version' }
$old=@{}
foreach ($var in 'APPDATA','LOCALAPPDATA','JAVA_HOME','ANDROID_HOME','ANDROID_SDK_ROOT','PATH') { $old[$var]=[Environment]::GetEnvironmentVariable($var,'Process') }
try {
    $env:APPDATA="$Toolchain/profile/roaming"
    $env:LOCALAPPDATA="$Toolchain/profile/local"
    $env:JAVA_HOME="$Toolchain/jdk"
    $env:ANDROID_HOME="$Toolchain/sdk"
    $env:ANDROID_SDK_ROOT=$env:ANDROID_HOME
    $bt="$Toolchain/sdk/build-tools/36.1.0"
    $env:PATH="$env:JAVA_HOME/bin;$bt;$env:PATH"
    $templates="$env:APPDATA/Godot/export_templates/$version"
    if (!(Test-Path "$templates/android_debug.apk")) { throw 'Run build.ps1 first.' }
    Copy-Item -LiteralPath "$Toolchain/android_release.apk" -Destination "$templates/android_release.apk" -Force
    New-Item -ItemType Directory -Force $OutDir | Out-Null
    $tmp="$OutDir/intermediate-$([guid]::NewGuid().ToString('N')).apk"
    & $GodotBin --headless --path $project --export-release 'Android Release' $tmp *> "$OutDir/unsigned.log"
    if ($LASTEXITCODE -or (Select-String -Path "$OutDir/unsigned.log" -Pattern 'SCRIPT ERROR:|^ERROR:')) { throw 'Check unsigned.log' }
    $badging=& "$bt/aapt.exe" dump badging $tmp
    if ($LASTEXITCODE -or $badging -match '^application-debuggable' -or !($badging -match "^package: name='org\.zjvsdd\.mobile'") -or !($badging -match "^native-code:\s+'arm64-v8a'\s*$")) { throw 'Unexpected package' }
    $zip=[IO.Compression.ZipFile]::OpenRead($tmp)
    try {
        if ($zip.Entries.FullName -match '(^assets/(tests/|scripts/mobile/soak\.gd)|^META-INF/.+\.(RSA|DSA|EC)$|\.(pem|keystore|jks|dpapi)$)') { throw 'Test, signing or sensitive file found' }
    } finally { $zip.Dispose() }
    $dest="$OutDir/zj-vs-dd-unsigned.apk"
    & "$bt/zipalign.exe" -P 16 -f 4 $tmp $dest
    if ($LASTEXITCODE) { throw 'Alignment failed' }
    & "$bt/zipalign.exe" -c -P 16 4 $dest
    if ($LASTEXITCODE) { throw 'Invalid alignment' }
    Remove-Item -LiteralPath $tmp
    $badging | Set-Content "$OutDir/unsigned-badging.txt"
    Get-FileHash $dest
} finally {
    foreach ($key in $old.Keys) { [Environment]::SetEnvironmentVariable($key,$old[$key],'Process') }
}
