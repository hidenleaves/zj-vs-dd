extends SceneTree
## Regression coverage for 赤宸公子·玄一 (kind 4) and 青崖剑使 (kind 5).

const Duel = preload("res://scripts/combat/duel.gd")
const Moves = preload("res://scripts/combat/moves.gd")
const CharacterMotion = preload("res://scripts/characters/shared/character_atlas_motion.gd")
const AI = preload("res://scripts/combat/ai_controller.gd")
const HitBank = preload("res://scripts/presentation/hit_audio.gd")
const State = Duel.Fighter.State

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)


func _drive(duel, inputs: Array, frames: int) -> void:
	for i in frames:
		duel.advance(inputs if i < inputs.size() else [{}, {}])


func profiles() -> void:
	var xuan = Moves.profile(4)
	var qing = Moves.profile(5)
	check(int(xuan[4].hits) == 3 and int(xuan[5].hits) == 5, "Xuanyi multi-hit kit")
	check(int(xuan[8].cooldown) > 0 and int(qing[8].cooldown) > 0, "new rush skills have cooldown")
	check(int(qing[4].damage) == 18 and int(qing[5].hits) == 5, "Qingya sword kit")
	var bank = HitBank.new()
	check(bank.pick(5, true, false, false) != null, "Xuanyi heavy hit bank")
	check(bank.pick(6, false, false, false) != null, "Qingya light hit bank")


