extends Button

var button_kind: String = "fight"
var accent: Color = Color("25d9d4")
var heading_font: Font
var body_font: Font
var title_label: Label
var map_name_label: Label
var map_thumbnail: TextureRect

var _pulse_amount: float = 0.0
var _pulse_tween: Tween
var _scale_tween: Tween
var _base_scale:=1.

func compact(on:bool):
	_base_scale=(.65 if button_kind=="fight" else .79) if on else 1.
	if _scale_tween and _scale_tween.is_valid():_scale_tween.kill()
	scale=Vector2.ONE*_base_scale


var pulse_amount: float:
	get:
		return _pulse_amount
	set(value):
		_pulse_amount = clampf(value, 0.0, 1.0)
		queue_redraw()


func configure(kind: String, player_accent: Color, heading: Font, body: Font) -> void:
	button_kind = kind
	accent = player_accent
	heading_font = heading
	body_font = body
	name = {"fight": "FightButton", "map": "MapButton", "back": "BackButton"}.get(kind, "ActionButton")
	accessibility_name = {"fight": ("开始训练" if GameInput.training else "开始对决"), "map": "地图选择，切换地图", "back": "返回主菜单"}.get(kind, "")
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for style_name: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed", &"disabled"]:
		add_theme_stylebox_override(style_name, StyleBoxEmpty.new())

	title_label = Label.new()
	title_label.name = "Title"
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_theme_font_override(&"font", heading if kind != "back" else body)
	title_label.add_theme_color_override(&"font_color", Color("fff8ee"))
	title_label.add_theme_color_override(&"font_shadow_color", Color(0.08, 0.025, 0.055, 0.82))
	title_label.add_theme_constant_override(&"shadow_offset_x", 1)
	title_label.add_theme_constant_override(&"shadow_offset_y", 2)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(title_label)
	match kind:
		"fight":
			custom_minimum_size = Vector2(232, 38)
			size = custom_minimum_size
			title_label.text = ("开始训练" if GameInput.training else "开始对决")
			title_label.add_theme_font_size_override(&"font_size", 21)
			title_label.position = Vector2(22, 1)
			title_label.size = Vector2(194, 36)
			title_label.add_theme_color_override(&"font_outline_color", Color(0.20, 0.025, 0.055, 0.84))
			title_label.add_theme_constant_override(&"outline_size", 2)
		"map":
			custom_minimum_size = Vector2(208, 38)
			size = custom_minimum_size
			title_label.text = "地图选择  ▶"
			title_label.add_theme_font_size_override(&"font_size", 11 if MobileDisplay.uses_touch() else 9)
			title_label.position = Vector2(36, 3)
			title_label.size = Vector2(90, 14)
			title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			map_name_label = Label.new()
			map_name_label.name = "CurrentMapName"
			map_name_label.text = GameInput.map_name()
			map_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			map_name_label.add_theme_font_override(&"font", heading)
			map_name_label.add_theme_font_size_override(&"font_size", 12 if MobileDisplay.uses_touch() else 10)
			map_name_label.add_theme_color_override(&"font_color", Color("8ffff8"))
			map_name_label.position = Vector2(36, 17)
			map_name_label.size = Vector2(88, 16)
			map_name_label.clip_text = true
			add_child(map_name_label)
			map_thumbnail = TextureRect.new()
			map_thumbnail.name = "MapThumbnail"
			map_thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			map_thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			map_thumbnail.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			map_thumbnail.position = Vector2(132, 5)
			map_thumbnail.size = Vector2(68, 28)
			map_thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(map_thumbnail)
		"back":
			custom_minimum_size = Vector2(66, 25)
			size = custom_minimum_size
			title_label.text = "‹ 返回"
			title_label.add_theme_font_size_override(&"font_size", 12 if MobileDisplay.uses_touch() else 10)
			title_label.position = Vector2(2, 0)
			title_label.size = Vector2(60, 24)


func _ready() -> void:
	pivot_offset = size * 0.5
	resized.connect(_refresh_pivot)
	for signal_name: StringName in [&"mouse_entered", &"mouse_exited", &"focus_entered", &"focus_exited", &"button_down", &"button_up"]:
		connect(signal_name, _on_visual_state_changed)


func _refresh_pivot() -> void:
	pivot_offset = size * 0.5
	queue_redraw()


func _on_visual_state_changed() -> void:
	queue_redraw()
	if button_kind == "fight":
		_animate_scale(1.025 if is_hovered() or has_focus() or button_pressed else 1.0)


