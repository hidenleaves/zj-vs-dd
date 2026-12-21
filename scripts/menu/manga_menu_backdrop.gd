extends Control
const ComicPalette = preload("res://scripts/presentation/manga.gd")

const PAPER := ComicPalette.PAPER
const INK := ComicPalette.INK
const CYAN := ComicPalette.CYAN
const CORAL := ComicPalette.CORAL
const BEIGE := Color("ffdca8")
const XUANLING_IDLE := preload("res://assets/characters/xuanling/hd/idle.png")

var _pulse := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	_pulse = fmod(_pulse + delta, TAU)
	queue_redraw()


func _draw() -> void:
	# The game uses a fixed 16:9 logical canvas. Drawing in that coordinate
	# space keeps the ink frame attached to every edge during a resize.
	var scale_factor := Vector2(size.x / 640.0, size.y / 360.0)
	draw_set_transform(Vector2.ZERO, 0.0, scale_factor)
	draw_rect(Rect2(0, 0, 640, 360), PAPER)
	_draw_paper_texture()
	_draw_action_frame()
	_draw_speed_strokes()
	_draw_detail_card()
	_draw_character()
	_draw_outer_frame()


func _draw_paper_texture() -> void:
	# Sparse newsprint halftone. It stays behind controls and never competes
	# with the selected mode or the action illustration.
	for row in range(0, 45):
		var y := 18.0 + float(row) * 7.6
		var start_x := 8.0 if row % 2 == 0 else 12.0
		for column in range(0, 80):
			var x := start_x + float(column) * 8.0
			if x < 138.0 or x > 354.0:
				var strength := 0.045 if x < 138.0 else 0.07
				var radius := 0.42 + 0.34 * (1.0 - y / 360.0)
				draw_circle(Vector2(x, y), radius, Color(INK, strength))


func _draw_action_frame() -> void:
	var outer := PackedVector2Array([
		Vector2(370, 42), Vector2(611, 35),
		Vector2(590, 317), Vector2(347, 292),
	])
	draw_colored_polygon(_translated(outer, Vector2(5, 5)), CORAL)
	draw_colored_polygon(_translated(outer, Vector2(-4, 3)), CYAN)
	draw_colored_polygon(outer, INK)

	var inner := PackedVector2Array([
		Vector2(378, 49), Vector2(602, 43),
		Vector2(582, 307), Vector2(358, 284),
	])
	draw_colored_polygon(inner, BEIGE)

	# Warm comic dots inside the diagonal frame.
	for row in range(37):
		var y := 54.0 + float(row) * 6.6
		var offset := 0.0 if row % 2 == 0 else 3.2
		for column in range(39):
			var point := Vector2(359.0 + offset + float(column) * 6.4, y)
			if Geometry2D.is_point_in_polygon(point, inner):
				draw_circle(point, 0.72, Color(INK, 0.13))

	# Rough black inner rule and registration scratches.
	draw_polyline(
		PackedVector2Array([inner[0], inner[1], inner[2], inner[3], inner[0]]),
		Color(INK, 0.92),
		2.0,
		true
	)
	draw_line(Vector2(383, 55), Vector2(435, 48), CYAN, 2.0)
	draw_line(Vector2(550, 40), Vector2(598, 36), CORAL, 1.5)
	draw_line(Vector2(570, 311), Vector2(592, 316), CYAN, 2.0)


func _draw_speed_strokes() -> void:
	draw_colored_polygon(
		PackedVector2Array([Vector2(322, 112), Vector2(447, 79), Vector2(399, 101)]),
		Color(CYAN, 0.82)
	)
	draw_colored_polygon(
		PackedVector2Array([Vector2(329, 250), Vector2(410, 269), Vector2(345, 264)]),
		Color(CORAL, 0.84)
	)
	draw_line(Vector2(318, 130), Vector2(385, 101), Color(INK, 0.82), 3.0)
	draw_line(Vector2(331, 153), Vector2(385, 138), Color(INK, 0.36), 1.0)
	draw_line(Vector2(330, 236), Vector2(388, 251), Color(INK, 0.72), 2.0)
	for star in [
		Vector2(612, 111), Vector2(607, 257), Vector2(341, 71), Vector2(353, 308),
	]:
		var shift := sin(_pulse * 1.8 + star.x) * 1.1
		draw_colored_polygon(
			PackedVector2Array([
				star + Vector2(shift - 4, -1), star + Vector2(shift, -4),
				star + Vector2(shift + 4, 1), star + Vector2(shift, 4),
			]),
			CYAN
		)


func _draw_character() -> void:
	# First 320x256 cell of the shipped HD idle sheet. The UI displays the
	# real game sprite with nearest-neighbor filtering rather than baking
	# generated concept art into the executable.
	var target := Rect2(382, 55, 218, 224)
	draw_texture_rect_region(
		XUANLING_IDLE,
		target,
		Rect2(0, 0, 320, 256),
		Color.WHITE
	)


func _draw_detail_card() -> void:
	var card := PackedVector2Array([
		Vector2(29, 238), Vector2(352, 248),
		Vector2(349, 331), Vector2(25, 316),
	])
	draw_colored_polygon(_translated(card, Vector2(4, 3)), CORAL)
	draw_colored_polygon(_translated(card, Vector2(-3, 1)), CYAN)
	draw_colored_polygon(card, INK)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(29, 238), Vector2(67, 240),
			Vector2(25, 316), Vector2(25, 316),
		]),
		Color(CYAN, 0.76)
	)
	draw_line(Vector2(37, 240), Vector2(72, 241), CYAN, 2.0)
	draw_line(Vector2(310, 330), Vector2(347, 331), CORAL, 2.0)


func _draw_outer_frame() -> void:
	draw_rect(Rect2(3, 3, 634, 354), INK, false, 3.0)
	draw_line(Vector2(8, 5), Vector2(632, 5), CYAN, 2.0)
	draw_line(Vector2(8, 355), Vector2(632, 355), CYAN, 2.0)
	draw_line(Vector2(5, 10), Vector2(5, 244), CYAN, 2.0)
	draw_line(Vector2(635, 245), Vector2(635, 350), CYAN, 2.0)
	draw_line(Vector2(7, 356), Vector2(138, 356), CORAL, 1.0)
	draw_line(Vector2(503, 356), Vector2(633, 356), CORAL, 1.0)


func _translated(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point + offset)
	return result
