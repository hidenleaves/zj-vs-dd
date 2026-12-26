extends Button
const Palette = preload("res://scripts/presentation/manga.gd")

const LockPaint = preload("res://scripts/select/select_lock_paint.gd")

const BASE_SIZE := Vector2(65, 42)
const SLANT := 4.0

var player_index: int = 0
var character_id: int = 0
var accent: Color = Color.WHITE
var active: bool = false
var avatar: TextureRect
var name_label: Label
var tag_label: Label
var _owner_tag:=""
var rank:=""

var _flash_amount: float = 0.0
var _scale_tween: Tween
var _flash_tween: Tween

var flash_amount: float:
	get:
		return _flash_amount
	set(value):
		_flash_amount = clampf(value, 0.0, 1.0)
		if avatar:
			avatar.queue_redraw()


func configure(
	side: int,
	id: int,
	display_name: String,
	texture: Texture2D,
	region: Rect2,
	player_accent: Color,
	font: Font
) -> void:
	player_index = side
	character_id = id
	accent = player_accent
	name = "P%dSlot%d" % [side + 1, id + 1]
	accessibility_name = "%s · %s" % ["P1" if side == 0 else ("陪练" if GameInput.training else "CPU" if GameInput.solo else "P2"), display_name]
	# Capture identity on press even if scrolling moves the button before release.
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	custom_minimum_size = BASE_SIZE
	size = BASE_SIZE
	for style_name: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed", &"disabled"]:
		add_theme_stylebox_override(style_name, StyleBoxEmpty.new())

	var crop := AtlasTexture.new()
	crop.atlas = texture
	crop.region = region
	avatar = TextureRect.new()
	avatar.name = "Avatar"
	avatar.texture = crop
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_SCALE
	avatar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# ZJ's source faces left while the other six supplied portraits face right.
	avatar.flip_h = id in [0,9]
	avatar.position = Vector2(5, 2)
	avatar.size = Vector2(BASE_SIZE.x - 10.0, 27)
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.draw.connect(_draw_lock)
	add_child(avatar)

	name_label = Label.new()
	name_label.name = "Name"
	name_label.text = display_name
	name_label.position = Vector2(2, 26)
	name_label.size = Vector2(BASE_SIZE.x - 4.0, 13)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.add_theme_font_override(&"font", font)
	name_label.add_theme_constant_override(&"line_spacing", 0)
	name_label.add_theme_font_size_override(&"font_size", 9)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_label)

	tag_label = Label.new()
	tag_label.name = "PlayerTag"
	tag_label.text = "P1" if side == 0 else ("陪练" if GameInput.training else "CPU" if GameInput.solo else "P2")
	_owner_tag=tag_label.text
	tag_label.clip_text = true
	tag_label.position = Vector2(2, 2)
	tag_label.size = Vector2(16 if tag_label.text.length()<3 else 19, 10)
	tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag_label.add_theme_font_override(&"font",preload("res://scripts/presentation/manga.gd").face(780))
	tag_label.add_theme_font_size_override(&"font_size", 7)
	tag_label.add_theme_color_override(&"font_color", Color("071426"))
	var tag_style := StyleBoxFlat.new()
	tag_style.bg_color = accent
	tag_style.border_color = Color("071426")
	tag_style.set_border_width_all(1)
	tag_style.content_margin_left = 0
	tag_style.content_margin_right = 0
	tag_style.content_margin_top = 0
	tag_style.content_margin_bottom = 0
	tag_label.add_theme_stylebox_override(&"normal", tag_style)
	tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_label.visible = false
	add_child(tag_label)
	_apply_text_colors()


func _ready() -> void:
	offset_transform_enabled = true
	pivot_offset = size * 0.5
	resized.connect(_refresh_pivot)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _refresh_pivot() -> void:
	pivot_offset = size * 0.5
	queue_redraw()


func set_rank(value:String,online:bool) -> void:
	var title:=value if value!="" else "P%d"%(player_index+1) if online else _owner_tag
	if rank==value and title==tag_label.text:return
	rank=value
	tag_label.text=title
	tag_label.size.x=20 if rank!="" or title.length()>=3 else 16
	tag_label.visible=active or not rank.is_empty()


func set_active(value: bool, animate: bool = true) -> void:
	if active == value and animate:
		return
	active = value
	tag_label.visible = active or not rank.is_empty()
	_apply_text_colors()
	queue_redraw()
	if not animate:
		offset_transform_scale = Vector2.ONE * (1.06 if active else 1.0)
		return
	if _scale_tween != null:
		_scale_tween.kill()
	_scale_tween = create_tween()
	_scale_tween.tween_property(
		self,
		"offset_transform_scale",
		Vector2.ONE * (1.06 if active else 1.0),
		0.12
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func play_flash() -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	flash_amount = 1.0
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "flash_amount", 0.0, 0.22).set_trans(Tween.TRANS_LINEAR)


func _apply_text_colors() -> void:
	name_label.add_theme_color_override(&"font_color", Palette.INK if active else Palette.PAPER)
	name_label.add_theme_color_override(&"font_shadow_color", Color(0.02, 0.04, 0.08, 0.0 if active else 0.88))
	name_label.add_theme_constant_override(&"shadow_offset_x", 1)
	name_label.add_theme_constant_override(&"shadow_offset_y", 1)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var points := PackedVector2Array([
		Vector2(SLANT, 0), Vector2(w, 0), Vector2(w - SLANT, h), Vector2(0, h),
	])
	var shadow := PackedVector2Array([
		Vector2(SLANT + 2, 2), Vector2(w + 2, 2), Vector2(w - SLANT + 2, h + 2), Vector2(2, h + 2),
	])
	draw_colored_polygon(shadow, Color(0.01, 0.025, 0.06, 0.72))
	draw_colored_polygon(points, accent.darkened(0.66) if active else Palette.NAVY)
	var strip := PackedVector2Array([
		Vector2(2, h - 13), Vector2(w - 2, h - 13), Vector2(w - SLANT, h), Vector2(0, h),
	])
	draw_colored_polygon(strip, accent if active else Color(0.025, 0.055, 0.095, 0.96))
	var border := Palette.PAPER if active else Color(accent, 0.50 if is_hovered() or has_focus() else 0.30)
	draw_polyline(_closed(points), border, 2.0 if active else 1.1, true)
	if active:
		draw_polyline(_closed(_inset(points, 1.3)), Color(accent, 0.74), 0.8, true)
	if is_hovered() or has_focus():
		draw_polyline(_closed(points), Color(1, 1, 1, 0.92), 1.15, true)


func _draw_lock() -> void:
	LockPaint.play(avatar, player_index, _flash_amount, true)


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array(points)
	result.append(points[0])
	return result


func _inset(points: PackedVector2Array, amount: float) -> PackedVector2Array:
	var center := size * 0.5
	var result := PackedVector2Array()
	for point in points:
		result.append(point + (center - point).normalized() * amount)
	return result
