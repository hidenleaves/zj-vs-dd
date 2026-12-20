extends SceneTree
## Contact, return path, checkpoint and audio regression for chapter one.
const Chapter=preload("res://scripts/inn/chapter.gd")
const Journal=preload("res://scripts/inn/journal.gd")
var a
var n=0
var failures=0
var saves=[]
func _initialize():call_deferred("run")
func check(ok:bool,what:String):
	n+=1
	if not ok:
		failures+=1
		printerr("FAIL ",what)
func mix():
	var out={}
	for i in AudioServer.bus_count:
		out[AudioServer.get_bus_name(i)]=[AudioServer.get_bus_volume_db(i),AudioServer.is_bus_mute(i),AudioServer.get_bus_send(i)]
	return out

func touch(id:String):
	for obj in a.objects:
		if obj.id!=id:continue
		a.r.x=obj.x
		a.speed=0
		a._physics_process(1./60.)
		check(a.mode=="walk" and a.near==id,"contact "+a.site()+" / "+id)
		a.interact(id)
		return
	check(false,"missing "+id)

func restore_at(expected:String):
	var x=a.r.x
	var y=a.r.y
	var saved=a.book.save()
	check(saved and a.book.restore(),"load "+expected)
	a.resume_run()
	check(a.site()==expected and absf(a.r.x-x)<1.1 and absf(a.r.y-y)<.1,"resume "+expected)
	var backup=Journal.new()
	backup.path=a.book.path+".bak"
	check(backup.restore() and a.Byways.place(backup.run)==expected and absf(backup.run.x-x)<1.1,"preserve original checkpoint "+expected)

func byway(id:String,score:String):
	var parent=a.site()
	touch("visit_"+id)
	check(a.site()==id and a.music.room==score,"enter "+id)
	check(not a.upper and a.r.y==280,"annex floor "+id)
	restore_at(id)
	for row in a.Byways.STOPS[id]:
		var name=row.split(" ")[0]
		touch(name)
		check(a.mode=="talk","object response "+name)
		if name=="ferry_tea":
			a.choose(3)
			check(a.music.room=="rain","rain")
			restore_at("inn")
			check(a.r.flags.ferry_time=="rain" and a.music.room=="rain","restore rain")
		else:a.choose(0)
	touch("leave_annex")
	check(a.site()==parent,"exit "+id)

func run():
	var original=mix()
	var tree=load("res://scenes/adventure.tscn").instantiate()
	a=tree
	var base="user://check_scroll_"+str(OS.get_process_id())
	for suffix in ["","_folio2","_folio3"]:saves.append(base+suffix+".save")
	a.book.path=saves[0]
	root.add_child(a)
	a.set_process(false)
	a.set_physics_process(false)
	check(a.mode=="title" and not a.r,"clean start")
	for name in a.music.BUSES:check(AudioServer.get_bus_index(name)>=0,"send "+name)
	check(AudioServer.get_bus_index(a.music.duck_name)>=0,"local duck send")
	check(a.music.tracks.Music[0].bus==a.music.duck_name,"score routing")
	a.music.laugh()
	check(a.music.voice_line.bus==a.music.VOICE,"voice send")
	var voice=AudioServer.get_bus_index(a.music.VOICE)
	AudioServer.set_bus_mute(voice,false)
	a.music._process(.2)
	check(a.music.duck_db<0,"spoken line ducks local score")
	AudioServer.set_bus_mute(voice,true)
	a.music._process(.9)
	check(a.music.duck_db==0,"muting the voice leaves the score audible")
	a.confirm()
	a.skip()
	a.travel("hall",100)
	byway("kitchen","kitchen")
	byway("inn","ferry")
	touch("stairs")
	restore_at("gallery")
	check(a.r.y==98 and a.r.y+a.gallery_offset()==280,"balcony projection")
	byway("eaves","eaves")
	check(a.upper and a.r.y==98,"exit to upper hall")
	touch("down")
	a.travel("path",102)
	touch("brook")
	a.index=2
	a.panel("history")
	a.back()
	check(a.mode=="talk" and a.index==2,"history restores choice")
	a.choose(2)
	check(a.r.flags.brook_time=="mistnight" and a.music.room=="mistnight","night stream")
	touch("ridge")
	check(a.high_path(),"bridge")
	a.r.x=416.
	a._physics_process(1./60.)
	check(a.near!="bamboo_box" and a.r.y==Chapter.bridge_y(416),"unobstructed path below chest")
	var jump=InputEventKey.new()
	jump.keycode=KEY_W
	jump.pressed=true
	a._input(jump)
	for j in 45:a._physics_process(1./60.)
	check(a.grounded and a.r.y==129,"land on optional ledge")
	restore_at("pass")
	var gold=a.r.coins
	for j in 2:
		touch("bamboo_box")
		a.choose(0)
	check(a.r.coins==gold+4,"only one chest reward")
	a.r.x=580
	for j in 26:a._physics_process(1./60.)
	check(a.grounded and a.r.y==Chapter.bridge_y(580),"walk off ledge")
	touch("cavern")
	restore_at("cave")
	touch("descent")
	check(a.high_path() and a.r.x>1200,"eastern return")
	touch("foot")
	check(a.site()=="path" and a.music.room=="mistnight","restore weather after cave")
	a.travel("temple",130)
	byway("library","library")
	a.travel("vault",130)
	byway("engine","engine")
	a.travel("roof",110)
	byway("altar_roof","roof")
	for i in [1,2,0]:
		a.panel("slots")
		a.index=i
		a.confirm()
		check(a.book.path==saves[i] and a.mode=="title","switch folio "+str(i))
		if i==0:
			check(a.r.room=="roof" and a.r.flags.has("bamboo_box"),"first folio preserved")
		else:
			check(not a.r and not a.book.memory.endings,"separate folio")
			a.confirm()
			a.skip()
			a.book.finish(i==1)
			if i==1:
				check(a.book.memory.endings.is_empty(),"unread morning stays private")
				a.book.remember()
				a.save()
			check(a.book.memory.endings==["梦未醒" if i==1 else "又一次"],"separate memory")
			a.panel("title")
			a.panel("memories")
			check(a.entries()==a.book.memory.endings,"earned memories only")
			a.back()
			check(a.mode=="title","memory exit")
	a.save()
	var data=a.book.memory.duplicate(true)
	data.endings=["invalid"]
	var f=FileAccess.open(a.book.path,FileAccess.WRITE)
	f.store_buffer(var_to_bytes([1,a.r,data]))
	f.close()
	check(a.book.restore() and a.book.recovered,"bad memory falls back to backup")
	a.queue_free()
	await process_frame
	await create_timer(.9).timeout
	check(mix()==original,"original bus state and sends restored")
	for path in saves:
		for ext in ["",".bak",".new"]:
			if FileAccess.file_exists(path+ext):DirAccess.remove_absolute(path+ext)
	print("INN_BYWAYS checks=",n," failures=",failures)
	quit(int(failures>0))
