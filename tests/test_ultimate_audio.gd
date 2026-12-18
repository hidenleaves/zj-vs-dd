extends SceneTree

const Teardown = preload("res://tests/support/arena_teardown.gd")

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label)

func stream_name(player: AudioStreamPlayer) -> String:
	if player.stream == null:
		return ""
	return player.stream.resource_path.get_file()

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var prefs := root.get_node("GameInput")
	prefs.roster = [2,1]
	prefs.xuanling = [false,false]
	var arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	arena.set_physics_process(false)

	check(stream_name(arena.system_sound)=="round_start.wav","round start uses provided sound")
	arena.play_hit(false,6)
	check(stream_name(arena.hit_sound)=="zj_light_1.wav","light hit uses provided sound")
	var light = arena.hit_sound
	arena.play_hit(false,18)
	check(light != arena.hit_sound and stream_name(light)=="zj_light_1.wav","heavy contact preserves independent light voice")
	check(stream_name(arena.hit_sound)=="zj_heavy_1.wav","heavy hit uses provided sound")
	arena.play_hit(true,18)
	check(stream_name(arena.hit_sound)=="guard_light_1.wav","guard sample")
	arena.play_hit(true,18,true)
	check(stream_name(arena.hit_sound)=="perfect_light_1.wav","perfect guard sample")
	var bank = preload("res://scripts/presentation/hit_audio.gd").new()
	for i in 5:
		var role = ["zj","boxer","naruto","yanqiu","xuanling"][i]
		for heavy in [false,true]:
			for take in [1,2,1]:
				var sample = bank.pick(i,heavy,false,false)
				check(sample.resource_path.get_file()=="%s_%s_%d.wav"%[role,"heavy" if heavy else "light",take] and sample.get_length()>0,"hit variant")

	arena.players[0].energy = 100
	arena._advance_match([{skill=true,ultimate=true},{}])
	check(not arena.cinematic.is_empty(),"ultimate starts cinematic")
	check(arena.cinematic.phase==&"slow" and int(arena.cinematic.total)==24,"ultimate begins with slow motion")
	check(arena.duel.freeze==0,"slow motion precedes time stop")
	check(Engine.time_scale==1.0,"world freeze does not alter engine time scale")
	check(stream_name(arena.ultimate_sound)=="ultimate_cue.wav","ultimate uses provided cue")
	for frame in 14:
		arena._advance_match([{},{}])
	var focus_x: float = arena.position.x+arena.players[0].x*arena.camera_zoom
	var focus_y: float = arena.position.y+250.0*arena.camera_zoom
	check(arena.camera_zoom>1.5,"ultimate camera zooms toward caster")
	check(absf(focus_x-320.0)<8.0 and absf(focus_y-180.0)<8.0,"caster is centered by camera transform")
	for frame in 30:
		if arena.cinematic.is_empty():
			break
		arena._advance_match([{},{}])
	check(arena.cinematic.is_empty() and arena.duel.freeze==0,"time stop ends before combat resumes")
	check(arena.players[0].age==int(arena.players[0].moves[5].start),"time stop ends at release frame")
	for frame in 10:
		arena._advance_match([{},{}])
	check(arena.camera_zoom<1.2,"camera starts returning after release")

	arena.hud.reduced = true
	arena._restart()
	arena.players[0].energy = 100
	arena._advance_match([{skill=true,ultimate=true},{}])
	for frame in 30:
		if arena.cinematic.get("phase",&"")==&"stop":
			break
		arena._advance_match([{},{}])
	check(arena.cinematic.get("phase",&"")==&"stop" and int(arena.cinematic.total)==18,"reduced effects keep deterministic time stop")

	arena.hud.reduced = false
	arena._restart()
	arena.players[1].health = 0
	for frame in 140:
		arena._advance_match([{},{}])
		if arena.duel.result != "":
			break
	check(arena.duel.result!="" and stream_name(arena.system_sound)=="ko.wav","KO uses provided result sound")

	prefs.roster = [1,2]
	prefs.xuanling = [false,false]
	arena._restart()
	arena.players[0].energy = 100
	arena._advance_match([{skill=true,ultimate=true},{}])
	check(arena.cinematic.is_empty() and arena.duel.freeze==0 and arena.camera_x==0.0 and arena.camera_zoom==1.0,"charged ultimate skips camera stop")
	check(stream_name(arena.ultimate_sound)=="ultimate_cue.wav","charged ultimate still plays cue")

	print("ULTIMATE_AUDIO checks=%d failures=%d" % [checks,failures])
	await Teardown.release(arena, arena)
	quit(1 if failures else 0)
