extends RefCounted

const Fighter = preload("res://scripts/combat/fighter.gd")

const PROFILE := [
	{
		"name": "简单",
		"reaction": 24,
		"decision_min": 10,
		"decision_max": 14,
		"defense": 0.20,
		"combo": 0.25,
		"punish": 0.10,
		"mistake": 0.35,
		"habit": 0.0,
		"aggression": 0.48,
	},
	{
		"name": "普通",
		"reaction": 18,
		"decision_min": 8,
		"decision_max": 11,
		"defense": 0.40,
		"combo": 0.50,
		"punish": 0.30,
		"mistake": 0.20,
		"habit": 0.15,
		"aggression": 0.55,
	},
	{
		"name": "困难",
		"reaction": 13,
		"decision_min": 6,
		"decision_max": 9,
		"defense": 0.60,
		"combo": 0.75,
		"punish": 0.55,
		"mistake": 0.12,
		"habit": 0.35,
		"aggression": 0.63,
	},
	{
		"name": "专家",
		"reaction": 9,
		"decision_min": 5,
		"decision_max": 7,
		"defense": 0.75,
		"combo": 0.90,
		"punish": 0.75,
		"mistake": 0.06,
		"habit": 0.60,
		"aggression": 0.72,
	},
	{
		"name": "大师",
		"reaction": 6,
		"decision_min": 4,
		"decision_max": 6,
		"defense": 0.90,
		"combo": 0.98,
		"punish": 0.90,
		"mistake": 0.02,
		"habit": 0.85,
		"aggression": 0.80,
	},
]

var seat := 1
var difficulty := 1
var rng := RandomNumberGenerator.new()
var _queue: Array[Dictionary] = []
var _last_tick := -1
var _next_decision_tick := 0
var _last_action: StringName = &"wait"
var _last_axis := 0
var _intent_until := 0
var _chain_key := ""
var _chain_allowed := false
var _observed_frames := 0
var _observed_attacks := 0
var _observed_guards := 0
var _observed_gap := 320.0
var _common_move_counts: Dictionary = {}
var _last_learned_attack_tick := -1


func _init(p_seat := 1, p_difficulty := 1, seed_value := 1) -> void:
	seat = clampi(p_seat, 0, 1)
	difficulty = clampi(p_difficulty, 0, PROFILE.size() - 1)
	rng.seed = maxi(1, seed_value)


func reset(seed_value := 1) -> void:
	rng.seed = maxi(1, seed_value)
	_queue.clear()
	_last_tick = -1
	_next_decision_tick = 0
	_last_action = &"wait"
	_last_axis = 0
	_intent_until = 0
	_chain_key = ""
	_chain_allowed = false
	_observed_frames = 0
	_observed_attacks = 0
	_observed_guards = 0
	_observed_gap = 320.0
	_common_move_counts.clear()
	_last_learned_attack_tick = -1


func profile() -> Dictionary:
	return PROFILE[difficulty]


static func profile_for(level: int) -> Dictionary:
	return PROFILE[clampi(level, 0, PROFILE.size() - 1)]


func think(duel) -> Dictionary:
	if duel == null or duel.result != "":
		return {}
	var now := int(duel.tick)
	if now != _last_tick:
		_last_tick = now
		_queue.append(_capture(duel))
		var delay := int(profile()["reaction"])
		while _queue.size() > delay + 1:
			_learn(_queue.pop_front())
	if _queue.size() < int(profile()["reaction"]) + 1:
		return {}

	var observed: Dictionary = _queue[0]
	var chain := _chain_input(observed)
	if not chain.is_empty():
		return chain

	if now < _next_decision_tick:
		return _current_input(now, false, observed)

	_next_decision_tick = now + rng.randi_range(
		int(profile()["decision_min"]),
		int(profile()["decision_max"])
	)
	var action := _choose_action(observed)
	_last_action = action
	_intent_until = now + _intent_duration(action)
	return _current_input(now, true, observed)


