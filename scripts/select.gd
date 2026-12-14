extends Node2D

const Hud = preload("res://scripts/presentation/duel_hud.gd")
const SPIRIT: SpriteFrames = preload("res://assets/characters/xuanling/Xuanling.tres")
const SKY = preload("res://scripts/presentation/skyline.gd")
const AdventureBackdrop = preload("res://scripts/presentation/adventure_backdrop.gd")
const NarutoMotion = preload("res://scripts/presentation/naruto.gd")
const Fighter = preload("res://scripts/combat/fighter.gd")
const PAPER := Color("fff6e7")
const GOLD := Color("ffcf74")
const INK := Color("101126")
const NAMES := ["ZJ","拳术师","玄铃","鸣人","砚秋"]
const TYPES := ["速攻型","拳术型","召唤型","忍术型","墨影型"]
const TRAITS := ["近身连击","浮空连拳","通灵追踢","分身突击","留影换位"]
var cards: Array[Button] = []
var skins: Array[Button] = []
var previews: Array[AnimatedSprite2D] = []
var naruto_motions: Array[NarutoMotion] = [null,null]
var naruto_probes: Array[Fighter] = []
var portraits := [[],[]]
var fight_button: Button
var back_button: Button
var map_button: Button
var _sky: Node2D
var _map_backdrop: Node2D
var age := 0.0
var reveal := [0.0,0.0]
var animation_accumulator := 0.0

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_sky = SKY.new()
	_sky.z_index = -1
	add_child(_sky)
	_map_backdrop = AdventureBackdrop.new()
	_map_backdrop.z_index = -1
	_map_backdrop.visible = false
	add_child(_map_backdrop)
	back_button = _button(Rect2(14,7,81,30),"返回主菜单",back)
	map_button = _button(Rect2(471,8,155,29),"切换地图",cycle_map)
	fight_button = _button(Rect2(250,255,140,54),"开始对战",fight)
	for i in 2:
		var probe := Fighter.new(0)
		probe.select(2)
		probe.face=1 if i==0 else -1
		naruto_probes.append(probe)
		naruto_motions[i]=NarutoMotion.new()
		naruto_motions[i].advance(probe)
		var card := _button(Rect2(13+330*i,52,284,168),"切换角色",pick_next.bind(i))
		cards.append(card)
		var spirit := AnimatedSprite2D.new()
		spirit.sprite_frames = SPIRIT
		spirit.offset = Vector2(0,-104)
		spirit.scale = Vector2.ONE * 0.625
		add_child(spirit)
		previews.append(spirit)
		for id in NAMES.size():
			var x:int = 6 + [0,1,4,2,3][id]*48 if i==0 else 590 - [0,1,4,2,3][id]*48
			var b := _button(Rect2(x,247,44,69),NAMES[id],pick.bind(i,id))
			portraits[i].append(b)
			b.focus_neighbor_top = card.get_path()
			b.focus_neighbor_bottom = fight_button.get_path()
		skins.append(portraits[i][2])
		card.focus_neighbor_bottom = skins[i].get_path()
		card.focus_neighbor_top = map_button.get_path()
		refresh(i)
	map_button.focus_neighbor_left = back_button.get_path()
	map_button.focus_neighbor_bottom = cards[1].get_path()
	var row := [portraits[0][0],portraits[0][1],portraits[0][3],portraits[0][4],skins[0],skins[1],portraits[1][4],portraits[1][3],portraits[1][1],portraits[1][0]]
	for j in row.size():
		row[j].focus_neighbor_left = row[posmod(j-1,row.size())].get_path()
		row[j].focus_neighbor_right = row[(j+1)%row.size()].get_path()
	fight_button.focus_neighbor_top = skins[1].get_path()
	fight_button.focus_neighbor_left = skins[0].get_path()
	fight_button.focus_neighbor_right = skins[1].get_path()
	fight_button.grab_focus()
	_refresh_map_preview()

func _button(rect: Rect2,title: String,action: Callable) -> Button:
	var b := Button.new()
	add_child(b)
	b.position = rect.position
	b.size = rect.size
	b.accessibility_name = title
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for key in ["normal","pressed","focus","hover","hover_pressed"]:
		b.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	b.pressed.connect(action)
	b.gui_input.connect(_pointer_focus.bind(b))
	return b

