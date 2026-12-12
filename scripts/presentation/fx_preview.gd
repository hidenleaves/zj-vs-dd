extends Node2D
## This is an asset preview, not a hitbox, attack or damage implementation.

signal selection_changed(label: String)
signal played(total: int)

@export var effects: Array[SpriteFrames] = []
@export var pixel_scale: int = 2

var selected_index: int = 0
var play_count: int = 0
@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * pixel_scale
	sprite.animation_finished.connect(_on_animation_finished)
	_select_current()


func current_label() -> String:
	if effects.is_empty():
		return "No effect loaded"
	return effects[selected_index].resource_name


func play_preview() -> void:
	if effects.is_empty():
		return
	sprite.stop()
	sprite.frame = 0
	sprite.visible = true
	sprite.play(&"preview")
	play_count += 1
	played.emit(play_count)


func next_effect() -> void:
	if effects.is_empty():
		return
	selected_index = (selected_index + 1) % effects.size()
	_select_current()


func reset_preview() -> void:
	selected_index = 0
	play_count = 0
	_select_current()
	played.emit(play_count)


func _select_current() -> void:
	sprite.stop()
	sprite.visible = false
	if not effects.is_empty():
		sprite.sprite_frames = effects[selected_index]
	selection_changed.emit(current_label())


func _on_animation_finished() -> void:
	sprite.visible = false
