#Requires -Version 7.2
param(
    [string]$Adb = "$PSScriptRoot/../../../toolchain/sdk/platform-tools/adb.exe",
    [string]$Apk = "$PSScriptRoot/../../../out/zj-vs-dd-debug.apk",
    [string]$Serial
)
$ErrorActionPreference='Stop'
$app='org.zjvsdd.mobile.debug'
$apkPath=(Resolve-Path -LiteralPath $Apk).Path
$expected=((Get-Content -LiteralPath "$apkPath.sha256" -First 1) -split '\s+')[0]
if ((Get-FileHash -LiteralPath $apkPath -Algorithm SHA256).Hash -ne $expected){throw 'APK checksum mismatch'}
$target=@()
if($Serial){$target=@('-s',$Serial)}
& $Adb @target get-state
if($LASTEXITCODE){throw 'Select one authorized test phone with -Serial'}
$result=& $Adb @target install -r -t --no-incremental $apkPath
if($LASTEXITCODE -or $result -notcontains 'Success'){throw "Install failed. Existing data preserved. $result"}
& $Adb @target shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p $app
if($LASTEXITCODE){throw 'Could not launch APK'}
for($i=0;$i -lt 30;$i++){
    Start-Sleep -Seconds 1
    $gamePid=(& $Adb @target shell pidof $app)
    if(!$gamePid){continue}
    $report=& $Adb @target logcat -d "--pid=$gamePid" -s godot
    if($report -match 'MENU_READY' -and $report -match 'MOBILE_DISPLAY native=true'){
        $report | Select-String 'MENU_READY|MOBILE_DISPLAY'
        & $Adb @target shell dumpsys package $app | Select-String 'versionCode=|versionName='
        return
    }
}
throw 'Menu not ready. Check that the screen is awake and unlocked, then inspect the Godot log.'
