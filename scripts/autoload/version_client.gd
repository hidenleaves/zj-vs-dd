extends Node

signal status_changed

const MANIFEST_URL := "https://github.com/hidenleaves/zj-vs-dd/releases/latest/download/version.json"
const RELEASE_PREFIX := "https://github.com/hidenleaves/zj-vs-dd/releases/latest/download/"
const WINDOWS_LAUNCHER := "启动游戏.cmd"
enum RequestKind { NONE, MANIFEST, PCK }

var status_text := "尚未检查版本"
var status_level := "muted"
var update_available := false
var busy := false
var checked := false

var _http: HTTPRequest
var _request_kind := RequestKind.NONE
var _manifest: Dictionary = {}
var _download_path := ""
var _last_progress := -1

func _ready() -> void:
	status_text="当前版本 v%s"%current_version()
	if ProjectSettings.get_setting("application/config/duel_preview",false):
		status_text="本机试玩 v%s　·　请使用同一批客户端与房间服"%current_version()
		return
	if DisplayServer.get_name()=="headless" or OS.has_feature("android"):
		return
	_http=HTTPRequest.new()
	_http.timeout=12.0
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)

func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version","0.0.0"))

func check_latest(force := false) -> void:
	if DisplayServer.get_name()=="headless" or _http==null:
		return
	if OS.has_feature("web"):
		return
	if busy or (checked and not force):
		return
	checked=true
	busy=true
	update_available=false
	_set_status("正在检查客户端版本…","gold")
	_request_kind=RequestKind.MANIFEST
	_http.download_file=""
	var error: Error = _http.request(MANIFEST_URL,PackedStringArray(),HTTPClient.METHOD_GET,"")
	if error != OK:
		_finish_error("版本检查启动失败")

func _on_request_completed(result: int,response_code: int,_headers: PackedStringArray,body: PackedByteArray) -> void:
	if _request_kind==RequestKind.MANIFEST:
		_handle_manifest(result,response_code,body)
	elif _request_kind==RequestKind.PCK:
		_handle_download(result,response_code)

func _handle_manifest(result: int,response_code: int,body: PackedByteArray) -> void:
	if result!=HTTPRequest.RESULT_SUCCESS or response_code!=200:
		_finish_error("无法读取最新版本信息")
		return
	var parsed: Variant=JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary or not valid_manifest(parsed):
		_finish_error("最新版本信息格式无效")
		return
	_manifest=(parsed as Dictionary).duplicate(true)
	var latest := str(_manifest.version)
	if compare_versions(latest,current_version())<=0:
		busy=false
		_request_kind=RequestKind.NONE
		_set_status("已是最新版本 v%s"%current_version(),"ok")
		return
	update_available=true
	if OS.has_feature("editor"):
		busy=false
		_request_kind=RequestKind.NONE
		_set_status("发现 v%s，开发环境请更新源码"%latest,"gold")
		return
	_start_download()

func _start_download() -> void:
	var downloads := ProjectSettings.globalize_path("user://updates")
	DirAccess.make_dir_recursive_absolute(downloads)
	_download_path=downloads.path_join("versus.pck")
	if FileAccess.file_exists(_download_path):
		DirAccess.remove_absolute(_download_path)
	_request_kind=RequestKind.PCK
	_last_progress=-1
	_set_status("正在下载 v%s…"%str(_manifest.version),"gold")
	_http.download_file=_download_path
	var error: Error = _http.request(str(_manifest.download_url),PackedStringArray(),HTTPClient.METHOD_GET,"")
	if error != OK:
		_finish_error("更新下载启动失败")

func _process(_delta: float) -> void:
	if _request_kind!=RequestKind.PCK or _http==null or not busy:
		return
	var total := _http.get_body_size()
	if total<=0:
		return
	var percent := clampi(floori(_http.get_downloaded_bytes()*100.0/total),0,100)
	if percent!=_last_progress:
		_last_progress=percent
		_set_status("正在下载 v%s  %d%%"%[str(_manifest.version),percent],"gold")

func _handle_download(result: int,response_code: int) -> void:
	if result!=HTTPRequest.RESULT_SUCCESS or response_code!=200:
		_finish_error("新版客户端下载失败")
		return
	var expected := str(_manifest.sha256).to_lower()
	var actual := FileAccess.get_sha256(_download_path).to_lower()
	if actual!=expected:
		DirAccess.remove_absolute(_download_path)
		_finish_error("更新文件校验失败")
		return
	busy=false
	_request_kind=RequestKind.NONE
	_set_status("更新已下载，正在重启…","ok")
	if not launch_updater(_download_path):
		_finish_error("无法启动自动更新")

func _finish_error(message: String) -> void:
	busy=false
	_request_kind=RequestKind.NONE
	_set_status(message,"error")

func _set_status(text: String,level: String) -> void:
	status_text=text
	status_level=level
	status_changed.emit()

static func compare_versions(left: String,right: String) -> int:
	var a := left.trim_prefix("v").split(".")
	var b := right.trim_prefix("v").split(".")
	var count := maxi(a.size(),b.size())
	for i in count:
		var av := int(a[i]) if i<a.size() and a[i].is_valid_int() else 0
		var bv := int(b[i]) if i<b.size() and b[i].is_valid_int() else 0
		if av!=bv:
			return 1 if av>bv else -1
	return 0

static func valid_manifest(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	var manifest := data as Dictionary
	var version := str(manifest.get("version",""))
	var download := str(manifest.get("download_url",""))
	var sha := str(manifest.get("sha256",""))
	if version.is_empty() or download.is_empty() or sha.length()!=64:
		return false
	if not download.begins_with(RELEASE_PREFIX):
		return false
	for char in sha:
		if char not in "0123456789abcdefABCDEF":
			return false
	return true

func launch_updater(download_path: String) -> bool:
	if not OS.has_feature("windows"):
		_set_status("当前平台不支持自动替换，请手动下载新版","error")
		return false
	var executable := OS.get_executable_path()
	if executable.get_extension().to_lower()!="exe":
		_set_status("开发环境不执行自动替换","gold")
		return false
	var target := executable.get_base_dir().path_join("versus.pck")
	var launcher := executable.get_base_dir().path_join(WINDOWS_LAUNCHER)
	var resume_target := launcher if FileAccess.file_exists(launcher) else executable
	var script_path := ProjectSettings.globalize_path("user://updates/apply_update.ps1")
	var script := (
		"param([int]$GamePid,[string]$Source,[string]$Target,[string]$GameLauncher)\n"
		+"$ErrorActionPreference='Stop'\n"
		+"Wait-Process -Id $GamePid -Timeout 60 -ErrorAction SilentlyContinue\n"
		+"Copy-Item -LiteralPath $Target -Destination ($Target+'.bak') -Force\n"
		+"Move-Item -LiteralPath $Source -Destination $Target -Force\n"
		+"Start-Process -FilePath $GameLauncher -WorkingDirectory (Split-Path $GameLauncher)\n"
		+"Remove-Item -LiteralPath $PSCommandPath -Force -ErrorAction SilentlyContinue\n"
	)
	var file := FileAccess.open(script_path,FileAccess.WRITE)
	if file==null:
		return false
	file.store_string(script)
	file.close()
	var pid := OS.create_process("powershell.exe",[
		"-NoProfile",
		"-ExecutionPolicy","Bypass",
		"-WindowStyle","Hidden",
		"-File",script_path,
		str(OS.get_process_id()),
		download_path,
		target,
		resume_target,
	])
	if pid<=0:
		return false
	get_tree().quit()
	return true
