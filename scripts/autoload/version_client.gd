extends Node
signal status_changed
const Channel=preload("res://scripts/update/channel.gd")
const Policy=preload("res://scripts/update/policy.gd")
const Media=preload("res://scripts/update/media.gd")
const Windows=preload("res://scripts/update/windows.gd")
const Android=preload("res://scripts/update/android.gd")
const ApkDelta=preload("res://scripts/update/apk_delta.gd")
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
var _waiting_for_menu:=false
var _restored:=false
var _origin_index:=0
var _worker:=Thread.new()
var _response_code:=0
var _block_rejected:=false
var _delta_failed:=""
var _trial_apk:="" # Local loopback runner only. Never set from release data.

func _exit_tree():
	if _worker.is_started():_worker.wait_to_finish()

# APK hashing and reconstruction are disk-bound. Never touch the scene tree in a job.
func _run_job(job:Callable)->String:
	if _worker.start(job,Thread.PRIORITY_LOW)!=OK:return "无法启动更新任务"
	while _worker.is_alive():await get_tree().process_frame
	var result:Variant=_worker.wait_to_finish()
	return result if result is String else "更新任务异常"

static func _check_file(path:String,expected:Dictionary)->String:
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()!=int(expected.size):return "文件大小不符"
	file.close()
	return "" if FileAccess.get_sha256(path)==expected.sha256 else "文件校验失败"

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
	if platform=="android":
		get_tree().scene_changed.connect(_resume_media)
	if FileAccess.file_exists(folder+"trying"):
		# Never automatically re-mount a patch which crashed on startup.
		if FileAccess.file_exists(folder+"pending"):
			_write("rejected",FileAccess.get_file_as_bytes(folder+"pending"))
		_remove("pending")
		_remove("trying")
	elif FileAccess.file_exists(folder+"pending"):
		if _mount("pending"):return
		_remove("pending")
		_remove("trying")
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
	if not Policy.applicable(data,platform):return false
	var path:=folder+str(data.assets.sha256)+".zip"
	if not _check_file(path,data.assets).is_empty():return false
	if name=="pending" and not _write("trying","1".to_utf8_buffer()):return false
	var decoded:=Media.decode(path)
	if decoded.is_empty() and not Media.empty_pack(path):return false
	if not Media.replace(_active,decoded):return false
	_active=decoded
	_asset_build=int(data.assets.build)
	_mounted=name=="pending"
	if not _mounted:_restored=name=="previous"
	return true

func menu_ready():
	if OS.has_feature("windows") and not OS.has_feature("editor"):Windows.acknowledge()
	if _waiting_for_menu:_resume_media.call_deferred()
	if not _mounted:return
	if not _restored and FileAccess.file_exists(folder+"active") and not _write("previous",FileAccess.get_file_as_bytes(folder+"active")):return
	if _write("active",FileAccess.get_file_as_bytes(folder+"pending")):
		_remove("pending")
		_remove("trying")
		_remove("rejected")
		_mounted=false
		_restored=false

func _resume_media()->void:
	if not _waiting_for_menu or platform!="android":return
	var scene:=get_tree().current_scene
	if not scene or scene.scene_file_path not in ["res://scenes/main_menu.tscn","res://scenes/online.tscn"]:return
	if NetRoom.phase!=NetRoom.OFF or NetDuel.phase!=NetDuel.OFF:return
	_waiting_for_menu=false
	if not _mount("pending"):
		_remove("trying")
		_remove("pending")
		update_available=true
		_error("素材更新失败，已保留原版，可重试")
		return
	# The active scene stays visible. Future selections load the replacement
	# media via the normal ResourceLoader cache, with no APK installation.
	required=false
	update_available=false
	ready_to_apply=false
	busy=false
	progress=100
	_set_status("素材已更新 · 第 %d 版"%_asset_build,"ok")
	await get_tree().process_frame
	if _mounted:menu_ready()

func _stage_media()->void:
	if not _write("pending",_envelope()):
		_error("无法保存素材更新，请检查剩余空间")
		return
	_waiting_for_menu=true
	ready_to_apply=false
	update_available=false
	busy=false
	_resume_media()
	if _waiting_for_menu:_set_status("素材已下载，返回主菜单后自动更新","gold")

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
	_response_code=0
	if not base.begins_with("https://") and not (_testing and base.begins_with("http://127.0.0.1:")):return PackedByteArray()
	# A small manifest should fail over quickly. Give an APK block room on slow links.
	if platform=="android":
		_http.timeout=65.0 if path.begins_with("chunks/") else 8.0
		_http.accept_gzip=false
	_http.body_size_limit=limit
	if _http.request(base.trim_suffix("/")+"/"+path,PackedStringArray(["Cache-Control: no-cache"]))!=OK:return PackedByteArray()
	var response:Array=await _http.request_completed
	_response_code=int(response[1])
	if response[0]!=HTTPRequest.RESULT_SUCCESS or response[1]!=200:return PackedByteArray()
	return response[3]

