extends SceneTree

const Teardown = preload("res://tests/support/arena_teardown.gd")

const AIController = preload("res://scripts/combat/ai_controller.gd")
const BoxerGoal6AI = preload("res://scripts/combat/boxer_six_frame_guard_ai.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", label)


func _run() -> void:
	var prefs := root.get_node("GameInput")
	_check(prefs.AI_LEVEL_NAMES.size() == 6, "six CPU difficulties are registered")
	_check(prefs.AI_LEVEL_NAMES[5] == "地狱" and prefs.AI_LEVEL_CODES[5] == "HELL",
		"difficulty index 5 is Hell")
	_check(prefs.ai_level_name(5) == "地狱", "Hell difficulty has a display name")
	var master := AIController.profile_for(4)
	var hell := AIController.profile_for(5)
	_check(String(hell["name"]) == "地狱", "Hell profile is selectable by index")
	_check(int(hell["reaction"]) < int(master["reaction"]), "Hell observes faster than Master")
	_check(float(hell["defense"]) > float(master["defense"]) and float(hell["mistake"]) < float(master["mistake"]),
		"Hell defends more reliably than Master")
	var base := AIController.new(1, 5, 123)
	_check(base.difficulty == 5 and base._reaction_frames() == 4, "base controller accepts the sixth difficulty")

	var original := [prefs.solo, prefs.roster.duplicate(), prefs.xuanling.duplicate(), prefs.ai_level, prefs.map_id]
	prefs.solo = true
	prefs.roster = [2, 1]
	prefs.xuanling = [false, false]
	prefs.ai_level = 5
	prefs.map_id = 0
	var arena = (load("res://scenes/arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	await process_frame
	_check(arena.combat_ai is BoxerGoal6AI, "Hell boxer selects the uploaded six-frame guard controller")
	if arena.combat_ai is BoxerGoal6AI:
		var boxer = arena.combat_ai as BoxerGoal6AI
		_check(boxer.difficulty == 5, "Hell boxer keeps difficulty index 5")
		_check(boxer.six_frame_guard_enabled, "Hell enables six-frame guard")
		_check(boxer.pressure_enabled and boxer.pressure_reaction_frames == 1,
			"Hell enables one-frame pressure observation")
		_check(boxer.pressure_decision_min == 1 and boxer.pressure_decision_max == 2,
			"Hell uses one-to-two-frame decisions")
		_check(boxer.block_reply and boxer.ultimate_policy == &"reward",
			"Hell keeps block reply and rewarded ultimate policy")
		_check(not boxer.jump_projectile and not boxer.collect_attempts,
			"Hell disables generic projectile jumping and diagnostic collection")
		_check(arena.duel.matrix_audit, "Hell boxer enables contact diagnostics")
		arena.players[0].x = 260
		arena.players[1].x = 380
		for frame in 40:
			var ai_input: Dictionary = arena.combat_ai.think(arena.duel)
			arena._advance_match([{"ranged": frame == 0}, ai_input])
			if arena.duel.result != "":
				break
		_check(int(boxer.six_frame_guard_stats.get("recognized", 0)) > 0,
			"Hell boxer recognizes Naruto shuriken through the live arena")
		_check(int(boxer.six_frame_guard_stats.get("exact_effect", 0)) > 0,
			"Hell boxer enters guard on the sixth logical frame")

	prefs.roster = [2, 0]
	prefs.xuanling = [false, false]
	arena._restart()
	await process_frame
	_check(not arena.combat_ai is BoxerGoal6AI and arena.combat_ai.difficulty == 5,
		"non-boxer opponents use the stronger generic Hell controller")
	_check(not arena.combat_ai._params_injected, "generic Hell ZJ does not receive Xuanling weights")
	prefs.xuanling = [false, true]
	arena._restart()
	await process_frame
	arena.combat_ai._refresh_active_mode(arena.duel)
	_check(arena.combat_ai.difficulty == 5 and arena.combat_ai._params_injected,
		"Hell Xuanling automatically loads packaged PSO parameters")
	_check(arena.combat_ai._is_xuanling_active and String(arena.combat_ai.profile().get("name", "")) == "玄玲-PSO",
		"packaged PSO profile is active for Hell Xuanling")
	_check(int(arena.combat_ai.profile()["reaction"]) == 1, "packaged PSO reaction is fixed to schema value 1")
	_check(absf(float(arena.combat_ai._params["profile.aggression"]) - 0.5954565542) < 0.000001
		and absf(float(arena.combat_ai._params["role.ideal_min"]) - 260.0558522932) < 0.000001,
		"Hell Xuanling uses the trained champion values")
	prefs.ai_level = 4
	arena._restart()
	await process_frame
	arena.combat_ai._refresh_active_mode(arena.duel)
	_check(not arena.combat_ai._params_injected and not arena.combat_ai._is_xuanling_active,
		"Master Xuanling keeps the ordinary controller unless weights are explicitly supplied")
	await Teardown.release(arena, arena)
	prefs.solo = original[0]
	prefs.roster = original[1]
	prefs.xuanling = original[2]
	prefs.ai_level = original[3]
	prefs.map_id = original[4]
	print("HELL_MODE_TESTS checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
