extends Control

var display_font: Font
var energy: float = 0.2:
	set(value):
		energy = clampf(value, 0.0, 1.0)
		queue_redraw()


func configure(font: Font) -> void:
	display_font = font
	name = "VersusMark"
	position = Vector2(278, 61)
	size = Vector2(84, 96)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var pulse := create_tween().set_loops()
	pulse.tween_property(self, "energy", 1.0, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(self, "energy", 0.0, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _draw() -> void:
	var font: Font = display_font if display_font != null else ThemeDB.fallback_font
	var cyan_glow := Color("25d9d4")
	var coral_glow := Color("ff5b68")
	# Two opposing brush-cut strokes keep the mark graphic without adding a new texture.
	draw_colored_polygon(
		PackedVector2Array([Vector2(7, 84), Vector2(19, 67), Vector2(27, 13), Vector2(15, 23), Vector2(4, 72)]),
		Color(cyan_glow, 0.46 + 0.34 * energy)
	)
	draw_colored_polygon(
		PackedVector2Array([Vector2(77, 10), Vector2(66, 25), Vector2(57, 79), Vector2(70, 68), Vector2(81, 21)]),
		Color(coral_glow, 0.48 + 0.34 * energy)
	)
	draw_colored_polygon(
		PackedVector2Array([Vector2(10, 41), Vector2(29, 27), Vector2(20, 45), Vector2(38, 40), Vector2(14, 53)]),
		Color(0.045, 0.07, 0.14, 0.92)
	)
	draw_colored_polygon(
		PackedVector2Array([Vector2(74, 55), Vector2(55, 69), Vector2(64, 51), Vector2(46, 56), Vector2(70, 43)]),
		Color(0.045, 0.07, 0.14, 0.92)
	)
	draw_line(Vector2(7, 61), Vector2(20, 37), Color(cyan_glow.lightened(0.42), 0.76), 1.4, true)
	draw_line(Vector2(64, 58), Vector2(77, 34), Color(coral_glow.lightened(0.28), 0.80), 1.4, true)

	var label := "VS"
	var font_size := 50
	var span := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var origin := Vector2(size.x * 0.5 - span.x * 0.5, 64.0)
	draw_string_outline(
		font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 7, Color(0.025, 0.035, 0.08, 0.98)
	)
	draw_string_outline(
		font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4,
		Color(coral_glow.lerp(Color.WHITE, 0.18), 0.40 + 0.42 * energy)
	)
	draw_string(
		font, origin + Vector2(2.2, 2.8), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("ef445f")
	)
	draw_string(
		font, origin, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("fff7ea")
	)
	if energy > 0.02:
		var spark_alpha := energy * 0.88
		for spark in [Vector2(14, 17), Vector2(72, 14), Vector2(20, 86)]:
			draw_circle(spark, 1.25 + 0.45 * energy, Color(1.0, 0.88, 0.68, spark_alpha))