func _capture(duel) -> Dictionary:
	var me: Fighter = duel.players[seat]
	var opponent: Fighter = duel.players[1 - seat]
	return {
		"tick": int(duel.tick),
		"gap": int(opponent.x - me.x),
		"self": _fighter_snapshot(me),
		"opponent": _fighter_snapshot(opponent),
	}


func _fighter_snapshot(p: Fighter) -> Dictionary:
	var current: Dictionary = p.moves.get(p.move, {})
	return {
		"kind": p.kind,
		"spirit": p.spirit,
		"x": p.x,
		"y": p.y,
		"state": p.state,
		"move": p.move,
		"age": p.age,
		"health": p.health,
		"energy": p.energy,
		"confirmed": p.confirmed,
		"hits": p.hits,
		"guard_window": p.guard_window,
		"ink_cooldown": p.ink_cooldown,
		"ink": p.ink.duplicate(true),
		"can_ranged": p.can_ranged(),
		"attack_reach": int(p.moves.get(1, {}).get("reach", 50)),
		"skill_reach": int(p.moves.get(4, {}).get("reach", 50)),
		"ultimate_reach": int(p.moves.get(5, {}).get("reach", 120)),
		"current": current.duplicate(true),
	}


func _learn(snapshot: Dictionary) -> void:
	var opponent: Dictionary = snapshot["opponent"]
	_observed_frames += 1
	_observed_gap = lerpf(
		_observed_gap,
		absf(float(snapshot["gap"])),
		0.08
	)
	if int(opponent["state"]) in [Fighter.State.GUARD, Fighter.State.BLOCK]:
		_observed_guards += 1
	if int(opponent["state"]) == Fighter.State.ATTACK \
			and int(opponent["age"]) == 1 \
			and int(snapshot["tick"]) != _last_learned_attack_tick:
		_observed_attacks += 1
		_last_learned_attack_tick = int(snapshot["tick"])
		var move := int(opponent["move"])
		_common_move_counts[move] = int(_common_move_counts.get(move, 0)) + 1


