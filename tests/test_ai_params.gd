extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const AI = preload("res://scripts/combat/ai_controller.gd")
const AIParams = preload("res://scripts/combat/ai_params.gd")
const StagePlatforms = preload("res://scripts/combat/stage_platforms.gd")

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
	var defaults: Dictionary = AIParams.defaults()
	check(defaults.size() >= 300, "schema loaded with full parameter catalog")
	check(int(defaults.get("profile.reaction", -1)) == 5, "reaction fixed to 5 frames")
	var reaction_meta: Dictionary = AIParams.meta("profile.reaction")
	check(not bool(reaction_meta.get("optimize", true)), "reaction excluded from PSO")
	var merged := AIParams.merge({
		"profile.reaction": 99,
		"profile.decision_min": 9,
		"profile.decision_max": 4,
		"role.ideal_min": 120.0,
		"role.ideal_max": 100.0,
	})
	check(int(merged["profile.reaction"]) == 5, "reaction cannot exceed fixed cap")
	check(int(merged["profile.decision_max"]) >= int(merged["profile.decision_min"]), "decision interval repaired")
	check(float(merged["role.ideal_max"]) > float(merged["role.ideal_min"]), "ideal distance repaired")

	var ai := AI.new(0, 4, 12345)
	ai.configure_params({
		"role.ideal_min": 100.0,
		"profile.aggression": 0.7,
		"matchup.default.retreat_bias": 0.05,
		"map.0.jump_bias": 0.03,
		"reaction.projectile.guard_bias": 0.04,
	})
	var duel := Duel.new()
	duel.players[0].select(0, true)
	duel.players[1].select(2, false)
	duel.players[1].state = Duel.Fighter.State.ATTACK
	duel.players[1].move = 8
	duel.players[1].age = 4
	ai._refresh_active_mode(duel)
	check(bool(ai._is_xuanling_active), "xuanling params active on xuanling")
	check(int(ai.profile()["reaction"]) == 5, "active xuanling profile uses fixed reaction 5")
	check(absf(float(ai.profile()["aggression"]) - 0.7) < 0.0001, "profile override applied")
	var snap: Dictionary = ai._capture(duel)
	check(String(ai._opponent_attack_type(snap)) == "projectile", "move 8 non-spirit classified projectile")
	check(String(ai._opponent_role_id(snap)) == "naruto", "opponent role detected")
	check(absf(ai._reaction_bias("projectile", "guard_bias") - 0.04) < 0.0001, "reaction bias read")
	check(absf(ai._map_value(snap, "jump_bias") - 0.03) < 0.0001, "map-specific bias read")

	# Randomized opponent profile overrides apply to non-Xuanling characters too.
	var opp_ai := AI.new(1, 4, 333)
	opp_ai.configure_params({
		"behavior.reaction": 17,
		"behavior.defense": 0.45,
		"behavior.aggression": 0.62,
	}, true)
	var opp_duel := Duel.new()
	opp_duel.players[0].select(0, true)
	opp_duel.players[1].select(1, false)
	opp_ai._refresh_active_mode(opp_duel)
	check(bool(opp_ai._generic_profile_active), "generic opponent profile flag active")
	check(int(opp_ai.profile()["reaction"]) == 17, "opponent reaction override applied")
	check(absf(float(opp_ai.profile()["defense"]) - 0.45) < 0.0001, "opponent defense override applied")
	check(absf(float(opp_ai.profile()["aggression"]) - 0.62) < 0.0001, "opponent aggression override applied")

	# Perfect guard timing: with a full-weight attempt and active_in=1 the AI presses guard now.
	var pg_ai := AI.new(0, 4, 444)
	pg_ai.configure_params({"perfect.chance": 1.0, "perfect.weight": 0.0, "profile.defense": 0.9})
	var pg_duel := Duel.new()
	pg_duel.players[0].select(0, true)
	pg_duel.players[1].select(1, false)
	pg_duel.players[1].x = 320
	pg_duel.players[0].x = 360
	pg_duel.players[1].state = Duel.Fighter.State.ATTACK
	pg_duel.players[1].move = 1
	pg_duel.players[1].age = int(pg_duel.players[1].moves[1].get("start", 5)) - 1
	pg_ai._refresh_active_mode(pg_duel)
	var pg_snapshot: Dictionary = pg_ai._capture(pg_duel)
	var pg_input: Dictionary = pg_ai._perfect_guard_input(pg_snapshot, int(pg_duel.tick), pg_duel)
	check(bool(pg_input.get("guard", false)), "perfect guard press scheduled")
	check(bool(AIParams.defaults().has("perfect.chance")), "perfect guard chance parameter present")
	check(bool(AIParams.defaults().has("perfect.weight")), "perfect guard weight parameter present")

	# Unknown opponent falls back to generic default instead of failing.
	duel.players[1].kind = 99
	duel.players[1].spirit = false
	var unknown_snap: Dictionary = ai._capture(duel)
	check(String(ai._opponent_role_id(unknown_snap)) == "default", "unknown opponent uses default role")
	check(absf(ai._matchup_value(unknown_snap, "retreat_bias") - 0.05) < 0.0001,
		"unknown opponent default matchup applied")

	# Xuanling-specific move classification.
	var xuan_ai := AI.new(0, 4, 222)
	var x_duel := Duel.new()
	x_duel.players[0].select(0, true)
	x_duel.players[1].select(0, true)
	x_duel.players[1].state = Duel.Fighter.State.ATTACK
	x_duel.players[1].move = 8
	var x_snap: Dictionary = xuan_ai._capture(x_duel)
	check(String(xuan_ai._opponent_attack_type(x_snap)) == "low_wave", "spirit move 8 classified low_wave")
	check(String(xuan_ai._opponent_role_id(x_snap)) == "xuanling", "spirit opponent detected")

	# Map/platform features.
	var map_duel := Duel.new()
	map_duel.players[0].select(0, true)
	map_duel.players[1].select(1, false)
	map_duel.map_id = 1
	map_duel.platforms = StagePlatforms.for_map(1)
	map_duel.players[0].x = 100
	map_duel.players[0].support_y = -72
	map_duel.players[0].grounded = true
	map_duel.players[0].y = -72
	var map_snap: Dictionary = xuan_ai._capture(map_duel)
	check(int(map_snap["map_id"]) == 1, "map id captured")
	check(int(map_snap["platform_count"]) == 4, "platform count captured")
	check(bool(map_snap["self_on_platform"]), "on-platform feature captured")
	check(float(map_snap["platform_edge_dist"]) < 9999.0, "platform edge distance computed")

	# Full short match with configured Xuanling vs boxer on a platform map.
	var match_duel := Duel.new()
	match_duel.map_id = 3
	match_duel.platforms = StagePlatforms.for_map(3)
	match_duel.players[0].select(0, true)
	match_duel.players[1].select(1, false)
	var p_ai := AI.new(0, 4, 9001)
	p_ai.configure_params({"role.ranged_bias": 0.15, "profile.reaction": 5})
	var o_ai := AI.new(1, 4, 9002)
	var valid_keys := {
		"axis": true, "jump": true, "burst": true, "attack": true,
		"guard": true, "ranged": true, "skill": true, "ultimate": true,
	}
	for tick in 240:
		if match_duel.result != "":
			break
		var input: Dictionary = p_ai.think(match_duel)
		for key: Variant in input:
			check(valid_keys.has(String(key)), "configured AI emits valid input key")
		match_duel.advance([input, o_ai.think(match_duel)])
	check(match_duel.tick > 100, "configured AI match progresses")

	print("AI_PARAM checks=%d failures=%d params=%d" % [checks, failures, defaults.size()])
	quit(1 if failures else 0)
