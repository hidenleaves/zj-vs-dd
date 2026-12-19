extends Control

const MenuSounds = preload("res://scripts/presentation/menu_sounds.gd")

const AdventureBackdrop = preload("res://scripts/presentation/adventure_backdrop.gd")
const VOICES := [
	preload("res://assets/audio/adventure/voice/street.wav"),
	preload("res://assets/audio/adventure/voice/corridor.wav"),
	preload("res://assets/audio/adventure/voice/rooftop.wav"),
	preload("res://assets/audio/adventure/voice/altar.wav"),
	preload("res://assets/audio/adventure/voice/terminal.wav"),
]
const PAPER := Color("fff7e9")
const INK := Color("171824")
const CYAN := Color("25d9d4")
const ORANGE := Color("ff765f")
const GOLD := Color("8ffff8")
const PINK := Color("ff765f")
const MUTED := Color("aab3c4")
const PANEL := Color("202431e8")
const SIGILS := ["战", "拳", "灵", "忍", "墨"]
const DIFFICULTY := ["简单", "普通", "困难", "专家", "大师"]
const MAIN_MENU := "res://scenes/main_menu.tscn"
const ARENA := "res://scenes/arena.tscn"

var _font: SystemFont
var _targets: Dictionary = {}
var _selected_hero := 0
var _age := 0.0
var _backdrop: Node2D
var _voice: AudioStreamPlayer
var _announce_key := ""


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_font = SystemFont.new()
	_font.fallbacks = [preload("res://assets/fonts/NotoSansSC-VF.ttf")]
	_font.font_names = PackedStringArray([
		"Microsoft YaHei UI",
		"Microsoft YaHei",
		"Noto Sans CJK SC",
		"sans-serif",
	])
	var ui_theme := Theme.new()
	ui_theme.default_font = _font
	theme = ui_theme
	_backdrop = AdventureBackdrop.new()
	_backdrop.z_index = -2
	add_child(_backdrop)
	_voice = AudioStreamPlayer.new()
	_voice.bus = &"SFX"
	_voice.max_polyphony = 1
	_voice.volume_db = -1.0
	add_child(_voice)
	_selected_hero = clampi(AdventureRun.hero_index, 0, AdventureRun.HEROES.size() - 1)
	_rebuild()


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()


func _rebuild() -> void:
	for child: Node in get_children():
		if child is Button:
			child.queue_free()
	_targets.clear()
	var mode := _screen_mode()
	_sync_backdrop()
	_sync_voice()
	match mode:
		"select":
			for index in AdventureRun.HEROES.size():
				_add_hit(Rect2(24 + index * 120, 82, 112, 176), "选择%s" % AdventureRun.HEROES[index].name, _select_hero.bind(index), "hero_%d" % index)
			_add_hit(Rect2(250, 282, 148, 42), "开始旅程", _start_run, "start")
			_add_hit(Rect2(42, 282, 112, 42), "返回主菜单", _go_main_menu, "main")
			_focus_later("hero_%d" % _selected_hero)
		"map":
			_add_hit(Rect2(246, 316, 158, 34), "迎战 %s" % AdventureRun.current_stage().enemy_name, _start_battle, "battle")
			_add_hit(Rect2(418, 319, 116, 28), "放弃并重选", _reset_selection, "reset")
			_add_hit(Rect2(542, 319, 80, 28), "返回主菜单", _go_main_menu, "main")
			_focus_later("battle")
		"reward":
			for index in AdventureRun.boon_options().size():
				var id: String = AdventureRun.boon_options()[index]
				_add_hit(Rect2(42 + index * 190, 96, 176, 170), "选择%s" % AdventureRun.BOONS[id].title, _choose_boon.bind(id), "boon_%d" % index, not AdventureRun.boon_available(id))
			_focus_later("boon_0")
		"defeat", "complete":
			_add_hit(Rect2(178, 275, 142, 40), "重新出发", _reset_selection, "restart")
			_add_hit(Rect2(336, 275, 126, 40), "返回主菜单", _go_main_menu, "main")
			_focus_later("restart")