func _pointer_focus(event: InputEvent,b: Button) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		if b != back_button and b != fight_button:
			fight_button.grab_focus.call_deferred()

func selected(i: int) -> int:
	return 2 if GameInput.xuanling[i] and GameInput.roster[i]==0 else [0,1,3,4][GameInput.roster[i]]

func pick(i: int,id: int) -> void:
	GameInput.roster[i] = [0,1,0,2,3][id]
	GameInput.xuanling[i] = id==2
	refresh(i)

func pick_next(i: int) -> void:
	pick(i,[1,3,0,4,2][selected(i)])

func cycle(i: int) -> void:
	pick(i,int(GameInput.roster[i]==0))

func toggle_skin(i: int) -> void:
	pick(i,0 if selected(i)==2 else 2)

func cycle_map() -> void:
	GameInput.map_id = (GameInput.map_id + 1) % GameInput.MAP_NAMES.size()
	_refresh_map_preview()
	queue_redraw()

func _refresh_map_preview() -> void:
	var custom := GameInput.map_id > 0
	_sky.visible = not custom
	_map_backdrop.visible = custom
	if custom:
		_map_backdrop.call("configure", GameInput.map_id - 1)

func refresh(i: int) -> void:
	var spirit := previews[i]
	spirit.visible = selected(i)==2
	if spirit.visible:
		spirit.play(&"idle" if i==0 else &"idle_left")
	else:
		spirit.stop()
	reveal[i] = 0.16
	queue_redraw()

func _process(delta: float) -> void:
	age += delta
	animation_accumulator += delta
	var ticks := mini(4,int(animation_accumulator*60.0))
	if ticks>0:
		animation_accumulator -= ticks/60.0
		for i in 2:
			for tick in ticks:
				naruto_motions[i].advance(naruto_probes[i])
	for i in 2:
		reveal[i] = maxf(0.0,reveal[i]-delta)
		previews[i].position = Vector2(_x(i),216)
	queue_redraw()

func _x(i: int) -> float:
	var offset := roundf(14.0*pow(reveal[i]/0.16,2))
	var origin := 210.0 if selected(i)==2 else 191.0
	return origin-offset*0.42 if i==0 else 640-origin+offset*0.42

func _hot(b: Button) -> bool:
	return b.has_focus() or b.is_hovered()

func _plate(x: float,y: float,w: float,h: float,slant: float,c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w+slant,y+h),Vector2(x+slant,y+h)]),c)

func _text(s: String,x: float,y: float,px: int,c: Color,span: float) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER,span,px,c)

