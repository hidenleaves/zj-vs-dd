extends SceneTree
## Run after a fresh --editor --import. Any failed check exits non-zero.

var checks: int = 0
var failures: PackedStringArray = []


func _initialize() -> void:
	call_deferred(&"_run")


func _check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		printerr("FAIL: " + description)


func _on_timeout() -> void:
	printerr("FAIL: foundation tests exceeded 20 seconds (possible runtime error).")
	quit(1)


func _run() -> void:
	create_timer(20.0).timeout.connect(_on_timeout)
	_check(Engine.physics_ticks_per_second == 60, "fixed physics tick is 60 Hz")
	_check(ProjectSettings.get_setting("rendering/renderer/rendering_method") == "gl_compatibility", "compatibility renderer")
	for action in [&"preview_play", &"preview_next", &"preview_reset"]:
		_check(InputMap.has_action(action), "named input exists: " + action)
	var packed := load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "main scene loads")
	if packed == null:
		quit(1)
		return
	var main: Node = packed.instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	await physics_frame
	_check(main.tick_count > 0, "fixed-tick callback advances")
	for path in ["Stage/LeftPreview", "Stage/RightPreview"]:
		var visual: Node = main.get_node(path)
		var sprite := visual.get_node("Sprite") as AnimatedSprite2D
		_check(sprite.sprite_frames != null, path + " SpriteFrames exists")
		_check(sprite.sprite_frames.has_animation(&"idle"), path + " idle animation exists")
		_check(sprite.sprite_frames.get_frame_count(&"idle") == 1, path + " explicitly static placeholder")
		_check(visual.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, path + " nearest filter")
		_check(visual.position.y == 278, path + " shared foot baseline")
	_check(main.get_node("Stage/RightPreview").sprite.flip_h, "right placeholder faces left")
	var fx: Node = main.get_node("Stage/FxPreview")
	var timer := main.get_node("PreviewTimer") as Timer
	timer.stop()
	_check(fx.effects.size() == 2, "two reviewed effect presets")
	for index in range(fx.effects.size()):
		var frames: SpriteFrames = fx.effects[index]
		var expected: int = 35 if index == 0 else 46
		_check(frames.get_frame_count(&"preview") == expected, "effect frame count %d" % index)
		_check(not frames.get_animation_loop(&"preview"), "effect does not loop indefinitely")
		_check(frames.get_animation_speed(&"preview") == 25.0, "preserve original 40 ms frame duration")
		for frame_index in range(expected):
			var texture := frames.get_frame_texture(&"preview", frame_index) as AtlasTexture
			_check(texture != null and texture.region.size == Vector2(128, 128), "valid effect atlas region")
			_check(texture.region.end.x <= texture.atlas.get_width() and texture.region.end.y <= texture.atlas.get_height(), "frame stays inside sheet")
	fx.play_preview()
	_check(fx.play_count == 1 and fx.sprite.visible, "play starts visible one-shot")
	fx.next_effect()
	_check(fx.selected_index == 1 and not fx.sprite.visible, "switch hides previous effect")
	fx.play_preview()
	_check(fx.sprite.sprite_frames == fx.effects[1], "switch uses correct resource")
	# Test the actual named-action handler, without claiming a physical keyboard test.
	var action := InputEventAction.new()
	action.action = &"preview_next"
	action.pressed = true
	main._input(action)
	_check(fx.selected_index == 0, "named next action wraps selection")
	main.reset_foundation()
	timer.stop()
	_check(main.tick_count == 0 and fx.play_count == 0 and not fx.sprite.visible, "reset clears presentation state")
	fx.play_preview()
	await create_timer(1.6).timeout
	_check(not fx.sprite.visible, "one-shot hides after playback completes")
	_check(not OS.get_cmdline_user_args().has("--force-failure"), "runner negative control")
	print("FOUNDATION_TESTS checks=%d failures=%d" % [checks, failures.size()])
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
