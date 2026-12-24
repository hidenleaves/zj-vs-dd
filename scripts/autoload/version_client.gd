extends Node
signal status_changed
const Channel=preload("res://scripts/update/channel.gd")
const Policy=preload("res://scripts/update/policy.gd")
const Media=preload("res://scripts/update/media.gd")
const Windows=preload("res://scripts/update/windows.gd")
const Android=preload("res://scripts/update/android.gd")
var status_text:="尚未检查版本"
var status_level:="muted"
var update_available:=false
var busy:=false
var checked:=false
var required:=false
var announcement:=""
var progress:=-1
var ready_to_apply:=false
var origins:Array[String]=Channel.ORIGINS.duplicate()
var pem:String=Channel.PUBLIC_KEY
var platform:="android" if OS.has_feature("android") else "web" if OS.has_feature("web") else "windows"
var folder:="user://updates7/"
var _item:={}
var _index:={}
var _active:={}
var _asset_build:=0
var _raw:=PackedByteArray()
var _sig:=PackedByteArray()
var _file:=""
var _verified:=false
var _http:HTTPRequest
var _time:=0
var _disabled:=false
var _testing:=false
var _mounted:=false
var _origin_index:=0

func current_version()->String:
	return str(ProjectSettings.get_setting("application/config/version","0.0.0"))

func _ready():
	status_text="当前版本 v"+current_version()
	_disabled=origins.is_empty() or pem.is_empty() or DisplayServer.get_name()=="headless" or OS.has_feature("editor") or "--server" in OS.get_cmdline_user_args()
	if _disabled:
		checked=true
		return
	_boot()
	if OS.get_environment("ZJDD_ROLLBACK")=="1":
		checked=true
		required=true
		_set_status("启动失败，已恢复旧版，可离线游玩","error")
	else:check_latest.call_deferred()

func _boot():
	DirAccess.make_dir_recursive_absolute(folder+"chunks")
	_http=HTTPRequest.new()
	_http.timeout=15
	_http.max_redirects=0
	add_child(_http)
	if FileAccess.file_exists(folder+"trying"):
		_remove("pending")
		_remove("trying")
	elif FileAccess.file_exists(folder+"pending"):
		if _mount("pending"):return
		_remove("pending")
	if not _mount("active"):_mount("previous")

func _remove(name:String):
	if FileAccess.file_exists(folder+name):DirAccess.remove_absolute(ProjectSettings.globalize_path(folder+name))

func _write(name:String,data:PackedByteArray)->bool:
	var out:=FileAccess.open(folder+name+".new",FileAccess.WRITE)
	if not out:return false
	var ok:=out.store_buffer(data)
	out.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(folder+name+".new"),ProjectSettings.globalize_path(folder+name))==OK

func _saved(name:String)->Dictionary:
	if not FileAccess.file_exists(folder+name):return {}
	var envelope=JSON.parse_string(FileAccess.get_file_as_string(folder+name))
	if not envelope is Array or envelope.size()!=2 or not envelope[0] is String or not envelope[1] is String:return {}
	return Policy.verify(Marshalls.base64_to_raw(envelope[0]),Marshalls.base64_to_raw(envelope[1]),pem)

func _envelope()->PackedByteArray:
	return JSON.stringify([Marshalls.raw_to_base64(_raw),Marshalls.raw_to_base64(_sig)]).to_utf8_buffer()

func _mount(name:String)->bool:
	var data:=_saved(name)
	if not data.has("assets") or data.rules!=Channel.RULES:return false
	var path:=folder+str(data.assets.sha256)+".zip"
	if not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=data.assets.sha256:return false
	if name=="pending" and not _write("trying","1".to_utf8_buffer()):return false
	_active=Media.decode(path)
	if _active.is_empty():return false
	for key in _active:_active[key].take_over_path(key)
	_asset_build=int(data.assets.build)
	_mounted=name=="pending"
	return true

func menu_ready():
	if OS.has_feature("windows") and not OS.has_feature("editor"):Windows.acknowledge()
	if not _mounted:return
	if FileAccess.file_exists(folder+"active") and not _write("previous",FileAccess.get_file_as_bytes(folder+"active")):return
	if _write("active",FileAccess.get_file_as_bytes(folder+"pending")):
		_remove("pending")
		_remove("trying")
		_mounted=false

