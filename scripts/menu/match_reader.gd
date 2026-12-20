extends Control
## Visualize recorded state only. No input injection, no rewrites to MatchLog.
signal closed
const Print=preload("res://scripts/presentation/manga.gd")
const Tape=preload("res://scripts/recording/frame_tape.gd")
const Names=preload("res://scripts/presentation/move_labels.gd")
const F=Tape.Field
const PALETTE=[Print.CYAN,Print.CORAL]
const SKY=preload("res://assets/ui/duel/duel_sky.webp")
const CHART:=Rect2(24,80,592,69)
const EVENTS:=["","命中","格挡","完美防御"]
const ACTIONS=[["prev_hit","上一击"],["prev","上一帧"],["play","播放"],["next","下一帧"],["next_hit","下一击"]]
var tape:=Tape.new()
var record:Dictionary
var when:=""
var cursor:=0
var playing:=false
var dragging:=false
var elapsed:=0.
var home:=Vector2.ZERO
var buttons:Dictionary={}
var leave:Button
var paths:Array[PackedVector2Array]=[]

func inspect_record(data:Dictionary,stamp:String):
	record=data
	when=stamp
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	leave=_button("返回战绩",Vector2(81,25),"close")
	for item in ACTIONS:buttons[item[0]]=_button(item[1],Vector2(110,25),item[0])
	resized.connect(_layout)
	_layout()
	tape.begin(record,MatchLog.frame_directory)
	_refresh()
	set_process(tape.stream!=null)
	leave.grab_focus()

func _layout():
	home=((size-Vector2(640,360))*.5).floor()
	leave.position=home+Vector2(536,13)
	for i in ACTIONS.size():buttons[ACTIONS[i][0]].position=home+Vector2(25+120*i,294)
	queue_redraw()

func _button(caption:String,dimensions:Vector2,id:String)->Button:
	var b:=Button.new()
	b.text=caption
	b.name=id
	b.size=dimensions
	b.custom_minimum_size=dimensions
	Print.button(b,Color("1d304b") if id!="play" else Print.CYAN,Print.GOLD,12)
	add_child(b)
	b.pressed.connect(action.bind(id))
	return b

func _refresh():
	var ready_now:=tape.stream==null and not tape.rows.is_empty()
	for key in buttons:buttons[key].visible=ready_now
	if ready_now:
		buttons.play.text="暂停" if playing else "播放"
		buttons.prev_hit.disabled=tape.hits.is_empty()
		buttons.next_hit.disabled=tape.hits.is_empty()
	queue_redraw()

func _process(delta:float):
	if tape.stream:
		tape.advance()
		if not tape.stream:
			_paths()
			_refresh()
			set_process(false)
			if not tape.rows.is_empty():buttons.play.grab_focus()
		else:queue_redraw()
		return
	if not playing:return
	elapsed+=minf(.125,delta)*tape.fps
	var steps:=floori(elapsed)
	elapsed-=steps
	if steps:_seek(cursor+steps,cursor+steps<tape.rows.size()-1)

func _paths():
	paths.clear()
	if tape.rows.is_empty():return
	# Downsample only the drawn path. Every original sample remains addressable.
	for side in 2:
		var path:=PackedVector2Array()
		var last:=-1
		for i in int(CHART.size.x)+1:
			var k:=roundi(float(i)*(tape.rows.size()-1)/CHART.size.x)
			if k==last:continue
			var y:=tape.rows[k][F.LIFE+side*Tape.STRIDE]
			path.append(Vector2(_x(k),_y(y,side)))
			last=k
		paths.append(path)

func _seek(index:int,resume:=false):
	cursor=clampi(index,0,maxi(0,tape.rows.size()-1))
	playing=resume
	if not resume:elapsed=0.
	set_process(playing)
	_refresh()

