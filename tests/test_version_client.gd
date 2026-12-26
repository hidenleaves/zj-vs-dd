extends SceneTree

const Policy=preload("res://scripts/update/policy.gd")
var failures:=0
var count:=0

const HERO:="res://assets/characters/qingya/avatar.png"
const ART:="res://assets/characters/xuanyi/finish/next.webp"
const AUDIO:="res://assets/characters/xuanyi/finish/foley.ogg"
const SWORD:="res://assets/audio/combat/blade.wav"
const BUILD:=Policy.Channel.BUILD.android

func mobile_client(pem:String,folder:String):
	var client=load("res://scripts/autoload/version_client.gd").new()
	root.add_child(client)
	client.platform="android"
	client._testing=true
	client._disabled=false
	client.folder=folder
	client.pem=pem
	client._boot()
	return client

func fetch(client,url:String,route:String):
	client.origins.assign([url+"/"+route])
	await client.check_latest(true)
	await process_frame
	await process_frame

func android_hot(url:String,pem:String):
	var path:="user://trial-mobile-%d/"%OS.get_process_id()
	var client=mobile_client(pem,path)
	var original:Texture2D=load(HERO)
	var color:=original.get_image().get_pixel(0,0)
	await fetch(client,url,"hot")
	check(client._waiting_for_menu and client._asset_build==0,"no swap outside menus")
	check(load(HERO)==original and not client.ready_to_apply,"battle retains original, no installer")
	var menu=load("res://scenes/main_menu.tscn").instantiate()
	menu.version=client
	root.add_child(menu)
	current_scene=menu
	await process_frame
	await process_frame
	check(client._asset_build==BUILD+1 and client.can_connect(),"deferred media commits in menu")
	check(not menu._update_prompt.opened() and not client.ready_to_apply,"media needs no installer action")
	check(load(HERO).get_image().get_pixel(0,0).is_equal_approx(Color("329687")),"PNG overrides same path")
	check(client._active.get(ART) is ImageTexture and client._active.get(AUDIO) is AudioStreamOggVorbis and client._active.get(SWORD) is AudioStreamWAV,"WebP Ogg and WAV decoded")
	check(client._saved("active").get("sequence")==BUILD+1,"overlay persisted")
	await fetch(client,url,"hot")
	check(not client.update_available and client.can_connect(),"same overlay not downloaded twice")
	var room=root.get_node("NetRoom")
	room.phase=room.ROOM
	await fetch(client,url,"hot2")
	check(client._waiting_for_menu and client._asset_build==BUILD+1,"room cannot swap")
	room.phase=room.OFF
	client._resume_media()
	await process_frame
	await process_frame
	check(client._asset_build==BUILD+2 and client._active.size()==1,"complete overlay replaces previous set")
	check(load(HERO).get_image().get_pixel(0,0).is_equal_approx(Color("ff4455")),"second hot image active")
	check(load(ART) is CompressedTexture2D,"removed override restores imported texture")
	await fetch(client,url,"badmedia")
	check(client.status_level=="error" and client._asset_build==BUILD+2 and not FileAccess.file_exists(path+"pending"),"forbidden file preserves active set")
	await fetch(client,url,"reset")
	check(client._active.is_empty() and client._asset_build==BUILD+4 and load(HERO).get_image().get_pixel(0,0).is_equal_approx(color),"empty overlay restores base APK")
	check(client.can_connect() and not client.update_available and not client.ready_to_apply,"empty overlay confirms media revision")
	await fetch(client,url,"newapk")
	check(client.update_kind()=="apk" and client.required and client._asset_build==BUILD+4,"newer APK has priority")
	client._write("pending",client._envelope())
	check(not client._mount("pending"),"foreign APK must not mount")
	client._remove("pending")
	await fetch(client,url,"wrongbase")
	check(not client.update_available and client._asset_build==BUILD+4,"old APK cannot override installed APK")
	await fetch(client,url,"mismatch")
	check(not client._verified,"inconsistent manifest rejected")
	var restart=mobile_client(pem,path)
	check(restart._asset_build==BUILD+4 and restart._active.is_empty(),"empty overlay survives restart")
	restart.queue_free()
	client._write("pending",FileAccess.get_file_as_bytes(path+"previous"))
	client._write("trying","1".to_utf8_buffer())
	var retry=mobile_client(pem,path)
	check(retry._asset_build==BUILD+4 and retry._saved("rejected").get("sequence")==BUILD+2,"interrupted mount rolls back")
	retry.queue_free()
	unload_current_scene()
	client.queue_free()
	await process_frame

