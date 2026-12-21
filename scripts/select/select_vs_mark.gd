extends Control

const EMBLEM := preload("res://assets/ui/select_fx/versus.png")
var energy: float = 0.2:
	set(value):
		energy = clampf(value, 0.0, 1.0)
		queue_redraw()


func configure(_font: Font) -> void:
	name = "VersusMark"
	position = Vector2(278, 52)
	size = Vector2(84, 96)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var pulse := create_tween().set_loops()
	pulse.tween_property(self, "energy", 1.0, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(self, "energy", 0.0, 1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _draw() -> void:
	draw_texture_rect(EMBLEM, Rect2(-5, 16, 94, 64), false, Color(1, 1, 1, .89 + .11 * energy))