func action(id:String):
	if id=="close":
		tape.close()
		playing=false
		set_process(false)
		set_process_input(false)
		closed.emit()
		return
	if tape.stream or tape.rows.is_empty():return
	match id:
		"prev":_seek(cursor-1)
		"next":_seek(cursor+1)
		"prev_hit","next_hit":_seek(tape.next_hit(cursor,id=="next_hit"))
		"play":_seek(0 if cursor==tape.rows.size()-1 else cursor,not playing)

func _input(event:InputEvent):
	if not is_visible_in_tree():return
	var key:=event as InputEventKey
	if event.is_action_pressed("ui_cancel") or (key and key.pressed and key.keycode in [KEY_ESCAPE,KEY_F9]):
		get_viewport().set_input_as_handled()
		action("close")
		return
	if tape.stream or tape.rows.is_empty():return
	if key and key.pressed:
		match key.keycode:
			KEY_LEFT,KEY_RIGHT:_seek(cursor+(1 if key.keycode==KEY_RIGHT else -1)*(10 if key.shift_pressed else 1))
			KEY_UP,KEY_DOWN:action("next_hit" if key.keycode==KEY_DOWN else "prev_hit")
			KEY_HOME:_seek(0)
			KEY_END:_seek(tape.rows.size()-1)
			KEY_SPACE:
				if not key.echo:action("play")
			_:return
		get_viewport().set_input_as_handled()

func _gui_input(event:InputEvent):
	if tape.stream or tape.rows.is_empty():return
	var mouse:=event as InputEventMouse
	if not mouse:return
	var at:=mouse.position-home
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging=event.pressed and CHART.grow(6).has_point(at)
	if dragging:
		_seek(roundi((at.x-CHART.position.x)/CHART.size.x*(tape.rows.size()-1)))
		accept_event()

func _x(index:int)->float:
	return CHART.position.x+CHART.size.x*index/maxi(1,tape.rows.size()-1)

func _y(hp:int,i:int)->float:
	return CHART.end.y-6.-clampi(hp,0,100)*.56+i*2.

func _draw():
	if record.is_empty():return
	draw_rect(Rect2(Vector2.ZERO,size),Print.INK)
	draw_set_transform(home)
	draw_texture_rect(SKY,Rect2(0,0,640,360),false,Color(1,1,1,.19))
	Print.skew(self,0,0,166,45,Color("213557"),-17.)
	Print.tone(self,Vector2(154,4),20,7,Color(Print.CYAN,.2))
	Print.text(self,"对局复盘",21,31,21,Print.PAPER,131,0,900)
	var label:=str(MatchLog.MODE_LABELS.get(record.get("mode",""),"对局"))
	Print.text(self,label+"   /   "+str(record.get("map_name","")),190,22,13,Print.GOLD,324,0,730)
	Print.text(self,"%s   ·   %.1f 秒"%[when,record.get("duration_seconds",0.)],190,38,10,Print.DIM,324)
	if tape.stream or tape.rows.is_empty():
		var note:=tape.notice
		if tape.stream:note="正在读取第 %d / %d 帧…"%[tape.rows.size(),tape.expected]
		Print.skew(self,27,69,590,58,Color("19283e"))
		Print.text(self,note,32,104,14,Print.GOLD,576,1)
		for i in 2:_player(i,false)
		Print.text(self,"Esc  返回战绩",0,315,12,Print.DIM,640,1)
	else:
		_graph()
		for i in 2:_player(i,true)
		Print.text(self,"← → 逐帧     Shift + 方向键 十帧     ↑ ↓ 跳到交手     空格 播放 / 暂停     Esc 返回",12,343,11,Print.DIM,616,1)
	draw_set_transform(Vector2.ZERO)

