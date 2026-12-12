extends Node2D
## Presentation only. Replace SpriteFrames/anchor, never attach combat rules here.

@export var frames: SpriteFrames
@export var pixel_scale: int = 3
@export var facing_left: bool = false
@export var tint: Color = Color.WHITE
@export var anchor_offset: Vector2 = Vector2.ZERO

@onready var sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.sprite_frames = frames
	sprite.scale = Vector2.ONE * pixel_scale
	sprite.flip_h = facing_left
	sprite.modulate = tint
	if frames == null or not frames.has_animation(&"idle"):
		push_error("FighterVisual requires an idle SpriteFrames resource.")
		return
	var texture: Texture2D = frames.get_frame_texture(&"idle", 0)
	# Bottom-centre anchor. GAM crop offsets belong in anchor_offset.
	sprite.position = Vector2(0, -texture.get_height() * pixel_scale * 0.5) + anchor_offset
	sprite.play(&"idle")
