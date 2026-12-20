extends Node2D
## Wide cascade at the centre and the two streams pouring from the dragon heads.
const FALLS := [
	Rect2(307,156,96,81), Rect2(359,56,48,109),
	Rect2(96,162,13,73), Rect2(528,162,12,73)
]
var flow:=ShaderMaterial.new()

func _ready():
	flow.shader=preload("res://scripts/presentation/fx/altar_flow.gdshader")
	material=flow

func _draw():
	for r in FALLS:
		var points:=PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])
		draw_polygon(points,PackedColorArray([Color.WHITE]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]))
