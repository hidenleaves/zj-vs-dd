extends Control
const C=preload("chapter.gd")
const Byways=preload("byways.gd")
const Story=preload("story.gd")
const Logbook=preload("logbook.gd")
const Arts=preload("arts.gd")
const Manual=preload("manual.gd")
const Gazetteer=preload("gazetteer.gd")
const Satchel=preload("satchel.gd")
const Records=preload("records.gd")
var task_focus=-1
const Battle=preload("battle.gd")
var book=preload("journal.gd").new()
var story=Story.new()
var music=preload("music.gd").new()
var feedback=preload("feedback.gd").new()
var world=preload("world.gd").new()
var ui=preload("view.gd").new()
var bridge
# The first folio keeps the original save name. Other folios never share memory.
var folio=0
var folio_base=""
var folios=[]
var return_to="title"
var leaves=[]
var leaf=0
var bag_choice=0
var history_page=0
var hold_time=Vector3.ZERO
var log_choice=0
var mode="title"
var index=0
var t=0.
var elapsed=0.
var fade=0.
var notice=""
var left=0.
var cam=0.
var upper=false
var lock_times={}
func site()->String:
	return Byways.place(r)
func gallery_offset()->float:
	return 182. if upper and r.room=="hall" else 0.

func high_path():
	return r.flags.get("high_path",false) and r.room=="path"

func cross_bridge(east:bool):
	lane(false)
	r.flags.high_path=true
	r.flags.seen_pass=true
	r.x=1216 if east else 116
	r.y=C.bridge_y(r.x)
	cam=clampf(r.x-320.,0.,640.)
	objects=[{id="foot",x=116,y=C.bridge_y(116),label="回到主路",type="door"},
		{id="bamboo_box",x=416,y=129,label="桥边旧匣",type="box"},
		{id="shrine_lamp",x=1144,y=C.bridge_y(1144),label="桥头石灯",type="sign"},
		{id="cavern",x=1228,y=C.bridge_y(1228),label="穿过瀑帘",type="door"}]

func lane(on:bool):
	feedback.clear()
	grounded=true
	r.flags.erase("high_path")
	upper=on
	if r.room=="hall":
		r.x=131 if on else 389
		r.y=98 if on else 280
		objects=[] if on else C.objects("hall")
		Byways.add_doors(objects,"gallery" if on else "hall")
		if on:
			objects.append_array([{id="down",x=112,y=98,label="下楼",type="door"},{id="tea",x=367,y=98,label="留给谁的糕",type="box"},{id="ledger",x=1036,y=98,label="翻看账簿",type="box"}])
	else:
		r.x=153 if on else 927
		r.y=280
		objects=[{id="descent",x=153,y=280,label="返回竹径",type="door"},{id="page1",x=991,y=280,label="水帘后的旧拳谱",type="box"}] if on else C.objects("path")
		music.place("cave" if on else "path",r.flags,book.memory.loops)
	speed=0
	vy=0
	near=""
	cam=clampf(r.x-320,0,640)
	if r.room=="hall":music.place("gallery" if on else "hall",r.flags,book.memory.loops)
	if on:
		r.flags.upper_room=r.room
		r.flags["seen_gallery" if r.room=="hall" else "seen_cave"]=true
	else:r.flags.erase("upper_room")

var speed=0.
var vy=0.
var face=1
var grounded=true
var objects=[]
var input_delay=0.0
var near=""
var advance_to:=""
var shot_start:=-1.
var previous_shot:=""
var shot:=""
func shot_age()->float:
	if previous_shot!=shot or shot_start<0:
		previous_shot=shot
		shot_start=t
	return t-shot_start
var portrait:=""
var section_start:=-6.
var reel_mark:=-1
var who=""
var speaker_label:=""
var line=""
var options=[]
var shown=0.
var last_step=0.
# Advance only through distance actually covered, even in a left-facing run.
var gait_phase=0.
var walking=false
var lost_step=preload("lost_step.gd").new()
var opened_at={}
var burst=0.
var boxes=[]
var r:Dictionary:
	get:return book.run

