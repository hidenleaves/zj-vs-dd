extends RefCounted
## Run the updater separately so Windows can release the live PCK first.
## Paths are process environment data, never interpolated into PowerShell code.
const PREFIX := "ZJDD_UPDATE_"
const READY_MS := 5000
const WORKER := """
$ErrorActionPreference='Stop'
$exe=$env:ZJDD_UPDATE_EXE
$root=[IO.Path]::GetDirectoryName($exe)
$target=[IO.Path]::Combine($root,'versus.pck')
$backup=$target+'.bak'
$base=$target+'.'+$env:ZJDD_UPDATE_TOKEN
$staged=$base+'.next'
$ready=$base+'.ready'
$go=$base+'.go'
$ack=$base+'.ack'
$failed=$base+'.failed'
$log=$target+'.update.log'
$lock=$null
$swapped=$false
$restart=$false
$child=$null
function Record([string]$message) {
    try { [IO.File]::AppendAllText($log,([DateTime]::UtcNow.ToString('o')+' '+$message+[Environment]::NewLine)) } catch {}
}
try {
    $parent=Get-Process -Id ([int]$env:ZJDD_UPDATE_PARENT)
    $lock=[IO.FileStream]::new($target+'.lock',[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None,4096,[IO.FileOptions]::DeleteOnClose)
    if (![IO.File]::Exists($target) -or ![IO.File]::Exists($env:ZJDD_UPDATE_SRC)) { throw 'missing input' }
    [IO.File]::WriteAllText($ready,'ready')
    if (!$parent.WaitForExit(60000) -or ![IO.File]::Exists($go)) { throw 'no exit authorization' }
    $restart=$true
    # A download may be on a different volume. Replace only the local copy.
    [IO.File]::Copy($env:ZJDD_UPDATE_SRC,$staged,$false)
    $stream=[IO.File]::OpenRead($staged)
    $hasher=[Security.Cryptography.SHA256]::Create()
    try { $digest=[BitConverter]::ToString($hasher.ComputeHash($stream)).Replace('-','') }
    finally { $stream.Dispose(); $hasher.Dispose() }
    if ($digest -ne $env:ZJDD_UPDATE_SHA) { throw 'staged hash mismatch' }
    [IO.File]::Replace($staged,$target,$backup)
    $swapped=$true
    Record 'installed; waiting for menu'
    $params=@{FilePath=$exe;WorkingDirectory=$root;PassThru=$true}
    if ($env:ZJDD_UPDATE_DRIVER -in @('opengl3','opengl3_angle')) {
        $params.ArgumentList=@('--rendering-method','gl_compatibility','--rendering-driver',$env:ZJDD_UPDATE_DRIVER)
    }
    $child=Start-Process @params
    $clock=[Diagnostics.Stopwatch]::StartNew()
    while ($clock.ElapsedMilliseconds -lt 90000) {
        $confirmed=$false
        if ([IO.File]::Exists($ack)) {
            try { $confirmed=[IO.File]::ReadAllText($ack) -eq [string]$child.Id } catch [IO.IOException] {}
        }
        if ($confirmed) {
            Record 'menu confirmed'
            $restart=$false
            return
        }
        if ($child.HasExited) { throw 'exited before menu' }
        Start-Sleep -Milliseconds 120
    }
    throw 'menu timeout'
} catch {
    Record ('failed: '+$_.Exception.Message)
    if ($swapped) {
        # Never stop processes by name. Only this trial launch owns the new PCK.
        if ($null -ne $child -and !$child.HasExited) {
            $child.Kill()
            if (!$child.WaitForExit(10000)) { throw 'trial still running' }
        }
        for ($attempt=0;$attempt -lt 20;$attempt++) {
            try {
                [IO.File]::Replace($backup,$target,$failed)
                $swapped=$false
                Record 'rolled back'
                break
            } catch { Start-Sleep -Milliseconds 250 }
        }
        if ($swapped) { Record 'restore failed; recover versus.pck.bak manually'; return }
    }
    if ($restart) {
        $env:ZJDD_UPDATE_TOKEN=$null
        $env:ZJDD_ROLLBACK='1'
        $launcher=[IO.Path]::Combine($root,'启动游戏.cmd')
        if ([IO.File]::Exists($launcher)) {
            Start-Process -FilePath $launcher -WorkingDirectory $root -WindowStyle Hidden
        } else {
            Start-Process -FilePath $exe -WorkingDirectory $root
        }
    }
} finally {
    foreach ($file in @($ready,$go,$ack,$staged,$failed)) {
        try { [IO.File]::Delete($file) } catch {}
    }
    if ($null -ne $lock) { $lock.Dispose() }
}
"""


static func launch(path:String,sha:String) -> bool:
	if not OS.has_feature("windows") or OS.has_feature("editor"):
		return false
	var exe:=OS.get_executable_path()
	if exe.get_file().to_lower()!="versus.exe":
		return false
	var args:=OS.get_cmdline_args()
	var i:=args.find("--rendering-driver")
	var driver:=args[i+1] if i>=0 and i+1<args.size() else ""
	return _begin(exe,ProjectSettings.globalize_path(path),sha,driver)


static func _begin(exe:String,path:String,sha:String,driver:String) -> bool:
	var target:=exe.get_base_dir().path_join("versus.pck")
	if not FileAccess.file_exists(target) or not FileAccess.file_exists(path):
		return false
	if sha.length()!=64 or not sha.is_valid_hex_number(false):
		return false
	var shell:=OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	if not FileAccess.file_exists(shell):return false
	var token:=Crypto.new().generate_random_bytes(16).hex_encode()
	var request:={"EXE":exe,"SRC":path,"SHA":sha,"DRIVER":driver,"TOKEN":token,"PARENT":str(OS.get_process_id())}
	var prior:={}
	for name:String in request:
		if OS.has_environment(PREFIX+name):prior[name]=OS.get_environment(PREFIX+name)
		OS.set_environment(PREFIX+name,request[name])
	var worker:=OS.create_process(shell,["-NoProfile","-NonInteractive","-WindowStyle","Hidden","-Command",WORKER])
	for name:String in request:
		if prior.has(name):OS.set_environment(PREFIX+name,prior[name])
		else:OS.unset_environment(PREFIX+name)
	if worker<=0:return false
	# Do not exit if the installation is read-only, another updater owns the
	# lock, or Windows refused to run the helper.
	var base:=target+"."+token
	var deadline:=Time.get_ticks_msec()+READY_MS
	while Time.get_ticks_msec()<deadline and OS.is_process_running(worker):
		if FileAccess.file_exists(base+".ready"):
			var go:=FileAccess.open(base+".go",FileAccess.WRITE)
			if go==null:return false
			go.close()
			return true
		OS.delay_msec(25)
	return false


static func acknowledge() -> void:
	if not OS.has_feature("windows") or OS.has_feature("editor"):return
	var token:=OS.get_environment(PREFIX+"TOKEN")
	if token.length()!=32 or not token.is_valid_hex_number(false):return
	var base:=OS.get_executable_path().get_base_dir().path_join("versus.pck."+token)
	if not FileAccess.file_exists(base+".go"):return
	var ack:=FileAccess.open(base+".ack",FileAccess.WRITE)
	if ack!=null:
		ack.store_string(str(OS.get_process_id()))
		ack.close()
		OS.unset_environment(PREFIX+"TOKEN")
