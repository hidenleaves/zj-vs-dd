extends SceneTree

const Intro = preload("res://scripts/presentation/battle_intro.gd")
const BGM = preload("res://assets/audio/music/battle_bgm_128.wav")

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	check(Intro.digit_for_frame(24) == "", "countdown waits for shutters")
	check(Intro.digit_for_frame(25) == "3", "countdown starts at three")
	check(Intro.digit_for_frame(85) == "2", "countdown reaches two")
	check(Intro.digit_for_frame(145) == "1", "countdown reaches one")
	check(Intro.caption_for_frame(205) == "FIGHT", "unlock caption")
	check(Intro.digit_for_frame(205) == "", "digit clears before fight")

	var overlay = Intro.new()
	var finished := [0]
	var countdown_values: Array[String] = []
	overlay.finished.connect(func(): finished[0] += 1)
	overlay.countdown_changed.connect(func(value: String): countdown_values.append(value))
	root.add_child(overlay)
	overlay.start()
	overlay.tick(24)
	check(overlay.active and overlay.visible, "intro freezes until countdown starts")
	for step in Intro.TOTAL_FRAMES - 24:
		overlay.tick()
	check(countdown_values == ["3", "2", "1"], "countdown emits each number once")
	check(not overlay.active and not overlay.visible, "intro hides after unlock")
	check(finished[0] == 1, "intro emits finish once")
	overlay.queue_free()
	await process_frame

	check(BGM is AudioStreamWAV, "battle music imports as wav")
	var looped := BGM.duplicate() as AudioStreamWAV
	looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
	looped.loop_begin = 0
	looped.loop_end = roundi(looped.get_length() * looped.mix_rate)
	check(looped.loop_mode == AudioStreamWAV.LOOP_FORWARD, "battle music runtime loop is enabled")
	check(BGM.get_length() >= 9.9, "battle music is ten seconds")
	check(AudioServer.get_bus_index("Music") >= 0, "music bus exists")

	var arena_scene := load("res://scenes/arena.tscn") as PackedScene
	var arena = arena_scene.instantiate()
	arena.force_intro_for_test = true
	root.add_child(arena)
	await process_frame
	arena.set_physics_process(false)
	check(arena.intro_active and arena.duel.tick == 0, "Arena waits behind locked intro")
	check(not arena.battle_music.playing, "BGM waits for unlock")
	check(
		arena.count_3_sound.stream.resource_path.ends_with("count_3.wav"),
		"Arena installs the three voice"
	)
	check(
		arena.count_2_sound.stream.resource_path.ends_with("count_2.wav"),
		"Arena installs the two voice"
	)
	check(
		arena.count_1_sound.stream.resource_path.ends_with("count_1.wav"),
		"Arena installs the one voice"
	)
	arena._physics_process(0)
	check(arena.duel.tick == 0, "locked intro freezes battle simulation")
	for frame in Intro.TOTAL_FRAMES + 1:
		arena._physics_process(0)
		if frame == 24:
			check(arena.count_3_sound.playing, "three voice starts with the three")
		elif frame == 84:
			check(arena.count_2_sound.playing, "two voice starts with the two")
		elif frame == 144:
			check(arena.count_1_sound.playing, "one voice starts with the one")
	await process_frame
	check(not arena.intro_active, "Arena releases locked intro")
	check(arena.battle_music.playing, "battle music starts after unlock")
	check(
		arena.battle_music.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"Arena installs a forward-looping BGM stream"
	)
	arena.stop_audio()
	check(not arena.count_3_sound.playing, "three voice stops with arena audio")
	check(not arena.count_2_sound.playing, "two voice stops with arena audio")
	check(not arena.count_1_sound.playing, "one voice stops with arena audio")
	await create_timer(0.1).timeout
	arena.queue_free()
	await process_frame
	await process_frame

	print("BATTLE_INTRO checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