func check_latest(force:=false):
	if _disabled or busy:return
	if _waiting_for_menu:
		_resume_media()
		return
	if not _testing and (NetRoom.phase!=NetRoom.OFF or NetDuel.phase!=NetDuel.OFF):return
	if not force and checked and Time.get_ticks_msec()-_time<120000:return
	busy=true
	checked=false
	_verified=false
	required=false
	update_available=false
	ready_to_apply=false
	announcement=""
	_item={}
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
	if not plan.error.is_empty():
		_error(plan.error)
		return
	update_available=not _item.is_empty()
	if not update_available:
		busy=false
		var label:=" · 素材 %d"%_asset_build if _asset_build else ""
		_set_status("当前版本 v"+current_version()+label+" · 对战版本一致","ok")
		return
	if _item.kind=="reload":
		busy=false
		ready_to_apply=true
		_set_status("新版已发布，请刷新游戏","gold")
		return
	_file=folder+str(_item.sha256)+str({"apk":".apk","pck":".pck","pack":".zip"}[_item.kind])
	if FileAccess.file_exists(_file):
		ready_to_apply=(await _run_job(_check_file.bind(_file,_item))).is_empty() if _item.kind=="apk" else FileAccess.get_sha256(_file)==_item.sha256
	busy=false
	if platform=="android" and _item.kind=="pack":
		if _saved("rejected").get("sequence")==_index.sequence:
			ready_to_apply=false
			_error("上次素材启动异常，已回退，可手动重试")
		elif ready_to_apply:_stage_media()
		else:await download_update()
		return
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
	_block_rejected=false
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
		if _response_code in [404,410] or not data.is_empty():_block_rejected=true
	return PackedByteArray()

# Downloaded chunks are retained individually; partial concatenations can always
# be rebuilt after process death. Only publish the APK after final verification.
func _receive(artifact:Dictionary,path:String)->String:
	var is_delta:bool=artifact.kind=="apk_delta"
	var label:="素材更新" if artifact.kind=="pack" else "差分更新" if is_delta else "分块更新"
	progress=0
	_block_rejected=false
	_set_status("%s %s · 共 %.2f MiB"%[label,_index.version,artifact.size/1048576.0] if platform=="android" else "准备更新…","gold")
	var out:=FileAccess.open(path,FileAccess.WRITE)
	if not out:return "无法创建更新文件"
	var written:=0
	for chunk in artifact.chunks:
		var name:String="chunks/"+chunk.sha256
		var bytes:=PackedByteArray()
		if FileAccess.file_exists(folder+name) and FileAccess.get_sha256(folder+name)==chunk.sha256:
			bytes=FileAccess.get_file_as_bytes(folder+name)
		if bytes.is_empty():
			bytes=await _download_block(name,chunk)
			if bytes.is_empty():
				out.close()
				return "下载中断或校验失败，已保留进度，可继续下载"
			if not _write(name,bytes):
				out.close()
				return "无法保存分块，请检查剩余空间"
		if not out.store_buffer(bytes):
			out.close()
			return "空间不足，请清理后重试"
		written+=bytes.size()
		progress=int(100.0*written/artifact.size)
		if platform=="android":
			_set_status("%s · %.2f / %.2f MiB" % [label,written/1048576.0,artifact.size/1048576.0],"gold")
		else:
			_set_status("正在更新 %d%%"%progress,"gold")
		await get_tree().process_frame
	out.close()
	if written!=artifact.size:return "文件大小不符，已保留原版"
	return ""

# Prefer a nearly complete full-package download to a more expensive patch.
static func _missing_bytes(root:String,artifact:Dictionary)->int:
	var missing:=0
	var counted:={}
	for chunk in artifact.chunks:
		if counted.has(chunk.sha256):continue
		counted[chunk.sha256]=true
		var path:String=root+"chunks/"+chunk.sha256
		if not FileAccess.file_exists(path) or not _check_file(path,chunk).is_empty():
			missing+=int(chunk.size)
	return missing

static func _check_base(base:String,root:String,delta:Dictionary,target:Dictionary)->String:
	if not _check_file(base,{"size":delta.base_size,"sha256":delta.base_sha256}).is_empty():
		return "旧包不匹配"
	if _missing_bytes(root,target)<=_missing_bytes(root,delta):
		return "继续使用已缓存的分块"
	return ""

