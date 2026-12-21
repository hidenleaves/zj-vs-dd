extends RefCounted

const ART := preload("res://assets/ui/select_fx/lock.png")
const Paint := preload("res://scripts/presentation/fx/painted.gd")


static func play(canvas: Control, side: int, remaining: float, small := false) -> void:
	if remaining <= 0.0 or not canvas.get_node("/root/GameInput").flash:
		return
	var phase := clampi(int((1.0 - remaining) * 4.0), 0, 3)
	var size := Vector2(62, 14) if small else Vector2(198, 32)
	var anchor := Vector2(27.5, 22) if small else Vector2(137 if side == 0 else 113, 125)
	Paint.pose(canvas, ART, Vector2i(2, 4), 2 * phase + side, anchor,
		size, minf(1.0, remaining * 5.0), 1.0 if side == 0 else -1.0)