func _animate_scale(target: float) -> void:
	if _scale_tween != null:
		_scale_tween.kill()
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", Vector2.ONE * target * _base_scale, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_map(map_name: String, texture: Texture2D, animate: bool = true) -> void:
	if map_name_label != null:
		map_name_label.text = map_name
	if map_thumbnail != null:
		map_thumbnail.texture = texture
	if _pulse_tween != null:
		_pulse_tween.kill()
	if not animate:
		pulse_amount = 0.0
		return
	pulse_amount = 1.0
	_pulse_tween = create_tween()
	_pulse_tween.tween_property(self, "pulse_amount", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var slant := 8.0 if button_kind != "back" else 4.0
	var points := PackedVector2Array([
		Vector2(slant, 0), Vector2(w, 0), Vector2(w - slant, h), Vector2(0, h),
	])
	var hot := not disabled and (is_hovered() or has_focus() or button_pressed)
	var shadow := _translated(points, Vector2(2.5, 3.0))
	draw_colored_polygon(shadow, Color(0.01, 0.02, 0.055, 0.78))
	match button_kind:
		"fight":
			if disabled:
				draw_colored_polygon(points,Color("27374d"))
				draw_polyline(_closed(points),Color("7494ac"),1.15,true)
				draw_line(Vector2(16,4),Vector2(w-20,4),Color("466178"),1)
				return
			draw_colored_polygon(_translated(points, Vector2(-3, 1)), Color("25d9d4"))
			draw_colored_polygon(points, Color("7b1e3a"))
			var inner := PackedVector2Array([
				Vector2(slant + 2.5, 2.5), Vector2(w - 2.5, 2.5),
				Vector2(w - slant - 2.5, h - 2.5), Vector2(2.5, h - 2.5),
			])
			draw_colored_polygon(inner, Color("ff7180") if hot else Color("dd4058"))
			draw_line(Vector2(slant + 12, 4), Vector2(w - 24, 4), Color("ffd0bd"), 1.1, true)
			draw_polyline(_closed(points), Color("ffd5c4"), 1.2, true)
			_draw_fight_icon(Vector2(30, h * 0.5))
			if _pulse_amount > 0.0:
				draw_polyline(_closed(points), Color(1, 1, 1, _pulse_amount), 2.2, true)
		"map":
			var border := Color("8ffff8") if hot or _pulse_amount > 0.0 else Color("25d9d4")
			draw_colored_polygon(points, Color("071a2d"))
			var inner := PackedVector2Array([
				Vector2(slant + 2, 2), Vector2(w - 2, 2),
				Vector2(w - slant - 2, h - 2), Vector2(2, h - 2),
			])
			draw_colored_polygon(inner, Color("0c263d") if hot else Color("0a2036"))
			draw_polyline(_closed(points), border, 1.5, true)
			if _pulse_amount > 0.0:
				draw_polyline(_closed(_translated(points, Vector2(-2, 0))), Color("25d9d4", _pulse_amount * 0.72), 2.4, true)
			_draw_map_icon(Vector2(20, h * 0.5))
			var frame_rect := Rect2(131, 4, 70, 30)
			draw_rect(frame_rect, border, false, 1.1)
			draw_line(Vector2(11, 30), Vector2(120, 30), Color(border, 0.34), 0.8, true)
		"back":
			draw_colored_polygon(_translated(points, Vector2(-2, 0)), Color("25d9d4", 0.76))
			draw_colored_polygon(points, Color("0a1c30"))
			draw_polyline(_closed(points), Color("8ffff8") if hot else Color("25d9d4"), 1.3, true)


func _draw_fight_icon(center: Vector2) -> void:
	var line_color := Color("fff4df")
	draw_line(center + Vector2(-7, -8), center + Vector2(7, 9), Color("3a1222"), 4.0, true)
	draw_line(center + Vector2(7, -8), center + Vector2(-7, 9), Color("3a1222"), 4.0, true)
	draw_line(center + Vector2(-7, -8), center + Vector2(7, 9), line_color, 1.8, true)
	draw_line(center + Vector2(7, -8), center + Vector2(-7, 9), line_color, 1.8, true)
	draw_line(center + Vector2(-8, 4), center + Vector2(-4, 8), line_color, 1.7, true)
	draw_line(center + Vector2(8, 4), center + Vector2(4, 8), line_color, 1.7, true)


func _draw_map_icon(center: Vector2) -> void:
	var color := Color("eef7ff")
	draw_arc(center + Vector2(0, -2), 5.2, PI * 0.84, PI * 2.16, 14, color, 1.5, true)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-4.2, 0), center + Vector2(4.2, 0), center + Vector2(0, 8),
	]), color)
	draw_circle(center + Vector2(0, -2), 1.7, Color("0a2036"))


func _translated(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point + offset)
	return result


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array(points)
	result.append(points[0])
	return result
