extends Node2D

const Hud = preload("res://scripts/presentation/duel_hud.gd")
const SPIRIT: SpriteFrames = preload("res://assets/characters/xuanling/Xuanling.tres")
const SKY = preload("res://scripts/presentation/skyline.gd")
const INK_BURST = preload("res://assets/ui/select_ink_burst.png")
const AdventureBackdrop = preload("res://scripts/presentation/adventure_backdrop.gd")
const NarutoMotion = preload("res://scripts/presentation/naruto.gd")
const Fighter = preload("res://scripts/combat/fighter.gd")
const PAPER := Color("fff7e9")
const GOLD := Color("25d9d4")
const INK := Color("171824")
const CYAN := Color("25d9d4")
const CORAL := Color("ff765f")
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
var _display_font: SystemFont
var age := 0.0
var reveal := [0.0,0.0]
var animation_accumulator := 0.0

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_display_font = SystemFont.new()
	_display_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "sans-serif"])
	_display_font.font_weight = 900
	_sky = SKY.new()
	_sky.z_index = -1
	add_child(_sky)
	_map_backdrop = AdventureBackdrop.new()
	_map_backdrop.z_index = -1
	_map_backdrop.visible = false
	add_child(_map_backdrop)
	back_button = _button(Rect2(14,7,94,28),"返回主菜单",back)
	map_button = _button(Rect2(466,8,160,29),"切换地图",cycle_map)
	fight_button = _button(Rect2(246,300,148,39),"开始对决",fight)
	for i in 2:
		var probe := Fighter.new(0)
		probe.select(2)
		probe.face=1 if i==0 else -1
		naruto_probes.append(probe)
		naruto_motions[i]=NarutoMotion.new()
		naruto_motions[i].advance(probe)
		var card := _button(Rect2(66,52,210,244) if i == 0 else Rect2(364,52,210,244),"切换角色",pick_next.bind(i))
		cards.append(card)
		var spirit := AnimatedSprite2D.new()
		spirit.sprite_frames = SPIRIT
		spirit.offset = Vector2(0,-104)
		spirit.scale = Vector2.ONE * 0.68
		add_child(spirit)
		previews.append(spirit)
		for id in NAMES.size():
			var b := _button(Rect2(11,54+54*id,52,50) if i==0 else Rect2(577,54+54*id,52,50),NAMES[id],pick.bind(i,id))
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
		previews[i].position = Vector2(_x(i),252)
	queue_redraw()

func _x(i: int) -> float:
	var offset := roundf(14.0*pow(reveal[i]/0.16,2))
	var origin := 214.0 if selected(i)==2 else 202.0
	return origin-offset*0.42 if i==0 else 640-origin+offset*0.42

func _hot(b: Button) -> bool:
	return b.has_focus() or b.is_hovered()

func _plate(x: float,y: float,w: float,h: float,slant: float,c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w+slant,y+h),Vector2(x+slant,y+h)]),c)

func _text(s: String,x: float,y: float,px: int,c: Color,span: float) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_CENTER,span,px,c)


func _display_text(s: String,center: Vector2,px: int,color: Color) -> void:
	var font: Font = _display_font if _display_font != null else ThemeDB.fallback_font
	var span := font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	draw_string(font,Vector2(center.x-span.x*0.5,center.y+span.y*0.34),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)


func _draw() -> void:
	if cards.size()!=2:
		return
	# The selected stage remains the lowest visual layer. A warm translucent
	# paper wash preserves comic readability while letting the map show through.
	draw_rect(Rect2(0,0,640,360),Color(PAPER,0.68))
	_draw_paper_texture()
	# VS and its ink burst are extracted from the approved local Qwen concept.
	draw_texture_rect(INK_BURST,Rect2(211,43,218,275),false)
	# Header: orange back, black title capsule, teal map capsule.
	_plate(15,8,86,27,-4,CORAL if _hot(back_button) else Color("ff815f"))
	draw_polyline(PackedVector2Array([Vector2(15,8),Vector2(96,8),Vector2(92,35),Vector2(11,35),Vector2(15,8)]),INK,2,true)
	_display_text("‹ 返回",Vector2(55,21),12,INK)
	_plate(99,8,158,27,-4,INK)
	_display_text("角色选择  /  热血对战",Vector2(178,21),13,PAPER)
	var map_hot := _hot(map_button)
	_plate(469,8,157,27,-4,Color("8ffff8") if map_hot else CYAN)
	draw_polyline(PackedVector2Array([Vector2(472,8),Vector2(625,8),Vector2(621,35),Vector2(468,35),Vector2(472,8)]),INK,2,true)
	_display_text("‹  地图 · "+GameInput.map_name()+"  ›",Vector2(548,21),10,INK)
	for i in 2:
		_side(i)
	var lit := _hot(fight_button)
	_plate(242,304,156,37,-8,INK)
	_plate(246,300,152,37,-8,Color("ff9678") if lit else Color("ff6e55"))
	draw_polyline(PackedVector2Array([Vector2(250,300),Vector2(397,300),Vector2(389,337),Vector2(242,337),Vector2(250,300)]),INK,2,true)
	_display_text("开始对决",Vector2(321,318),22,PAPER)
	draw_rect(Rect2(0,342,640,18),INK)
	draw_line(Vector2(0,342),Vector2(640,342),CYAN,1)
	_text("← → / A D   选择 P1",8,355,10,Hud.COLORS[0],142)
	_text("点击左右头像选择角色 · 双方可选同一角色",146,355,10,PAPER,350)
	var opponent_label := "CPU %s" % GameInput.ai_level_name() if GameInput.solo else "← → 选择 P2"
	_text(opponent_label,486,355,10,Hud.COLORS[1],140)


