extends Control

const CURTAIN := preload("res://assets/ui/select_fx/wipe.png")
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
	if progress <= 0.0:
		return
	# Only move the painted sheet. Its torn leading edge is the transition mask.
	var width := size.x * 1.76
	draw_texture_rect(CURTAIN, Rect2(size.x - width * progress, 0, width, size.y), false)
