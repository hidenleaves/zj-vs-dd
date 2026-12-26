extends Node2D
const Roster = preload("res://scripts/characters/roster.gd")
const ORDER := Roster.LOBBY_ORDER
const ALIASES := {"zj":"机甲","xuanling":"玄玲"}
const SHEET := preload("res://assets/ui/web_lobby.png")
var slot := 0
var face := 1
var tick := 0

func display_title() -> String:
	var id:String = Roster.IDS[ORDER[slot]]
	return ALIASES.get(id,Roster.CHARACTER_NAMES[id])

func show_slot(index:int, direction:int) -> void:
	slot = index
	face = direction
	texture_filter = TEXTURE_FILTER_NEAREST
	queue_redraw()

func _physics_process(_delta:float) -> void:
	tick = (tick+1)%96
	if tick%4 == 0:
		queue_redraw()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,0,Vector2(face,1))
	draw_texture_rect_region(SHEET,Rect2(-80,-99,160,128),Rect2(320*slot,256*(tick/4),320,256))
