extends Node2D

const TEXTURES := [
	preload("res://assets/arena/adventure/backgrounds/liuhunjie_640x360.png"),
	preload("res://assets/arena/adventure/backgrounds/zoulang_640x360.png"),
	preload("res://assets/arena/adventure/backgrounds/louding_640x360.png"),
	preload("res://assets/arena/adventure/backgrounds/pubu_640x360.png"),
	preload("res://assets/arena/adventure/backgrounds/shuangji_640x360.png"),
]

const BATTLE := preload("res://scripts/combat/stage_platforms.gd").SCENERY
var stage_index := 0
var versus := false

func configure_versus(id:int):
	versus = true
	stage_index = id - 1
	stage_texture = load("res://assets/arena/painted/%s.webp" % BATTLE[id])
	queue_redraw()

# Web builds load on demand. Keep the texture alive after drawing its RID.
var stage_texture: Texture2D


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	queue_redraw()


func configure(index: int) -> void:
	stage_index = clampi(index, 0, TEXTURES.size() - 1)
	queue_redraw()


func _draw() -> void:
	if not versus:
		stage_texture = TEXTURES[clampi(stage_index, 0, TEXTURES.size() - 1)]
		draw_texture_rect(stage_texture, Rect2(0, 0, 640, 360), false)
		return
	var w:=stage_texture.get_width()
	# The foot line and playable foreground never move relative to the fighters.
	draw_texture_rect_region(stage_texture,Rect2(0,-rise,w,62+rise),Rect2(0,0,w,62))
	draw_texture_rect_region(stage_texture,Rect2(0,62,w,230),Rect2(0,62,w,230))
	draw_texture_rect_region(stage_texture,Rect2(0,292,w,68+drop),Rect2(0,292,w,68))

var rise:=0
var drop:=0

func follow_vertical(offset:float,zoom:float):
	var above:=maxi(0,ceili(offset/zoom))
	var below:=maxi(0,ceili((360.-offset)/zoom)-360)
	if above!=rise or below!=drop:
		rise=above
		drop=below
		queue_redraw()
