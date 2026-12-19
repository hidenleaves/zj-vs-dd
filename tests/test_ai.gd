extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const AI = preload("res://scripts/combat/ai_controller.gd")
const Protocol = preload("res://scripts/net/protocol.gd")

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _initialize() -> void:
	call_deferred("run")


func _new_duel(kind := 3) -> Duel:
	var duel := Duel.new()
	duel.players[0].select(kind, kind == 0)
	duel.players[1].select(kind, kind == 0)
	return duel


func _first_action_tick(level: int) -> int:
	var duel := _new_duel()
	var ai := AI.new(1, level, 7000 + level)
	for tick in 120:
		var input: Dictionary = ai.think(duel)
		if not input.is_empty():
			return int(duel.tick)
		duel.advance([{}, input])
	return -1


func _deterministic_digest(level: int, seed_value: int) -> int:
	var duel := _new_duel()
	var ai := AI.new(1, level, seed_value)
	for tick in 420:
		if duel.result != "":
			break
		duel.advance([{}, ai.think(duel)])
	return Protocol.digest(duel)


func _snapshot_for(character: int, opponent_character: int) -> Dictionary:
	var duel := Duel.new()
	var self_kind: int = [0, 1, 0, 2, 3][character]
	var opponent_kind: int = [0, 1, 0, 2, 3][opponent_character]
	duel.players[1].select(self_kind, character == 2)
	duel.players[0].select(opponent_kind, opponent_character == 2)
	duel.players[0].x = 230
	duel.players[1].x = 320
	var ai := AI.new(1, 4, 55401)
	return ai._capture(duel)


func run() -> void:
	var previous := -1
	for level in AI.PROFILE.size():
		var profile: Dictionary = AI.profile_for(level)
		check(int(profile["reaction"]) < 30, "reaction configured")
		if previous >= 0:
			check(int(profile["reaction"]) < previous, "reaction gets faster")
		previous = int(profile["reaction"])
		check(float(profile["combo"]) > 0.0 and float(profile["combo"]) <= 1.0, "combo rate")
		check(float(profile["defense"]) > 0.0 and float(profile["defense"]) <= 1.0, "defense rate")

	var first_simple := _first_action_tick(0)
	var first_master := _first_action_tick(4)
	check(first_simple > first_master, "simple reacts later than master")
	check(first_master >= 6, "master still observes delayed state")
	check(_deterministic_digest(4, 99173) == _deterministic_digest(4, 99173), "seed is deterministic")
	var seed_digests: Dictionary = {}
	for seed_value in range(99173, 99183):
		seed_digests[_deterministic_digest(4, seed_value)] = true
	check(seed_digests.size() > 1, "different seeds explore behavior")

	var forecast_duel := _new_duel(3)
	var forecast_ai := AI.new(1, 4, 8817)
	forecast_duel.players[0].state = Duel.Fighter.State.ATTACK
	forecast_duel.players[0].move = 4
	forecast_duel.players[0].age = 2
	forecast_duel.players[0].x = 230
	forecast_duel.players[1].x = 300
	forecast_duel.tick = 0
	var forecast_snapshot := forecast_ai._capture(forecast_duel)
	var forecast: Dictionary = forecast_ai._forecast_attack(forecast_snapshot, 6)
	check(not forecast.is_empty(), "master forecasts visible attack")
	check(int(forecast.get("active_in", -99)) == -1, "master projects startup through delay")
	check(bool(forecast.get("in_range", false)), "forecast checks attack range")
	var defense_action := forecast_ai._master_tactical_action(
		forecast_snapshot,
		6,
		absf(float(forecast_snapshot["gap"])),
		0.9
	)
	check(defense_action in [&"guard", &"jump", &"retreat", &"attack", &"approach"], "master answers forecast")

	var punish_duel := _new_duel(3)
	var punish_ai := AI.new(1, 4, 991)
	punish_duel.players[0].state = Duel.Fighter.State.ATTACK
	punish_duel.players[0].move = 4
	punish_duel.players[0].age = 13
	punish_duel.players[0].contact = false
	punish_duel.players[0].confirmed = false
	punish_duel.players[0].x = 250
	punish_duel.players[1].x = 310
	punish_duel.players[1].energy = 100
	punish_duel.tick = 0
	var punish_snapshot := punish_ai._capture(punish_duel)
	var punish_action: StringName = &""
	for decision_tick in 20:
		punish_action = punish_ai._master_punish_action(
			punish_snapshot,
			decision_tick,
			absf(float(punish_snapshot["gap"]))
		)
		if punish_action != &"":
			break
	check(punish_action in [&"attack", &"skill", &"ultimate"], "master selects reachable recovery punish")

	var habit_ai := AI.new(1, 4, 7781)
	var boxer_snapshot := _snapshot_for(4, 1)
	var naruto_snapshot := _snapshot_for(4, 3)
	for event in 18:
		habit_ai.habits.record_habit_event(boxer_snapshot, &"guard")
	for event in 18:
		habit_ai.habits.record_habit_event(naruto_snapshot, &"attack")
	var boxer_prediction := habit_ai.habits.opponent_probabilities(boxer_snapshot)
	var naruto_prediction := habit_ai.habits.opponent_probabilities(naruto_snapshot)
	check(StringName(boxer_prediction[&"top"]) == &"guard", "habit model distinguishes boxer guard pattern")
	check(StringName(naruto_prediction[&"top"]) == &"attack", "habit model distinguishes Naruto attack pattern")

	var role_ai := AI.new(1, 4, 77)
	var role_ids: Dictionary = {}
	for character in 5:
		var kind: int = [0, 1, 0, 2, 3][character]
		var me := Duel.Fighter.new(160)
		me.select(kind, character == 2)
		var snapshot := role_ai._fighter_snapshot(me)
		var role := role_ai._role_strategy(snapshot)
		role_ids[String(role["id"])] = true
	check(role_ids.size() == 5, "five characters have distinct strategy profiles")

	var valid_keys := {
		"axis": true,
		"jump": true,
		"burst": true,
		"attack": true,
		"guard": true,
		"ranged": true,
		"skill": true,
		"ultimate": true,
	}
	for level in AI.PROFILE.size():
		for character in 5:
			var kind: int = [0, 1, 0, 2, 3][character]
			var duel := _new_duel(kind)
			var ai := AI.new(1, level, 12000 + level * 40 + kind)
			duel.players[0].select(kind, character == 2)
			duel.players[1].select(kind, character == 2)
			for tick in 150:
				var input: Dictionary = ai.think(duel)
				for key: Variant in input:
					check(valid_keys.has(String(key)), "valid input key")
				duel.advance([{}, input])
			check(duel.tick > 100, "match progresses")

	print("AI checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
