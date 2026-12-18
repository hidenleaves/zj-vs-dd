extends SceneTree

const MENU_SCENE := "res://scenes/main_menu.tscn"
const VIDEO_PATH := "res://assets/ui/main_menu_background.ogv"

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
	printerr("FAIL: menu video tests exceeded 15 seconds.")
	quit(1)


func _wait_until_playing(player: VideoStreamPlayer, max_frames: int) -> bool:
	for _frame in range(max_frames):
		await process_frame
		if player.is_playing() and player.stream_position > 0.0 and player.visible:
			return true
	return false


func _run() -> void:
	create_timer(15.0).timeout.connect(_on_timeout)
	var stream := load(VIDEO_PATH) as VideoStream
	_check(stream != null, "animated menu background loads as a VideoStream")

	var packed := load(MENU_SCENE) as PackedScene
	_check(packed != null, "menu scene loads")
	if packed == null:
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = Vector2i(640, 360)
	root.add_child(viewport)
	var menu := packed.instantiate() as Control
	viewport.add_child(menu)
	await process_frame
	await process_frame

	var poster := menu.find_child("LandscapeBackground", true, false) as TextureRect
	var player := menu.find_child("AnimatedBackground", true, false) as VideoStreamPlayer
	var backdrop := menu.find_child("Backdrop", true, false) as Control
	_check(poster != null and poster.texture != null, "landscape still remains available as a fallback")
	_check(
		poster != null
		and poster.expand_mode == TextureRect.EXPAND_IGNORE_SIZE
		and poster.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED,
		"fallback still covers the menu without stretching"
	)
	_check(player != null, "menu creates the animated background player")
	_check(backdrop != null, "decorative comic frame remains present")
	if player == null:
		viewport.queue_free()
		await process_frame
		print("MENU_VIDEO_TESTS checks=%d failures=%d" % [checks, failures.size()])
		quit(1)
		return

	_check(player.stream == stream, "animated background uses the bundled OGV stream")
	var stream_length: float = player.get_stream_length()
	_check(stream_length >= 14.9 and stream_length <= 15.3, "video keeps the supplied 15-second loop")
	_check(player.loop and player.autoplay, "animated background autoplays and loops")
	_check(player.expand, "animated background expands to the menu viewport")
	_check(player.audio_track == 0, "the supplied background music track stays enabled")
	_check(String(player.bus) == "Music", "video audio follows the game Music volume bus")
	_check(AudioServer.get_bus_index("Music") >= 0, "Music bus exists before playback")
	_check(is_equal_approx(player.volume_db, 0.0), "video music keeps its original gain")
	_check(
		poster != null and player.z_index > poster.z_index and backdrop != null and backdrop.z_index > player.z_index,
		"layer order is still poster, video, then comic frame"
	)
	_check(
		menu.get("_background_poster") == poster and menu.get("_background_video") == player,
		"menu keeps references to both background layers"
	)
	_check(
		player.get_global_rect().is_equal_approx(Rect2(Vector2.ZERO, Vector2(640, 360))),
		"video fills the logical 16:9 menu canvas"
	)

	var started := await _wait_until_playing(player, 120)
	_check(started, "video decoder presents frames and reveals the animated layer")
	if started:
		var first_position: float = player.stream_position
		await create_timer(0.2).timeout
		_check(player.is_playing(), "video keeps playing after its first frames")
		_check(player.stream_position > first_position, "video playback advances over time")
		_check(player.stream_position < stream_length, "video position stays within the loop")

	viewport.queue_free()
	await process_frame
	await process_frame
	print("MENU_VIDEO_TESTS checks=%d failures=%d" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
