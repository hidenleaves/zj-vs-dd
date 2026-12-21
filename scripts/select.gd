extends Control

const Print = preload("res://scripts/presentation/manga.gd")
const MenuSounds = preload("res://scripts/presentation/menu_sounds.gd")

# Selection uses a still rendered by tools/review/venue_art.gd. The large
# audio/scene packs are only needed on entry into the actual arena.
class MapArt extends Sprite2D:
	var stage_index:=0

	func configure(index:int,picture:Texture2D):
		centered=false
		stage_index=index
		texture=picture
		texture_filter=TEXTURE_FILTER_NEAREST

const SPIRIT: SpriteFrames = preload("res://assets/characters/xuanling/Xuanling.tres")
const ROSTER_BUTTON = preload("res://scripts/select/select_roster_button.gd")
const HERO_CARD = preload("res://scripts/select/select_hero_card.gd")
const VS_MARK = preload("res://scripts/select/select_vs_mark.gd")
const ACTION_BUTTON = preload("res://scripts/select/select_action_button.gd")
const PLAYER_TAG = preload("res://scripts/select/select_player_tag.gd")
const TRANSITION = preload("res://scripts/select/select_transition.gd")

const PAPER := Color("fff7e9")
const CYAN := Color("25d9d4")
const CYAN_BRIGHT := Color("8ffff8")
const CORAL := Color("ff765f")
const INK := Color("071426")
const Roster = preload("res://scripts/characters/roster.gd")
static var NAMES := Roster.display_names()
const CYCLE_ORDER := [0, 1, 3, 4, 5, 6, 2]
const PLAYER_COLORS: Array[Color] = [CYAN, CORAL]
const HEADSHOTS: Array[Texture2D] = [
	preload("res://assets/ui/headshots/zj.png"),
	preload("res://assets/ui/headshots/boxer.png"),
	preload("res://assets/ui/headshots/xuanling.png"),
	preload("res://assets/ui/headshots/naruto.png"),
	preload("res://assets/ui/headshots/yanqiu.png"),
	preload("res://assets/ui/headshots/xuanyi.png"),
	preload("res://assets/ui/headshots/qingya.png"),
]
const HEADSHOT_ANCHORS: Array[Vector2] = [
	Vector2(0.50, 0.40),
	Vector2(0.57, 0.28),
	Vector2(0.58, 0.38),
	Vector2(0.62, 0.32),
	Vector2(0.58, 0.34),
	Vector2(0.50, 0.00),
	Vector2(0.58, 0.00),
]
const MAP_THUMBNAILS: Array[Texture2D] = [
	preload("res://assets/ui/map_thumbs/duel/rooftop.png"),
	preload("res://assets/ui/map_thumbs/duel/liuhunjie_640x360.png"),
	preload("res://assets/ui/map_thumbs/duel/zoulang_640x360.png"),
	preload("res://assets/ui/map_thumbs/duel/louding_640x360.png"),
	preload("res://assets/ui/map_thumbs/duel/pubu_640x360.png"),
	preload("res://assets/ui/map_thumbs/duel/shuangji_640x360.png"),
]
const HERO_PORTRAIT_ASPECT := 250.0 / 142.0
const AVATAR_ASPECT := 55.0 / 27.0
const ROW_START := Vector2(84, 191)
const ROW_GAP := 47.0
const WHEEL_ROW_WIDTH := 473.0
const WHEEL_STEP := 68.0
const WHEEL_CENTER_INDEX := 3
const WHEEL_VERTICAL_PADDING := 2.0

var cards: Array[Button] = []
var skins: Array[Button] = []
var previews: Array[AnimatedSprite2D] = []
var portraits: Array[Array] = [[], []]
var hero_cards: Array[Control] = []
var vs_mark: Control
var fight_button: Button
var back_button: Button
var map_button: Button
var _sky: Node2D
var _map_backdrop: Node2D
var _roster_rows: Array[Control] = []
var _wheel_slots: Array[Array] = [[], []]
var _wheel_active: Array[int] = [-1, -1]
var _wheel_tweens: Array[Array] = [[], []]
var _transition: Control
var _display_font: Font
var _body_font: Font
var _roster_theme: Theme
var _starting_fight: bool = false


