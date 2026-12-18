extends Control
## Layered blue comic frame matching the approved landscape main-menu reference.

const INK := Color("0b1b2e")
const NAVY := Color("102a43")
const PAPER := Color("f7dfb0")
const CYAN := Color("20e4e0")
const CYAN_BRIGHT := Color("83fff7")
const CORAL := Color("ff766d")
const XUANLING_IDLE := preload("res://assets/characters/xuanling/hd/idle.png")

var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta, TAU)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(size.x / 640.0, size.y / 360.0))
	_draw_color_grade()
	_draw_action_frame()
	_draw_character()
	_draw_detail_card()


func _draw_color_grade() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color(0.025, 0.075, 0.15, 0.25))
	for band in 10:
		var t := float(band) / 9.0
		draw_rect(
			Rect2(0, 270.0 + float(band) * 9.0, 640, 9.0),
			Color(0.025, 0.085, 0.17, lerpf(0.04, 0.28, t))
		)
	for band in 5:
		var t := float(band) / 4.0
		draw_rect(
			Rect2(0, float(band) * 22.0, 640, 22.0),
			Color(0.02, 0.07, 0.15, lerpf(0.22, 0.0, t))
		)


func _draw_action_frame() -> void:
	var outer := PackedVector2Array([
		Vector2(373, 69), Vector2(606, 60),
		Vector2(590, 282), Vector2(354, 272),
	])
	draw_colored_polygon(_translated(outer, Vector2(5, 5)), CORAL)
	draw_colored_polygon(_translated(outer, Vector2(-5, 4)), CYAN)
	draw_colored_polygon(outer, INK)

	var inner := PackedVector2Array([
		Vector2(381, 75), Vector2(596, 67),
		Vector2(581, 273), Vector2(364, 264),
	])
	draw_colored_polygon(inner, PAPER)
	for row in range(34):
		var y := 76.0 + float(row) * 5.7
		var offset := 0.0 if row % 2 == 0 else 2.8
		for column in range(37):
			var point := Vector2(365.0 + offset + float(column) * 6.1, y)
			if Geometry2D.is_point_in_polygon(point, inner):
				draw_circle(point, 0.62, Color("b57445", 0.34))
	draw_polyline(_closed(inner), Color(INK, 0.95), 2.2, true)
	draw_line(Vector2(384, 80), Vector2(446, 77), Color(CYAN, 0.92), 2.0)
	draw_line(Vector2(535, 61), Vector2(599, 58), CORAL, 2.0)
	draw_line(Vector2(573, 277), Vector2(591, 282), CYAN, 2.0)


func _draw_character() -> void:
	draw_texture_rect_region(
		XUANLING_IDLE,
		Rect2(377, 64, 225, 222),
		Rect2(0, 0, 320, 256),
		Color.WHITE
	)


func _draw_detail_card() -> void:
	var card := PackedVector2Array([
		Vector2(28, 250), Vector2(337, 251),
		Vector2(347, 278), Vector2(335, 314),
		Vector2(25, 311), Vector2(33, 277),
	])
	draw_colored_polygon(_translated(card, Vector2(4, 3)), Color(CORAL, 0.94))
	draw_colored_polygon(_translated(card, Vector2(-3, 2)), Color(CYAN, 0.78))
	draw_colored_polygon(card, Color(NAVY, 0.95))
	draw_polyline(
		PackedVector2Array([card[0], card[1], card[2]]),
		Color(CYAN_BRIGHT, 0.88), 1.6, true
	)
	draw_polyline(
		PackedVector2Array([card[2], card[3], card[4]]),
		Color(CORAL, 0.90), 1.6, true
	)
	draw_line(Vector2(45, 278), Vector2(119, 278), Color(CYAN, 0.26), 1.0)
	# Controller glyph beside the mode description.
	draw_arc(Vector2(62, 291), 6.8, 0.25, PI - 0.25, 14, PAPER, 1.5, true)
	draw_circle(Vector2(58.5, 291), 1.15, PAPER)
	draw_circle(Vector2(65.5, 291), 1.15, PAPER)
	draw_line(Vector2(60, 296), Vector2(64, 296), Color(PAPER, 0.8), 1.0)


func _translated(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point + offset)
	return result


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array(points)
	result.append(points[0])
	return result
