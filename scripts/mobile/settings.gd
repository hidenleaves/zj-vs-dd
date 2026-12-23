extends Control
signal closed
const Art=preload("res://scripts/presentation/manga.gd")
const Layout=preload("res://scripts/mobile/pad_layout.gd")
const Editor=preload("res://scripts/mobile/layout_editor.gd")
const TABS:=["画面","操作","声音","网络","其他"]
const Q:=["低","中","高","自定义"]
const FEATURES:=["环境粒子","动作残影","动态背景","技能光效","场景泛光"]
var preferences
var page:=0
var body:=Control.new()
var editor
var options
var layout
var hint:Label
var live:Label
var _time:=0.

func _ready():
	name="SettingsOverlay"
	Art.theme_for(self,680)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	options=MobileDisplay.options
	add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func open(kind:String):
	show()
	_page({"audio":2,"ai":4,"controls":1}.get(kind,0))

func close():
	if is_instance_valid(editor):
		editor.cancel_edit()
		return
	hide()
	closed.emit()

func _text(s:String,x:int,y:int,w:int,px:=14,c:=Art.PAPER)->Label:
	var label:=Label.new()
	label.position=Vector2(x,y)
	label.size=Vector2(w,30)
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.text=s
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",c)
	label.mouse_filter=MOUSE_FILTER_IGNORE
	body.add_child(label)
	return label

func _button(s:String,x:int,y:int,w:int,cb:Callable,active:=false,h:=34)->Button:
	var b:=Button.new()
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.text=s
	b.focus_mode=Control.FOCUS_NONE
	Art.button(b,Art.CYAN if active else Art.NAVY,Art.GOLD,14)
	if active:b.add_theme_color_override("font_color",Art.INK)
	b.pressed.connect(cb)
	body.add_child(b)
	return b

func _page(n:int):
	page=n
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	live=null
	_text("游戏设置",38,25,156,22)
	_button("返回",519,24,80,close)
	for i in TABS.size():
		_button(TABS[i],35,79+i*47,103,_page.bind(i),i==n,39)
	hint=_text("",164,293,445,11,Art.DIM)
	match n:
		0:_video()
		1:_controls()
		2:_audio()
		3:_network()
		4:_other()
	_update_live()
	queue_redraw()

func _draw():
	if not body.visible:return
	draw_rect(Rect2(0,0,640,360),Color("040812a0"))
	Art.skew(self,17,14,606,318,Color("09172af8"))
	Art.skew(self,28,64,582,2,Art.CYAN)
	Art.skew(self,151,75,2,218,Art.NAVY)
	Art.skew(self,25,322,70,3,Art.CORAL)

func _save():
	if options.save()!=OK or preferences.save()!=OK:
		hint.text="本地写入失败，请检查可用空间"

func _pick_cap(cap:int):
	options.set_cap(cap,false)
	_save()
	_page(0)

func _pick_quality(q:int):
	options.set_quality(q,false)
	_save()
	_page(0)

func _flip(key:String):
	if key in options.FEATURES:options.quality=3
	options.set(key,not options.get(key))
	_save()
	_page(page)

func _switch(s:String,key:String,x:int,y:int,w:int):
	var enabled:bool=options.get(key)
	_button(s+("  开" if enabled else "  关"),x,y,w,_flip.bind(key),enabled)

func _video():
	live=_text("",184,26,327,12,Art.GOLD)
	_text("画质",168,83,66)
	for i in 4:_button(Q[i],234+i*92,80,85,_pick_quality.bind(i),options.quality==i)
	_text("帧率",168,127,66)
	for i in 5:
		var rate:int=options.CAPS[i]
		_button(str(rate),234+i*74,124,67,_pick_cap.bind(rate),options.cap==rate)
	for i in 5:
		_switch(FEATURES[i],options.FEATURES[i],168+(i%3)*146,177+int(i/3.)*45,138)
	_switch("显示帧率","show_fps",460,222,138)
	hint.text="165 帧为实验档，实际帧率受系统和设备限制。战斗逻辑固定 60 Hz。"

func _open_editor():
	body.hide()
	queue_redraw()
	editor=Editor.new()
	add_child(editor)
	editor.closed.connect(_editor_closed)

func _editor_closed():
	editor=null
	body.show()
	_page(1)

