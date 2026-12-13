extends Control

signal selection_changed(index: int)
signal mode_activated(index: int)

const INK := Color("f4eee2")
const MUTED := Color("97a7b7")
const GOLD := Color("e8b86d")
const GOLD_SOFT := Color("9d7042")
const ITEM_GAP := 43.0

var modes: Array[Dictionary] = []
var selected_index: int = 0
var font: Font

var _visual_index: float = 0.0
var _visual_target: float = 0.0
var _focus_pulse: float = 0.0
var _blur_offsets := PackedVector2Array([
	Vector2(-3, 0),
	Vector2(3, 0),
	Vector2(0, -2),
	Vector2(0, 2),
	Vector2(-2, -1),
	Vector2(2, 1),
	Vector2(-1, 2),
	Vector2(1, -2),
])


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	set_process(true)


func set_modes(value: Array) -> void:
	modes.clear()
	for item: Variant in value:
		if item is Dictionary:
			modes.append((item as Dictionary).duplicate(true))
	selected_index = clampi(selected_index, 0, maxi(0, modes.size() - 1))
	_visual_index = float(selected_index)
	_visual_target = _visual_index
	queue_redraw()


func select_index(index: int, notify: bool = true) -> void:
	if modes.is_empty():
		return
	var next_index := posmod(index, modes.size())
	if next_index == selected_index:
		return
	var delta := next_index - selected_index
	if delta > modes.size() / 2:
		delta -= modes.size()
	elif delta < -modes.size() / 2:
		delta += modes.size()
	_visual_target += float(delta)
	selected_index = next_index
	if notify:
		selection_changed.emit(selected_index)
	queue_redraw()


func select_relative(direction: int) -> void:
	select_index(selected_index + direction)


func activate_selected() -> void:
	if not modes.is_empty():
		mode_activated.emit(selected_index)


func _process(delta: float) -> void:
	_visual_index = lerpf(_visual_index, _visual_target, minf(1.0, delta * 12.0))
	_focus_pulse += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_up"):
		select_relative(-1)
		accept_event()
		return
	if event.is_action_pressed(&"ui_down"):
		select_relative(1)
		accept_event()
		return
	if event.is_action_pressed(&"ui_accept"):
		activate_selected()
		accept_event()
		return

	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_relative(-1)
			accept_event()
			return
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_relative(1)
			accept_event()
			return
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			var clicked := _mode_at_local_y(mouse_event.position.y)
			if clicked == selected_index:
				activate_selected()
			else:
				select_index(clicked)
			accept_event()


func _draw() -> void:
	if modes.is_empty():
		return

	var active_font: Font = font if font != null else ThemeDB.fallback_font
	var center := Vector2(size.x * 0.5, size.y * 0.5 + 7.0)
	var pulse := 0.5 + 0.5 * sin(_focus_pulse * 2.2)

	_draw_centered_text(
		active_font,
		"MODE SELECT  /  选择模式",
		Vector2(center.x, 15.0),
		9,
		Color(0.58, 0.67, 0.74, 0.78)
	)

	for index in range(modes.size()):
		var relative := _wrapped_relative(float(index) - _visual_index)
		var distance := absf(relative)
		if distance > 2.45:
			continue

		var mode: Dictionary = modes[index]
		var title := String(mode.get("title", ""))
		var weight := clampf(1.0 - distance / 2.45, 0.0, 1.0)
		var font_size := int(round(lerpf(14.0, 31.0, pow(weight, 1.22))))
		var y := center.y + relative * ITEM_GAP
		var blur_amount := clampf((distance - 0.12) / 1.75, 0.0, 1.0)
		var fade := clampf(1.0 - pow(distance / 2.55, 1.2), 0.08, 1.0)
		var title_color := INK if distance < 0.5 else MUTED

		if blur_amount > 0.01:
			for blur_index in range(_blur_offsets.size()):
				var blur_color := Color(
					title_color.r,
					title_color.g,
					title_color.b,
					(0.055 + 0.025 * (1.0 - float(blur_index) / 8.0)) * fade * blur_amount
				)
				_draw_centered_text(
					active_font,
					title,
					Vector2(center.x, y) + _blur_offsets[blur_index] * (0.7 + blur_amount * 1.3),
					font_size,
					blur_color
				)

		_draw_centered_text(
			active_font,
			title,
			Vector2(center.x, y + 1.0),
			font_size,
			Color(0.0, 0.0, 0.0, 0.38 * fade)
		)
		_draw_centered_text(
			active_font,
			title,
			Vector2(center.x, y),
			font_size,
			_with_alpha(title_color, title_color.a * fade)
		)

		if index == selected_index:
			var half_width := clampf(
				active_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.66,
				92.0,
				164.0
			)
			var line_alpha := 0.42 + pulse * 0.16
			draw_line(
				Vector2(center.x - half_width, y + 22.0),
				Vector2(center.x - 20.0, y + 22.0),
				Color(GOLD.r, GOLD.g, GOLD.b, line_alpha),
				1.0
			)
			draw_line(
				Vector2(center.x + 20.0, y + 22.0),
				Vector2(center.x + half_width, y + 22.0),
				Color(GOLD.r, GOLD.g, GOLD.b, line_alpha),
				1.0
			)
			draw_circle(Vector2(center.x - half_width - 7.0, y + 22.0), 2.0, GOLD)
			draw_circle(Vector2(center.x + half_width + 7.0, y + 22.0), 2.0, GOLD)

	if has_focus():
		var top := center.y - 26.0
		var bottom := center.y + 30.0
		var left := 7.0
		var right := size.x - 7.0
		var focus_color := Color(GOLD.r, GOLD.g, GOLD.b, 0.14 + pulse * 0.08)
		draw_line(Vector2(left, top + 8.0), Vector2(left, bottom - 8.0), focus_color, 1.0)
		draw_line(Vector2(right, top + 8.0), Vector2(right, bottom - 8.0), focus_color, 1.0)
		draw_line(Vector2(left, top), Vector2(left + 12.0, top), focus_color, 1.0)
		draw_line(Vector2(right - 12.0, bottom), Vector2(right, bottom), focus_color, 1.0)


func _draw_centered_text(
	active_font: Font,
	text: String,
	center: Vector2,
	font_size: int,
	color: Color
) -> void:
	var text_size := active_font.get_string_size(
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size
	)
	draw_string(
		active_font,
		Vector2(center.x - text_size.x * 0.5, center.y),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		color
	)


func _mode_at_local_y(local_y: float) -> int:
	var center_y := size.y * 0.5 + 7.0
	var offset := roundi((local_y - center_y) / ITEM_GAP)
	return posmod(selected_index + offset, modes.size())


func _wrapped_relative(value: float) -> float:
	var count := float(modes.size())
	return fposmod(value + count * 0.5, count) - count * 0.5


func _with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, alpha)
