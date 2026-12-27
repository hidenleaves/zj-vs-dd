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

func check_form_lines(arena, prefs) -> void:
	const Rules = preload("res://scripts/characters/shenbaiye/rules.gd")
	var lane = arena.ultimate_voice
	prefs.roster = [7,7]
	prefs.xuanling = [false,false]
	arena._restart()
	check(lane.clips.size()==3, "mirror shares Yelan, draw and return clips")
	for p in arena.players:
		Rules.gain(p,Rules.CAP)
	for i in Rules.DRAW_CUE:
		arena._advance_match([{},{}])
	check(not lane.playing, "no voice during initial canopy close")
	arena._advance_match([{},{}])
	check(arena.duel.awakening_mask()==3 and stream_name(lane)=="shenbaiye_draw.wav", "one mirror draw")
	check(lane.playing and lane.bus==&"CastVoice" and arena.duel.ultimate_event==0, "draw leaves attack clock alone")
	arena._pause_ultimate(true)
	check(lane.stream_paused,"draw pauses")
	arena._pause_ultimate(false)
	lane.reset() # Removing the take exposes any retrigger at the stop or release edge.
	for frame in 70:
		if arena.players[0].umbrella.phase==Rules.Phase.YELAN:break
		arena._advance_match([{},{}])
	check(lane.stream==null and arena.players[0].umbrella.ticks==720, "no duplicate on hold, full playable night")
	arena._advance_match([{}, {ultimate=true,skill=true}])
	check(stream_name(lane)=="shenbaiye.wav" and arena.duel.ultimate_event_player==1,"right Yelan attack")
	check(lane.start_shift(false)==0.0 and stream_name(lane)=="shenbaiye.wav", "return never takes the cast channel")
	# Finish the sound synchronously in this test. Leave the last caster ID set
	# so the following spoken return also checks the stale attack-end path.
	lane.reset()
	for frame in 140:arena._advance_match([{},{}])
	arena.players[0].umbrella.ticks=1
	for frame in 13:arena._advance_match([{},{}])
	check(stream_name(lane)=="shenbaiye_return.wav" and lane.playing, "Bailu speaks at white robe")
	arena.duel.freeze=3
	arena._advance_match([{},{}])
	check(lane.ending==null,"prior caster cannot cancel return")
	lane.reset()
	for frame in 21:arena._advance_match([{},{}])
	check(lane.stream==null,"frozen return pose and return end do not repeat voice")
	arena._restart()
	arena.players[0].umbrella.phase=Rules.Phase.RETURNING
	arena.players[0].umbrella.shift=11
	arena.players[1].health=0
	arena._advance_match([{},{}])
	check(lane.stream==null,"no return cue after KO")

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
	for i in 7:
		var role = ["zj","boxer","naruto","yanqiu","xuanling","xuanyi","qingya"][i]
		for heavy in [false,true]:
			for take in [1,2,1]:
				var sample = bank.pick(i,heavy,false,false)
				check(sample.resource_path.get_file()=="%s_%s_%d.wav"%[role,"heavy" if heavy else "light",take] and sample.get_length()>0,"hit variant")

	var action = preload("res://scripts/presentation/action_audio.gd")
	var fighter = preload("res://scripts/combat/fighter.gd")
	var unit = fighter.new(120)
	var voice = arena.action_voices[0]
	for role in [[0,false,"burst","finisher"],[1,false,"flurry","charged"],[2,false,"wind","vortex"],
			[0,true,"storm","fox"],[4,false,"fury","moon"],[5,false,"steel","tempest"]]:
		unit.select(role[0],role[1])
		for move in [4,5]:
			unit.state = fighter.State.ATTACK
			unit.move = move
			unit.age = unit.moves[move].start - (3 if move == 4 else 0)
			action.advance(voice,unit,true)
			check(stream_name(voice)==role[move-2]+".wav","technique "+role[move-2])
	unit.select(4,false)
	unit.fan = {back=unit.FAN_RETURN_TICKS-1}
	action.footstep(arena.step_voices[0],unit,unit.x)
	check(stream_name(arena.step_voices[0])=="catch_fan.wav","return reaches hand")
	unit.fan.clear()
	unit.state = fighter.State.FREE
	unit.moving = true
	for step in 4:
		action.footstep(arena.step_voices[0],unit,unit.x-3)
	check(stream_name(arena.step_voices[0])=="foot.wav","footfall after movement")
	unit.grounded = false
	unit.vy = -13
	action.advance(voice,unit,true)
	check(stream_name(voice)=="leap.wav","jump takeoff")
	unit.grounded = true
	for entry in [[2,false,8,0,"knife"],[5,false,1,2,"blade"],[4,false,1,2,"fan"],
			[4,false,8,0,"fan_cast"],[5,false,8,5,"sky_blade"],[0,true,8,0,"fox_thunder"],[1,false,1,2,"swing"]]:
		unit.select(entry[0],entry[1])
		unit.state = fighter.State.ATTACK
		unit.move = entry[2]
		unit.age = unit.moves[unit.move].start-entry[3]
		action.advance(arena.action_voices[0],unit,true)
		check(stream_name(arena.action_voices[0]) == entry[4]+".wav","attack cue "+entry[4])
	unit.state = fighter.State.DASH
	unit.cooldown = unit.DASH_COOLDOWN
	action.advance(arena.action_voices[1],unit,true)
	check(stream_name(arena.action_voices[1])=="dash_air.wav" and stream_name(arena.action_voices[0])=="swing.wav","independent dash")
	unit.state = fighter.State.FREE
	action.advance(arena.action_voices[1],unit,false)
	check(stream_name(arena.action_voices[1])=="land.wav","landing")

	arena.players[0].energy = 100
	arena._advance_match([{skill=true,ultimate=true},{}])
	check(not arena.cinematic.is_empty(),"ultimate starts cinematic")
	check(arena.cinematic.phase==&"slow" and int(arena.cinematic.total)==24,"ultimate begins with slow motion")
	check(arena.duel.freeze==0,"slow motion precedes time stop")
	check(Engine.time_scale==1.0,"world freeze does not alter engine time scale")
	check(arena.ultimate_voice.playing,"voice starts at cast")
	await create_timer(0.12).timeout
	check(arena.battle_music.volume_db < -7.0,"music leaves room for the warning")
	check(stream_name(arena.ultimate_voice)=="naruto.wav","Naruto uses the Japanese voice")
	await create_timer(0.85).timeout
	check(arena.battle_music.volume_db < -7.0,"long voice keeps music ducked")
	await create_timer(arena.ultimate_voice.stream.get_length()-0.25).timeout
	check(is_zero_approx(arena.battle_music.volume_db),"music returns after cue")
	for frame in 14:
		arena._advance_match([{},{}])
	var focus_x: float = arena.position.x+arena.players[0].x*arena.camera_zoom
	var focus_y: float = arena.position.y+250.0*arena.camera_zoom
	check(arena.camera_zoom>1.5,"ultimate camera zooms toward caster")
	check(absf(focus_x-320.0)<8.0 and absf(focus_y-180.0)<8.0,"caster is centered by camera transform")
	for frame in 110:
		if arena.cinematic.is_empty():
			break
		arena._advance_match([{},{}])
	check(arena.cinematic.is_empty() and arena.duel.freeze==0,"time stop ends before combat resumes")
	check(arena.players[0].age==int(arena.players[0].moves[5].start),"time stop ends at release frame")
	for frame in 10:
		arena._advance_match([{},{}])
	check(arena.camera_zoom<1.2,"camera starts returning after release")

	check(stream_name(arena.action_voices[0])=="vortex.wav","cinematic release voice")
	arena.hud.reduced = true
	arena._restart()
	arena.players[0].energy = 100
	arena._advance_match([{skill=true,ultimate=true},{}])
	for frame in 30:
		if arena.cinematic.get("phase",&"")==&"stop":
			break
		arena._advance_match([{},{}])
	check(arena.cinematic.get("phase",&"")==&"stop" and int(arena.cinematic.total)==83,"reduced effects keep deterministic time stop")

	arena.hud.reduced = false
	arena._restart()
	arena.players[1].health = 0
	for frame in 140:
		arena._advance_match([{},{}])
		if arena.duel.result != "":
			break
	check(is_zero_approx(arena.battle_music.volume_db) or arena.battle_music.volume_db < 0,"round music gain is bounded")
	check(arena.duel.result!="" and stream_name(arena.system_sound)=="ko.wav","KO uses provided result sound")

	prefs.roster = [1,2]
	prefs.xuanling = [false,false]
	# Compare with the ordinary opening frame, including the venue's easing.
	arena._restart()
	arena._advance_match([{},{}])
	var neutral_camera := Vector3(arena.camera_x, arena.camera_y, arena.camera_zoom)
	arena._restart()
	arena.players[0].energy = 100
	arena._advance_match([{skill=true,ultimate=true},{}])
	var charge_camera := Vector3(arena.camera_x, arena.camera_y, arena.camera_zoom)
	check(arena.cinematic.is_empty() and arena.duel.freeze==0 and charge_camera.is_equal_approx(neutral_camera),"charged ultimate keeps the ordinary camera")
	check(stream_name(arena.ultimate_voice)=="boxer.wav","boxer starts his own charge")

	prefs.roster = [4,5]
	for side in 2:
		arena._restart()
		arena.players[side].energy = 100
		var commands := [{},{}]
		commands[side] = {skill=true,ultimate=true}
		arena._advance_match(commands)
		var clip := "xuanyi.wav" if side == 0 else "qingya.wav"
		check(stream_name(arena.ultimate_voice)==clip,"duo correct voice "+clip)
		check(arena.ultimate_voice.playing,"only cast track plays")
		check(arena.ultimate_voice.clips.size()==2,"only selected voices loaded")
		for frame in (66 if side == 0 else 42):
			arena._advance_match([{},{}])
		check(arena.cinematic.is_empty() and arena.players[side].age==arena.players[side].moves[5].start,"role-specific release frame")
		check(arena.duel.ultimate_event==1 and stream_name(arena.ultimate_voice)==clip,"no second trigger at release")
	prefs.roster = [4,5]
	arena._restart()
	for player in arena.players:
		player.energy = 100
	arena._advance_match([{skill=true,ultimate=true},{skill=true,ultimate=true}])
	check(stream_name(arena.action_voices[0])=="fan.wav" and stream_name(arena.action_voices[1])=="blade.wav","simultaneous cast uses both character accents")

	check(not arena.ultimate_voice.playing,"simultaneous cast has no overlapping lines")
	check_form_lines(arena,prefs)
	for item in [[0,true,"xuanling"],[0,false,"zj"],[3,false,"yanqiu"],[2,false,"naruto"],[4,false,"xuanyi"],[5,false,"qingya"],[1,false,"boxer"],[6,false,"yanchi"]]:
		prefs.roster = [1,item[0]]
		prefs.xuanling = [false,item[1]]
		arena._restart()
		check(not arena.ultimate_voice.playing,"no stale dialogue after restart")
		arena.players[1].energy = 100
		arena._advance_match([{}, {skill=true,ultimate=true}])
		check(stream_name(arena.ultimate_voice)==item[2]+".wav","right side voice "+item[2])
		var speech:=AudioServer.get_bus_index("CastVoice")
		check(speech>=0 and arena.ultimate_voice.bus==&"CastVoice" and arena.ultimate_voice.playing,"voice routing")
		check(speech>=0 and AudioServer.get_bus_send(speech)==&"SFX","desktop voice follows the effects slider")
		check(AudioServer.get_bus_send(AudioServer.get_bus_index(arena.ultimate_voice.effects_bus))==&"SFX","only the sibling effects mix is ducked")
		var first_mix:=AudioServer.get_bus_index(arena.ultimate_voice.effects_bus)
		check(first_mix>=0 and AudioServer.get_bus_volume_db(first_mix)<-3,"first spoken syllable has mix headroom")
		await create_timer(0.09).timeout
		var fx := AudioServer.get_bus_index(arena.ultimate_voice.effects_bus)
		check(fx>=0 and AudioServer.get_bus_volume_db(fx)<-3,"effects dip under speech")
		arena._pause_ultimate(true)
		check(arena.ultimate_voice.stream_paused,"pause dialogue")
		arena._pause_ultimate(false)
		arena._finish_ultimate_audio()
		await create_timer(.3).timeout
		check(not arena.ultimate_voice.playing and is_zero_approx(AudioServer.get_bus_volume_db(fx)),"KO resets speech and FX")
		await create_timer(.34).timeout
		check(is_zero_approx(arena.battle_music.volume_db) and is_equal_approx(arena.ambience.volume_db,arena.ambience.level),"KO releases background tracks")
	# Short lines can finish early. Never lengthen an attack just to fill silence.
	for role in [[0,true],[0,false],[1,false],[2,false],[3,false],[4,false],[5,false]]:
		prefs.roster = [role[0],1]
		prefs.xuanling = [role[1],false]
		arena._restart()
		arena.players[0].energy = 100
		arena.players[1].x = arena.players[0].x + 75
		arena._advance_match([{skill=true,ultimate=true},{}])
		var length_frames: int = roundi(arena.ultimate_voice.stream.get_length()*60)
		var frames := 1
		while arena.players[0].state == fighter.State.ATTACK and frames < 240:
			arena._advance_match([{},{}])
			frames += 1
		check(frames < 240 and length_frames <= frames+3, "no long voice overrun "+str(role))
		check(arena.duel.ultimate_event==1, "one cue per cast "+str(role))
	print("ULTIMATE_AUDIO checks=%d failures=%d" % [checks,failures])
	await Teardown.release(arena, arena)
	quit(1 if failures else 0)