func _prepare_android(partial:String,delta:Dictionary)->String:
	var base:=_trial_apk if _testing and not OS.has_feature("android") else Android.installed_apk()
	progress=-1
	_set_status("正在核对已安装版本…","gold")
	var snapshot_name:String=delta.base_sha256+".base"
	var saved:String=folder+delta.base_sha256+".apk"
	if OS.has_feature("android") and not base.is_empty():
		if not FileAccess.open(base,FileAccess.READ):
			if FileAccess.file_exists(saved) and (await _run_job(_check_file.bind(saved,{"size":delta.base_size,"sha256":delta.base_sha256}))).is_empty():
				base=saved
			else:
				_remove(snapshot_name)
				if await Android.snapshot(get_tree(),folder+snapshot_name,int(delta.base_size)):
					base=folder+snapshot_name
				else:
					_remove(snapshot_name)
					base=""
	var reason:="未找到旧包"
	if not base.is_empty():
		reason=await _run_job(_check_base.bind(base,folder,delta,_item))
	if reason.is_empty():
		var patch_name:String=delta.sha256+".patch"
		var error:=await _receive(delta,folder+patch_name)
		if error.is_empty():
			progress=-1
			_set_status("差分已下载，正在合成并校验安装包…","gold")
			reason=await _run_job(ApkDelta.apply.bind(base,folder+patch_name,partial,delta,_item))
		_remove(patch_name)
		_remove(snapshot_name)
		if not error.is_empty():
			# A transient outage must not turn a small patch into a full download.
			if not _block_rejected:return error
			reason="补丁不可用"
		if reason.is_empty():return ""
		# Retrying with the much larger full APK cannot repair local write failures.
		if reason in ["无法创建差分临时文件","写入差分数据失败","复制基包数据失败"]:
			return "合成写入失败，请检查可用空间后重试"
	_delta_failed=delta.sha256
	_remove(snapshot_name)
	_remove(partial.trim_prefix(folder))
	_set_status(reason+"，切换至分块更新","gold")
	await get_tree().process_frame
	return await _receive_full(partial)

func _receive_full(partial:String)->String:
	var error:=await _receive(_item,partial)
	if not error.is_empty():return error
	if _item.kind=="apk":
		progress=-1
		_set_status("正在校验安装包…","gold")
		return await _run_job(_check_file.bind(partial,_item))
	if FileAccess.get_sha256(partial)!=_item.sha256:return "整包校验失败，已保留原版"
	return ""

func download_update():
	if busy or not update_available or ready_to_apply or not _verified:return
	busy=true
	var partial:=_file+".part"
	_remove(partial.trim_prefix(folder))
	var delta:=Policy.delta_for(_item,Channel.BUILD.android) if platform=="android" else {}
	var error:String
	if not delta.is_empty() and delta.sha256!=_delta_failed:
		error=await _prepare_android(partial,delta)
	else:
		error=await _receive_full(partial)
	if not error.is_empty():
		_remove(partial.trim_prefix(folder))
		_error(error)
		return
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(partial),ProjectSettings.globalize_path(_file))!=OK:
		_error("无法保存更新文件")
		return
	if platform=="android" and _item.kind=="pack":
		_stage_media()
		return
	busy=false
	progress=100
	ready_to_apply=true
	_set_status("更新已校验，可应用","ok")

func apply_update():
	if busy or not ready_to_apply or not _verified:return
	if _item.kind=="reload":
		if OS.has_feature("web"):JavaScriptBridge.eval("window.location.reload()",true)
		return
	var changed:=false
	if _item.kind=="apk":
		busy=true
		progress=-1
		_set_status("正在验证安装包…","gold")
		changed=not (await _run_job(_check_file.bind(_file,_item))).is_empty()
		busy=false
	else:changed=FileAccess.get_sha256(_file)!=_item.sha256
	if changed:
		ready_to_apply=false
		_error("文件已变化，请重新下载")
		return
	if _item.kind=="pack":
		if platform=="android":
			_stage_media()
			return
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
		if Policy.applicable(data,platform):retain[data.assets.sha256]=true
	for artifact in [_index.platforms.get(platform,{}),_index.get("assets",{})]:
		if not artifact.has("chunks"):continue
		retain[artifact.sha256]=true
		for chunk in artifact.chunks:blocks[chunk.sha256]=true
		if platform=="android" and artifact.kind=="apk" and int(artifact.build)>Channel.BUILD.android:
			var delta:=Policy.delta_for(artifact,Channel.BUILD.android)
			if not delta.is_empty():retain[delta.base_sha256]=true
			for chunk in delta.get("chunks",[]):blocks[chunk.sha256]=true
	for file in DirAccess.get_files_at(folder+"chunks"):
		if Policy.valid_hash(file) and not blocks.has(file):_remove("chunks/"+file)
	for file in DirAccess.get_files_at(folder):
		var digest:=file.get_slice(".",0)
		if Policy.valid_hash(digest) and file.get_extension() in ["patch","part","base"]:
			_remove(file)
			continue
		if Policy.valid_hash(digest) and not retain.has(digest) and file.get_extension() in ["apk","zip","pck"]:
			_remove(file)
