extends Control

signal selection_changed(index: int)
signal mode_activated(index: int)

const INK := Color("171824")
const PAPER := Color("fff7e9")
const CYAN := Color("25d9d4")
const CYAN_BRIGHT := Color("8ffff8")
const CORAL := Color("ff765f")
const ITEM_GAP := 27.0
const MARKERS := [
	Color("25d9d4"),
	Color("8664dd"),
	Color("ff765f"),
	Color("30b8e8"),
	Color("ff9b43"),
	Color("25d9d4"),
	Color("e85c77"),
]

var modes: Array[Dictionary] = []
var selected_index: int = 0
var font: Font

var _focus_pulse: float = 0.0


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = TEXTURE_FILTER_NEAREST
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	set_process(true)


func set_modes(value: Array) -> void:
	modes.clear()
	for item: Variant in value:
		if item is Dictionary:
			modes.append((item as Dictionary).duplicate(true))
	selected_index = clampi(selected_index, 0, maxi(0, modes.size() - 1))
	queue_redraw()


func select_index(index: int, notify: bool = true) -> void:
	if modes.is_empty():
		return
	var next_index := posmod(index, modes.size())
	if next_index == selected_index:
		return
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
	var center_x := size.x * 0.5
	var pulse := 0.5 + 0.5 * sin(_focus_pulse * 2.2)
	for index in range(modes.size()):
		var mode: Dictionary = modes[index]
		var title := String(mode.get("title", ""))
		var selected := index == selected_index
		var center_y := 16.0 + float(index) * ITEM_GAP
		var marker: Color = MARKERS[index % MARKERS.size()]
		var caption_width := size.x - 10.0 if selected else size.x - 24.0
		var half_width := caption_width * 0.5
		var half_height := 13.5 if selected else 10.5
		var skew := 4.0 if selected else 3.0
		var left := center_x - half_width
		var right := center_x + half_width
		var box := PackedVector2Array([
			Vector2(left + skew, center_y - half_height),
			Vector2(right, center_y - half_height),
			Vector2(right - skew, center_y + half_height),
			Vector2(left, center_y + half_height),
		])

		if selected:
			var shadow_shift := Vector2(3.0, 2.0 + pulse * 0.5)
			draw_colored_polygon(_translated(box, shadow_shift), CORAL)
			draw_colored_polygon(box, CYAN_BRIGHT if has_focus() else CYAN)
			draw_polyline(_closed(box), INK, 2.0, true)
			_draw_selected_burst(Vector2(center_x, center_y), half_width, pulse)
			draw_circle(Vector2(left + 17.0, center_y), 3.2, INK)
			_draw_centered_text(active_font, title, Vector2(center_x + 3.0, center_y + 6.8), 20, INK)
			_draw_centered_text(active_font, "%02d" % (index + 1), Vector2(right - 15.0, center_y + 2.8), 6, Color(INK, 0.70))
			continue

		draw_colored_polygon(_translated(box, Vector2(1.5, 1.5)), Color(INK, 0.20))
		draw_colored_polygon(box, Color("202331"))
		draw_polyline(_closed(box), Color(PAPER, 0.82), 1.0, true)
		draw_line(
			Vector2(right - 21.0, center_y - half_height + 1.0),
			Vector2(right - 3.0, center_y - half_height + 1.0),
			Color(marker, 0.92),
			2.0
		)
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(left + 8.0, center_y - 3.0),
				Vector2(left + 13.0, center_y),
				Vector2(left + 8.0, center_y + 3.0),
				Vector2(left + 3.0, center_y),
			]),
			marker
		)
		_draw_centered_text(active_font, title, Vector2(center_x + 3.0, center_y + 4.6), 13, PAPER)
		_draw_centered_text(active_font, "%02d" % (index + 1), Vector2(right - 15.0, center_y + 2.4), 6, Color(CYAN, 0.72))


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
	var index := roundi((local_y - 16.0) / ITEM_GAP)
	return clampi(index, 0, modes.size() - 1)


func _draw_selected_burst(center: Vector2, half_width: float, pulse: float) -> void:
	var drift := 1.0 + pulse * 2.0
	draw_colored_polygon(
		PackedVector2Array([
			center + Vector2(-half_width - 13.0 - drift, -12),
			center + Vector2(-half_width - 1.0, -8),
			center + Vector2(-half_width - 7.0 - drift, -2),
		]),
		INK
	)
	draw_colored_polygon(
		PackedVector2Array([
			center + Vector2(half_width + 3.0, 4),
			center + Vector2(half_width + 15.0 + drift, 1),
			center + Vector2(half_width + 9.0 + drift, 10),
		]),
		INK
	)
	draw_line(
		center + Vector2(-half_width - 3.0, 14),
		center + Vector2(-half_width - 18.0 - drift, 17),
		CORAL,
		2.0
	)
	draw_line(
		center + Vector2(half_width - 12.0, -16),
		center + Vector2(half_width + 8.0 + drift, -18),
		Color(INK, 0.82),
		1.5
	)


func _translated(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point + offset)
	return result


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array(points)
	result.append(points[0])
	return result