func _choose_action(snapshot: Dictionary) -> StringName:
	var me: Dictionary = snapshot["self"]
	var opponent: Dictionary = snapshot["opponent"]
	if int(me["state"]) != Fighter.State.FREE:
		return &"wait"

	var gap := absf(float(snapshot["gap"]))
	var attack_reach := float(me["attack_reach"])
	var threat := _threat_strength(snapshot)
	var vulnerable := _vulnerability(snapshot)
	var hp01 := clampf(float(me["health"]) / 100.0, 0.0, 1.0)
	var profile_data := profile()
	var scores: Dictionary = {}

	var approach := 0.42
	if gap > attack_reach - 8.0:
		approach += clampf(gap / 420.0, 0.0, 0.30)
	else:
		approach -= 0.16
	if threat > 0.0:
		approach -= threat * 0.20
	scores[&"approach"] = approach

	if gap < 210.0:
		scores[&"retreat"] = clampf(
			(1.0 - hp01) * 0.22 + threat * 0.46,
			0.0,
			0.78
		)
	if gap > 145.0:
		scores[&"dash"] = 0.38 + clampf(gap / 500.0, 0.0, 0.32)

	if gap <= attack_reach + 28.0:
		var attack_score := 0.48 + float(profile_data["aggression"]) * 0.34
		attack_score += clampf(1.0 - gap / (attack_reach + 30.0), 0.0, 1.0) * 0.12
		if _is_guard(opponent):
			attack_score -= 0.22
		if vulnerable > 0.0:
			var punish_key := "%d:%d:%d" % [
				int(opponent["move"]),
				int(opponent["age"]),
				int(opponent["state"]),
			]
			if _roll_once(punish_key, float(profile_data["punish"])):
				attack_score += 0.22 + vulnerable * 0.18
		scores[&"attack"] = attack_score

	if int(me["energy"]) >= 50 \
			and gap <= float(me["skill_reach"]) + 42.0:
		var skill_score := 0.40
		if int(me["kind"]) == 3 or bool(me["spirit"]):
			skill_score += 0.08
		if vulnerable > 0.0:
			skill_score += vulnerable * 0.08
		scores[&"skill"] = skill_score

	if int(me["energy"]) >= 100 \
			and gap <= float(me["ultimate_reach"]) + 48.0:
		var ultimate_score := 0.48 + float(profile_data["aggression"]) * 0.15
		if vulnerable > 0.0:
			ultimate_score += 0.12 + vulnerable * 0.10
		scores[&"ultimate"] = ultimate_score

	var ranged_score := _ranged_score(snapshot, gap)
	if ranged_score > 0.0:
		scores[&"ranged"] = ranged_score

	if threat > 0.0:
		var defense_chance := clampf(
			float(profile_data["defense"]) * (0.78 + _habit_bonus()),
			0.0,
			0.98
		)
		var threat_key := "%d:%d" % [int(opponent["move"]), int(snapshot["tick"]) / 6]
		if _roll_once("guard:" + threat_key, defense_chance):
			scores[&"guard"] = 0.62 + threat * 0.32
		if int(opponent["move"]) == 8 and gap > 78.0:
			scores[&"jump"] = 0.48 + threat * 0.18
	elif gap < attack_reach + 42.0:
		# Stronger agents sometimes pre-empt rather than waiting for an active hitbox.
		var anticipation := 0.08 + float(profile_data["defense"]) * 0.08
		if rng.randf() < anticipation:
			scores[&"guard"] = 0.36

	scores[&"wait"] = 0.08
	if scores.is_empty():
		return &"approach"

	var best_action: StringName = &"wait"
	var best_score := -1000.0
	var mistake := float(profile_data["mistake"])
	for action: StringName in scores:
		if action == &"guard" and bool(scores[action] <= 0.0):
			continue
		var score := float(scores[action])
		score += rng.randf_range(-mistake * 0.52, mistake * 0.68)
		if action == _last_action and score > 0.0:
			score += 0.06
		if score > best_score:
			best_score = score
			best_action = action
	return best_action


func _threat_strength(snapshot: Dictionary) -> float:
	var opponent: Dictionary = snapshot["opponent"]
	if int(opponent["state"]) != Fighter.State.ATTACK:
		return 0.0
	var spec: Dictionary = opponent["current"]
	var age := int(opponent["age"])
	var start := int(spec.get("start", 1))
	var active := int(spec.get("active", 1))
	if age < start - 3 or age > start + active + 2:
		return 0.0
	var reach := float(spec.get("reach", 58))
	var gap := absf(float(snapshot["gap"]))
	if gap > reach + 44.0:
		return 0.0
	if age < start:
		return clampf(0.62 + float(start - age) * 0.035, 0.0, 0.9)
	return clampf(1.0 - float(age - start) / float(maxi(1, active + 3)), 0.45, 1.0)


func _vulnerability(snapshot: Dictionary) -> float:
	var opponent: Dictionary = snapshot["opponent"]
	var state := int(opponent["state"])
	if state in [Fighter.State.STUN, Fighter.State.BLOCK]:
		return 1.0
	if state in [Fighter.State.DOWN, Fighter.State.RISE]:
		return 0.65
	if state == Fighter.State.ATTACK:
		var spec: Dictionary = opponent["current"]
		var age := int(opponent["age"])
		var end := int(spec.get("end", 24))
		if age > int(spec.get("start", 1)) + int(spec.get("active", 1)):
			return clampf(float(age - end + 12) / 12.0, 0.35, 0.9)
	return 0.0


