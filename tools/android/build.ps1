#Requires -Version 7.2
<#
.SYNOPSIS
Build and verify an ARM64 development APK, without installing it or publishing it.
.EXAMPLE
pwsh -NoProfile -File tools/android/build.ps1 -GodotBin C:\Godot\Godot_v4.8-stable_win64_console.exe
.NOTES
By default game/, toolchain/ and out/ are siblings. The toolchain contains jdk/,
sdk/ and the official matching android_debug.apk. Preserve profile/signing/
across builds. The development key is tied to this Windows account by DPAPI.
Use -SkipImport only after a successful Android-capable import of the same project.
#>
[CmdletBinding()]
param(
    [string]$GodotBin = $env:GODOT_BIN,
    [string]$Toolchain = (Join-Path $PSScriptRoot '../../../toolchain'),
    [string]$OutDir = (Join-Path $PSScriptRoot '../../../out'),
    [switch]$SkipImport
)
$ErrorActionPreference = 'Stop'
if (-not $IsWindows) { throw 'The debug keystore helper requires Windows PowerShell 7 and DPAPI.' }
if (-not $GodotBin) { throw 'Set GODOT_BIN or pass -GodotBin with the Godot console executable.' }
$GodotBin = (Resolve-Path -LiteralPath $GodotBin).Path
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$Toolchain = (Resolve-Path -LiteralPath $Toolchain).Path
$OutDir = [IO.Path]::GetFullPath($OutDir, $PWD.Path)
foreach ($dir in @($Toolchain,$OutDir)) {
    if ($dir -eq $project -or $dir.StartsWith($project + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Keep the toolchain, key and output directory outside the game checkout.'
    }
}
$version = (Get-Content -LiteralPath "$project/.godot-version" -Raw).Trim()
$engine = (& $GodotBin --version | Select-Object -Last 1)
if ($LASTEXITCODE -or !$engine -or !$engine.StartsWith("$version.")) { throw "Expected Godot $version, found $engine" }
$jdk = "$Toolchain/jdk"
$sdk = "$Toolchain/sdk"
$buildTools = "$sdk/build-tools/36.1.0"
$profileDir = "$Toolchain/profile"
$signing = "$profileDir/signing"
$template = "$Toolchain/android_debug.apk"
foreach ($file in @("$jdk/bin/keytool.exe","$jdk/bin/java.exe","$sdk/platform-tools/adb.exe",
        "$sdk/platforms/android-36/android.jar","$sdk/cmdline-tools/latest/bin/sdkmanager.bat",
        "$buildTools/apksigner.bat","$buildTools/aapt.exe",$template)) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing Android toolchain file: $file" }
}
$vars = @('APPDATA','LOCALAPPDATA','JAVA_HOME','ANDROID_HOME','ANDROID_SDK_ROOT','PATH',
    'GODOT_ANDROID_KEYSTORE_DEBUG_PATH','GODOT_ANDROID_KEYSTORE_DEBUG_USER','GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD')