func _draw() -> void:
	if cards.size()!=2:
		return
	draw_rect(Rect2(0,0,640,360),Color("15143499"))
	for i in 2:
		var hue: Color = Hud.COLORS[i]
		draw_set_transform(Vector2(i*640,0),0,Vector2(1-2*i,1))
		_plate(-10,42,284,184,-67,Color(hue,0.14))
		_plate(-5,42,172,184,-67,Color(INK,0.64))
		_plate(169,42,4,184,-67,Color(hue,0.63))
		for k in 8:
			_plate(176+k*7,42,3,184,-67,Color(hue,0.19-k*0.019))
		for j in 25:
			for k in 15:
				var r := 1.35-k*0.075
				draw_rect(Rect2(k*7+(j%2)*3,49+j*7,r*2,r*2),Color(hue,0.25))
		for k in 9:
			var x := fmod(age*55+k*83,284.0)
			_plate(x,55+(k*41)%151,6+k*2,1,-2,Color(hue,0.34))
		draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0,0,640,43),Color("0c1024f5"))
	draw_rect(Rect2(0,42,640,1),Color("645675"))
	_plate(198,0,257,45,-15,Color("242642"))
	_plate(183,43,256,2,0,GOLD)
	for k in 3:
		_plate(182-10*k,0,5,43,-15,Color(Hud.COLORS[0],1-k*0.26))
		_plate(461+10*k,0,5,43,-15,Color(Hud.COLORS[1],1-k*0.26))
	_text("角 色 选 择",189,26,21,PAPER,260)
	_text("F I G H T E R    S E L E C T",190,39,8,GOLD,260)
	_text("‹   返回",14,27,14,GOLD if _hot(back_button) else PAPER,81)
	var map_hot := _hot(map_button)
	_plate(475,11,148,24,-4,Color("a34c34") if map_hot else Color("28345a"))
	_plate(473,8,151,27,-4,Color(GOLD,0.24) if map_hot else Color("151c38f2"))
	draw_rect(Rect2(474,9,149,25),GOLD if map_hot else Color("626b92"),false,1)
	_text("‹  地图  "+GameInput.map_name()+"  ›",477,25,10,PAPER,147)
	draw_rect(Rect2(0,223,640,137),Color("0d1024f9"))
	for i in 2:
		_side(i)
	_vs()
	var lit := _hot(fight_button)
	_plate(258,260,136,47,-12,Color("a34c34"))
	_plate(258,255,136,47,-12,Color("fff2ce") if lit else GOLD)
	_plate(260,257,131,42,-11,GOLD if lit else Color("f19958"))
	_text("开始对战",250,285,19,INK,140)
	_text("E N T E R",250,321,10,GOLD,140)
	draw_line(Vector2(22,329),Vector2(618,329),Color("343754"))
	_text("A / D   选择 P1",15,349,11,Hud.COLORS[0],139)
	_text("点击头像选择角色     ·     双方可选同一角色",144,349,11,Color("c3c7dd"),352)
	var opponent_label := "CPU %s" % GameInput.ai_level_name() if GameInput.solo else "← / →   选择 P2"
	_text(opponent_label,486,349,10,Hud.COLORS[1],139)


func _side(i: int) -> void:
	var hue: Color = Hud.COLORS[i]
	var side := "P1" if i==0 else (
		"CPU·%s" % GameInput.ai_level_name() if GameInput.solo else "P2"
	)
	var id := selected(i)
	var x := _x(i)
	var tx := 8 if i==0 else 520
	_plate(0 if not i else 323,222,317,3,0,hue)
	_plate(tx+24,70,65,22,-7,hue)
	_text(side,tx,87,16,INK,112)
	_text(NAMES[id],tx+1,136,37,INK,112)
	_text(NAMES[id],tx,133,37,PAPER,112)
	_text(TYPES[id],tx,157,13,hue,112)
	_text(TRAITS[id],tx,177,12,PAPER,112)
	_text("‹  切换  ›",tx,207,11,GOLD if _hot(cards[i]) else Color("c9cde0"),112)
	if cards[i].has_focus():
		draw_rect(cards[i].get_rect(),GOLD,false,2)
	draw_set_transform(Vector2(x,216),0,Vector2(1,0.115))
	draw_circle(Vector2.ZERO,62,Color("10112abd"))
	draw_arc(Vector2.ZERO,66,0,TAU,48,hue,2)
	draw_set_transform(Vector2.ZERO)
	if id==4:
		var key := &"idle" if i==0 else &"idle_left"
		var pose := Hud.InkMotion.sample_frame(key,int(age*60))
		draw_texture_rect(Hud.InkMotion.INK.get_frame_texture(key,pose),Rect2(x-120,51,240,180),false)
	if id==3:
		var motion := naruto_motions[i].texture() as AtlasTexture
		if motion != null:
			var source:=Rect2(motion.region.position+Vector2(80,16),Vector2(80,80))
			draw_texture_rect_region(motion.atlas,Rect2(x-100,71,200,160),source)
	if id==1:
		var img:=Hud.BOX.get_frame_texture("idle" if i==0 else "idle_left",int(age*8)%16)
		draw_texture_rect(img,Rect2(x-100,71,200,160),false)
	if id==0:
		var frame := 30 + int(age*5)%4
		draw_set_transform(Vector2(x,216),0,Vector2(2.6*(1-2*i),2.6))
		draw_texture_rect_region(Hud.BOT,Rect2(-32,-61,64,64),Rect2(frame%8*64,frame/8*64,64,64),hue)
		if id==1:
			draw_rect(Rect2(-13,-53,25,8),INK)
			draw_rect(Rect2(-10,-51,20,3),hue)
		draw_set_transform(Vector2.ZERO)
	for k in NAMES.size():
		var b: Button = portraits[i][k]
		var r := b.get_rect()
		var active := id==k
		var col := hue if active else Color("505576")
		draw_rect(r.grow(2),col)
		draw_rect(r,Color("1d2139"))
		draw_rect(Rect2(r.position,Vector2(44,49)),Color(hue,0.24 if active else 0.06))
		draw_set_transform(r.position+Vector2(22,0),0,Vector2(1-2*i,1))
		if k==4:
			draw_set_transform(Vector2.ZERO)
			Hud.ink_icon(self,i,Rect2(r.position+Vector2(0,3),Vector2(44,42)))
		elif k==3:
			draw_set_transform(Vector2.ZERO)
			Hud.nar_icon(self,i,Rect2(r.position,Vector2(44,49)))
		elif k==1:
			draw_set_transform(Vector2.ZERO)
			Hud.boxer_icon(self,i,Rect2(r.position+Vector2(2,0),Vector2(40,49)))
		elif k==2:
			draw_set_transform(r.position,0,Vector2.ONE)
			draw_texture_rect_region(Hud.HERO_PORTRAITS[i],Rect2(1,0,42,49),Rect2(122 if i==0 else 106,28,92,73))
		else:
			draw_texture_rect_region(Hud.BOT,Rect2(-21,0,42,49),Rect2(397,195,32,31),hue)
			if k==1:
				draw_rect(Rect2(-20,9,39,12),INK)
				draw_rect(Rect2(-16,12,31,5),hue)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(r.position.x,r.position.y+49,44,20),hue if active else INK)
		_text(NAMES[k],r.position.x,311,13,INK if active else PAPER,44)
		if active:
			_plate(r.position.x+4,235,34,14,-4,hue)
			_text(side,r.position.x,246,10,INK,36)
		if _hot(b):
			draw_rect(r.grow(4),GOLD,false,2)