func can_connect()->bool:
	return _disabled or (checked and not busy and _verified and not required)

func _set_status(msg:String,level:="muted"):
	status_text=msg
	status_level=level
	status_changed.emit()

func _error(msg:String):
	busy=false
	checked=true
	progress=-1
	_set_status(msg,"error")

func _fetch_bytes(base:String,path:String,limit:int)->PackedByteArray:
	if not base.begins_with("https://") and not (_testing and base.begins_with("http://127.0.0.1:")):return PackedByteArray()
	# A small manifest should fail over quickly. Give an APK block room on slow links.
	if platform=="android":
		_http.timeout=65.0 if path.begins_with("chunks/") else 8.0
		_http.accept_gzip=false
	_http.body_size_limit=limit
	if _http.request(base.trim_suffix("/")+"/"+path,PackedStringArray(["Cache-Control: no-cache"]))!=OK:return PackedByteArray()
	var response:Array=await _http.request_completed
	if response[0]!=HTTPRequest.RESULT_SUCCESS or response[1]!=200:return PackedByteArray()
	return response[3]

func check_latest(force:=false):
	if _disabled or busy:return
	if not _testing and (NetRoom.phase!=NetRoom.OFF or NetDuel.phase!=NetDuel.OFF):return
	if not force and checked and Time.get_ticks_msec()-_time<120000:return
	busy=true
	checked=false
	_verified=false
	required=false
	update_available=false
	ready_to_apply=false
	announcement=""
	progress=-1
	_set_status("正在核对对战版本…","gold")
	var previous:=_saved("last")
	_index={}
	for i in origins.size():
		if i>0 and platform=="android":_set_status("正在核对备用更新源…","gold")
		var raw:=await _fetch_bytes(origins[i],"release.json",2097152)
		if raw.is_empty():continue
		var sig:=await _fetch_bytes(origins[i],"release.json.sig",1024)
		var data:=Policy.verify(raw,sig,pem)
		if data.is_empty():continue
		if not previous.is_empty() and (data.sequence<previous.sequence or (data.sequence==previous.sequence and data!=previous)):continue
		_raw=raw
		_sig=sig
		_index=data
		_origin_index=i
		break
	if _index.is_empty():
		_error("无法验证版本，可离线游玩或重试")
		return
	if not _write("last",_envelope()):
		_error("无法保存版本记录，请检查可用空间")
		return
	_time=Time.get_ticks_msec()
	_clean_cache()
	var plan:=Policy.plan(_index,platform,_asset_build)
	_item=plan.item
	required=plan.required
	announcement=_index.get("announcement","")
	_verified=true
	checked=true
	busy=false
	if not plan.error.is_empty():
		_error(plan.error)
		return
	update_available=not _item.is_empty()
	if not update_available:
		_set_status("当前版本 v"+current_version()+" · 对战版本一致","ok")
		return
	if _item.kind=="reload":
		ready_to_apply=true
		_set_status("新版已发布，请刷新游戏","gold")
		return
	_file=folder+str(_item.sha256)+str({"apk":".apk","pck":".pck","pack":".zip"}[_item.kind])
	ready_to_apply=FileAccess.file_exists(_file) and FileAccess.get_sha256(_file)==_item.sha256
	if required and not ready_to_apply and not _testing:
		download_update()
		return
	_set_status(("更新已就绪 " if ready_to_apply else "发现新版 ")+str(_index.version),"gold")

func _hash(bytes:PackedByteArray)->String:
	var ctx:=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()

func _download_block(name:String, chunk:Dictionary)->PackedByteArray:
	# Retry only the selected Android mirror once, then use the independent backup.
	var extra:=1 if platform=="android" and not _testing else 0
	for attempt in range(origins.size()+extra):
		var offset:=maxi(0,attempt-extra)
		if attempt>0 and extra>0:
			var hint:="重试当前分块" if offset==0 else "正在切换下载源"
			_set_status("%s · %d%%" % [hint,progress],"gold")
			await get_tree().create_timer(0.8).timeout
		var index:=(_origin_index+offset)%origins.size()
		var data:=await _fetch_bytes(origins[index],name,int(chunk.size))
		if data.size()==chunk.size and _hash(data)==chunk.sha256:
			if extra>0:_origin_index=index
			return data
	return PackedByteArray()

