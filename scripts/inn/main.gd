extends Control
const C=preload("chapter.gd")
const Story=preload("story.gd")
const Arts=preload("arts.gd")
const Battle=preload("battle.gd")
var book=preload("journal.gd").new()
var story=Story.new()
var music=preload("music.gd").new()
var feedback=preload("feedback.gd").new()
var world=preload("world.gd").new()
var ui=preload("view.gd").new()
var bridge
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
func high_path():
	return r.flags.get("high_path",false) and r.room=="path"

func cross_bridge(east:bool):
	lane(false)
	r.flags.high_path=true
	r.x=1180 if east else 898
	r.y=C.bridge_y(r.x)
	cam=640
	objects=[{id="foot",x=898,y=C.bridge_y(898),label="回到主路",type="door"},
		{id="cavern",x=1180,y=C.bridge_y(1180),label="穿过瀑帘",type="door"}]

func lane(on:bool):
	r.flags.erase("high_path")
	upper=on
	if r.room=="hall":
		r.x=245 if on else 389
		r.y=98 if on else 280
		objects=C.objects("hall")
		if on:
			objects.append_array([{id="down",x=245,y=98,label="下楼",type="door"},{id="tea",x=456,y=98,label="留给谁的糕",type="box"},{id="ledger",x=848,y=98,label="翻看账簿",type="box"}])
	else:
		r.x=153 if on else 927
		r.y=280
		objects=[{id="descent",x=153,y=280,label="返回竹径",type="door"},{id="page1",x=991,y=280,label="水帘后的旧拳谱",type="box"}] if on else C.objects("path")
		music.play("grove" if on else "path")
	speed=0
	vy=0
	near=""
	cam=clampf(r.x-320,0,640)
	if on:r.flags.upper_room=r.room
	else:r.flags.erase("upper_room")

var speed=0.
var vy=0.
var face=1
var grounded=true
var objects=[]
var input_delay=0.0
var near=""
var who=""
var line=""
var options=[]
var shown=0.
var last_step=0.
var opened_at={}
var burst=0.
var boxes=[]
var hero=5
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
	mode=id
	elapsed=0.
	boxes=[]
	index=0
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

func new_run(id:int):
	book.begin(id)
	story.bind(self)
	travel("room",215)
	panel("intro")
	music.play("dream")
	music.cue("bell")

func resume_run():
	story.bind(self)
	if r.ending!="":
		panel("summary")
		music.play("end")
		return
	var resume_lane=r.flags.get("upper_room","")==r.room and r.room in ["hall","path"]
	var was_high=high_path()
	var saved_x=r.x
	travel(r.room,r.x,r.y)
	if was_high:
		cross_bridge(false)
		r.x=clampf(saved_x,877,1200)
		r.y=C.bridge_y(r.x)
		save()
	if resume_lane:
		lane(true)
		r.x=saved_x
		cam=clampf(r.x-320,0,640)
		save()
	if r.cards:panel("cards")
	elif r.pending!="":fight(r.pending)

func rewind():
	var id=r.hero
	book.begin(id)
	story.bind(self)
	travel("room",215)
	toast("第一日 · 窗外那只鸟又叫了三声","bell")

func travel(room:String,x,_y=280):
	feedback.clear()
	r.flags.erase("high_path")
	lock_times.clear()
	r.room=room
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
	objects=C.objects(room)
	preload("echoes.gd").trace(self)
	for obj in objects:feedback.label(obj,r)
	if room not in r.seen:r.seen.append(room)
	panel("walk")
	music.play(room)
	music.cue("door")
	fade=.42
	save()

func talk(name_tag:String,text:String,choices:Array=[]):
	who=name_tag
	line=text
	options=choices
	shown=0
	music.cue("speech")
	panel("talk")
	r.history.append(who+"　"+line.replace("\n",""))
	if r.history.size()>40:r.history.pop_front()

func interact(id:String):
	if mode!="walk":return
	for obj in objects:
		if obj.id!=id or absf(obj.x-r.x)>44 or absf(obj.y-r.y)>28:continue
		if obj.x!=r.x:face=1 if obj.x>r.x else -1
		feedback.begin(self,obj)
		if id in ["water","chime","wind"] and not r.flags.has("seal"):lock_times[id]=t
		if obj.type=="box" and not r.flags.has(id):opened_at[id]=t
		story.act(id)
		feedback.label(obj,r)
		save()
		return

func choose(i:int):
	if mode!="talk" or i<0 or i>=maxi(1,options.size()):return
	var act="" if not options else options[i][1]
	if not line in book.memory.read:book.memory.read.append(line)
	panel("walk")
	if act!="":story.act(act)
	save()

func fight(id:String):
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
	music.play(r.room)
	if not won:
		r.hp=100
		panel("walk")
		toast("败阵 · 原地调息，可再次挑战","bell")
	else:
		r.flags[id]=true
		if id=="fox":r.flags.bell=true
		r.coins+=12
		toast("胜 · 获得十二文","quest")
		reward()
	save()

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
	save()

func skip():
	if mode=="intro":
		travel("room",215)
		toast("第一日 · 你以为，这是第一次醒来。","bell")
	elif mode=="end":panel("summary")
	elif mode=="arrival":
		panel("walk")
		story.act("fan")