func motion_data() -> void:
	for id in ["xuanyi", "qingya"]:
		var motion = CharacterMotion.new(id)
		for clip_name in [&"idle", &"run", &"guard", &"attack_1", &"cast", &"ranged", &"hurt", &"down", &"rise", &"ko"]:
			check(motion.clips.has(String(clip_name)), "%s clip %s" % [id, clip_name])
		motion.set_preview(&"idle", 0)
		check(motion.texture().get_size().x > 20 and motion.texture().get_size().y > 35, "%s idle region" % id)
		check(motion.pose_scale > 0.9 and motion.pose_scale < 2.0, "%s normalized scale" % id)
		var scaled_idle_height: float = float(motion.texture().get_size().y) * float(motion.pose_scale)
		check(scaled_idle_height >= 48.0 and scaled_idle_height <= 62.0, "%s idle height %.1f" % [id, scaled_idle_height])
		motion.set_preview(&"run", 0)
		var scaled_run_height: float = float(motion.texture().get_size().y) * float(motion.pose_scale)
		check(scaled_run_height >= 38.0 and scaled_run_height <= 48.0, "%s run height %.1f" % [id, scaled_run_height])
	check(CharacterMotion.new("xuanyi").clips.has("ultimate_fx"), "Xuanyi ultimate atlas")
	check(CharacterMotion.new("qingya").clips.has("ultimate_fx"), "Qingya ultimate atlas")
	var xuan_motion = CharacterMotion.new("xuanyi")
	var qing_motion = CharacterMotion.new("qingya")
	check(xuan_motion.facing_scale(1) == 1.0 and xuan_motion.facing_scale(-1) == -1.0, "Xuanyi follows the world facing direction without a flip")
	check(qing_motion.facing_scale(1) == 1.0 and qing_motion.facing_scale(-1) == -1.0, "Qingya follows the world facing direction with the same native-right art rule")
	check((xuan_motion.clips["idle"] as Array).size() == 14, "repaired Xuanyi idle has the extracted frames")
	check((qing_motion.clips["ranged"] as Array).size() == 3, "repaired Qingya ranged keeps character-only frames")
	for motion in [xuan_motion, qing_motion]:
		var derived_run: Array = motion.clips["run"]
		check(derived_run.size() == 12, "%s uses a twelve-frame motion-paced run cycle" % motion.character_id)
		var run_keys: Array[int] = []
		var in_between_count := 0
		for phase in derived_run.size():
			check(
				int((derived_run[phase] as Dictionary).get("derived_run_phase", -1)) == phase,
				"%s run pose %d is a derived production frame" % [motion.character_id, phase + 1]
			)
			var variant := String((derived_run[phase] as Dictionary).get("derived_run_variant", ""))
			check(
				variant in ["key", "in_between"],
				"%s run pose %d keeps authored keys and motion in-betweens" % [motion.character_id, phase + 1]
			)
			if variant == "key":
				run_keys.append(int((derived_run[phase] as Dictionary).get("derived_from_frame", -1)))
			elif variant == "in_between":
				in_between_count += 1
				check(
					int((derived_run[phase] as Dictionary).get("derived_to_frame", -1)) > 0,
					"%s in-between pose %d records both key endpoints" % [motion.character_id, phase + 1]
				)
		check(run_keys.size() >= 6, "%s preserves at least six authored run keys" % motion.character_id)
		check(in_between_count == 12 - run_keys.size(), "%s fills its remaining run slots with real in-betweens" % motion.character_id)
		var ordered_keys := run_keys.duplicate()
		ordered_keys.sort()
		check(run_keys == ordered_keys, "%s keeps the source key-pose order instead of shuffling it" % motion.character_id)
		check(run_keys.back() <= (7 if motion.character_id == "xuanyi" else 6), "%s does not invent extra key poses" % motion.character_id)
	for motion in [xuan_motion, qing_motion]:
		for clip_name in [
			"idle", "run", "dash", "guard", "jump", "attack_1", "attack_2", "attack_3", "air",
			"cast", "ranged", "rise", "ultimate_pose", "ultimate_fx",
		]:
			var heights: Array[float] = []
			var clip_scale := float(motion.scales[clip_name])
			for entry: Dictionary in motion.clips[clip_name]:
				heights.append(float(entry["rect"][3]) * clip_scale)
			heights.sort()
			var median_height := heights[heights.size() / 2]
			if clip_name == "run":
				check(
					median_height >= 38.0 and median_height <= 48.0,
					"%s run stays lighter than the idle silhouette (%.1f)" % [motion.character_id, median_height]
				)
			else:
				check(
					median_height >= 42.0 and median_height <= 56.0,
					"%s %s stays in the existing-roster body-height band (%.1f)" % [motion.character_id, clip_name, median_height]
				)
			if clip_name in ["attack_1", "attack_2", "attack_3", "air", "cast", "ranged", "ultimate_fx"]:
				var idle_height := 47.0 * float(motion.scales["idle"])
				check(
					median_height <= idle_height - 7.0,
					"%s %s remains visibly lighter than idle (%.1f vs %.1f)" % [motion.character_id, clip_name, median_height, idle_height]
				)
	for id in ["xuanyi", "qingya"]:
		var run_duel := Duel.new()
		run_duel.players[0].select(4 if id == "xuanyi" else 5)
		run_duel.players[1].select(5 if id == "xuanyi" else 4)
		run_duel.players[0].x = 180
		run_duel.players[1].x = 360
		var run_motion = CharacterMotion.new(id)
		run_motion.advance(run_duel.players[0])
		run_duel.advance([{axis = -1}, {}])
		run_motion.advance(run_duel.players[0])
		check(
			run_duel.players[0].face == 1 and run_motion.facing == -1 and run_motion.clip == &"run",
			"%s running left follows movement instead of lock-on facing" % id
		)
		run_duel.advance([{axis = 1}, {}])
		run_motion.advance(run_duel.players[0])
		check(
			run_motion.facing == 1 and run_motion.clip == &"run",
			"%s running right follows movement direction" % id
		)
		var run_cycle := Duel.new()
		run_cycle.players[0].select(4 if id == "xuanyi" else 5)
		run_cycle.players[1].select(5 if id == "xuanyi" else 4)
		run_cycle.players[0].x = 180
		run_cycle.players[1].x = 420
		var stride_motion = CharacterMotion.new(id)
		stride_motion.advance(run_cycle.players[0])
		var stride_frames: Array[int] = []
		var stride_bobs: Array[float] = []
		var run_schedule: Array = stride_motion.RUN_FRAME_HOLD_TICKS[id] as Array
		var run_cycle_ticks := 0
		for hold in run_schedule:
			run_cycle_ticks += int(hold)
		var expected_cycle_ticks := 20 if id == "qingya" else 36
		check(run_cycle_ticks == expected_cycle_ticks, "%s run loop uses its intended cadence" % id)
		for tick in run_cycle_ticks:
			run_cycle.advance([{axis = 1}, {}])
			stride_motion.advance(run_cycle.players[0])
			stride_frames.append(stride_motion.frame)
			stride_bobs.append(stride_motion.visual_offset.y)
		var expected_stride: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
		var schedule_offset := 0
		for stride_index in expected_stride.size():
			var expected_frame := int(expected_stride[stride_index])
			for hold_tick in int(run_schedule[stride_index]):
				check(
					stride_frames[schedule_offset + hold_tick] == expected_frame,
					"%s stride frame %d follows the motion-paced limb pattern" % [id, stride_index]
				)
				check(
					is_equal_approx(stride_bobs[schedule_offset + hold_tick], float(stride_motion.RUN_BOB_OFFSETS[stride_index])),
					"%s stride frame %d raises the body on the alternating step" % [id, stride_index]
				)
			schedule_offset += int(run_schedule[stride_index])
		var bob_peaks := 0
		for bob_value in stride_motion.RUN_BOB_OFFSETS:
			if is_equal_approx(float(bob_value), -2.0):
				bob_peaks += 1
		check(bob_peaks == 2, "%s run bob completes exactly two smooth cycles per loop" % id)
	var sampled_fx: Dictionary = xuan_motion.effect_frame(&"fan_arc", 0.5)
	check(
		not sampled_fx.is_empty()
		and (sampled_fx["texture"] as AtlasTexture).atlas.resource_path.ends_with("combat_green_fx_atlas.png"),
		"runtime effects sample the supplied FX atlas"
	)
	for effect_name in [
		&"fan_arc", &"fan_afterimage", &"fan_impact", &"ranged_blade",
		&"ground_wave", &"cast_ring", &"fan_formation", &"ultimate_burst",
	]:
		check(xuan_motion.effects.has(String(effect_name)), "repaired Xuanyi effect %s" % effect_name)
		check(not xuan_motion.effect_frame(effect_name, 0.5).is_empty(), "repaired Xuanyi effect sample %s" % effect_name)
	for effect_name in [
		&"sword_arc", &"sword_afterimage", &"step_impact", &"ranged_sword_qi",
		&"ground_sword_wave", &"sword_clone", &"cast_mark", &"sword_rain", &"formation_burst",
	]:
		check(qing_motion.effects.has(String(effect_name)), "repaired Qingya effect %s" % effect_name)
		check(not qing_motion.effect_frame(effect_name, 0.5).is_empty(), "repaired Qingya effect sample %s" % effect_name)
	for id in ["xuanyi", "qingya"]:
		var ultimate_duel := Duel.new()
		ultimate_duel.players[0].select(4 if id == "xuanyi" else 5)
		ultimate_duel.players[0].energy = 100
		ultimate_duel.players[0].x = 160
		ultimate_duel.players[1].x = 270
		var ultimate_motion = CharacterMotion.new(id)
		var saw_pose := false
		var saw_burst := false
		for tick in 70 + int(Duel.CAST_HOLD.get(id, 0)):
			ultimate_duel.advance([{skill = tick == 0, ultimate = tick == 0}, {}])
			var fighter = ultimate_duel.players[0]
			if fighter.state == State.ATTACK and fighter.move == 5:
				ultimate_motion.advance(fighter)
				saw_pose = saw_pose or ultimate_motion.clip == &"ultimate_pose"
				saw_burst = saw_burst or ultimate_motion.clip == &"ultimate_fx"
		check(saw_pose and saw_burst, "%s ultimate switches from pose to supplied burst action" % id)
		for move_id in [1, 2, 3, 4, 8]:
			var sample_fighter = Duel.Fighter.new(160)
			sample_fighter.select(4 if id == "xuanyi" else 5)
			sample_fighter.energy = 100
			sample_fighter.begin(move_id)
			var paced_motion = CharacterMotion.new(id)
			var held_frames: Array[int] = []
			var last_frame := -1
			for age in range(1, int(sample_fighter.moves[move_id].end)):
				sample_fighter.age = age
				paced_motion.advance(sample_fighter)
				if paced_motion.frame != last_frame:
					held_frames.append(1)
					last_frame = paced_motion.frame
				else:
					held_frames[held_frames.size() - 1] += 1
			var shortest_hold := 999
			for hold in held_frames:
				shortest_hold = mini(shortest_hold, hold)
			check(
				held_frames.size() >= 2 and shortest_hold >= 6,
				"%s move %d keeps attack details readable (%d frames, shortest hold %d ticks)" % [
					id, move_id, held_frames.size(), shortest_hold
				]
			)