func _screen_mode() -> String:
	match AdventureRun.phase:
		"map", "reward", "defeat", "complete":
			return AdventureRun.phase
		_:
			return "select"


func _sync_backdrop() -> void:
	if _backdrop == null:
		return
	var stage := clampi(AdventureRun.stage_index, 0, AdventureRun.STAGES.size() - 1)
	match _screen_mode():
		"select":
			stage = 0
		"complete":
			stage = AdventureRun.STAGES.size() - 1
	_backdrop.call("configure", stage)


func _sync_voice() -> void:
	if _voice == null or _screen_mode() != "map":
		return
	var stage := clampi(AdventureRun.stage_index, 0, VOICES.size() - 1)
	var key := "%d:%d" % [AdventureRun.runs, stage]
	if key == _announce_key:
		return
	_announce_key = key
	_voice.stream = VOICES[stage]
	_voice.play()


func _focus_later(key: String) -> void:
	_focus_button.call_deferred(key)


func _focus_button(key: String) -> void:
	if not is_inside_tree():
		return
	var button := _targets.get(key) as Button
	if button != null and is_instance_valid(button) and button.is_inside_tree() \
			and not button.is_queued_for_deletion() and button.focus_mode != Control.FOCUS_NONE:
		button.grab_focus()


func _add_hit(rect: Rect2, label: String, action: Callable, key: String, disabled := false) -> Button:
	var button := Button.new()
	button.position = rect.position
	button.size = rect.size
	button.accessibility_name = label
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not disabled else Control.CURSOR_ARROW
	button.disabled = disabled
	button.focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(action)
	button.focus_entered.connect(queue_redraw)
	button.focus_exited.connect(queue_redraw)
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	add_child(button)
	_targets[key] = button
	return button


func _hot(key: String) -> bool:
	var button := _targets.get(key) as Button
	return button != null and not button.disabled and (button.has_focus() or button.is_hovered())


func _select_hero(index: int) -> void:
	_selected_hero = clampi(index, 0, AdventureRun.HEROES.size() - 1)
	MenuSounds.selection(self, AdventureRun.HEROES[_selected_hero].id)
	queue_redraw()


func _start_run() -> void:
	MenuSounds.play(self, "confirm")
	AdventureRun.new_run(_selected_hero)
	_rebuild()


func _start_battle() -> void:
	if AdventureRun.begin_battle():
		MenuSounds.play(self, "confirm")
		GameInput.solo = true
		get_tree().change_scene_to_file(ARENA)


func _choose_boon(id: String) -> void:
	if AdventureRun.choose_boon(id):
		MenuSounds.play(self, "reward")
		_rebuild()


func _reset_selection() -> void:
	MenuSounds.play(self, "back")
	AdventureRun.prepare_for_selection()
	_selected_hero = clampi(AdventureRun.hero_index, 0, AdventureRun.HEROES.size() - 1)
	_rebuild()


func _go_main_menu() -> void:
	MenuSounds.play(self, "back")
	get_tree().change_scene_to_file(MAIN_MENU)


func _text(text: String, pos: Vector2, size_px: int, color: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font, pos, text, align, width, size_px, color)


func _plate(x: float, y: float, width: float, height: float, slant: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(x, y), Vector2(x + width, y),
		Vector2(x + width + slant, y + height), Vector2(x + slant, y + height),
	]), color)


func _frame(rect: Rect2, color: Color, alpha: float, fill := 0.86) -> void:
	_plate(rect.position.x, rect.position.y, rect.size.x, rect.size.y, -4, Color(INK, alpha * fill))
	_plate(rect.position.x, rect.position.y, rect.size.x, 2, 0, Color(color, alpha))
	_plate(rect.position.x + 2, rect.end.y - 2, rect.size.x - 4, 1, 0, Color(color, alpha * 0.3))


func _bar(rect: Rect2, ratio: float, color: Color) -> void:
	draw_rect(rect, Color("27284a"))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0.0, 1.0), rect.size.y)), color)


