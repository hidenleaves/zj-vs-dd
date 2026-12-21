extends Control
const Palette = preload("res://scripts/presentation/manga.gd")

const LockPaint = preload("res://scripts/select/select_lock_paint.gd")

const CARD_SIZE := Vector2(250, 130)

var side: int = 0
var ink_pose: Sprite2D
var ink_clock := 0.0

func _process(delta: float) -> void:
	if ink_pose != null and ink_pose.visible:
		ink_clock += delta
		ink_pose.frame = int(ink_clock*12)%18

var character_id: int = 0
var accent: Color = Color("25d9d4")
var display_font: Font
var portrait_clip: Control
var portrait: TextureRect
var frame_overlay: Control
var name_label: Label

var _atlas: AtlasTexture
var _enter_tween: Tween
var _flash_tween: Tween
var _flash_amount: float = 0.0

var flash_amount: float:
	get:
		return _flash_amount
	set(value):
		_flash_amount = clampf(value, 0.0, 1.0)
		if is_instance_valid(frame_overlay):
			frame_overlay.queue_redraw()


func configure(player_side: int, heading_font: Font) -> void:
	side = player_side
	accent = Color("25d9d4") if side == 0 else Color("ff765f")
	display_font = heading_font
	name = "HeroCardP%d" % [side + 1]
	position = Vector2(24, 35) if side == 0 else Vector2(366, 35)
	size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	portrait_clip = Control.new()
	portrait_clip.name = "PortraitClip"
	portrait_clip.position = Vector2.ZERO
	portrait_clip.size = CARD_SIZE
	portrait_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	portrait_clip.draw.connect(_draw_portrait_mask.bind(portrait_clip))
	add_child(portrait_clip)

	_atlas = AtlasTexture.new()
	_atlas.filter_clip = true
	portrait = TextureRect.new()
	portrait.name = "Portrait"
	portrait.texture = _atlas
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_SCALE
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	portrait.position = Vector2.ZERO
	portrait.size = CARD_SIZE
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_clip.add_child(portrait)

	frame_overlay = Control.new()
	frame_overlay.name = "FrameOverlay"
	frame_overlay.position = Vector2.ZERO
	frame_overlay.size = CARD_SIZE
	frame_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_overlay.draw.connect(_draw_frame_overlay.bind(frame_overlay))
	add_child(frame_overlay)

	# The lower portrait area contains only the character ID.
	name_label = Label.new()
	name_label.name = "CharacterID"
	name_label.text = ""
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_override(&"font", display_font)
	name_label.add_theme_color_override(&"font_color", Color("fffaf1"))
	name_label.add_theme_color_override(&"font_outline_color", Color(0.012, 0.025, 0.06, 0.98))
	name_label.add_theme_constant_override(&"outline_size", 3)
	name_label.add_theme_color_override(&"font_shadow_color", Color(0.01, 0.02, 0.05, 0.96))
	name_label.add_theme_constant_override(&"shadow_offset_x", 2)
	name_label.add_theme_constant_override(&"shadow_offset_y", 2)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frame_overlay.add_child(name_label)
	_layout_label()


func _layout_label() -> void:
	name_label.add_theme_font_size_override(&"font_size", 22 if name_label.text.length() >= 4 else 24)
	if side == 0:
		name_label.position = Vector2(25, 93)
		name_label.size = Vector2(190, 33)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		name_label.position = Vector2(35, 93)
		name_label.size = Vector2(190, 33)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func set_character(
	id: int,
	display_name: String,
	texture: Texture2D,
	region: Rect2,
	animate: bool = true
) -> void:
	character_id = id
	var ink:bool=preload("res://scripts/characters/roster.gd").IDS[id]=="yanqiu"
	if ink and ink_pose == null:
		ink_pose = Sprite2D.new()
		ink_pose.texture = load("res://assets/ui/headshots/yanqiu_play.png")
		ink_pose.hframes = 6
		ink_pose.vframes = 3
		ink_pose.texture_filter = TEXTURE_FILTER_NEAREST
		ink_pose.position = Vector2(208 if side==0 else 42,86)
		ink_pose.flip_h = side == 0
		portrait_clip.add_child(ink_pose)
	if ink_pose != null:
		ink_pose.visible = ink
		ink_clock = 0.0
	_atlas.atlas = texture
	_atlas.region = region
	_atlas.emit_changed()
	# Most supplied portraits face right. ZJ's source faces left, so its
	# facing rule is mirrored to keep P1 looking right and P2 looking left.
	portrait.flip_h = (side == 0) if id == 0 else (side == 1)
	name_label.text = display_name
	_layout_label()
	_play_enter(animate)


func play_lock_flash() -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	flash_amount = 1.0
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "flash_amount", 0.0, 0.24).set_trans(Tween.TRANS_LINEAR)


func _play_enter(animate: bool) -> void:
	if _enter_tween != null:
		_enter_tween.kill()
	if not animate or not is_inside_tree():
		portrait_clip.position = Vector2.ZERO
		portrait_clip.modulate.a = 1.0
		return
	var start_x := -15.0 if side == 0 else 15.0
	portrait_clip.position = Vector2(start_x, 0)
	portrait_clip.modulate.a = 0.0
	_enter_tween = create_tween().set_parallel(true)
	_enter_tween.tween_property(portrait_clip, "position", Vector2.ZERO, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_enter_tween.tween_property(portrait_clip, "modulate:a", 1.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _draw_portrait_mask(item: Control) -> void:
	item.draw_colored_polygon(_inner_points(), Color.WHITE)


func _draw_frame_overlay(item: Control) -> void:
	var outer := _outer_points()
	item.draw_polyline(_closed(outer), accent.lerp(Color.WHITE, 0.2), 1.35, true)
	var inset := _inner_points()
	item.draw_polyline(_closed(inset), Color(Palette.GOLD, .60), .85, true)
	for k in [0, 2]:
		var origin := inset[k]
		item.draw_line(origin, origin.lerp(inset[k+1], .14), Palette.GOLD, 1.6, true)
		item.draw_line(origin, origin.lerp(inset[(k+3)%4], .10), Palette.GOLD, 1.6, true)
	LockPaint.play(item, side, _flash_amount)


func _outer_points() -> PackedVector2Array:
	if side == 0:
		return PackedVector2Array([Vector2(12, 0), Vector2(250, 2), Vector2(242, 130), Vector2(0, 122)])
	return PackedVector2Array([Vector2(0, 2), Vector2(238, 0), Vector2(250, 122), Vector2(8, 130)])


func _inner_points() -> PackedVector2Array:
	if side == 0:
		return PackedVector2Array([Vector2(17, 5), Vector2(244, 7), Vector2(237, 124), Vector2(7, 118)])
	return PackedVector2Array([Vector2(6, 7), Vector2(233, 5), Vector2(243, 118), Vector2(13, 124)])


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array(points)
	result.append(points[0])
	return result


func _draw() -> void:
	var outer := _outer_points()
	var shadow := PackedVector2Array()
	for point in outer:
		shadow.append(point + Vector2(4, 4))
	draw_colored_polygon(shadow, Color(0.01, 0.02, 0.055, 0.8))
	var rim := PackedVector2Array()
	for point in outer:
		rim.append(point + (Vector2(-3, 0) if side == 0 else Vector2(3, 0)))
	draw_colored_polygon(rim, Color(accent, 0.88))
	draw_colored_polygon(outer, Palette.INK)
