extends Node2D

const Hud = preload("res://scripts/presentation/duel_hud.gd")
const SPIRIT: SpriteFrames = preload("res://assets/characters/xuanling/Xuanling.tres")
const SKY = preload("res://scripts/presentation/skyline.gd")
const PAPER := Color("fff6e7")
const SOFT := Color("bdc2d9")
const AMBER := Color("ffcb87")
const PANEL := Color("191b31f5")
const BORDER := Color("4a4e6a")
var cards: Array[Button] = []
var skins: Array[Button] = []
var previews: Array[AnimatedSprite2D] = []
var fight_button: Button
var back_button: Button

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	add_child(SKY.new())
	var layer := CanvasLayer.new()
	add_child(layer)
	var base := Control.new()
	layer.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var veil := ColorRect.new()
	base.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color("10132ab8")
	var content := VBoxContainer.new()
	base.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 34
	content.offset_right = -34
	content.offset_top = 17
	content.offset_bottom = -20
	content.add_theme_constant_override("separation",13)
	var head := HBoxContainer.new()
	content.add_child(head)
	head.custom_minimum_size.y = 39
	var title := _text(head,"选择角色",23,PAPER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text(head,"单人模式   /   VS CPU" if GameInput.solo else "双人模式   /   LOCAL",12,AMBER)
	var slots := HBoxContainer.new()
	content.add_child(slots)
	slots.add_theme_constant_override("separation",16)
	slots.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in 2:
		_build_player(slots,i)
	var foot := HBoxContainer.new()
	content.add_child(foot)
	foot.add_theme_constant_override("separation",12)
	back_button = _button(foot,"返回",back)
	back_button.custom_minimum_size = Vector2(120,44)
	fight_button = _button(foot,"开始对战    →",fight)
	fight_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paint(fight_button,AMBER,Color("ffe1ac"),AMBER,Color("201b2f"))
	for i in 2:
		var other := 1-i
		cards[i].focus_neighbor_bottom = skins[i].get_path()
		skins[i].focus_neighbor_top = cards[i].get_path()
		skins[i].focus_neighbor_bottom = (back_button if not i else fight_button).get_path()
		cards[i].set("focus_neighbor_right" if i==0 else "focus_neighbor_left",cards[other].get_path())
		skins[i].set("focus_neighbor_right" if i==0 else "focus_neighbor_left",skins[other].get_path())
	back_button.focus_neighbor_top = skins[0].get_path()
	fight_button.focus_neighbor_top = skins[1].get_path()
	fight_button.grab_focus()

func _box(fill: Color, border: Color, edge: int = 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(5)
	s.set_border_width_all(edge)
	s.border_color = border
	s.anti_aliasing = false
	s.set_content_margin_all(0)
	return s

func _paint(b: Button, normal: Color, hover: Color, edge: Color, ink: Color) -> void:
	b.add_theme_stylebox_override("normal",_box(normal,edge))
	b.add_theme_stylebox_override("hover",_box(hover,AMBER))
	b.add_theme_stylebox_override("pressed",_box(hover.darkened(0.12),AMBER))
	var focus := _box(Color.TRANSPARENT,Color("fff3c7"),2)
	focus.set_expand_margin_all(3)
	b.add_theme_stylebox_override("focus",focus)
	for state in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(state,ink)

func _button(parent: Control, title: String, action: Callable) -> Button:
	var b := Button.new()
	parent.add_child(b)
	b.text = title
	b.add_theme_font_size_override("font_size",16)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	_paint(b,PANEL,Color("303653"),BORDER,PAPER)
	return b

func _text(parent: Control, title: String, px: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = title
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _caption(parent: Control, key: String, title: String, point: Vector2, px: int, color: Color) -> void:
	var label := _text(parent,title,px,color)
	label.name = key
	label.position = point

func _build_player(parent: Control,i: int) -> void:
	var column := VBoxContainer.new()
	parent.add_child(column)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",8)
	var card := _button(column,"",cycle.bind(i))
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(270,151)
	card.clip_contents = true
	var hue: Color = Hud.COLORS[i]
	_paint(card,PANEL,Color("282d48"),hue.darkened(0.43),PAPER)
	var sky := ColorRect.new()
	card.add_child(sky)
	sky.color = Color(hue,0.075)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.position = Vector2(1,1)
	sky.size = Vector2(148,0)
	sky.anchor_bottom = 1.0
	sky.offset_bottom = -1
	var floor_line := ColorRect.new()
	card.add_child(floor_line)
	floor_line.position = Vector2(14,138)
	floor_line.size = Vector2(123,2)
	floor_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_line.color = Color(hue,0.35)
	var robot := Sprite2D.new()
	robot.name = "Robot"
	robot.texture = Hud.BOT
	robot.hframes = 8
	robot.vframes = 8
	robot.frame = 30
	robot.scale = Vector2(2,2)
	robot.position = Vector2(74,80)
	robot.flip_h = i == 1
	robot.self_modulate = hue
	card.add_child(robot)
	var visor := Polygon2D.new()
	visor.polygon = PackedVector2Array([Vector2(-13,-24),Vector2(12,-24),Vector2(12,-19),
		Vector2(9,-16),Vector2(-10,-16),Vector2(-13,-19)])
	visor.color = Color("211b34")
	robot.add_child(visor)
	var glow := Polygon2D.new()
	glow.polygon = PackedVector2Array([Vector2(-10,-22),Vector2(10,-22),Vector2(8,-19),Vector2(-8,-19)])
	glow.color = hue
	visor.add_child(glow)
	var spirit := AnimatedSprite2D.new()
	spirit.sprite_frames = SPIRIT
	spirit.texture_filter = TEXTURE_FILTER_NEAREST
	spirit.scale = Vector2(0.5,0.5)
	spirit.position = Vector2(79 if i==0 else 70,138)
	spirit.offset = Vector2(0,-104)
	card.add_child(spirit)
	previews.append(spirit)
	var side := "P1" if not i else ("CPU" if GameInput.solo else "P2")
	_caption(card,"Side",side,Vector2(12,5),12,hue)
	_caption(card,"Name","",Vector2(163,11),24,PAPER)
	_caption(card,"Kind","",Vector2(164,49),13,hue)
	_caption(card,"Trait","",Vector2(164,76),12,SOFT)
	_caption(card,"Switch","‹   切换机体   ›",Vector2(162,119),13,PAPER)
	cards.append(card)
	var b := _button(column,"",toggle_skin.bind(i))
	b.custom_minimum_size.y = 39
	b.add_theme_font_size_override("font_size",14)
	skins.append(b)
	refresh(i)

func cycle(i: int) -> void:
	GameInput.roster[i] = 1 - GameInput.roster[i]
	GameInput.xuanling[i] = false
	refresh(i)

func toggle_skin(i: int) -> void:
	GameInput.roster[i] = 0
	GameInput.xuanling[i] = not GameInput.xuanling[i]
	refresh(i)

func refresh(i: int) -> void:
	var heavy := bool(GameInput.roster[i])
	var show_hero := not heavy and bool(GameInput.xuanling[i])
	var card := cards[i]
	card.get_node("Robot").visible = not show_hero
	card.get_node("Robot").get_child(0).visible = heavy
	card.get_node("Name").text = "玄铃" if show_hero else ("DD" if heavy else "ZJ")
	card.get_node("Kind").text = "重装型" if heavy else ("ZJ · 速攻型" if show_hero else "速攻型")
	card.get_node("Trait").text = "远距击飞追击" if heavy else "近身快速连击"
	var spirit := previews[i]
	spirit.visible = show_hero
	if show_hero:
		spirit.play(&"idle" if i == 0 else &"idle_left")
	else:
		spirit.stop()
	skins[i].text = ("换回 ZJ 原装" if show_hero else
		("切换到 ZJ   ·   玄铃外观" if heavy else "使用玄铃外观"))
	if show_hero:
		_paint(skins[i],Color("423041"),Color("513b4a"),AMBER,AMBER)
	else:
		_paint(skins[i],PANEL,Color("333853"),BORDER,PAPER)

func fight() -> void:
	get_tree().change_scene_to_file("res://scenes/arena.tscn")

func back() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