func _wrap(text: String, max_chars: int) -> Array[String]:
	var lines: Array[String] = []
	for paragraph: String in text.split("\n"):
		var cursor := 0
		while cursor < paragraph.length():
			var take := mini(max_chars, paragraph.length() - cursor)
			while cursor + take < paragraph.length() and paragraph[cursor + take] in "，。；：、！？）》」":
				take += 1
			lines.append(paragraph.substr(cursor, take))
			cursor += take
	return lines


func _draw_header(title: String, english: String, right_text: String) -> void:
	draw_rect(Rect2(0, 0, 640, 50), Color("171824fa"))
	draw_rect(Rect2(0, 49, 640, 2), GOLD)
	_plate(18, 0, 6, 48, 0, CYAN)
	_plate(28, 0, 3, 48, 0, PINK)
	_text(title, Vector2(44, 29), 23, PAPER)
	_text(english, Vector2(45, 43), 8, GOLD)
	_text(right_text, Vector2(398, 30), 10, MUTED, 216, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("171824b8"))
	draw_rect(Rect2(4, 4, 632, 352), Color(PAPER, 0.20), false, 1)
	match _screen_mode():
		"select":
			_draw_select()
		"map":
			_draw_map()
		"reward":
			_draw_reward()
		"defeat":
			_draw_result(false)
		"complete":
			_draw_result(true)