const Relay=preload("res://scripts/combat/relay.gd")
var squads:=[]
var team_mode:=true
var locks:=[false,false]
var edit_slot:=[0,0]
var draft_buttons:=[]
var mode_button:Button
func _draft_button(x:int,w:int,action:Callable)->Button:
	var b:=Button.new()
	b.position=Vector2(x,282)
	b.size=Vector2(w,22)
	b.add_theme_font_override("font",_display_font)
	b.add_theme_font_size_override("font_size",10)
	b.clip_text=true
	b.pressed.connect(action)
	add_child(b)
	return b

func _draft_init():
	if GameInput.training and not has_method("sync_room"):return
	for i in 2:
		var a:=selected(i)
		squads.append([a,(a+2)%7,(a+4)%7])
		var buttons:=[]
		for j in 3:
			buttons.append(_draft_button(10+i*354+j*61,59,_focus_member.bind(i,j)))
		buttons.append(_draft_button(193+i*354,39,_shuffle_team.bind(i)))
		buttons.append(_draft_button(233+i*354,43,_lock_team.bind(i)))
		draft_buttons.append(buttons)
	mode_button=_draft_button(282,76,_toggle_format)
	if GameInput.solo and not has_method("sync_room"):_shuffle_team(1)
	_draw_draft()

func _draw_draft():
	if not mode_button:return
	mode_button.text="三人接力 ⇄" if team_mode else "单挑 ⇄"
	for i in 2:
		for j in 5:
			var b:Button=draft_buttons[i][j]
			b.visible=team_mode
			b.tooltip_text=("选择第%d位，再点下方头像换人。选择队友可互换顺序。"%(j+1)) if j<3 else ("随机三人" if j==3 else "锁定或解锁本队")
			var active:bool=j==edit_slot[i] or (j==4 and locks[i])
			var hue:Color=PLAYER_COLORS[i]
			var style:=StyleBoxFlat.new()
			style.bg_color=hue if active else Color("0b1127")
			style.border_color=hue
			style.border_width_bottom=2
			b.add_theme_stylebox_override("normal",style)
			b.add_theme_color_override("font_color",Color("081423") if active else Color.WHITE)
			b.text=("%d %s"%[j+1,NAMES[squads[i][j]]]) if j<3 else "随机" if j==3 else "解锁" if locks[i] else "锁定"

func _toggle_format():
	if locks.has(true):return
	team_mode=not team_mode
	for i in 2:
		edit_slot[i]=0
		if team_mode:_assign(i,selected(i))
	_draw_draft()

func _focus_member(i:int,j:int):
	if locks[i]:return
	edit_slot[i]=j
	pick(i,squads[i][j])

func _shuffle_team(i:int):
	if locks[i]:return
	var pool:=range(7)
	pool.shuffle()
	squads[i]=pool.slice(0,3)
	_focus_member(i,0)

func _lock_team(i:int):
	locks[i]=not locks[i]
	_draw_draft()

func _assign(i:int,id:int):
	if squads.size()!=2:return
	var j:int=edit_slot[i]
	var old:int=squads[i].find(id)
	if old>=0:squads[i][old]=squads[i][j]
	squads[i][j]=id
	_draw_draft()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_display_font = Print.face(840)
	_body_font = Print.face(670)
	_roster_theme = _build_theme()
	theme = _roster_theme
	_build_background()
	_build_header()
	_build_roster()
	_build_actions()
	_draft_init()
	_build_transition()
	_wire_focus()
	for i in 2:
		refresh(i, false, false)
	_refresh_map_preview(false)
	MenuSounds.selection(self, "open")
	_focus_ready.call_deferred()
	print("SELECT_READY fighters=%d maps=%d" % [NAMES.size(), MAP_THUMBNAILS.size()])


func _focus_ready() -> void:
	if is_inside_tree():
		fight_button.grab_focus()


func _build_theme() -> Theme:
	var interface_theme := Theme.new()
	interface_theme.default_font = _body_font
	interface_theme.default_font_size = 10
	interface_theme.set_color(&"font_color", &"Label", Color("f4f8ff"))
	interface_theme.set_font(&"font", &"Label", _body_font)
	interface_theme.set_color(&"font_color", &"Button", Color("f4f8ff"))
	interface_theme.set_font(&"font", &"Button", _body_font)
	return interface_theme