func _draw_paper_texture() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7331
	for index in 26:
		var x := rng.randf_range(8.0,632.0)
		var y := rng.randf_range(42.0,330.0)
		var length := rng.randf_range(4.0,16.0)
		draw_line(Vector2(x,y),Vector2(x+length,y+rng.randf_range(-1.2,1.2)),Color(INK,rng.randf_range(0.025,0.055)),0.6)
	for row in 15:
		for column in 11:
			draw_circle(Vector2(9+column*4.2,225+row*5.2),0.55,Color(INK,0.035))
			draw_circle(Vector2(574+column*4.0,60+row*8.0),0.52,Color(CORAL,0.045))


func _draw_center_impact() -> void:
	# Broken brush fragments frame the VS without joining into a continuous slab.
	var fragments := [
		PackedVector2Array([Vector2(307,43),Vector2(316,42),Vector2(325,112),Vector2(315,132),Vector2(305,91)]),
		PackedVector2Array([Vector2(334,58),Vector2(340,67),Vector2(337,139),Vector2(329,154),Vector2(327,109)]),
		PackedVector2Array([Vector2(337,213),Vector2(351,201),Vector2(347,263),Vector2(333,307),Vector2(316,308),Vector2(326,271)]),
		PackedVector2Array([Vector2(301,235),Vector2(313,221),Vector2(316,265),Vector2(307,300),Vector2(294,310)]),
		PackedVector2Array([Vector2(281,272),Vector2(298,286),Vector2(286,307),Vector2(268,318),Vector2(276,296)]),
	]
	for index in fragments.size():
		var paint := Color("171824") if index%2==0 else Color("292a34")
		draw_colored_polygon(fragments[index],paint)
	# Broken paper cuts make the ink feel torn rather than ruler-drawn.
	draw_colored_polygon(PackedVector2Array([Vector2(318,82),Vector2(323,89),Vector2(320,119),Vector2(314,126)]),Color("eee8da"))
	draw_colored_polygon(PackedVector2Array([Vector2(336,236),Vector2(341,228),Vector2(338,277),Vector2(332,291)]),Color("eee8da"))
	draw_colored_polygon(PackedVector2Array([Vector2(302,254),Vector2(307,249),Vector2(307,278),Vector2(302,286)]),Color("eee8da"))
	draw_line(Vector2(313,61),Vector2(320,131),Color(CORAL,0.78),2)
	draw_line(Vector2(341,224),Vector2(331,289),Color(CYAN,0.80),2)
	# Fine flying splinters around the central brush mark.
	for splinter in [
		[Vector2(292,159),Vector2(276,148),Color(CYAN)],
		[Vector2(350,164),Vector2(368,151),Color(CORAL)],
		[Vector2(293,206),Vector2(270,216),Color(CORAL)],
		[Vector2(350,207),Vector2(373,217),Color(CYAN)],
	]:
		draw_line(splinter[0],splinter[1],splinter[2],2)