func _draw_select() -> void:
	_draw_header("霓虹灵潮", "NEON SPIRIT TIDE   /   CHAPTER 01", "历史最佳  %d / %d    旅程  %d" % [AdventureRun.best_cleared, AdventureRun.STAGES.size(), AdventureRun.runs])
	_text("选择本次旅程的出战角色", Vector2(24, 72), 12, PAPER)
	_text("五重试炼 · 血量跨关保留 · 每次胜利三选一强化", Vector2(235, 72), 9, MUTED, 380, HORIZONTAL_ALIGNMENT_RIGHT)
	for index in AdventureRun.HEROES.size():
		var hero: Dictionary = AdventureRun.HEROES[index]
		var accent := Color.from_string(String(hero.accent), PAPER)
		var rect := Rect2(24 + index * 120, 82, 112, 176)
		var active := index == _selected_hero
		var hot := _hot("hero_%d" % index)
		_plate(rect.position.x, rect.position.y, rect.size.x, rect.size.y, -5, Color(accent, 0.18 if active else 0.055))
		_plate(rect.position.x, rect.position.y, rect.size.x, 3 if not active else 5, 0, accent)
		draw_rect(Rect2(rect.position + Vector2(3, 8), Vector2(rect.size.x - 6, rect.size.y - 11)), Color("11142de8"))
		if active or hot:
			draw_rect(Rect2(rect.position + Vector2(3, 8), Vector2(rect.size.x - 6, rect.size.y - 11)), accent, false, 2)
		_text(SIGILS[index], Vector2(rect.position.x + 8, rect.position.y + 68), 50, Color(accent, 0.12))
		_text(String(hero.english), Vector2(rect.position.x + 12, rect.position.y + 25), 8, accent)
		_text(String(hero.name), Vector2(rect.position.x + 12, rect.position.y + 54), 22, PAPER)
		_text(String(hero.role), Vector2(rect.position.x + 12, rect.position.y + 76), 11, accent)
		var y := rect.position.y + 101.0
		for line: String in _wrap(String(hero.blurb), 10):
			_text(line, Vector2(rect.position.x + 12, y), 10, Color("c5cee6"))
			y += 16
		if active:
			_plate(rect.position.x + 75, rect.position.y + 150, 28, 17, -3, accent)
			_text("已选", Vector2(rect.position.x + 76, rect.position.y + 163), 9, INK, 28, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_action_button(Rect2(42, 282, 112, 42), "返回主菜单", "main", PINK, false)
	_draw_action_button(Rect2(250, 282, 148, 42), "开始旅程  ▶", "start", CYAN, true)
	_text("点击角色卡片切换出战角色", Vector2(24, 349), 10, MUTED)


func _draw_action_button(rect: Rect2, label: String, key: String, accent: Color, primary: bool) -> void:
	var hot := _hot(key)
	if primary:
		_plate(rect.position.x, rect.position.y, rect.size.x, rect.size.y, -6, Color(accent, 0.22 if hot else 0.10))
		_plate(rect.position.x, rect.position.y, rect.size.x, rect.size.y - 2, -6, accent if hot else Color(accent, 0.82))
		_text(label, Vector2(rect.position.x, rect.position.y + 27), 14, INK, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_plate(rect.position.x, rect.position.y, rect.size.x, rect.size.y, -4, Color(accent, 0.22 if hot else 0.09))
		draw_rect(rect, accent if hot else Color(accent, 0.52), false, 1)
		_text(label, Vector2(rect.position.x, rect.position.y + 26), 11, PAPER, rect.size.x, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_map() -> void:
	_draw_header("霓虹灵潮  /  第一章", "NEON SPIRIT TIDE   /   ROUTE", "历史最佳  %d / %d    灵晶  %d" % [AdventureRun.best_cleared, AdventureRun.STAGES.size(), AdventureRun.shards])
	_draw_hero_card(Rect2(18, 62, 166, 242))
	draw_rect(Rect2(196, 62, 426, 242), Color("10152eeb"))
	draw_rect(Rect2(196, 62, 426, 2), Color("6667a5"))
	_text("灵脉路线", Vector2(211, 82), 12, GOLD)
	_text("第一夜 · 五重试炼", Vector2(409, 82), 9, MUTED, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	var points: Array[Vector2] = []
	for index in AdventureRun.STAGES.size():
		points.append(Vector2(236 + index * 85, 112 + (index % 2) * 38))
	for index in points.size() - 1:
		var done := index < AdventureRun.cleared_count() - 0 and index + 1 <= AdventureRun.cleared_count()
		draw_line(points[index], points[index + 1], CYAN if done and index + 1 < AdventureRun.cleared_count() else Color("3e426b"), 3)
	for index in points.size():
		var stage: Dictionary = AdventureRun.STAGES[index]
		var complete := index < AdventureRun.cleared_count()
		var current := index == AdventureRun.stage_index and AdventureRun.phase == "map"
		var accent := CYAN if current else (GOLD if complete else Color("596082"))
		var pulse := 0.5 + 0.5 * sin(_age * 4.0 + index) if current else 0.0
		var point := points[index]
		if current:
			draw_circle(point, 21.0 + pulse * 2.0, Color(CYAN, 0.12 + pulse * 0.09))
			draw_arc(point, 18.0 + pulse * 2.0, 0.0, TAU, 24, Color(CYAN, 0.7), 1.5, true)
		_plate(point.x - 10, point.y - 10, 20, 20, -4, Color(INK, 0.95))
		draw_rect(Rect2(point - Vector2(8, 8), Vector2(16, 16)), accent, true)
		draw_rect(Rect2(point - Vector2(5, 5), Vector2(10, 10)), GOLD if complete else Color(INK, 0.86), true)
		if complete:
			draw_polyline(PackedVector2Array([point + Vector2(-4, 0), point + Vector2(-1, 3), point + Vector2(5, -4)]), INK, 2)
		else:
			_text(str(index + 1), Vector2(point.x - 5, point.y + 4), 10, PAPER if current else MUTED)
		_text(String(stage.name), Vector2(point.x - 37, point.y + 35), 9, PAPER if current else (GOLD if complete else MUTED), 74, HORIZONTAL_ALIGNMENT_CENTER)
		_text(String(stage.enemy_name), Vector2(point.x - 37, point.y + 47), 8, accent, 74, HORIZONTAL_ALIGNMENT_CENTER)
	var next_stage: Dictionary = AdventureRun.current_stage()
	draw_rect(Rect2(208, 208, 402, 82), Color("171a38e8"))
	draw_rect(Rect2(208, 208, 3, 82), CYAN)
	_text(String(next_stage.subtitle), Vector2(222, 227), 9, CYAN)
	_text(String(next_stage.name), Vector2(222, 250), 20, PAPER)
	_text("对手  %s    /    AI %s" % [next_stage.enemy_name, DIFFICULTY[int(next_stage.difficulty)]], Vector2(397, 245), 10, GOLD)
	_text("奖励  %d 灵晶" % int(next_stage.shards), Vector2(512, 226), 9, PINK, 90, HORIZONTAL_ALIGNMENT_RIGHT)
	var hint_y := 266.0
	for line: String in _wrap(String(next_stage.hint), 33):
		_text(line, Vector2(222, hint_y), 8, Color("b4bedb"))
		hint_y += 12
	_draw_action_button(Rect2(246, 316, 158, 34), "迎战 %s  ▶" % next_stage.enemy_name, "battle", CYAN, true)
	_draw_action_button(Rect2(418, 319, 116, 28), "放弃并重选", "reset", PINK, false)
	_draw_action_button(Rect2(542, 319, 80, 28), "主菜单", "main", PINK, false)
	_text("胜利后保留生命并选择灵契", Vector2(18, 330), 9, MUTED)
	_text("伤害加成  +%d    开局能量  %d" % [AdventureRun.damage_bonus, AdventureRun.starting_energy()], Vector2(18, 347), 9, GOLD)


func _draw_hero_card(rect: Rect2) -> void:
	var hero: Dictionary = AdventureRun.hero()
	var accent := Color.from_string(String(hero.accent), PAPER)
	_plate(rect.position.x, rect.position.y, rect.size.x, rect.size.y, -5, Color(accent, 0.08))
	draw_rect(rect, Color(accent, 0.62), false, 1)
	draw_rect(Rect2(rect.position.x, rect.position.y, 3, rect.size.y), accent)
	_text("当前旅者", Vector2(31, 82), 9, MUTED)
	_text(String(hero.name), Vector2(31, 112), 27, PAPER)
	_text(String(hero.role), Vector2(31, 130), 10, accent)
	_text("生命", Vector2(31, 153), 9, MUTED)
	_text("%d / 100" % AdventureRun.health, Vector2(98, 153), 9, PAPER, 72, HORIZONTAL_ALIGNMENT_RIGHT)
	_bar(Rect2(31, 159, 138, 8), AdventureRun.health / 100.0, CYAN if AdventureRun.health > 35 else PINK)
	_text("开局能量", Vector2(31, 185), 9, MUTED)
	_text(str(AdventureRun.starting_energy()), Vector2(102, 185), 10, GOLD, 68, HORIZONTAL_ALIGNMENT_RIGHT)
	_bar(Rect2(31, 191, 138, 5), AdventureRun.starting_energy() / 100.0, GOLD)
	_text("已获得灵契", Vector2(31, 216), 9, MUTED)
	var rows: Array[String] = []
	if AdventureRun.damage_bonus > 0:
		rows.append("赤焰契  ×%d  伤害 +%d" % [AdventureRun.damage_bonus, AdventureRun.damage_bonus])
	if AdventureRun.energy_stacks > 0:
		rows.append("聚灵环  ×%d  能量 +%d" % [AdventureRun.energy_stacks, AdventureRun.energy_stacks * 25])
	if AdventureRun.heals_used > 0:
		rows.append("回春露  ×%d" % AdventureRun.heals_used)
	if rows.is_empty():
		rows.append("尚未签订，胜利后选择。")
	var row_y := 235.0
	for row: String in rows:
		_text(row, Vector2(31, row_y), 9, GOLD if not rows.is_empty() else MUTED)
		row_y += 16
	_text("通过 %d / %d" % [AdventureRun.cleared_count(), AdventureRun.STAGES.size()], Vector2(31, 290), 9, accent)


func _draw_reward() -> void:
	_draw_header("试炼通过", "TRIAL CLEAR   /   CHOOSE A BOON", "剩余生命  %d / 100" % AdventureRun.health)
	_text("选择一项灵契，继续走向下一处灵脉", Vector2(0, 78), 13, PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
	var options := AdventureRun.boon_options()
	for index in options.size():
		var id := options[index]
		var boon: Dictionary = AdventureRun.BOONS[id]
		var accent := Color.from_string(String(boon.color), PAPER)
		var rect := Rect2(42 + index * 190, 96, 176, 170)
		var hot := _hot("boon_%d" % index)
		var enabled := AdventureRun.boon_available(id)
		_plate(rect.position.x, rect.position.y, rect.size.x, rect.size.y, -6, Color("11152df2"))
		draw_rect(Rect2(rect.position.x, rect.position.y, rect.size.x - 6, 4), Color(accent, 1.0 if enabled else 0.3))
		var border := Color(accent, 1.0 if hot and enabled else (0.45 if enabled else 0.16))
		draw_rect(Rect2(rect.position, rect.size - Vector2(6, 0)), border, false, 2 if hot else 1)
		_text(String(boon.tag), Vector2(rect.position.x + 15, rect.position.y + 29), 9, Color(accent, 1.0 if enabled else 0.45))
		_text(String(boon.title), Vector2(rect.position.x + 15, rect.position.y + 65), 23, PAPER if enabled else Color("777b96"))
		draw_line(Vector2(rect.position.x + 15, rect.position.y + 80), Vector2(rect.position.x + 151, rect.position.y + 80), Color(accent, 0.3), 1)
		var y := rect.position.y + 103.0
		for line: String in _wrap(String(boon.description), 14):
			_text(line, Vector2(rect.position.x + 15, y), 10, Color("c7d0e7") if enabled else Color("72768e"))
			y += 15
		if not enabled:
			_text("已达上限", Vector2(rect.position.x + 15, rect.position.y + 157), 9, PINK)
		elif hot:
			_text("ENTER  选择  ▶", Vector2(rect.position.x + 15, rect.position.y + 157), 9, accent)
		else:
			_text("点击卡片选择", Vector2(rect.position.x + 15, rect.position.y + 157), 9, MUTED)
	_text("回春露即时生效；其余灵契存入本次旅程，战败或通关后结算。", Vector2(0, 303), 10, MUTED, 640, HORIZONTAL_ALIGNMENT_CENTER)
	_text("当前：生命 %d / 100  ·  伤害加成 +%d  ·  开局能量 %d" % [AdventureRun.health, AdventureRun.damage_bonus, AdventureRun.starting_energy()], Vector2(0, 329), 11, GOLD, 640, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_result(won: bool) -> void:
	var accent := CYAN if won else PINK
	_draw_header("霓虹灵潮  /  结算", "NEON SPIRIT TIDE   /   EXPEDITION REPORT", "历史最佳  %d / %d" % [AdventureRun.best_cleared, AdventureRun.STAGES.size()])
	draw_rect(Rect2(104, 70, 432, 260), Color("11152df2"))
	draw_rect(Rect2(104, 70, 432, 4), accent)
	draw_rect(Rect2(104, 70, 432, 260), Color(accent, 0.54), false, 1)
	_text("第一章 · 通关" if won else "试炼中止", Vector2(0, 123), 29, accent, 640, HORIZONTAL_ALIGNMENT_CENTER)
	_text("天穹终端已经平静，新的灵脉正在回应你。" if won else "稍作休整，下一次出发会走得更远。", Vector2(0, 150), 11, PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
	var hero: Dictionary = AdventureRun.hero()
	_text("%s  /  %s" % [hero.name, hero.role], Vector2(0, 178), 12, GOLD, 640, HORIZONTAL_ALIGNMENT_CENTER)
	var stats := AdventureRun.summary_lines()
	for index in stats.size():
		_text(stats[index], Vector2(0, 207 + index * 17), 11, PAPER if index < 2 else MUTED, 640, HORIZONTAL_ALIGNMENT_CENTER)
	_draw_action_button(Rect2(178, 275, 142, 40), "重新出发", "restart", CYAN, true)
	_draw_action_button(Rect2(336, 275, 126, 40), "返回主菜单", "main", PINK, false)