func _build_background() -> void:
	_sky = MapArt.new()
	_sky.configure(-1,MAP_THUMBNAILS[0])
	_sky.name = "RooftopBackdrop"
	_sky.z_index = -3
	_sky.modulate = Color(0.62, 0.67, 0.80, 1.0)
	add_child(_sky)
	_map_backdrop = MapArt.new()
	_map_backdrop.name = "SelectedMapBackdrop"
	_map_backdrop.z_index = -3
	_map_backdrop.modulate = Color(0.66, 0.70, 0.82, 1.0)
	_map_backdrop.visible = false
	add_child(_map_backdrop)

	var grade := ColorRect.new()
	grade.name = "BackdropColorGrade"
	grade.color = Color(0.018, 0.032, 0.085, 0.40)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade.z_index = -2
	add_child(grade)
	grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.015, 0.03, 0.085, 0.08),
		Color(0.015, 0.03, 0.08, 0.16),
		Color(0.012, 0.024, 0.065, 0.72),
	])
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.width = 4
	gradient_texture.height = 64
	gradient_texture.fill_from = Vector2(0, 0)
	gradient_texture.fill_to = Vector2(0, 1)
	var shade := TextureRect.new()
	shade.name = "BottomReadabilityShade"
	shade.texture = gradient_texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.z_index = -1
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_header() -> void:
	back_button = ACTION_BUTTON.new()
	back_button.call("configure", "back", CYAN, _display_font, _body_font)
	back_button.position = Vector2(18, 10)
	back_button.pressed.connect(back)
	back_button.gui_input.connect(_pointer_focus.bind(back_button))
	add_child(back_button)

	var title := _label("训练选角" if GameInput.training else "角色选择", 21, _display_font, Color("f8fbff"))
	title.name = "SelectTitle"
	title.position = Vector2(96, 5)
	title.size = Vector2(190, 29)
	title.add_theme_color_override(&"font_outline_color", Color(0.025, 0.05, 0.11, 0.92))
	title.add_theme_constant_override(&"outline_size", 2)
	add_child(title)

	var subtitle := _label("上排选择角色，下排选择陪练" if GameInput.training else "CHARACTER SELECT  /  07 FIGHTERS", 8 if GameInput.training else 7, _display_font, CYAN_BRIGHT)
	subtitle.name = "SelectSubtitle"
	subtitle.position = Vector2(98, 30)
	subtitle.size = Vector2(240, 11)
	add_child(subtitle)

	var accent := ColorRect.new()
	accent.name = "TitleAccent"
	accent.color = CYAN
	accent.position = Vector2(98, 41)
	accent.size = Vector2(138, 2)
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(accent)
	var accent_tip := ColorRect.new()
	accent_tip.color = CORAL
	accent_tip.position = Vector2(238, 41)
	accent_tip.size = Vector2(20, 2)
	accent_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(accent_tip)
	var mode_text := "训练模式    /    自选陪练" if GameInput.training else "单人模式    /    "+GameInput.ai_level_name()+" 电脑" if GameInput.solo else "双人模式    /    本地同屏"
	var mode := _label(mode_text,13,_display_font,CYAN_BRIGHT)
	mode.name="ModeInfo"
	mode.position=Vector2(357,10)
	mode.size=Vector2(256,25)
	mode.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	mode.add_theme_color_override("font_outline_color",Color("0b1428"))
	mode.add_theme_constant_override("outline_size",3)
	add_child(mode)