func combat() -> void:
	for kind in [4, 5]:
		var f = Duel.Fighter.new(160)
		f.select(kind)
		f.advance({burst = true}, 1)
		for tick in 7:
			f.advance({}, 1)
		check(f.cooldown > 0 and f.can_ranged(), "dash leaves rush available")
		f.buffer({ranged = true})
		f.advance({}, 1)
		check(f.move == 8 and f.rush_cooldown == f.moves[8].cooldown - 1 and f.cooldown == 4, "rush during dash cooldown")
		for tick in f.moves[8].end:
			f.advance({}, 1)
		var remaining: int = f.rush_cooldown
		f.advance({burst = true}, 1)
		check(f.dash > 0 and f.cooldown == 12 and remaining > 1, "dash during rush cooldown")
		check(f.rush_cooldown == remaining - 1 and not f.can_ranged(), "dash preserves rush cooldown")
	# Xuanyi: three-hit fan formation, fan cooldown, and five-hit ultimate.
	var d := Duel.new()
	d.players[0].select(4)
	d.players[0].x = 160
	d.players[1].x = 270
	_drive(d, [{skill = true}, {}], 70)
	check(d.players[1].health == 82, "Xuanyi fan formation hits 3 times (health=%d)" % d.players[1].health)

	d = Duel.new()
	d.players[0].select(4)
	d.players[0].x = 110
	d.players[1].x = 250
	var started_x: int = d.players[0].x
	var max_cooldown := 0
	for i in 45:
		d.advance([{ranged = i == 0}, {}])
		max_cooldown = maxi(max_cooldown, d.players[0].rush_cooldown)
	check(d.players[0].x == started_x, "Xuanyi throws from a stationary stance")
	check(max_cooldown > 0, "Xuanyi thrown fan enters cooldown")
	check(d.players[1].health <= 86, "Xuanyi thrown fan can connect")

	d = Duel.new()
	d.players[0].select(4)
	d.players[0].energy = 100
	d.players[0].x = 160
	d.players[1].x = 270
	_drive(d, [{skill = true, ultimate = true}, {}], 169)
	check(d.players[1].health == 60, "Xuanyi ultimate hits 5 times (health=%d)" % d.players[1].health)

	# Qingya: normals build sword intent; the next wind-return slash consumes it.
	d = Duel.new()
	d.players[0].select(5)
	d.players[0].x = 160
	d.players[1].x = 215
	for tick in 48:
		d.advance([{attack = tick in [0, 8, 15]}, {}])
	check(d.players[0].sword_intent == 2, "Qingya three-hit chain builds 2 sword intent")
	check(d.players[1].health < 100, "Qingya normal chain connects")

	d = Duel.new()
	d.players[0].select(5)
	d.players[0].energy = 50
	d.players[0].sword_intent = 2
	d.players[0].intent_ttl = 180
	d.players[0].x = 160
	d.players[1].x = 240
	_drive(d, [{skill = true}, {}], 50)
	check(d.players[0].cast_intent == 2, "Qingya wind slash consumes intent snapshot")
	check(d.players[1].health == 70, "enhanced Qingya skill deals 30 (health=%d)" % d.players[1].health)

	d = Duel.new()
	d.players[0].select(5)
	d.players[0].energy = 100
	d.players[0].x = 160
	d.players[1].x = 270
	_drive(d, [{skill = true, ultimate = true}, {}], 150)
	check(d.players[1].health == 50, "Qingya ultimate hits 5 times (health=%d)" % d.players[1].health)