func _side(i: int) -> void:
	var hue: Color = Hud.COLORS[i]
	var side := "P1" if i==0 else ("CPU" if GameInput.solo else "P2")
	var tag_side := "P1" if i==0 else ("CPU·%s" % GameInput.ai_level_name() if GameInput.solo else "P2")
	var id := selected(i)
	var x := _x(i)
	# Fighter spotlight and the current character tag.
	draw_set_transform(Vector2(x,273),0,Vector2(1,0.15))
	draw_circle(Vector2.ZERO,72,Color(INK,0.19))
	draw_arc(Vector2.ZERO,78,0,TAU,48,Color(hue,0.86),2)
	draw_set_transform(Vector2.ZERO)
	var tag_x := 72.0 if i==0 else 406.0
	_plate(tag_x,288,164,25,-5,Color(hue,0.94))
	draw_polyline(PackedVector2Array([Vector2(tag_x+3,288),Vector2(tag_x+164,288),Vector2(tag_x+159,313),Vector2(tag_x-2,313),Vector2(tag_x+3,288)]),INK,2,true)
	_display_text("%s · %s  /  %s" % [tag_side,NAMES[id],TYPES[id]],Vector2(tag_x+80,300),11,INK)
	if cards[i].has_focus():
		draw_rect(cards[i].get_rect(),Color(hue,0.72),false,2)
	if id==4:
		var key := &"idle" if i==0 else &"idle_left"
		var pose := Hud.InkMotion.sample_frame(key,int(age*60))
		draw_texture_rect(Hud.InkMotion.INK.get_frame_texture(key,pose),Rect2(x-136,63,272,230),false)
	if id==3:
		var motion := naruto_motions[i].texture() as AtlasTexture
		if motion != null:
			var source:=Rect2(motion.region.position+Vector2(80,16),Vector2(80,80))
			draw_texture_rect_region(motion.atlas,Rect2(x-116,71,232,215),source)
	if id==1:
		var img:=Hud.BOX.get_frame_texture("idle" if i==0 else "idle_left",int(age*8)%16)
		draw_texture_rect(img,Rect2(x-116,72,232,220),false)
	if id==0:
		var frame := 30 + int(age*5)%4
		draw_set_transform(Vector2(x,289),0,Vector2(3.0*(1-2*i),3.0))
		draw_texture_rect_region(Hud.BOT,Rect2(-32,-61,64,64),Rect2(frame%8*64,frame/8*64,64,64),hue)
		draw_set_transform(Vector2.ZERO)
	for k in NAMES.size():
		var b: Button = portraits[i][k]
		var r := b.get_rect()
		var active := id==k
		var col := hue if active else Color("6c7076")
		draw_rect(r.grow(2),INK)
		draw_rect(r.grow(1),col)
		draw_rect(r,Color("252833"))
		draw_rect(Rect2(r.position,Vector2(52,37)),Color(hue,0.32 if active else 0.07))
		draw_set_transform(r.position+Vector2(26,0),0,Vector2(1-2*i,1))
		if k==4:
			draw_set_transform(Vector2.ZERO)
			Hud.ink_icon(self,i,Rect2(r.position+Vector2(2,0),Vector2(48,37)))
		elif k==3:
			draw_set_transform(Vector2.ZERO)
			Hud.nar_icon(self,i,Rect2(r.position+Vector2(2,0),Vector2(48,37)))
		elif k==1:
			draw_set_transform(Vector2.ZERO)
			Hud.boxer_icon(self,i,Rect2(r.position+Vector2(3,0),Vector2(46,37)))
		elif k==2:
			draw_set_transform(r.position,0,Vector2.ONE)
			draw_texture_rect_region(Hud.HERO_PORTRAITS[i],Rect2(2,0,48,37),Rect2(122 if i==0 else 106,28,92,73))
		else:
			draw_texture_rect_region(Hud.BOT,Rect2(-24,0,48,37),Rect2(397,195,32,31),hue)
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(r.position.x,r.position.y+37,52,13),hue if active else Color("11131b"))
		_text(NAMES[k],r.position.x,r.position.y+47,9,INK if active else PAPER,52)
		if active:
			_plate(r.position.x+4,52,43,15,-4,hue)
			draw_polyline(PackedVector2Array([Vector2(r.position.x+7,52),Vector2(r.position.x+47,52),Vector2(r.position.x+43,67),Vector2(r.position.x+3,67),Vector2(r.position.x+7,52)]),INK,2,true)
			_text(side,r.position.x+4,63,10,INK,40)
		if _hot(b):
			draw_rect(r.grow(4),hue,false,2)

func _vs() -> void:
	# Offset ink strokes imitate a rough printed brush mark.
	_draw_vs_spray(Vector2(315,177),Color(CYAN,0.92))
	_draw_vs_spray(Vector2(326,183),Color(CORAL,0.94))
	_draw_vs_spray(Vector2(320,180),INK)
	draw_circle(Vector2(320,279),13,Color("d8392f"))
	draw_arc(Vector2(320,279),13,0,TAU,24,Color("8c1c1c"),2,true)
	_text("战",307,284,12,PAPER,26)


func _draw_vs_spray(center: Vector2,paint: Color) -> void:
	_display_text("VS",center,72,paint)
	draw_colored_polygon(PackedVector2Array([center+Vector2(-47,10),center+Vector2(-26,-24),center+Vector2(-33,-2)]),paint)
	draw_colored_polygon(PackedVector2Array([center+Vector2(38,-16),center+Vector2(62,-9),center+Vector2(45,1)]),paint)
	draw_line(center+Vector2(-33,32),center+Vector2(22,25),paint,5.0)
	draw_line(center+Vector2(-25,33),center+Vector2(57,30),paint,2.0)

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