func _build_roster() -> void:
	vs_mark = VS_MARK.new()
	vs_mark.call("configure", _display_font)
	add_child(vs_mark)

	for i in 2:
		var hero: Control = HERO_CARD.new()
		hero.call("configure", i, _display_font)
		add_child(hero)
		hero_cards.append(hero)
		var card := _button(
			Rect2(hero.position, hero.size),
			"切换%s角色" % ("P1" if i == 0 else ("陪练" if GameInput.training else "电脑" if GameInput.solo else "P2")),
			pick_next.bind(i),
			"HeroCardButtonP%d" % [i + 1]
		)
		cards.append(card)

		var spirit := AnimatedSprite2D.new()
		spirit.name = "LegacyXuanlingPreview%d" % [i + 1]
		spirit.sprite_frames = SPIRIT
		spirit.animation = &"idle_left" if i == 1 else &"idle"
		spirit.visible = false
		add_child(spirit)
		previews.append(spirit)

		var tag: Control = PLAYER_TAG.new()
		tag.call("configure", i, _display_font)
		add_child(tag)

		var row := Control.new()
		row.name = "RosterRowP%d" % [i + 1]
		row.position = ROW_START + Vector2(0, ROW_GAP * float(i) - WHEEL_VERTICAL_PADDING)
		row.size = Vector2(WHEEL_ROW_WIDTH, 46)
		row.clip_contents = true
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		_roster_rows.append(row)

		for id in NAMES.size():
			var slot := ROSTER_BUTTON.new()
			slot.call(
				"configure",
				i,
				id,
				NAMES[id],
				HEADSHOTS[id],
				_crop_region(HEADSHOTS[id], AVATAR_ASPECT, HEADSHOT_ANCHORS[id]),
				PLAYER_COLORS[i],
				_display_font
			)
			slot.pressed.connect(pick.bind(i, id))
			slot.gui_input.connect(_pointer_focus.bind(slot))
			row.add_child(slot)
			portraits[i].append(slot)
		skins.append(portraits[i][2])


func _build_actions() -> void:
	fight_button = ACTION_BUTTON.new()
	fight_button.call("configure", "fight", CORAL, _display_font, _body_font)
	fight_button.position = Vector2(168, 307)
	fight_button.pressed.connect(fight)
	fight_button.gui_input.connect(_pointer_focus.bind(fight_button))
	add_child(fight_button)

	map_button = ACTION_BUTTON.new()
	map_button.call("configure", "map", CYAN, _display_font, _body_font)
	map_button.position = Vector2(408, 307)
	map_button.pressed.connect(cycle_map)
	map_button.gui_input.connect(_pointer_focus.bind(map_button))
	add_child(map_button)
	var opponent := "陪练" if GameInput.training else "电脑" if GameInput.solo else "P2"
	var legend := _label("A / D  选 P1      ← / →  选 "+opponent+"\nM  换场地       回车  确认",10,_display_font,Color("def7ff"))
	legend.name="SelectionKeys"
	legend.position=Vector2(18,303)
	legend.size=Vector2(142,45)
	legend.add_theme_color_override("font_outline_color",Color("081422"))
	legend.add_theme_constant_override("outline_size",3)
	add_child(legend)


func _build_transition() -> void:
	_transition = TRANSITION.new()
	_transition.call("configure")
	add_child(_transition)
	_transition.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _label(text: String, font_size: int, font: Font, color: Color) -> Label:
	var result := Label.new()
	result.text = text
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_override(&"font", font)
	result.add_theme_font_size_override(&"font_size", font_size)
	result.add_theme_color_override(&"font_color", color)
	result.add_theme_color_override(&"font_shadow_color", Color(0.01, 0.025, 0.06, 0.86))
	result.add_theme_constant_override(&"shadow_offset_x", 1)
	result.add_theme_constant_override(&"shadow_offset_y", 1)
	return result


func _button(rect: Rect2, title: String, action: Callable, node_name: String = "") -> Button:
	var button := Button.new()
	if not node_name.is_empty():
		button.name = node_name
	add_child(button)
	button.position = rect.position
	button.size = rect.size
	button.accessibility_name = title
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for key: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed", &"disabled"]:
		button.add_theme_stylebox_override(key, StyleBoxEmpty.new())
	button.pressed.connect(action)
	button.gui_input.connect(_pointer_focus.bind(button))
	return button


func _pointer_focus(event: InputEvent, button: Button) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if button != back_button and button != fight_button:
			_focus_ready.call_deferred()


func selected(i: int) -> int:
	return Roster.slot_for(GameInput.roster[i], GameInput.xuanling[i])


func pick(i: int, id: int) -> void:
	if _starting_fight:
		return
	if locks[i]:return
	_assign(i,id)
	MenuSounds.selection(self, Roster.IDS[id], i)
	GameInput.roster[i] = Roster.KINDS[id]
	GameInput.xuanling[i] = id == Roster.SPIRIT_SLOT
	refresh(i, true, true)


func pick_next(i: int) -> void:
	pick(i, CYCLE_ORDER[posmod(CYCLE_ORDER.find(selected(i)) + 1, CYCLE_ORDER.size())])


func cycle(i: int) -> void:
	pick(i, int(GameInput.roster[i] == 0))