func download_update():
	if busy or not update_available or ready_to_apply or not _verified:return
	busy=true
	progress=0
	_set_status("正在下载 %s · 共 %.1f MB" % [_index.version,_item.size/1048576.0] if platform=="android" else "准备更新…","gold")
	var partial:=_file+".part"
	var out:=FileAccess.open(partial,FileAccess.WRITE)
	if not out:
		_error("无法创建更新文件")
		return
	var written:=0
	for chunk in _item.chunks:
		var name:String="chunks/"+chunk.sha256
		var bytes:=PackedByteArray()
		if FileAccess.file_exists(folder+name) and FileAccess.get_sha256(folder+name)==chunk.sha256:
			bytes=FileAccess.get_file_as_bytes(folder+name)
		if bytes.is_empty():
			bytes=await _download_block(name,chunk)
			if bytes.is_empty():
				out.close()
				_error("下载中断或校验失败，已保留进度，可继续下载")
				return
			if not _write(name,bytes):
				out.close()
				_error("无法保存分块，请检查剩余空间")
				return
		if not out.store_buffer(bytes):
			out.close()
			_error("空间不足，请清理后重试")
			return
		written+=bytes.size()
		progress=int(100.0*written/_item.size)
		if platform=="android":
			_set_status("更新 %s · %.1f / %.1f MB" % [_index.version,written/1048576.0,_item.size/1048576.0],"gold")
		else:
			_set_status("正在更新 %d%%"%progress,"gold")
		await get_tree().process_frame
	out.close()
	if written!=_item.size or FileAccess.get_sha256(partial)!=_item.sha256:
		_error("整包校验失败，已保留原版")
		return
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(partial),ProjectSettings.globalize_path(_file))!=OK:
		_error("无法保存更新文件")
		return
	busy=false
	ready_to_apply=true
	_set_status("更新已校验，可应用","ok")

func apply_update():
	if busy or not ready_to_apply or not _verified:return
	if _item.kind=="reload":
		if OS.has_feature("web"):JavaScriptBridge.eval("window.location.reload()",true)
		return
	if FileAccess.get_sha256(_file)!=_item.sha256:
		ready_to_apply=false
		_error("文件已变化，请重新下载")
		return
	if _item.kind=="pack":
		if Media.decode(_file).is_empty() or not _write("pending",_envelope()):
			_error("素材包不可用，保留原版")
			return
		_set_status("素材已就绪，重新启动游戏后生效","gold")
	elif _item.kind=="apk":
		_set_status(Android.install(_file),"gold")
	elif not OS.has_feature("editor") and Windows.launch(ProjectSettings.globalize_path(_file),_item.sha256):
		busy=true
		get_tree().quit()
	else:_error("未能启动更新器，保留当前版本")

func updates_enabled()->bool:
	return not _disabled

func update_kind()->String:
	return _item.get("kind","")

# Preserve the active and rollback archives, current download and reusable blocks.
func _clean_cache():
	var retain:={}
	var blocks:={}
	for name in ["active","previous","pending"]:
		var data:=_saved(name)
		if data.has("assets"):retain[data.assets.sha256]=true
	for artifact in [_index.platforms.get(platform,{}),_index.get("assets",{})]:
		if not artifact.has("chunks"):continue
		retain[artifact.sha256]=true
		for chunk in artifact.chunks:blocks[chunk.sha256]=true
	for file in DirAccess.get_files_at(folder+"chunks"):
		if Policy.valid_hash(file) and not blocks.has(file):_remove("chunks/"+file)
	for file in DirAccess.get_files_at(folder):
		var digest:=file.get_slice(".",0)
		if Policy.valid_hash(digest) and not retain.has(digest) and file.get_extension() in ["apk","zip","pck","part"]:
			_remove(file)
