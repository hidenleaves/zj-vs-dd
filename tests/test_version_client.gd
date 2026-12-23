extends SceneTree

const Policy=preload("res://scripts/update/policy.gd")
var failures:=0
var count:=0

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
	print("VERSION_CLIENT checks=",count," failures=",failures)
	quit(int(failures>0))