func _graph():
	var data:=tape.rows[cursor]
	Print.text(self,"生命轨迹",24,68,12,Print.CYAN,95,0,820)
	Print.text(self,"拖动选帧  ·  金线标记交手位置",99,68,10,Print.DIM,212)
	Print.text(self,"第 %d / %d 帧    %.2f 秒"%[data[F.TICK],tape.rows[-1][F.TICK],float(data[F.TICK])/tape.fps],335,68,13,Print.PAPER,282,2,790)
	draw_rect(CHART,Color("0d172c"))
	for line in 5:
		var y:=_y(line*25,0)+1.
		draw_line(Vector2(24,y),Vector2(616,y),Color("30445c"))
	for hit in tape.hits:
		var u:=_x(hit)
		draw_line(Vector2(u,80),Vector2(u,149),Color(Print.GOLD,.36),1.)
	for i in paths.size():
		if paths[i].size()>1:draw_polyline(paths[i],PALETTE[i],2.,true)
	var x:=_x(cursor)
	draw_line(Vector2(x,75),Vector2(x,153),Print.PAPER,1.5)
	for i in 2:
		var at:=Vector2(x,_y(data[F.LIFE+i*Tape.STRIDE],i))
		draw_circle(at,4.,Print.INK)
		draw_circle(at,2.5,PALETTE[i])
	var event:String=EVENTS[data[F.HIT]]
	if event=="":event="交手 %d 次"%tape.hits.size()
	if data[F.FREEZE]>0:event+="  ·  顿帧 %d"%data[F.FREEZE]
	Print.text(self,event,24,166,11,Print.GOLD,220)
	Print.text(self,tape.notice if tape.notice!="" else "本局记录  %d 帧  /  每秒 %d 帧"%[tape.rows.size(),tape.fps],264,166,10,Print.DIM,352,2)

func _player(i:int,detail:bool):
	var member:Dictionary=record.participants[i]
	var x:=24+i*301
	var tone:Color=PALETTE[i]
	var summary:=str(member.get("outcome","draw"))
	var outcome:="胜" if summary=="win" else "负" if summary=="loss" else "平"
	Print.skew(self,x,176,291,105,Color("142339f5"),-4.,Color(tone,.46))
	Print.skew(self,x,176,34,21,tone,-4.)
	Print.text(self,"P%d"%(i+1),x,191,12,Print.INK,30,1,830)
	Print.text(self,member.get("character_name","未知"),x+39,192,13,Print.PAPER,90,0,810)
	Print.text(self,"终局  %s   ·   余血 %d"%[outcome,int(member.get("health_remaining",0))],x+123,192,10,tone,157,2)
	if not detail:
		Print.text(self,"输出伤害  %d     命中  %d"%[int(member.get("damage_dealt",0)),int(member.get("hits",0))],x+12,222,14,Print.PAPER,265)
		Print.text(self,"格挡  %d     完美防御  %d"%[int(member.get("blocks",0)),int(member.get("perfect_blocks",0))],x+12,259,13,Print.DIM,265)
		return
	var d:=tape.rows[cursor]
	var s:=i*Tape.STRIDE
	var state:String=Tape.STATES[clampi(d[F.STATE+s],0,Tape.STATES.size()-1)]
	if d[F.STATE+s]==3:state=Names.caption(member.get("character_id",""),d[F.MOVE+s])+"  ·  第 %d 帧"%d[F.AGE+s]
	elif d[F.DMG+s]>0:state+="  -%d"%d[F.DMG+s]
	Print.text(self,"生命  %d    气  %d"%[d[F.LIFE+s],d[F.QI+s]],x+9,217,13,tone,136,0,775)
	Print.text(self,state,x+141,217,12,Print.GOLD,139,2)
	Print.text(self,"输入  "+Tape.keys(d[F.INPUT+s]),x+9,237,11,Print.PAPER,272)
	Print.text(self,"坐标  %d, %d    ·    本局伤害 %d   命中 %d   格挡 %d   完防 %d"%[
		d[F.X+s],d[F.Y+s],int(member.get("damage_dealt",0)),int(member.get("hits",0)),int(member.get("blocks",0)),int(member.get("perfect_blocks",0))],
		x+9,265,10,Print.DIM,271)