func toggle_skin(i: int) -> void:
	pick(i, 0 if selected(i) == 2 else 2)


func refresh(i: int, animate: bool = true, flash: bool = false) -> void:
	if i < 0 or i >= 2 or hero_cards.size() != 2:
		return
	var id := selected(i)
	var hero: Control = hero_cards[i]
	hero.call(
		"set_character",
		id,
		NAMES[id],
		HEADSHOTS[id],
		_crop_region(HEADSHOTS[id], HERO_PORTRAIT_ASPECT, HEADSHOT_ANCHORS[id]),
		animate
	)
	for k in NAMES.size():
		var slot: Button = portraits[i][k]
		slot.call("set_active", k == id, animate)
	_update_wheel(i, id, animate)
	if flash:
		var active_slot: Button = portraits[i][id]
		active_slot.call("play_flash")
		hero.call("play_lock_flash")
	if cards.size() == 2:
		var card: Button = cards[i]
		card.focus_neighbor_bottom = portraits[i][id].get_path()
	if i == 1 and skins.size() == 2 and fight_button != null:
		fight_button.focus_neighbor_left = skins[0].get_path()
		fight_button.focus_neighbor_right = map_button.get_path()
	for preview: AnimatedSprite2D in previews:
		preview.visible = false
		preview.stop()