func _slider(y:int,title:String,key:String,v:float,lo:int,hi:int,step:int):
	_text(title,166,y,102)
	var readout:=_text("%d%%"%roundi(v*100),540,y,64,14,Art.CYAN)
	var bar:=HSlider.new()
	bar.position=Vector2(272,y-5)
	bar.size=Vector2(250,40)
	bar.min_value=lo
	bar.max_value=hi
	bar.step=step
	bar.value=v*100
	bar.focus_mode=Control.FOCUS_NONE
	body.add_child(bar)
	bar.value_changed.connect(func(val:float):
		readout.text="%d%%"%roundi(val)
		if page==1:
			layout.set(key,val/100.)
		elif key=="voice":
			options.set_voice(val/100.,false)
		else:
			preferences.values[key]=val/100.
			preferences.apply_audio()
	)
	bar.drag_ended.connect(func(_changed:bool):_flush())

func _flush():
	if page==1:
		if layout.save()!=OK:hint.text="操作参数未能保存"
	else:_save()

func _controls():
	layout=Layout.new()
	_button("编辑按键布局    /    方案 "+str(layout.slot+1),170,79,276,_open_editor,true,38)
	_button("重置摇杆",460,79,135,_reset_stick,false,38)
	_slider(134,"灵敏度","sensitivity",layout.sensitivity,50,200,5)
	_slider(175,"中心死区","deadzone",layout.deadzone,0,40,1)
	_slider(216,"横向阈值","horizontal",layout.horizontal,10,80,1)
	_slider(257,"纵向阈值","vertical",layout.vertical,30,95,1)
	hint.text="阈值越低，越容易触发。战斗中可切换方向模式、双闪和振动。"

func _reset_stick():
	layout.sensitivity=1.
	layout.deadzone=.15
	layout.horizontal=.25
	layout.vertical=.65
	_flush()
	_page(1)

func _audio():
	_slider(93,"总音量","master_volume",preferences.values.master_volume,0,100,1)
	_slider(144,"背景音乐","music_volume",preferences.values.music_volume,0,100,1)
	_slider(195,"战斗音效","sfx_volume",preferences.values.sfx_volume,0,100,1)
	_slider(246,"角色语音","voice",options.voice,0,100,1)
	hint.text="角色语音单独控制奥义台词，静音仍保留原来的演出时序。"

func _network():
	_text("连接状态",168,85,100)
	live=_text("",294,85,307,14,Art.CYAN)
	_switch("对战显示连接信息","show_link",170,138,220)
	_text("房间服",168,201,90)
	_text(NetRoom.address if NetRoom.address!="" else "进入联网大厅后选择",262,201,325,13,Art.DIM).clip_text=true
	hint.text="直连与 UDP 房间显示实测延迟，网页连接显示传输方式。"

func _toggle(key:String):
	preferences.values[key]=not preferences.values[key]
	GameInput.shake=preferences.values.shake_enabled
	GameInput.flash=preferences.values.flash_enabled
	_save()
	_page(4)

func _ai(i:int):
	GameInput.ai_level=i
	preferences.values.ai_level=i
	_save()
	_page(4)

func _other():
	_text("电脑难度",168,82,132)
	for i in GameInput.AI_LEVEL_NAMES.size():
		_button(GameInput.AI_LEVEL_NAMES[i],168+(i%3)*145,122+int(i/3.)*43,137,_ai.bind(i),GameInput.ai_level==i)
	_button("镜头震动",168,231,200,_toggle.bind("shake_enabled"),GameInput.shake)
	_button("强闪光",385,231,207,_toggle.bind("flash_enabled"),GameInput.flash)
	hint.text="亮色按钮为当前选项。电脑难度在下一局生效。"

func _process(delta:float):
	if not visible or not is_instance_valid(live):return
	_time+=delta
	if _time>=.5:
		_time=0.
		_update_live()

func _update_live():
	if not is_instance_valid(live):return
	if page==0:
		var hz:=DisplayServer.screen_get_refresh_rate()
		live.text=("屏幕 %d Hz    /    "%roundi(hz) if hz>0 else "")+"当前 %d 帧/秒"%Engine.get_frames_per_second()
	elif page==3:
		live.text=NetRoom.connection_text() if NetRoom.phase>=NetRoom.LOBBY else NetDuel.connection_text() if NetDuel.phase>=NetDuel.ROOM else "未连接"
