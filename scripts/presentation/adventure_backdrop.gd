extends Node2D

const TEXTURES := [
	preload("res://assets/arena/adventure/backgrounds/liuhunjie_640x360.png"),
	preload("res://assets/arena/adventure/backgrounds/zoulang_640x360.png"),
	preload("res://assets/arena/adventure/backgrounds/louding_640x360.png"),
	preload("res://assets/arena/adventure/backgrounds/pubu_640x360.png"),
	preload("res://assets/arena/adventure/backgrounds/shuangji_640x360.png"),
]

var stage_index := 0


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	queue_redraw()


func configure(index: int) -> void:
	stage_index = clampi(index, 0, TEXTURES.size() - 1)
	queue_redraw()


func _draw() -> void:
	var texture: Texture2D = TEXTURES[clampi(stage_index, 0, TEXTURES.size() - 1)]
	draw_texture_rect(texture, Rect2(0, 0, 640, 360), false)