func _ready():
	add_child(music)
	book.restore()
	music.play("dream")
	if book.recovered:toast("已恢复上一份有效存档")
	for pair in [["inspect",KEY_E],["bag",KEY_B],["log",KEY_N],["map",KEY_M],["jump",KEY_W],["run",KEY_SHIFT]]:
		var action="inn_"+pair[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var key=InputEventKey.new()
			key.keycode=pair[1]
			InputMap.action_add_event(action,key)

func panel(id:String):
	card_reveal=false
	if id=="slots":
		if folio_base.is_empty():folio_base=book.path
		folios.clear()
		for i in 3:
			if i==folio:
				folios.append(book)
				continue
			var entry=preload("journal.gd").new()
			entry.path=folio_base if i==0 else folio_base.get_basename()+"_folio"+str(i+1)+".save"
			entry.restore()
			folios.append(entry)
	if id=="memories":return_to=mode
	if id=="map":task_focus=index if mode=="log" else -1
	if id=="history":
		hold_time=Vector3(elapsed,t,shot_start)
		log_choice=index
		history_page=0
	mode=id
	if id not in ["talk","history"] and not (id=="walk" and shot):previous_shot=""
	reel_mark=-1
	walking=false
	gait_phase=0.
	elapsed=0.
	boxes=[]
	index=folio if id=="slots" else 0
	if id=="map":
		index=Gazetteer.GRID.find(r.room)
		music.cue("paper")
	queue_redraw()

func toast(text:String,sound="move"):
	notice=text
	left=2.3
	music.cue(sound)

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and mode=="walk" and book:
		save()

func spark():
	burst=.8
	music.cue("box")

func save():
	if not book.save():toast("存档写入失败，请检查可用空间")

# Native chapter entry only. Keep strong resource references for this visit.
# Construct the actual arena, bind input and start its clock only in fight().
var _duel_loader: Thread
var _duel_files: Array = []

static func _read_duel_files() -> Array:
	return [
		ResourceLoader.load("res://scenes/arena.tscn"),
		ResourceLoader.load("res://scripts/inn/battle_scroll.gd"),
		ResourceLoader.load("res://assets/inn/audio/song_fight.ogg"),
	]

func _prepare_duels() -> void:
	# WebPacks owns loading on the single-threaded browser build.
	if OS.has_feature("web") or DisplayServer.get_name()=="headless":
		return
	if _duel_loader or not _duel_files.is_empty():
		return
	var worker := Thread.new()
	if worker.start(_read_duel_files, Thread.PRIORITY_LOW)==OK:
		_duel_loader=worker

func _collect_duels() -> void:
	if _duel_loader:
		_duel_files=_duel_loader.wait_to_finish()
		_duel_loader=null

func _exit_tree() -> void:
	_collect_duels()
	_duel_files.clear()

func new_run(id:int):
	_prepare_duels()
	book.begin(id)
	story.bind(self)
	travel("room",215)
	panel("intro")
	music.play("dream")
	music.cue("bell")

func resume_run():
	story.bind(self)
	if r.ending!="" and r.flags.get("afterword","")=="pending":
		panel("end")
		music.play("end")
		return
	if r.ending!="" and not C.afterword(r):
		panel("summary")
		music.play("end")
		return
	if r.pending=="" and not C.afterword(r):_prepare_duels()
	var resume_lane=r.flags.get("upper_room","")==r.room and r.room in ["hall","path"]
	var was_high=high_path()
	var sub=site()
	var saved_x=r.x
	var saved_y=r.y
	# Restoring the parent as a checkpoint would overwrite the valid side path backup.
	travel(r.room,r.x,sub==r.room)
	if sub in Byways.BRANCHES:
		if sub=="eaves":r.flags.upper_room="hall"
		Byways.enter(self,sub,saved_x)
	elif was_high:
		cross_bridge(false)
		r.x=clampf(saved_x,76,1255)
		r.y=129 if r.x>=371 and r.x<=459 and saved_y<=129.1 else C.bridge_y(r.x)
		cam=clampf(r.x-320.,0.,640.)
		save()
	elif resume_lane:
		lane(true)
		r.x=saved_x
		cam=clampf(r.x-320,0,640)
		save()
	if r.cards:panel("cards")
	elif r.pending!="":fight(r.pending)
	elif r.has("reading") or r.has("prompt"):story.resume()
	elif r.flags.has("coda"):follow()

func rewind():
	_prepare_duels()
	book.begin()
	story.bind(self)
	travel("room",215)
	toast("再醒 · 窗外那只鸟又叫了三声","bell")

func travel(room:String,x,checkpoint:bool=true):
	feedback.clear()
	r.flags.erase("high_path")
	r.flags.erase("annex")
	lock_times.clear()
	var previous=C.section(r)
	r.room=room
	if C.section(r)>previous:section_start=t
	r.x=x
	r.y=280
	upper=false
	r.flags.erase("upper_room")
	speed=0.
	vy=0.
	grounded=true
	face=-1 if x>800 else 1
	cam=clampf(x-320,0,640)
	near=""
	opened_at.clear()
	objects=C.objects(room,C.afterword(r))
	if not C.afterword(r):Byways.add_doors(objects,room)
	preload("echoes.gd").trace(self)
	for obj in objects:feedback.label(obj,r)
	if room not in r.seen:r.seen.append(room)
	panel("walk")
	fade=.42
	if checkpoint:
		music.place(room,r.flags,book.memory.loops)
		music.cue("door")
		save()

func talk(name_tag:String,text:String,choices:Array=[],credit:String=""):
	shot=""
	portrait=""
	advance_to=""
	who=name_tag
	speaker_label=credit if credit else name_tag
	line=text
	options=choices
	shown=0
	music.cue("speech")
	panel("talk")
	r.history.append(speaker_label+"　"+line.replace("\n",""))
	if r.history.size()>40:r.history.pop_front()

func interact(id:String):
	if mode!="walk":return
	for obj in objects:
		if obj.id!=id or absf(obj.x-r.x)>44 or absf(obj.y-r.y)>28:continue
		if obj.x!=r.x:face=1 if obj.x>r.x else -1
		feedback.begin(self,obj)
		if id in ["water","chime","wind"] and not r.flags.has("seal"):lock_times[id]=t
		if id=="key" or obj.type=="box" and not r.flags.has(id):opened_at[id]=t
		story.act(id)
		bookmark(id)
		feedback.label(obj,r)
		save()
		return

func bookmark(id:String):
	if mode=="talk" and options and not r.has("reading"):
		if id=="fan":id="parley"
		if book.can_resume(r,id):r.prompt=id

func choose(i:int):
	if mode!="talk" or i<0 or i>=maxi(1,options.size()):return
	var act=advance_to if not options else options[i][1]
	if shot in ["paperbridge","silver"]:music.end_cue()
	r.erase("reading")
	r.erase("prompt")
	if not line in book.memory.read:book.memory.read.append(line)
	panel("walk")
	if act!="":
		story.act(act)
		bookmark(act)
	if act.begins_with("fight:") and mode=="battle":bridge.step_apart(self)
	save()

func fight(id:String):
	_collect_duels()
	music.end_cue()
	r.pending=id
	save()
	panel("battle")
	music.play("boss" if id=="boss" else "fight")
	bridge=Battle.new()
	add_child(bridge)
	bridge.finished.connect(after_fight.bind(id),CONNECT_ONE_SHOT)
	bridge.moonrise.connect(func():music.play("phase"),CONNECT_ONE_SHOT)
	bridge.start(r,id)

func after_fight(won:bool,hp:int,id:String):
	bridge.queue_free()
	input_delay=.55
	bridge=null
	r.pending=""
	r.charge=0
	r.hp=clampi(hp,1,100)
	if id=="boss":
		book.finish(won)
		music.play("end")
		music.cue("moon")
		panel("end")
		return
	music.place(site(),r.flags,book.memory.loops)
	if not won:
		r.hp=100
		panel("walk")
		toast("败阵 · 原地调息，可再次挑战","bell")
	else:
		r.flags[id]=true
		if id in ["fox","spar","shade"]:r.flags.coda={"fox":"uphill","spar":"qin_rest","shade":"charm"}[id]
		r.coins+=12
		toast("胜 · 获得十二文","quest")
		reward()
		if mode=="cards":card_reveal=true
		else:follow()
	save()

func follow():
	if not r.flags.has("coda"):return
	var id=r.flags.coda
	r.flags.erase("coda")
	story.read(id)

func afterword():
	r.flags.afterword="walk"
	r.day=6
	r.bag.letter=1
	r.bag.jade=1
	r.bag.thread=1
	section_start=t
	travel("room",168)
	toast("桂花糕的香气。手腕上……我全记得。","paper")

func reward():
	var pool=Arts.ALL.keys().filter(func(k):return not k in r.arts)
	pool.shuffle()
	r.cards=pool.slice(0,3)
	panel("cards" if r.cards else "walk")
	save()

func pick(i:int):
	if mode!="cards" or i<0 or i>=r.cards.size():return
	var key=r.cards[i]
	r.arts.append(key)
	r.cards=[]
	panel("walk")
	toast("悟得 · "+Arts.ALL[key].name,"art")
	spark()
	follow()
	save()

func skip():
	music.end_cue()
	if mode=="intro":
		travel("room",215)
		section_start=t
		toast("东厢 · 枕边多了一封信","paper")
	elif mode=="end":
		if r.flags.get("afterword","")=="pending":afterword()
		else:panel("summary")
	elif mode=="arrival":
		panel("walk")
		story.act("fan")
		bookmark("fan")
		save()

func _process(dt):
	if _duel_loader and not _duel_loader.is_alive():_collect_duels()
	t+=dt
	elapsed+=dt
	fade=maxf(0,fade-dt)
	if mode not in ["history","talk"]:left=maxf(0,left-dt)
	burst=maxf(0,burst-dt)
	if mode=="battle":
		if bridge and bridge.paused:t-=dt
		queue_redraw()
		return
	input_delay=maxf(0,input_delay-dt)
	if mode=="talk":
		if not shot:previous_shot=""
		var count=int(shown/9.)
		shown+=dt*31
		if int(shown/9.)!=count and shown<line.length():music.cue("speech")
	if mode in ["end","intro"]:
		preload("reel.gd").advance(self,dt)
	elif mode=="arrival":
		if elapsed>=.57 and reel_mark<0:
			reel_mark=0
			music.cue("pour")
		if elapsed>3.2:skip()
	queue_redraw()

func _physics_process(dt):
	if mode!="walk":return
	var old_x=float(r.x)
	var axis=int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	speed=move_toward(speed,axis*(215 if Input.is_action_pressed("inn_run") else 128),dt*1260)
	if axis:face=axis
	r.x=clampf(r.x+speed*dt,25,1255)
	vy+=1050*dt
	var floor_y=280.
	if upper and r.room=="hall":
		r.x=clampf(r.x,48,1234)
		floor_y=98.
	if high_path():
		r.x=clampf(r.x,76,1255)
		floor_y=C.bridge_y(r.x)
		# A low optional ledge sits off the clear path. Walking under it stays on the bridge.
		if r.x>=371 and r.x<=459 and r.y<=129.1:floor_y=129.
	for pl in C.PLAT[r.room]:
		if r.x>=pl[0] and r.x<=pl[1] and r.y<=pl[2]+.1:floor_y=minf(floor_y,pl[2])
	r.y+=vy*dt
	if not grounded and r.y>=floor_y and vy>155:
		feedback.landing=t
		feedback.feet=Vector2(r.x,floor_y)
		music.cue("step")
		last_step=t
	grounded=r.y>=floor_y
	if grounded:
		r.y=floor_y
		vy=0.
		var distance=absf(r.x-old_x)
		var previous=int(gait_phase/4.)
		walking=distance>.001 and absf(speed)>8.
		if walking:
			var stride=13. if absf(speed)>155. else 8.
			gait_phase=fposmod(gait_phase+distance/stride,8.)
			if int(gait_phase/4.)!=previous and t-last_step>.10:
				music.cue("step")
				last_step=t
		else:gait_phase=0.
	else:walking=false
	lost_step.advance(self,dt)
	cam=lerpf(cam,clampf(r.x-320+face*40,0,640),1.-exp(-7.5*dt))
	near=""
	var closest=44.
	for obj in objects:
		var distance=absf(obj.x-r.x)
		if distance<=closest and absf(obj.y-r.y)<=28:
			near=obj.id
			feedback.label(obj,r)
			closest=distance
	if near!=feedback.focus_id:
		feedback.focus_id=near
		feedback.focus=t
	if site()=="roof" and r.x>=775 and not r.flags.has("arrival"):
		r.flags.arrival=true
		panel("arrival")
		music.cue("moon")

func entries()->Array:
	match mode:
		"title":
			var choices=["新冒险","继续冒险","清除记录","返回主菜单"] if r else ["新冒险","返回主菜单"]
			choices.append("选择存档")
			if book.memory.endings:choices.append("轮回回顾")
			return choices
		"slots":return ["存档一","存档二","存档三"]
		"memories":return book.memory.endings
		"confirm","reset":return ["取消","确认"]
		"talk":return options.map(func(v):return v[0]) if options else ["继续"]
		"pause":return ["继续探索","行囊","任务","地图","武学","声音","保存并退出"]
		"sound":return ["总音量","音乐","环境","音效","语音","界面"]
		"bag":return r.bag.keys()
		"summary":return ["再启此行","返回卷首","返回主菜单","轮回回顾"] if book.memory.endings else ["再启此行","返回卷首","返回主菜单"]
		"cards":return r.cards
		"arts":return Manual.keys(r)
		"map":return Gazetteer.GRID
		"log":return C.tasks(r)
	return []

var card_reveal=false
var embarking=false
func embark(continuing:bool):
	if embarking:return
	var packs=get_node_or_null("/root/WebPacks")
	if packs:
		embarking=true
		var ids=["story_walk","duelists","night","ink","fox","boxer"]
		var ready_to_walk=await packs.prepare(ids)
		embarking=false
		if not ready_to_walk:
			toast("未能加载旅途资源，请重试")
			return
	if continuing:resume_run()
	else:new_run(C.LEAD)

func confirm():
	music.cue("ok")
	match mode:
		"title":
			match entries()[index]:
				"新冒险":
					if r:panel("confirm")
					else:embark(false)
				"继续冒险":embark(true)
				"清除记录":panel("reset")
				"选择存档":panel("slots")
				"轮回回顾":panel("memories")
				_:home()
		"slots":
			var selected=folios[index]
			if not selected.run and not selected.memory.loops and FileAccess.file_exists(selected.path) and not selected.restore():
				toast("这卷存档已损坏，原件未改动","close")
				return
			folio=index
			book=selected
			if r:story.bind(self)
			folios.clear()
			panel("title")
			index=1 if r else 0
			if book.recovered:toast("已恢复上一份有效存档")
		"memories":back()
		"confirm","reset":
			if index==0:panel("title")
			elif mode=="confirm":embark(false)
			else:
				book.reset()
				panel("title")
		"intro","end","arrival":skip()
		"talk":
			if shown<line.length():shown=line.length()
			else:choose(index)
		"walk":interact(near)
		"pause":
			if index==6:
				if not book.save():
					toast("存档写入失败")
					return
				home()
			else:panel(["walk","bag","log","map","arts","sound"][index])
		"cards":pick(index)
		"log":
			var target=entries()[index][3]
			panel("map")
			index=Gazetteer.GRID.find(target)
		"bag":
			if entries():
				var key=entries()[index]
				if key in Logbook.HANDLES:
					open_leaf(key)
					return
				if key=="herb":return toast("在浅滩替阿霜敷药")
				story.use(key)
				if mode=="bag":index=clampi(index,0,maxi(0,entries().size()-1))
				save()
		"sound":music.adjust(index,5)
		"summary":
			match index:
				0:rewind()
				1:panel("title")
				2:home()
				3:panel("memories")
		_:back()

func home():
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func back():
	music.cue("close")
	match mode:
		"title","summary":home()
		"confirm","reset":panel("title")
		"intro","end","arrival":skip()
		"walk":panel("pause")
		"cards":return
		"slots":
			folios.clear()
			panel("title")
		"memories":panel(return_to)
		"map":
			if task_focus<0:panel("walk")
			else:
				panel("log")
				index=clampi(task_focus,0,entries().size()-1)
				task_focus=-1
		"leaves":
			leaves.clear()
			panel("bag")
			index=clampi(bag_choice,0,maxi(0,entries().size()-1))
		"history":
			panel("talk")
			elapsed=hold_time.x
			shot_start=hold_time.z+t-hold_time.y
			index=clampi(log_choice,0,maxi(0,options.size()-1))
		"talk":
			if (options and options.back()[1]!="") or advance_to.begins_with("fight:"):shown=line.length()
			else:choose(maxi(0,options.size()-1))
		_:panel("walk")

func open_leaf(key:String):
	leaves=Logbook.leaves(r)
	bag_choice=index
	leaf=leaves.size()-1
	if key!="logbook":
		for i in leaves.size():
			if leaves[i][0]==key:leaf=i
	panel("leaves")
	music.cue("paper")

func turn_leaf(step:int):
	if leaves.size()<2:return
	leaf=posmod(leaf+step,leaves.size())
	elapsed=0.
	music.cue("paper")
	queue_redraw()

func history_lines()->Array:
	return Records.lines(r.history)

func scroll_log(step:int):
	history_page=clampi(history_page+step,0,maxi(0,(history_lines().size()-1)/Records.HISTORY_LINES))
	queue_redraw()

func _input(e):
	if embarking:return
	if mode=="battle" or (input_delay>0 and mode in ["cards","end","summary"]):return
	if mode in ["end","summary","cards","intro","arrival"] and e is InputEventKey:
		if e.keycode==KEY_J or (mode=="end" and e.keycode!=KEY_ESCAPE):return
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		var clicked=e is InputEventMouseButton and e.pressed
		if clicked and e.button_index==MOUSE_BUTTON_RIGHT:return back()
		if clicked and mode in ["map","arts","bag","log"] and entries() and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			index=posmod(index+(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1),entries().size())
			return
		if clicked and mode=="leaves" and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			return turn_leaf(-1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		if clicked and mode=="history" and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			return scroll_log(1 if e.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
		for b in boxes:
			if b[0].has_point(e.position):
				if b[1]>=0:index=b[1]
				if b[1]==-3:index=b[3]
				if clicked:
					if b[1]==-1:back()
					elif b[1]==-2:panel(b[2])
					elif b[1]==-3:music.adjust(b[3],b[2])
					elif b[1]==-4:scroll_log(b[2])
					elif b[1]==-5:turn_leaf(b[2])
					elif mode in ["map","arts"]:music.cue("paper")
					else:confirm()
				return
		if clicked and mode in ["intro","end","arrival","walk","talk","history","log","map","arts"]:
			if mode!="talk" or not options or shown<line.length():confirm()
		return
	if not e is InputEventKey or not e.pressed or e.echo:return
	var k=e.keycode
	if k==KEY_ESCAPE:return back()
	if mode=="walk":
		match k:
			KEY_W,KEY_SPACE,KEY_UP:
				if grounded:
					vy=-334. if high_path() else -405.
					grounded=false
					music.cue("jump")
			KEY_B:panel("bag")
			KEY_N:panel("log")
			KEY_M:panel("map")
			KEY_E,KEY_ENTER,KEY_J:confirm()
		return
	if (mode in ["bag","leaves"] and k==KEY_B) or (mode=="log" and k==KEY_N) or (mode=="map" and k==KEY_M):return back()
	if mode=="history" and k==KEY_H:return back()
	if mode=="talk" and k==KEY_H:return panel("history")
	if mode=="talk" and k==KEY_TAB and line in book.memory.read and not options:return choose(0)
	if k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E,KEY_J]:return confirm()
	var step=int(k in [KEY_DOWN,KEY_RIGHT,KEY_S,KEY_D])-int(k in [KEY_UP,KEY_LEFT,KEY_W,KEY_A])
	if mode in ["bag","map","arts"] and step and entries():
		var width=Satchel.TILES if mode=="bag" else Manual.COLUMNS if mode=="arts" else Gazetteer.TILES
		var n=entries().size()
		if k in [KEY_UP,KEY_W,KEY_DOWN,KEY_S]:
			var row=posmod(index/width+step,ceili(float(n)/width))
			index=mini(n-1,row*width+index%width)
		elif mode=="map":
			index=index/width*width+posmod(index%width+step,width)
		else:
			index=posmod(index+step,n)
		music.cue("move")
		return
	if mode=="leaves" and step:return turn_leaf(step)
	if mode=="history" and step:return scroll_log(-step)
	if mode=="sound" and k in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:music.adjust(index,step*5)
	elif step and entries():
		index=posmod(index+step,entries().size())
		music.cue("move")

func _draw():
	boxes=[]
	if mode!="battle":ui.paint(self)
	elif is_instance_valid(bridge) and is_instance_valid(bridge.arena):
		var arena=bridge.arena
		var z=arena.camera_zoom
		draw_set_transform(arena.position,0,Vector2.ONE*z)
		world.stage(self,r.room,cam,t,true,arena.chapter_night)
		arena.chapter_lead.stage_tint=world.light()
		arena.chapter_lead.stage_rim=world.rim()
		draw_set_transform(Vector2.ZERO)
		if bridge.spacing and bridge.spacing.frame<bridge.spacing.STEPS:bridge.spacing.paint(self,bridge)

