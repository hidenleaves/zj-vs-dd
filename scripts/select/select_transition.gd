extends Control

var progress: float = 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()


func configure() -> void:
	name = "BattleTransition"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	z_index = 20


func _draw() -> void:
	if progress <= 0.001:
		return
	var w := size.x
	var h := size.y
	var edge := lerpf(w + 60.0, -88.0, progress)
	var cover := PackedVector2Array([
		Vector2(edge + 24, 0), Vector2(w + 90, 0), Vector2(w + 90, h), Vector2(edge - 24, h),
	])
	draw_colored_polygon(_translated(cover, Vector2(8, 0)), Color(0.01, 0.025, 0.07, 0.66))
	draw_colored_polygon(cover, Color("07182b"))
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(edge + 24, 0), Vector2(edge + 37, 0), Vector2(edge - 11, h), Vector2(edge - 24, h),
		]),
		Color("25d9d4")
	)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(edge + 48, 0), Vector2(edge + 54, 0), Vector2(edge + 6, h), Vector2(edge, h),
		]),
		Color("ff765f")
	)
	draw_line(Vector2(edge + 71, 0), Vector2(edge + 23, h), Color(0.70, 0.88, 0.97, 0.22), 1.0, true)
	draw_line(Vector2(edge + 88, 0), Vector2(edge + 40, h), Color(0.70, 0.88, 0.97, 0.12), 1.0, true)


func _translated(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point + offset)
	return result
