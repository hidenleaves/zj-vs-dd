extends Control

signal start_requested
signal restart_requested
signal menu_requested

const HUD = preload("res://scripts/presentation/duel_hud.gd")
const PAPER := Color("fff5df")
const MUTED := Color("9eb2c9")
const GOLD := Color("ffd36e")
const CYAN := Color("54f5de")
const ORANGE := Color("ff955e")
const INK := Color("0b1124")
const PANEL := Color("0d1528f4")
const BORDER := Color("455b7a")
const SUCCESS := Color("78e7ac")

var view: Dictionary = {}
var start_button: Button
var restart_button: Button
var menu_button: Button
var _last_phase := ""


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	start_button = _make_button("开始训练   /   ENTER", Rect2(205, 278, 230, 38))
	start_button.pressed.connect(func(): start_requested.emit())
	restart_button = _make_button("再来一局   /   R", Rect2(154, 222, 152, 38))
	restart_button.pressed.connect(func(): restart_requested.emit())
	menu_button = _make_button("返回主菜单   /   ESC", Rect2(334, 222, 152, 38))
	menu_button.pressed.connect(func(): menu_requested.emit())
	sync({"phase": "welcome"})


func _make_button(title: String, rect: Rect2) -> Button:
	var button := Button.new()
	button.text = title
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_focus_color", INK)
	var normal := _style(GOLD, Color("b97945"))
	var hover := _style(Color("ffe6a5"), PAPER)
	var pressed := _style(Color("e8aa55"), GOLD)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	add_child(button)
	return button


func _style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(2)
	return style


func sync(data: Dictionary) -> void:
	view = data
	var current_phase := String(view.get("phase", "welcome"))
	start_button.visible = current_phase == "welcome"
	restart_button.visible = current_phase == "practice_over"
	menu_button.visible = current_phase == "practice_over"
	if current_phase != _last_phase:
		_last_phase = current_phase
		if current_phase == "welcome":
			start_button.grab_focus.call_deferred()
		elif current_phase == "practice_over":
			restart_button.grab_focus.call_deferred()
	queue_redraw()


func _text(value: String, x: float, y: float, px: int, color: Color = PAPER, width: int = 0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), value, align, width, px, color)


func _box(rect: Rect2, fill: Color, border: Color = Color.TRANSPARENT, width: int = 1) -> void:
	draw_rect(rect, fill)
	if border.a > 0.0:
		draw_rect(rect, border, false, width)


func _draw() -> void:
	match String(view.get("phase", "welcome")):
		"welcome":
			_draw_welcome()
		"lesson", "success":
			_draw_lesson()
		"practice", "practice_over":
			_draw_practice()


