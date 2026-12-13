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
	check(_deterministic_digest(4, 99173) != _deterministic_digest(4, 99174), "seed changes behavior")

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
