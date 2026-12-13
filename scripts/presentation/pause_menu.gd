extends Control
## Pause overlay. Holds keyboard and gamepad focus while visible.

signal resume
signal restart
signal quit

const Hud = preload("res://scripts/presentation/duel_hud.gd")
const COLORS = Hud.COLORS
const INK = Hud.INK
const PAPER = Hud.PAPER
const ICON = preload("res://assets/arena/hitbox_2d.svg")
const ACTIONS := ["MOVE","JUMP","DASH","HIT","GUARD","SKILL","远攻"]
const PAD := [["←","→"],["A"],["B"],["X"],["LB"],["RB"],["Y"]]
var hud
var page := "main"
var _main: VBoxContainer
var _resume: Button
var _back: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_main = VBoxContainer.new()
	_main.add_theme_constant_override(&"separation", 6)
	add_child(_main)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 24)
	title.add_theme_color_override(&"font_color", PAPER)
	_main.add_child(title)
	_resume = _button("RESUME", resume.emit)
	_main.add_child(_resume)
	_main.add_child(_button("RESTART", restart.emit))
	_main.add_child(_button("CONTROLS", _show_controls))
	_main.add_child(_button("MAIN MENU", quit.emit))
	_main.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_back = _button("BACK", _show_main)
	_back.position = Vector2(245, 222)
	add_child(_back)


func open(target: String) -> void:
	page = target
	_main.visible = target == "main"
	_back.visible = target == "controls"
	visible = true
	queue_redraw()
	if target == "main":
		_resume.grab_focus()
	else:
		_back.grab_focus()


func close() -> void:
	visible = false


func _show_controls() -> void:
	open("controls")


func _show_main() -> void:
	open("main")


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(150, 28)
	button.add_theme_font_size_override(&"font_size", 13)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("182438")
	panel.border_color = Color("33465f")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(4)
	var hover := panel.duplicate() as StyleBoxFlat
	hover.bg_color = Color("293c52")
	hover.border_color = Color("8b9bb2")
	var focused := panel.duplicate() as StyleBoxFlat
	focused.border_color = Color("ffda91")
	focused.set_border_width_all(2)
	button.add_theme_stylebox_override(&"normal", panel)
	button.add_theme_stylebox_override(&"hover", hover)
	button.add_theme_stylebox_override(&"pressed", hover)
	button.add_theme_stylebox_override(&"focus", focused)
	button.pressed.connect(action)
	return button


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0a0a20b8"))
	if page == "controls":
		_draw_controls()


func _draw_controls() -> void:
	draw_rect(Rect2(73, 64, 494, 146), INK)
	for j in 7:
		_text(ACTIONS[j], 118 + j * 62, 84, 11, PAPER, 62)
	for i in 2:
		_text("P1" if i == 0 else "P2", 86, 105 + 22 * i, 11, COLORS[i])
		var keys: Array = hud.keys[i]
		for j in 7:
			var shown := [keys[j + 1]] if j else [keys[0], keys[1]]
			_keys(149 + j * 62, 92 + 22 * i, shown, COLORS[i])
	_text("PAD", 80, 149, 10, Color(PAPER, 0.8))
	for j in 7:
		_keys(149 + j * 62, 136, PAD[j], PAPER)
	var footer := "F1 BOXES    F2 FX %s    ESC / START  BACK" % ("LOW" if hud.reduced else "FULL")
	var width := ThemeDB.fallback_font.get_string_size(footer, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_texture(ICON, Vector2(320 - width * 0.5 - 20, 165))
	_text(footer, 0, 176, 11, PAPER, 640)
	_text("PAD 1 → P1    PAD 2 → P2", 0, 196, 10, Color(PAPER, 0.8), 640)


func _keys(cx: float, y: float, labels: Array, color: Color) -> void:
	var start := cx - 13.0 * (labels.size() - 1)
	for k in labels.size():
		var x := start + 26.0 * k
		_bar(x - 11, y, 22, 18, -3, Color("2a2943"))
		_bar(x - 14, y + 18, 22, 1, 0, Color(color, 0.6))
		_text(labels[k], x - 12, y + 14, 12, color, 24)


func _text(s: String, x: float, y: float, size_px: int, c: Color, span: int = -1) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_CENTER if span > 0 else HORIZONTAL_ALIGNMENT_LEFT, span, size_px, c)


func _bar(x: float, y: float, w: float, h: float, slant: float, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + w, y),
		Vector2(x + w + slant, y + h), Vector2(x + slant, y + h)]), c)
