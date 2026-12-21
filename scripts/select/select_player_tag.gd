extends Control
const Palette=preload("res://scripts/presentation/manga.gd")

var side: int = 0
var accent: Color = Color("25d9d4")
var font: Font
var label: Label


func configure(player_side: int, heading_font: Font) -> void:
	side = player_side
	accent = Palette.CYAN if side == 0 else Palette.CORAL
	font = heading_font
	name = "RosterTagP%d" % [side + 1]
	position = Vector2(18, 175) if side == 0 else Vector2(564, 221)
	size = Vector2(58, 36)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	label = Label.new()
	label.name = "TagText"
	label.text = "P1" if side == 0 else ("陪练" if GameInput.training else "CPU" if GameInput.solo else "P2")
	label.position = Vector2(0, 0)
	label.size = size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", font)
	label.add_theme_font_size_override(&"font_size", 17 if side == 0 or not GameInput.solo else 14)
	label.add_theme_color_override(&"font_color", Color("061326"))
	label.add_theme_color_override(&"font_shadow_color", Color(1, 1, 1, 0.20))
	label.add_theme_constant_override(&"shadow_offset_x", 1)
	label.add_theme_constant_override(&"shadow_offset_y", 1)
	add_child(label)


func _draw() -> void:
	var points: PackedVector2Array
	if side == 0:
		points = PackedVector2Array([Vector2(8, 0), Vector2(58, 2), Vector2(50, 36), Vector2(0, 32)])
	else:
		points = PackedVector2Array([Vector2(2, 1), Vector2(52, 4), Vector2(58, 34), Vector2(8, 36)])
	draw_colored_polygon(_translated(points, Vector2(2, 3)), Color(0.01, 0.025, 0.06, 0.72))
	draw_colored_polygon(_translated(points, Vector2(-2 if side == 0 else 2, 0)), accent.darkened(0.30))
	draw_colored_polygon(points, accent)
	draw_polyline(_closed(points), Color("fff6ea"), 1.2, true)
	var chevron: PackedVector2Array
	if side == 0:
		chevron = PackedVector2Array([Vector2(2, 15), Vector2(10, 10), Vector2(10, 20)])
	else:
		chevron = PackedVector2Array([Vector2(56, 15), Vector2(48, 10), Vector2(48, 20)])
	draw_colored_polygon(chevron, accent.lightened(0.35))
	draw_polyline(_closed(chevron), Color("071426"), 1.2, true)


func _translated(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point + offset)
	return result


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array(points)
	result.append(points[0])
	return result