func ai_profiles() -> void:
	var ai = AI.new(1, 4, 4201)
	for kind in [4, 5]:
		var fighter = Duel.Fighter.new(160)
		fighter.select(kind)
		var snapshot: Dictionary = ai._fighter_snapshot(fighter)
		var role: Dictionary = ai._role_strategy(snapshot)
		var expected := "xuanyi" if kind == 4 else "qingya"
		check(String(role.id) == expected, "%s AI role" % expected)
	var ranged_snapshot := {
		"self": {
			"kind": 4, "spirit": false, "can_ranged": true, "ink": {},
			"ink_cooldown": 0, "x": 160,
		},
		"gap": 110.0,
	}
	check(ai._ranged_score(ranged_snapshot, 110.0) > 0.0, "Xuanyi AI values blood step")
	check(ai._opponent_attack_type({"opponent": {"state": State.ATTACK, "current": {}, "move": 8, "kind": 4, "spirit": false}}) == "rush", "Xuanyi rush recognized")
	check(ai._opponent_attack_type({"opponent": {"state": State.ATTACK, "current": {}, "move": 8, "kind": 5, "spirit": false}}) == "rush", "Qingya rush recognized")


func arena_integration() -> void:
	var prefs = root.get_node("GameInput")
	var saved_solo: bool = prefs.solo
	var saved_roster: Array = prefs.roster.duplicate()
	var saved_xuanling: Array = prefs.xuanling.duplicate()
	prefs.solo = false
	prefs.roster = [4, 5]
	prefs.xuanling = [false, false]
	change_scene_to_file("res://scenes/arena.tscn")
	await scene_changed
	await process_frame
	var arena = current_scene
	check(arena.players[0].kind == 4 and arena.players[1].kind == 5, "arena selects new roster kinds")
	check(arena._fighter_character_id(arena.players[0]) == "xuanyi", "Xuanyi match id")
	check(arena._fighter_character_id(arena.players[1]) == "qingya", "Qingya match id")
	check(arena.costumes[0].get("is_atlas_motion") and arena.costumes[1].get("is_atlas_motion"), "arena uses atlas motion")
	await create_timer(0.08).timeout
	arena.stop_audio()
	arena.queue_free()
	# Allow the audio mixer to release stopped playbacks before SceneTree exits.
	await create_timer(0.1).timeout
	await process_frame
	prefs.solo = saved_solo
	prefs.roster = saved_roster
	prefs.xuanling = saved_xuanling


func run() -> void:
	profiles()
	motion_data()
	combat()
	ai_profiles()
	await arena_integration()
	print("NEW_CHARACTERS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
