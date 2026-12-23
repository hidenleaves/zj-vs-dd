extends Control

signal finished
signal countdown_changed(value: String)
signal unlocked

const TOTAL_FRAMES := 245
const LOCK := preload("res://assets/arena/intro_lock.png")
const SHACKLE := preload("res://assets/arena/intro_shackle.png")
const CHAINS := preload("res://assets/arena/intro_chain.png")
const SCREEN := Vector2(320, 173)
const CHAIN_SIZE := Vector2(264, 40)
const UNLOCK := 205

var stage := 0
var frame := 0
var active := false
var shake_enabled := true
var flash_enabled := true
var _last_countdown := ""
var ribbon: Control
var touch_play:=false

func roster(hud):
	touch_play=hud.touch_play
	ribbon=load("res://scripts/presentation/intro_ribbon.gd").new()
	ribbon.hud=hud
	add_child(ribbon)


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func start() -> void:
	var prefs := get_node_or_null("/root/GameInput")
	stage = clampi(prefs.map_id, 0, 5) if prefs else 0
	frame = 0
	if ribbon:ribbon.sync(0)
	active = true
	visible = true
	_last_countdown = ""
	queue_redraw()


func tick(amount := 1) -> void:
	if not active:
		return
	var previous := frame
	frame += amount
	if ribbon:ribbon.sync(frame)
	var countdown := digit_for_frame(frame)
	if countdown != "" and countdown != _last_countdown:
		_last_countdown = countdown
		countdown_changed.emit(countdown)
	if previous < UNLOCK and frame >= UNLOCK:
		unlocked.emit()
	queue_redraw()
	if frame >= TOTAL_FRAMES:
		active = false
		visible = false
		finished.emit()


static func digit_for_frame(value: int) -> String:
	if value >= 25 and value < 85:
		return "3"
	if value >= 85 and value < 145:
		return "2"
	if value >= 145 and value < UNLOCK:
		return "1"
	return ""


static func caption_for_frame(value: int) -> String:
	if value >= UNLOCK and value < 226:
		return "FIGHT"
	if value >= 12 and value < 25:
		return "LOCKED"
	return ""


const MARKS := preload("res://assets/arena/duel/brush_count.png")
const STAGE_ART := preload("res://assets/vfx/painted/stages.png")
const STRIKE := preload("res://assets/vfx/painted/burst.png")
const Paint := preload("res://scripts/presentation/fx/painted.gd")


func _draw() -> void:
	if not active:
		return
	var center := Vector2(320, 150 if touch_play else 169)
	var fade := smoothstep(0, 14, frame) * (1.0 - smoothstep(225, TOTAL_FRAMES, frame))
	var start_fight := frame >= UNLOCK
	var beat := frame - UNLOCK if start_fight else (frame - 25) % 60
	var art_size := Vector2(365, 135) if start_fight else Vector2(334, 124)
	if touch_play:art_size*=.86
	Paint.pose(self, STAGE_ART, Vector2i(2,3), stage, center, art_size, fade)
	if frame < 25:
		return
	var index := 3 if start_fight else clampi((frame - 25) / 60, 0, 2)
	if beat < 18 and flash_enabled:
		var radius := 190.0 if start_fight else 153.0
		if touch_play:radius*=.82
		Paint.pose(self, STRIKE, Vector2i(3,2), beat / 3, center, Vector2.ONE * radius, fade * .92)
	var opacity := fade if start_fight else 1.0 - smoothstep(51, 60, beat)
	var extent := 126.0 if start_fight else 103.0
	if touch_play:extent=118. if start_fight else 110.
	Paint.pose(self, MARKS, Vector2i(2,2), index, center, Vector2.ONE * extent, opacity)


# Keep the original socket coordinates for the old art inspection tool.
static func chain_rect(side: int, at_frame: int, center: Vector2) -> Rect2:
	var travel := 1.0 - smoothstep(2.0, 17.0, at_frame) + smoothstep(UNLOCK + 2, 224.0, at_frame)
	var offset := 86.0 + roundf(244.0 * travel)
	var x := center.x - offset - CHAIN_SIZE.x if side == 0 else center.x + offset
	return Rect2(x, center.y - 19, CHAIN_SIZE.x, CHAIN_SIZE.y)