func _draw_welcome() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("080d1df0"))
	_box(Rect2(48, 24, 544, 316), Color("0e1730f7"), BORDER, 1)
	draw_rect(Rect2(48, 24, 544, 3), CYAN)
	draw_rect(Rect2(580, 24, 12, 3), ORANGE)
	_text("新 手 教 程", 0, 65, 30, PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
	_text("契灵使 · 玄铃", 0, 91, 17, CYAN, 640, HORIZONTAL_ALIGNMENT_CENTER)
	_box(Rect2(82, 108, 108, 102), Color("17233f"), GOLD, 2)
	draw_texture_rect_region(HUD.HERO_PORTRAITS[0], Rect2(86, 111, 100, 96), Rect2(130, 31, 76, 72))
	_text("8 节互动课", 0, 232, 12, GOLD, 272, HORIZONTAL_ALIGNMENT_CENTER)
	_text("1 场人机练手", 0, 250, 11, MUTED, 272, HORIZONTAL_ALIGNMENT_CENTER)
	var roadmap := [
		"01   基础移动：走位、跳跃、冲刺",
		"02   四段普攻：直拳 → 上勾拳 → 击飞 → 追踢",
		"03   独立远攻、灵狼召唤与满能量焚息",
		"04   最后和简单人机实战一局",
	]
	for index in roadmap.size():
		_text(roadmap[index], 208, 125 + index * 27, 13, PAPER if index < 3 else GOLD)
	_text("全程使用你当前设置的 P1 键位，按 Esc 可随时返回主菜单。", 0, 266, 11, MUTED, 640, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_header(lesson_mode: bool) -> void:
	_box(Rect2(0, 0, 640, 54), Color("0a1024f4"))
	draw_rect(Rect2(0, 53, 640, 1), Color("6f6b8f"))
	draw_rect(Rect2(18, 53, 118, 2), CYAN)
	draw_rect(Rect2(504, 53, 118, 2), ORANGE)
	_text("TUTORIAL  /  玄铃", 18, 22, 10, GOLD)
	_text("新手训练" if lesson_mode else "简单人机 · 实战练手", 18, 43, 16, PAPER)
	var health := int(view.get("health", 100))
	var energy := int(view.get("energy", 50))
	_text("HP %3d   ENERGY %3d" % [health, energy], 238, 35, 12, CYAN if energy >= 50 else MUTED, 150, HORIZONTAL_ALIGNMENT_CENTER)
	if lesson_mode:
		var current := int(view.get("stage_index", 0))
		var total := int(view.get("total", 8))
		_text("%02d / %02d" % [current + 1, total], 502, 22, 11, GOLD, 120, HORIZONTAL_ALIGNMENT_CENTER)
		var start_x := 536.0 - (total * 11.0) * 0.5
		for index in total:
			var color := CYAN if index < current else (GOLD if index == current else Color("34415f"))
			draw_rect(Rect2(start_x + index * 11, 32, 7, 5), color)
		if bool(view.get("success", false)):
			draw_rect(Rect2(488, 36, 124, 2), SUCCESS)
	else:
		_text("玄铃  VS  ZJ 陪练", 486, 35, 12, ORANGE, 136, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_lesson() -> void:
	_draw_header(true)
	_box(Rect2(404, 62, 224, 246), PANEL, BORDER, 1)
	draw_rect(Rect2(404, 62, 3, 246), CYAN)
	var lesson: Dictionary = view.get("lesson", {})
	_text("LESSON %02d  ·  %s" % [int(view.get("stage_index", 0)) + 1, String(lesson.get("tag", ""))], 416, 82, 10, GOLD)
	_text(String(lesson.get("title", "")), 416, 105, 18, PAPER)
	var completed := bool(view.get("success", false))
	var key_rect := Rect2(416, 115, 200, 33)
	_box(key_rect, Color("12322f") if completed else Color("17233f"), SUCCESS if completed else Color("5e7897"), 1)
	_text("✓  本项完成  ·  正在进入下一课" if completed else String(lesson.get("key_hint", "")), 420, 137, 13, SUCCESS if completed else GOLD, 192, HORIZONTAL_ALIGNMENT_CENTER)
	var lines: Array = lesson.get("lines", [])
	for index in lines.size():
		_text(String(lines[index]), 416, 166 + index * 16, 11, PAPER if index == 0 else Color("d7dfeb"))
	var goal_header := 166 + lines.size() * 16 + 6
	_text("本课目标", 416, goal_header, 10, GOLD)
	var goals: Array = view.get("goals", [])
	for index in goals.size():
		var goal: Dictionary = goals[index]
		var y := goal_header + 18 + index * 16
		var done := bool(goal.get("done", false))
		_box(Rect2(416, y - 10, 10, 10), SUCCESS if done else Color("17233f"), SUCCESS if done else Color("667a98"), 1)
		if done:
			draw_line(Vector2(418, y - 5), Vector2(420, y - 2), INK, 2)
			draw_line(Vector2(420, y - 2), Vector2(424, y - 8), INK, 2)
		_text(String(goal.get("text", "")), 433, y, 11, SUCCESS if done else Color("b7c6d9"))
	_box(Rect2(0, 312, 640, 48), Color("0a1024f4"))
	draw_rect(Rect2(0, 312, 640, 1), Color("6f6b8f"))
	_text("使用自己的 P1 键位   ·   目标完成后自动进入下一课", 0, 332, 11, MUTED, 640, HORIZONTAL_ALIGNMENT_CENTER)
	_text("R  重练本课        Esc  返回主菜单", 0, 351, 11, GOLD, 640, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_practice() -> void:
	_draw_header(false)
	if String(view.get("phase", "practice")) == "practice":
		_box(Rect2(14, 64, 250, 49), Color("0d1528e8"), Color("52677f"), 1)
		draw_rect(Rect2(14, 64, 3, 49), GOLD)
		_text("自由练手", 27, 83, 13, GOLD)
		_text("用四段连招、远攻、灵狼和焚息试试看。", 27, 102, 11, PAPER)
	_box(Rect2(0, 312, 640, 48), Color("0a1024f4"))
	draw_rect(Rect2(0, 312, 640, 1), Color("6f6b8f"))
	_text(String(view.get("legend", "")), 0, 331, 10, Color("d7dfeb"), 640, HORIZONTAL_ALIGNMENT_CENTER)
	_text("R  重开练习        Esc  返回主菜单", 0, 350, 11, GOLD, 640, HORIZONTAL_ALIGNMENT_CENTER)
	if String(view.get("phase", "practice")) == "practice_over":
		draw_rect(Rect2(0, 0, 640, 360), Color("060a16b8"))
		_box(Rect2(140, 92, 360, 184), Color("0e1730fa"), GOLD, 2)
		draw_rect(Rect2(140, 92, 360, 3), CYAN)
		draw_rect(Rect2(488, 92, 12, 3), ORANGE)
		var result := String(view.get("practice_result", ""))
		var title := "练习完成 · 你赢了！" if result == "P1 WINS" else ("陪练获胜 · 再来一次" if result == "P2 WINS" else "平局 · 再来一局")
		_text("PRACTICE  /  RESULT", 0, 121, 10, GOLD, 640, HORIZONTAL_ALIGNMENT_CENTER)
		_text(title, 0, 154, 24, PAPER, 640, HORIZONTAL_ALIGNMENT_CENTER)
		_text("试着把四段连招和满能量焚息接进下一局。", 0, 183, 12, MUTED, 640, HORIZONTAL_ALIGNMENT_CENTER)
		_text("玄铃   VS   ZJ 陪练", 0, 206, 11, ORANGE, 640, HORIZONTAL_ALIGNMENT_CENTER)