func _ranged_score(snapshot: Dictionary, gap: float) -> float:
	var me: Dictionary = snapshot["self"]
	var ink: Dictionary = me["ink"]
	if int(me["kind"]) == 3:
		if not ink.is_empty() and not bool(ink.get("swapped", false)) and bool(me["can_ranged"]):
			if gap < 72.0 and absf(float(me["x"]) - float(ink.get("x", me["x"]))) > 32.0:
				return 0.88
		if int(me["ink_cooldown"]) == 0 and gap >= 54.0 and gap <= 205.0:
			return 0.58
		return 0.0
	if int(me["kind"]) == 2 and not bool(me["spirit"]):
		if gap >= 105.0 and gap <= 360.0:
			return 0.72
		return 0.0
	if bool(me["spirit"]) and gap > 92.0 and gap < 218.0:
		return 0.66
	return 0.0


func _chain_input(snapshot: Dictionary) -> Dictionary:
	var me: Dictionary = snapshot["self"]
	if int(me["state"]) != Fighter.State.ATTACK or not bool(me["confirmed"]):
		return {}
	var move := int(me["move"])
	var spec: Dictionary = me["current"]
	if int(spec.get("link", 0)) == 0:
		return {}
	var key := "%d:%d:%d" % [move, int(me["hits"]), int(me["age"]) / 3]
	if key != _chain_key:
		_chain_key = key
		_chain_allowed = rng.randf() < float(profile()["combo"])
	if not _chain_allowed:
		return {}
	if int(me["kind"]) == 3 and move == 2 and int(me["energy"]) >= 50:
		return {"skill": true}
	if int(me["kind"]) == 1 and move in [1, 2, 3]:
		return {"attack": true}
	if bool(me["spirit"]) and move in [1, 2, 3]:
		return {"attack": true}
	if int(me["kind"]) == 2 and move in [1, 2, 3]:
		return {"attack": true}
	if int(me["kind"]) == 3 and move in [1, 2]:
		return {"attack": true}
	return {}


func _current_input(now: int, emit_button: bool, snapshot: Dictionary) -> Dictionary:
	if now > _intent_until and _last_action == &"guard":
		_last_action = &"wait"
		_last_axis = 0
	var gap := int(snapshot.get("gap", 0))
	var result: Dictionary = {}
	match _last_action:
		&"approach":
			_last_axis = signi(gap)
			result.axis = _last_axis
		&"retreat":
			_last_axis = -signi(gap)
			result.axis = _last_axis
		&"dash":
			result.axis = signi(gap)
			if emit_button:
				result.burst = true
		&"jump":
			result.axis = signi(gap)
			if emit_button:
				result.jump = true
		&"guard":
			result.guard = true
		&"attack":
			if emit_button:
				result.attack = true
		&"skill":
			if emit_button:
				result.skill = true
		&"ultimate":
			if emit_button:
				result.skill = true
				result.ultimate = true
		&"ranged":
			if emit_button:
				result.ranged = true
		_:
			result.axis = 0
	return result


func _intent_duration(action: StringName) -> int:
	match action:
		&"guard":
			return 10 + difficulty * 2
		&"dash", &"jump", &"attack", &"skill", &"ultimate", &"ranged":
			return 2
		_:
			return 6


func _roll_once(key: String, chance: float) -> bool:
	if key.is_empty():
		return rng.randf() < chance
	if key == _chain_key:
		return _chain_allowed
	# Reuse the combo cache only for combo keys. Other decisions remain independent.
	return rng.randf() < chance


func _habit_bonus() -> float:
	if _observed_frames <= 0:
		return 0.0
	var attack_rate := float(_observed_attacks) * 10.0 / float(_observed_frames)
	var guard_rate := float(_observed_guards) / float(_observed_frames)
	var pattern := clampf(attack_rate * 0.55 + guard_rate * 0.25, 0.0, 1.0)
	return float(profile()["habit"]) * pattern


func _is_guard(snapshot: Dictionary) -> bool:
	return int(snapshot["state"]) in [Fighter.State.GUARD, Fighter.State.BLOCK]