func _vs() -> void:
	draw_set_transform(Vector2(320,137),0,Vector2.ONE)
	var diamond := PackedVector2Array([Vector2(0,-43),Vector2(43,0),Vector2(0,43),Vector2(-43,0)])
	draw_colored_polygon(diamond,Color("14142fe8"))
	draw_polyline(PackedVector2Array([diamond[3],diamond[0],diamond[1],diamond[2],diamond[3]]),GOLD,2,true)
	# Slanted arcade lettering, drawn on the same grid as the roster.
	var v := PackedVector2Array([Vector2(-34,-16),Vector2(-23,-16),Vector2(-19,6),Vector2(-7,-16),Vector2(4,-16),Vector2(-16,17),Vector2(-27,17)])
	var s := PackedVector2Array([Vector2(10,-16),Vector2(36,-16),Vector2(31,-8),Vector2(14,-8),Vector2(12,-4),Vector2(29,-4),Vector2(31,0),Vector2(22,17),Vector2(-5,17),Vector2(0,9),Vector2(17,9),Vector2(19,4),Vector2(2,4),Vector2(0,0)])
	draw_set_transform(Vector2(320,141))
	for points in [v,s]:
		draw_colored_polygon(points,Color("9d432c"))
	draw_set_transform(Vector2(320,137))
	draw_colored_polygon(v,PAPER)
	draw_colored_polygon(s,GOLD)
	draw_set_transform(Vector2.ZERO)

func fight() -> void:
	get_tree().change_scene_to_file("res://scenes/arena.tscn")

func back() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.keycode
		if key in [KEY_A,KEY_D] or (fight_button.has_focus() and key in [KEY_LEFT,KEY_RIGHT]):
			var i := 0 if key in [KEY_A,KEY_D] else 1
			pick(i,[0,1,3,4,2][posmod([0,1,3,4,2].find(selected(i))+(1 if key in [KEY_D,KEY_RIGHT] else -1),5)])
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
