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
	check(Intro.CHAINS.get_size() == Vector2(264, 80), "two 264 x 40 chain rows")
	check(Intro.LOCK.get_size() == Vector2(200, 140), "lock body matches display anchor")
	check(Intro.SHACKLE.get_size() == Vector2(96, 56), "independent sliding shackle")
	var chain := Intro.CHAINS.get_image()
	for y in [20, 60]:
		check(chain.get_pixel(0, y).a == 0, "transparent margin on each strip")
		check(chain.get_pixel(132, y).a == 0, "open links show the stage")
	for at in [0, 10, 25, 85, 145, 204, 215, 224]:
		var left := Intro.chain_rect(0, at, Intro.SCREEN)
		var right := Intro.chain_rect(1, at, Intro.SCREEN)
		check(left.end.x + right.position.x == 640 and left.end.x < 320, "opposed chain tips at %d" % at)
		if at == 0 or at == 224:
			check(left.end.x <= 0 and right.position.x >= 640, "both chains clear the view at %d" % at)
		elif at >= 25 and at <= 204:
			check(left.end.x == 234 and right.position.x == 406, "both sockets engaged at %d" % at)
			check(left.position.x <= 0 and right.end.x >= 640, "chains reach both edges at %d" % at)
	check(Intro.digit_for_frame(24) == "", "countdown waits for shutters")
	check(Intro.digit_for_frame(25) == "3", "countdown starts at three")
	check(Intro.digit_for_frame(85) == "2", "countdown reaches two")
	check(Intro.digit_for_frame(145) == "1", "countdown reaches one")
	check(Intro.caption_for_frame(205) == "FIGHT", "unlock caption")
	check(Intro.digit_for_frame(205) == "", "digit clears before fight")

	var overlay = Intro.new()
	var finished := [0]
	var unlocks := []
	var countdown_values: Array[String] = []
	overlay.finished.connect(func(): finished[0] += 1)
	overlay.unlocked.connect(func(): unlocks.append(overlay.frame))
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
	check(unlocks == [205], "FIGHT is spoken on the first unlock frame")
	overlay.start()
	overlay.tick(204)
	overlay.tick(2)
	overlay.tick(39)
	check(unlocks == [205,206], "two network commits crossing FIGHT announce it once")
	overlay.queue_free()
	await process_frame

	check(BGM is AudioStreamWAV, "battle music imports as wav")
	var looped := BGM.duplicate() as AudioStreamWAV
	looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
	looped.loop_begin = 0
	looped.loop_end = roundi(looped.get_length() * looped.mix_rate)
	check(looped.loop_mode == AudioStreamWAV.LOOP_FORWARD, "battle music runtime loop is enabled")
	check(absf(BGM.get_length() - 60.0) < 0.001 and BGM.stereo, "rooftop music loops over 32 bars at 128 BPM")
	check(AudioServer.get_bus_index("Music") >= 0, "music bus exists")

	var arena_scene := load("res://scenes/arena.tscn") as PackedScene
	var arena = arena_scene.instantiate()
	arena.force_intro_for_test = true
	root.add_child(arena)
	await process_frame
	arena.set_physics_process(false)
	check(arena.intro_active and arena.duel.tick == 0, "Arena waits behind locked intro")
	arena.hud.reduced = true
	arena._start_round()
	check(not arena.battle_intro.shake_enabled and not arena.battle_intro.flash_enabled, "reduced effects")
	arena.hud.reduced = false
	arena._start_round()
	check(arena.hud.intro_shutters and arena.battle_intro.ribbon!=null,"single matchup banner during countdown")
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
	var voices := [arena.count_3_sound, arena.count_2_sound, arena.count_1_sound]
	for voice in voices:
		var clip := voice.stream as AudioStreamWAV
		check(voice.bus == &"SFX", "countdown follows the effects slider")
		check(clip.get_length() > 0.0 and clip.get_length() < 1.0, "cue fits one beat")
		check(clip.loop_mode == AudioStreamWAV.LOOP_DISABLED, "cue plays once")
	for frame in range(1, Intro.TOTAL_FRAMES + 1):
		if frame in [25, 85, 145]:
			var index := [25, 85, 145].find(frame)
			check(not voices[index].playing, "cue waits for frame %d" % frame)
		arena._physics_process(0)
		if frame < Intro.TOTAL_FRAMES:
			check(not arena.ambience.playing and not arena.battle_music.playing,"no music or ambience behind countdown")
			check(not arena.accent.playing and arena.accent.stream==null,"no metal strike behind countdown")
		if frame < Intro.UNLOCK:
			check(not arena.system_sound.playing, "FIGHT waits for its own caption")
		if frame==Intro.UNLOCK:
			check(arena.system_sound.playing and arena.system_sound.stream==arena.ROUND_START,"spoken FIGHT at unlock")
		if frame == 25:
			check(arena.count_3_sound.playing, "three voice starts with the three")
		elif frame == 85:
			check(arena.count_2_sound.playing, "two voice starts with the two")
		elif frame == 145:
			check(arena.count_1_sound.playing, "one voice starts with the one")
	check(arena.duel.tick == 0, "locked intro freezes battle simulation")
	await process_frame
	check(not arena.intro_active, "Arena releases locked intro")
	check(not arena.hud.intro_shutters,"in-fight stage label restored after unlock")
	check(arena.battle_music.playing, "battle music starts after unlock")
	check(arena.ambience.playing, "stage ambience starts after unlock")
	arena._restart()
	check(arena.intro_active and not arena.battle_music.playing and not arena.ambience.playing and not arena.system_sound.playing,"restarting clears the old round first")
	arena.sync_online_intro(25)
	check(arena.count_3_sound.playing and not arena.accent.playing and not arena.ambience.playing, "committed frames also play voice alone")
	arena.sync_online_intro(245)
	check(arena.battle_music.playing and arena.ambience.playing and not arena.intro_active, "online unlock restores music and ambience")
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
