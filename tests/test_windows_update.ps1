#Requires -Version 7.2
# Local process fixture. No real game, network, or installer.
param([string]$GodotBin=$env:GODOT_BIN)
$ErrorActionPreference='Stop'
$GodotBin=(Resolve-Path -LiteralPath $GodotBin).Path
$project=(Resolve-Path -LiteralPath "$PSScriptRoot/..").Path
$root=Join-Path $project ("artifacts/update QA 测试 & "+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root | Out-Null
$exe="$root/versus.exe"
$target="$root/versus.pck"
$source="$root/download.pck"
$log="$target.update.log"
$state="$root/trial.txt"
$stub=@'
using System;
using System.IO;
using System.Diagnostics;
using System.Threading;
class Trial {
    static void Main() {
        var self=Process.GetCurrentProcess();
        var target=Path.Combine(AppDomain.CurrentDomain.BaseDirectory,"versus.pck");
        var mode=File.ReadAllText(target);
        if (Environment.GetEnvironmentVariable("ZJDD_ROLLBACK")=="1") {
            File.WriteAllText("trial.txt","fallback-"+mode);
            return;
        }
        if (mode=="crash") return;
        var token=Environment.GetEnvironmentVariable("ZJDD_UPDATE_TOKEN");
        if (mode=="confirm")
            File.WriteAllText(target+"."+token+".ack",self.Id.ToString());
        Thread.Sleep(mode=="hang" ? 15000 : 900);
    }
}
'@
# Shorten only the menu timeout in the temporary test copy.
$fixture=@'
extends SceneTree
func _initialize():
	var updater=load("res://windows.gd")
	var base=ProjectSettings.globalize_path("res://")
	var source=base.path_join("download.pck")
	var hash=FileAccess.get_sha256(source)
	if "--corrupt" in OS.get_cmdline_user_args():hash="0".repeat(64)
	quit(0 if updater._begin(base.path_join("versus.exe"),source,hash,"opengl3") else 2)
'@
$stub | Set-Content -LiteralPath "$root/trial.cs" -Encoding utf8NoBOM
$fixture | Set-Content -LiteralPath "$root/test.gd" -Encoding utf8NoBOM
'config_version=5' | Set-Content -LiteralPath "$root/project.godot" -Encoding ascii
(Get-Content -LiteralPath "$project/scripts/update/windows.gd" -Raw).Replace('-lt 90000','-lt 1400') |
    Set-Content -LiteralPath "$root/windows.gd" -Encoding utf8NoBOM
& "$env:WINDIR/Microsoft.NET/Framework64/v4.0.30319/csc.exe" /nologo /target:winexe "/out:$([IO.Path]::GetFullPath($exe))" "$([IO.Path]::GetFullPath($root+'/trial.cs'))"
if ($LASTEXITCODE) { throw 'Test fixture did not compile' }
[IO.File]::WriteAllText($target,'old')
[IO.File]::WriteAllText($source,'confirm')
$lock=[IO.File]::Open("$target.lock",[IO.FileMode]::CreateNew,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
try {
    & $GodotBin --headless --quit-after 800 --path $root --log-file "$root/engine.log" --script res://test.gd
    if ($LASTEXITCODE -ne 2 -or [IO.File]::ReadAllText($target) -ne 'old') {throw "Second worker admitted: $root"}
    Write-Output 'WINDOWS_UPDATE_OK case=busy target=old'
} finally {
    $lock.Dispose()
    Remove-Item -LiteralPath "$target.lock"
}
foreach ($case in 'confirm','crash','hang','corrupt') {
    [IO.File]::WriteAllText($target,'old')
    [IO.File]::WriteAllText($source,$case)
    [IO.File]::WriteAllText($log,'')
    [IO.File]::WriteAllText($state,'')
    & $GodotBin --headless --quit-after 800 --path $root --log-file "$root/engine.log" --script res://test.gd -- "--$case"
    if ($LASTEXITCODE) { throw "Could not start worker: $case; inspect $root" }
    $deadline=[datetime]::UtcNow.AddSeconds(12)
    do {
        Start-Sleep -Milliseconds 100
        $events=Get-Content -LiteralPath $log -Raw
        $fallback=Get-Content -LiteralPath $state -Raw
        $done=if ($case -eq 'confirm') {$events -match 'menu confirmed'} else {$fallback -eq 'fallback-old'}
    } until (($done -and !(Test-Path -LiteralPath "$target.lock")) -or [datetime]::UtcNow -ge $deadline)
    $want=if ($case -eq 'confirm') {'confirm'} else {'old'}
    $actual=Get-Content -LiteralPath $target -Raw
    if (!$done -or $want -ne $actual) { throw "$case failed; target=$actual events=$events ($root)" }
    if ($case -eq 'confirm' -and [IO.File]::ReadAllText("$target.bak") -ne 'old') {throw 'Wrong backup'}
    if ($case -eq 'corrupt' -and $events -notmatch 'hash mismatch') {throw 'Corruption was not caught'}
    if ($case -eq 'hang' -and $events -notmatch 'menu timeout') {throw 'Timeout path not exercised'}
    if (Get-ChildItem -LiteralPath $root -Filter 'versus.pck.*' | Where-Object Name -NotIn 'versus.pck','versus.pck.bak','versus.pck.update.log') {
        throw "Update residue: $root"
    }
    Write-Output "WINDOWS_UPDATE_OK case=$case target=$actual"
    if ($case -eq 'confirm') { Start-Sleep -Milliseconds 950 }
}
Remove-Item -LiteralPath $exe
Write-Output "Fixture logs: $root"