$prior = @{}
foreach ($name in $vars) { $prior[$name] = [Environment]::GetEnvironmentVariable($name,'Process') }
try {
    $env:APPDATA = "$profileDir/roaming"
    $env:LOCALAPPDATA = "$profileDir/local"
    $env:JAVA_HOME = $jdk
    $env:ANDROID_HOME = $sdk
    $env:ANDROID_SDK_ROOT = $sdk
    $env:PATH = "$jdk/bin;$buildTools;$sdk/platform-tools;$env:PATH"
    $editor = "$env:APPDATA/Godot"
    $templates = "$editor/export_templates/$version"
    New-Item -ItemType Directory -Force -Path $templates,$env:LOCALAPPDATA,$signing,$OutDir | Out-Null
    $settings = @(
        '[gd_resource type="EditorSettings" format=3]'
        '[resource]'
        'export/android/shutdown_adb_on_exit = false'
        ('export/android/java_sdk_path = "' + $jdk.Replace('\','/') + '"')
        ('export/android/android_sdk_path = "' + $sdk.Replace('\','/') + '"')
    )
    $settings | Set-Content -LiteralPath "$editor/editor_settings-4.8.tres" -Encoding utf8NoBOM
    Copy-Item -LiteralPath $template -Destination "$templates/android_debug.apk" -Force
    $version | Set-Content -LiteralPath "$templates/version.txt" -Encoding ascii
    $key = "$signing/mobile-debug.keystore"
    $credentials = "$signing/mobile-debug.dpapi"
    $env:GODOT_ANDROID_KEYSTORE_DEBUG_PATH = $key.Replace('\','/')
    $env:GODOT_ANDROID_KEYSTORE_DEBUG_USER = 'androiddebugkey'
    if ((Test-Path -LiteralPath $credentials) -and !(Test-Path -LiteralPath $key)) { throw 'Restore the missing development keystore from backup before rebuilding.' }
    if (!(Test-Path -LiteralPath $credentials)) {
        if (Test-Path -LiteralPath $key) { throw 'Existing key needs its original DPAPI credentials. Restore the matching pair.' }
        $password = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(24))
        ConvertTo-SecureString $password -AsPlainText -Force | ConvertFrom-SecureString | Set-Content -LiteralPath $credentials
    }
    $secret = Get-Content -LiteralPath $credentials | ConvertTo-SecureString
    $env:GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD = [Net.NetworkCredential]::new('', $secret).Password
    if (!(Test-Path -LiteralPath $key)) {
        $keyArgs = @('-genkeypair','-noprompt','-keystore',$key,'-alias',$env:GODOT_ANDROID_KEYSTORE_DEBUG_USER,
            '-storepass:env','GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD','-keypass:env','GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD',
            '-dname','CN=ZJ VS DD Android Debug','-validity','10000','-keyalg','RSA','-keysize','2048')
        & "$jdk/bin/keytool.exe" @keyArgs
        if ($LASTEXITCODE) { throw 'Unable to generate development keystore.' }
    }
    if (!$SkipImport) {
        & $GodotBin --headless --path $project --log-file "$OutDir/import.log" --import
        if ($LASTEXITCODE) { throw 'Import failed. Check import.log.' }
    }
    $candidate = "$OutDir/candidate-$([Guid]::NewGuid().ToString('N')).apk"
    & $GodotBin --headless --path $project --log-file "$OutDir/export.log" --export-debug 'Android Debug' $candidate
    if ($LASTEXITCODE -or !(Test-Path -LiteralPath $candidate)) { throw 'APK export failed. Check export.log.' }
    & "$buildTools/apksigner.bat" verify --verbose --print-certs $candidate
    if ($LASTEXITCODE) { throw 'Invalid APK signature.' }
    $badging = & "$buildTools/aapt.exe" dump badging $candidate
    if ($LASTEXITCODE -or !($badging -match "^package: name='org\.zjvsdd\.mobile\.debug'") -or
        !($badging -match "uses-permission: name='android\.permission\.INTERNET'") -or
        !($badging -match "^native-code:\s+'arm64-v8a'\s*$")) { throw 'Unexpected APK package, ABI, or missing Internet permission.' }
    $badging | Set-Content -LiteralPath "$OutDir/badging.txt"
    $archive = [IO.Compression.ZipFile]::OpenRead($candidate)
    try {
        $files = @('assets/characters/equipped_weapons.json','assets/characters/combat_green_atlas.json',
            'assets/characters/combat_green_contact.json','assets/characters/combat_green_fx_atlas.json',
            'resources/ai/xuanling_pso_champion.json','tools/xuanling_params_schema.json')
        foreach ($file in $files) {
            $entry = $archive.GetEntry("assets/$file")
            if (!$entry -or $entry.Length -ne (Get-Item -LiteralPath "$project/$file").Length) { throw "Missing or truncated APK resource: $file" }
        }
    } finally { $archive.Dispose() }
    $apk = "$OutDir/zj-vs-dd-debug.apk"
    Move-Item -LiteralPath $candidate -Destination $apk -Force
    # Android incremental installs pair a v4 signature with this exact APK.
    if (Test-Path -LiteralPath "$candidate.idsig") {
        Move-Item -LiteralPath "$candidate.idsig" -Destination "$apk.idsig" -Force
    }
    $hash = (Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash
    "$hash  zj-vs-dd-debug.apk" | Set-Content -LiteralPath "$apk.sha256" -Encoding ascii
    Write-Output "APK_OK $apk SHA256=$hash"
} finally {
    foreach ($name in $vars) { [Environment]::SetEnvironmentVariable($name, $prior[$name], 'Process') }
}