func _initialize():
	call_deferred("run")

func check(ok:bool,label:String):
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func run():
	var v=root.get_node("VersionClient")
	check(v.can_connect() and not v.updates_enabled(),"unconfigured isolation")
	check(not Policy.positive(-1) and not Policy.positive(1.5),"invalid build")
	check(not Policy.valid_hash("../bad") and not Policy.valid_hash("z".repeat(64)),"invalid hash")
	check(not Policy.artifact({"kind":"apk","build":9},"apk"),"missing fields")
	var args=OS.get_cmdline_user_args()
	if not args.is_empty():
		var url=args[0]
		v.platform="windows"
		v._testing=true
		v._disabled=false
		v.folder="user://trial-"+str(OS.get_process_id())+"/"
		v.pem=FileAccess.get_file_as_string(args[1])
		v.origins.assign([url+"/broken",url+"/good"])
		v._boot()
		v.check_latest(true)
		check(not v.can_connect(),"pending")
		while v.busy:await process_frame
		print("INDEX ",v.status_text)
		check(v.required and not v.can_connect() and v.update_available,"mandatory client")
		if not v.update_available:
			quit(1)
			return
		check(not root.get_node("NetRoom").connect_server("127.0.0.1",1),"lobby gated")
		root.get_node("NetDuel").open(false,"127.0.0.1",1)
		check(root.get_node("NetDuel").phase==0,"direct gated")
		var data:Dictionary=v._index.duplicate(true)
		check(Policy.plan(data,"android",0).item.kind=="apk","android installer path")
		check(Policy.plan(data,"web",0).item.kind=="reload","web reload")
		data.mandatory=false
		check(not Policy.plan(data,"windows",0).required,"optional update")
		for field in ["lobby","direct","rules"]:
			var copy=data.duplicate(true)
			copy[field]="changed" if field=="rules" else 100
			check(Policy.plan(copy,"windows",0).required,field+" mismatch")
		data.platforms.windows.build=8
		data.rules="changed"
		check(not Policy.plan(data,"windows",0).error.is_empty(),"no compatible binary")
		await v.download_update()
		check(not v.ready_to_apply and v.progress==-1,"interruption")
		await v.download_update()
		check(v.ready_to_apply and v.progress==100,"resume")
		var f=FileAccess.open(v._file,FileAccess.WRITE)
		f.store_string("bad")
		f.close()
		v.apply_update()
		check(not v.ready_to_apply,"recheck before use")
		await v.download_update()
		check(v.ready_to_apply,"rebuild from cached blocks")
		for route in ["broken","older"]:
			v.origins.assign([url+"/"+route])
			await v.check_latest(true)
			check(not v.can_connect() and not v.update_available,"reject "+route)
		v.origins.assign([url+"/media"])
		await v.check_latest(true)
		check(v.update_kind()=="pack" and v.can_connect(),"optional assets")
		await v.download_update()
		v.apply_update()
		check(FileAccess.file_exists(v.folder+"pending"),"stage")
		var portrait="res://assets/characters/qingya/portrait.png"
		var original=load(portrait)
		check(original.get_width()!=32,"base portrait")
		check(v._mount("pending"),"verified media")
		check(load("res://assets/ui/update_probe.png")!=null,"game resource cache")
		check(load(portrait).get_width()==32,"override existing resource")
		v.menu_ready()
		check(FileAccess.file_exists(v.folder+"active") and not FileAccess.file_exists(v.folder+"trying"),"commit on menu")
		v._write("pending",v._envelope())
		v._write("trying","1".to_utf8_buffer())
		var retry=load("res://scripts/autoload/version_client.gd").new()
		root.add_child(retry)
		retry.folder=v.folder
		retry.pem=v.pem
		retry._boot()
		check(retry._asset_build==11 and not FileAccess.file_exists(v.folder+"pending"),"recovery after interrupted start")
		retry.queue_free()
		await android_hot(url,v.pem)
	print("VERSION_CLIENT checks=",count," failures=",failures)
	quit(int(failures>0))