func _update_wheel(player_index: int, active_id: int, animate: bool) -> void:
	var slots: Array = _wheel_slots[player_index]
	if slots.size() != NAMES.size():
		slots.clear()
		for _id in NAMES.size():
			slots.append(-1)
	var running: Array = _wheel_tweens[player_index]
	for tween: Tween in running:
		if tween != null and tween.is_valid():
			tween.kill()
	running.clear()

	var targets: Array[int] = []
	for id in NAMES.size():
		targets.append(posmod(id - active_id + WHEEL_CENTER_INDEX, NAMES.size()))
	var old_active: int = _wheel_active[player_index]
	var had_layout := old_active >= 0 and int(slots[old_active]) == WHEEL_CENTER_INDEX
	if not animate or not had_layout:
		for id in NAMES.size():
			var slot: Button = portraits[player_index][id]
			slot.position = Vector2(float(targets[id]) * WHEEL_STEP, WHEEL_VERTICAL_PADDING)
			slot.modulate.a = 1.0
			slots[id] = targets[id]
		_wheel_active[player_index] = active_id
		return

	# If another input interrupted a scroll, snap it to its committed end state
	# before starting the next short rotation.
	for id in NAMES.size():
		var slot: Button = portraits[player_index][id]
		slot.position = Vector2(float(int(slots[id])) * WHEEL_STEP, WHEEL_VERTICAL_PADDING)
		slot.modulate.a = 1.0
	if old_active == active_id:
		return

	var forward := posmod(active_id - old_active, NAMES.size())
	var delta := forward if forward <= 3 else forward - NAMES.size()
	for id in NAMES.size():
		var slot: Button = portraits[player_index][id]
		var old_index: int = int(slots[id])
		var unwrapped_target := old_index - delta
		var target_x := float(targets[id]) * WHEEL_STEP
		var tween := create_tween()
		if unwrapped_target >= 0 and unwrapped_target < NAMES.size():
			tween.tween_property(slot, "position:x", target_x, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			var exit_x := float(unwrapped_target) * WHEEL_STEP
			var entry_index := targets[id] + delta
			var entry_x := float(entry_index) * WHEEL_STEP
			tween.tween_property(slot, "position:x", exit_x, 0.075).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_callback(_place_wheel_slot.bind(slot, entry_x))
			tween.tween_property(slot, "position:x", target_x, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		running.append(tween)
		slots[id] = targets[id]
	_wheel_active[player_index] = active_id


func _place_wheel_slot(slot: Control, x_position: float) -> void:
	slot.position.x = x_position


func _crop_region(texture: Texture2D, target_ratio: float, anchor: Vector2) -> Rect2:
	var source := texture.get_size()
	var source_ratio := source.x / source.y
	var region := Rect2(Vector2.ZERO, source)
	if source_ratio > target_ratio:
		region.size.x = source.y * target_ratio
		region.position.x = (source.x - region.size.x) * anchor.x
	else:
		region.size.y = source.x / target_ratio
		region.position.y = (source.y - region.size.y) * anchor.y
	return region


func cycle_map() -> void:
	if _starting_fight:
		return
	MenuSounds.play(self, "turn")
	GameInput.map_id = (GameInput.map_id + 1) % GameInput.MAP_NAMES.size()
	_refresh_map_preview(true)


func selection_map() -> int:
	return GameInput.map_id


func _refresh_map_preview(animate: bool) -> void:
	var map_id := clampi(selection_map(), 0, MAP_THUMBNAILS.size() - 1)
	var custom := map_id > 0
	_sky.visible = not custom
	_map_backdrop.visible = custom
	var picture:Texture2D=MAP_THUMBNAILS[map_id]
	if custom:
		_map_backdrop.call("configure", map_id - 1, picture)
	map_button.call("set_map", GameInput.map_name(map_id), picture, animate)


func _wire_focus() -> void:
	back_button.focus_neighbor_right = cards[0].get_path()
	back_button.focus_neighbor_bottom = portraits[0][selected(0)].get_path()
	for i in 2:
		var card: Button = cards[i]
		card.focus_neighbor_top = back_button.get_path()
		card.focus_neighbor_bottom = portraits[i][selected(i)].get_path()
		card.focus_neighbor_left = back_button.get_path() if i == 0 else cards[0].get_path()
		card.focus_neighbor_right = cards[1].get_path() if i == 0 else map_button.get_path()
		for id in NAMES.size():
			var slot: Button = portraits[i][id]
			slot.focus_neighbor_left = portraits[i][(id + NAMES.size() - 1) % NAMES.size()].get_path()
			slot.focus_neighbor_right = portraits[i][(id + 1) % NAMES.size()].get_path()
			if i == 0:
				slot.focus_neighbor_top = cards[0].get_path()
				slot.focus_neighbor_bottom = portraits[1][id].get_path()
			else:
				slot.focus_neighbor_top = portraits[0][id].get_path()
				slot.focus_neighbor_bottom = fight_button.get_path()
	# Preserve the established controller shortcut into the Xuanling cards.
	skins[1].focus_neighbor_left = skins[0].get_path()
	skins[0].focus_neighbor_right = skins[1].get_path()
	fight_button.focus_neighbor_top = skins[1].get_path()
	fight_button.focus_neighbor_left = skins[0].get_path()
	fight_button.focus_neighbor_right = map_button.get_path()
	map_button.focus_neighbor_left = fight_button.get_path()
	map_button.focus_neighbor_right = back_button.get_path()
	map_button.focus_neighbor_top = skins[1].get_path()
	map_button.focus_neighbor_bottom = portraits[1][selected(1)].get_path()


func fight() -> void:
	if _starting_fight:
		return
	GameInput.relay_teams=[]
	if team_mode and not GameInput.training and squads.size()==2:
		GameInput.relay_teams=squads.duplicate(true)
		for i in 2:
			GameInput.roster[i]=Roster.KINDS[squads[i][0]]
			GameInput.xuanling[i]=squads[i][0]==2
	MenuSounds.selection(self, "lock")
	_starting_fight = true
	for i in 2:
		var id := selected(i)
		var active_slot: Button = portraits[i][id]
		active_slot.call("play_flash")
		var hero: Control = hero_cards[i]
		hero.call("play_lock_flash")
	_transition.visible = true
	_transition.mouse_filter = Control.MOUSE_FILTER_STOP
	_transition.set("progress", 0.0)
	var sweep := create_tween()
	sweep.tween_property(_transition, "progress", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await sweep.finished
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/arena.tscn")


func back() -> void:
	if _starting_fight:
		return
	MenuSounds.play(self, "back")
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _input(event: InputEvent) -> void:
	if _starting_fight:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.keycode
		if key==KEY_M:
			cycle_map()
			fight_button.grab_focus()
			get_viewport().set_input_as_handled()
			return
		if key in [KEY_A, KEY_D] or (fight_button.has_focus() and key in [KEY_LEFT, KEY_RIGHT]):
			var i := 0 if key in [KEY_A, KEY_D] else 1
			var current := CYCLE_ORDER.find(selected(i))
			var direction := 1 if key in [KEY_D, KEY_RIGHT] else -1
			pick(i, CYCLE_ORDER[posmod(current + direction, CYCLE_ORDER.size())])
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _starting_fight:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()