func _process(dt):
	t+=dt
	elapsed+=dt
	fade=maxf(0,fade-dt)
	left=maxf(0,left-dt)
	burst=maxf(0,burst-dt)
	if mode=="battle":
		if bridge and bridge.paused:t-=dt
		queue_redraw()
		return
	input_delay=maxf(0,input_delay-dt)
	if mode=="talk":
		var count=int(shown/9.)
		shown+=dt*31
		if int(shown/9.)!=count and shown<line.length():music.cue("speech")
	if mode in ["end","intro"] and int(elapsed/4)>int((elapsed-dt)/4):music.cue("bell")
	if (mode=="intro" and elapsed>13) or (mode=="end" and elapsed>Story.ENDS[r.ending].size()*4+2) or (mode=="arrival" and elapsed>3.2):skip()
	queue_redraw()

func _physics_process(dt):
	if mode!="walk":return
	var axis=int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	speed=move_toward(speed,axis*(215 if Input.is_action_pressed("inn_run") else 128),dt*1260)
	if axis:face=axis
	r.x=clampf(r.x+speed*dt,25,1255)
	vy+=1050*dt
	var floor_y=280.
	if upper and r.room=="hall":
		r.x=clampf(r.x,110,1150)
		floor_y=98.
	if high_path():
		r.x=clampf(r.x,877,1200)
		floor_y=C.bridge_y(r.x)
		if grounded:r.y=floor_y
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
		if absf(speed)>30 and t-last_step>31./absf(speed):
			music.cue("step")
			last_step=t
	cam=lerpf(cam,clampf(r.x-320+face*40,0,640),dt*7)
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
	if r.room=="roof" and r.x>=775 and not r.flags.has("arrival"):
		r.flags.arrival=true
		panel("arrival")
		music.cue("moon")
		music.laugh()

func entries()->Array:
	match mode:
		"title":return ["新冒险","继续冒险","清除记录","返回主菜单"] if r else ["新冒险","返回主菜单"]
		"confirm","reset":return ["取消","确认"]
		"select":return C.HERO
		"talk":return options.map(func(v):return v[0]) if options else ["继续"]
		"pause":return ["继续探索","行囊","任务","地图","武学","声音","保存并退出"]
		"sound":return ["总音量","音乐","环境","音效","语音","界面"]
		"bag":return r.bag.keys()
		"summary":return ["回到第一日","重新选角","返回主菜单"]
		"cards":return r.cards
	return []

func embark(id:int,continuing:bool):
	var packs=get_node_or_null("/root/WebPacks")
	if packs:
		var ids=["duelists","night","ink","fox","boxer"]
		if id==2:ids.append("naruto")
		if not await packs.prepare(ids):
			toast("未能加载旅途资源，请重试")
			return
	if continuing:resume_run()
	else:new_run(id)

func confirm():
	music.cue("ok")
	match mode:
		"title":
			match entries()[index]:
				"新冒险":panel("confirm" if r else "select")
				"继续冒险":embark(r.hero,true)
				"清除记录":panel("reset")
				_:home()
		"confirm","reset":
			if index==0:panel("title")
			elif mode=="confirm":panel("select")
			else:
				book.reset()
				panel("title")
		"select":embark(index,false)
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
		"bag":
			if entries():
				story.use(entries()[index])
				index=0
				save()
		"sound":music.adjust(index,5)
		"summary":
			match index:
				0:rewind()
				1:panel("select")
				2:home()
		_:back()

func home():
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func back():
	music.cue("close")
	match mode:
		"title","summary":home()
		"select","confirm","reset":panel("title")
		"intro","end","arrival":skip()
		"walk":panel("pause")
		"cards":return
		"history":panel("talk")
		"talk":
			if options and options.back()[1]!="":shown=line.length()
			else:choose(maxi(0,options.size()-1))
		_:panel("walk")

func _input(e):
	if mode=="battle" or (input_delay>0 and mode in ["cards","end","summary"]):return
	if mode in ["end","summary","cards","intro","arrival"] and e is InputEventKey:
		if e.keycode==KEY_J or (mode=="end" and e.keycode!=KEY_ESCAPE):return
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		var clicked=e is InputEventMouseButton and e.pressed
		if clicked and e.button_index==MOUSE_BUTTON_RIGHT:return back()
		for b in boxes:
			if b[0].has_point(e.position):
				if b[1]>=0:index=b[1]
				if b[1]==-3:index=b[3]
				if clicked:
					if b[1]==-1:back()
					elif b[1]==-2:panel(b[2])
					elif b[1]==-3:music.adjust(b[3],b[2])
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
					vy=-207. if upper or high_path() else -405.
					grounded=false
					music.cue("jump")
			KEY_B:panel("bag")
			KEY_N:panel("log")
			KEY_M:panel("map")
			KEY_E,KEY_ENTER,KEY_J:confirm()
		return
	if (mode=="bag" and k==KEY_B) or (mode=="log" and k==KEY_N) or (mode=="map" and k==KEY_M):return back()
	if mode=="talk" and k==KEY_H:return panel("history")
	if mode=="talk" and k==KEY_TAB and line in book.memory.read and not options:return choose(0)
	if k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_E,KEY_J]:return confirm()
	var step=int(k in [KEY_DOWN,KEY_RIGHT,KEY_S,KEY_D])-int(k in [KEY_UP,KEY_LEFT,KEY_W,KEY_A])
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
		draw_set_transform(Vector2.ZERO)

