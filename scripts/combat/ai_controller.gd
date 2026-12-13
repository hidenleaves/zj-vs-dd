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
		"decision_min": 5,
		"decision_max": 7,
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
var advanced_master := true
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
var _habit_by_bucket: Dictionary = {}
var _last_observed_x := 0
var _last_observed_gap := 0
var _last_observed_state := -1
var _last_observed_move := -1
var _last_observed_y := 0
var last_trace: Dictionary = {}
var decision_counts: Dictionary = {}
var trace_counts: Dictionary = {}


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
	_habit_by_bucket.clear()
	_last_observed_x = 0
	_last_observed_gap = 0
	_last_observed_state = -1
	_last_observed_move = -1
	_last_observed_y = 0
	last_trace.clear()
	decision_counts.clear()
	trace_counts.clear()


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

	_next_decision_tick = now + _decision_interval(observed)
	var action := _choose_action(observed, now)
	decision_counts[action] = int(decision_counts.get(action, 0)) + 1
	var trace_reason := StringName(last_trace.get("reason", "unknown"))
	trace_counts[trace_reason] = int(trace_counts.get(trace_reason, 0)) + 1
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


func _decision_interval(snapshot: Dictionary) -> int:
	var low := int(profile()["decision_min"])
	var high := int(profile()["decision_max"])
	return rng.randi_range(low, high)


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
		"contact": p.contact,
		"hits": p.hits,
		"air_used": p.air_used,
		"lock": p.lock,
		"vy": p.vy,
		"guard_window": p.guard_window,
		"ink_cooldown": p.ink_cooldown,
		"ink": p.ink.duplicate(true),
		"can_ranged": p.can_ranged(),
		"attack_reach": int(p.moves.get(1, {}).get("reach", 50)),
		"attack_start": int(p.moves.get(1, {}).get("start", 4)),
		"skill_reach": int(p.moves.get(4, {}).get("reach", 50)),
		"skill_start": int(p.moves.get(4, {}).get("start", 10)),
		"ultimate_reach": int(p.moves.get(5, {}).get("reach", 120)),
		"ultimate_start": int(p.moves.get(5, {}).get("start", 13)),
		"ranged_start": int(p.moves.get(8, {}).get("start", 7)),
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
	_record_observed_habit(snapshot)


func _record_observed_habit(snapshot: Dictionary) -> void:
	var opponent: Dictionary = snapshot["opponent"]
	var state := int(opponent["state"])
	var move := int(opponent["move"])
	var y := int(opponent["y"])
	var x := int(opponent["x"])
	var gap := int(snapshot["gap"])
	var event: StringName = &""
	if state == Fighter.State.ATTACK and int(opponent["age"]) == 1:
		if move == 5:
			event = &"ultimate"
		elif move == 4:
			event = &"skill"
		elif move == 8:
			event = &"ranged"
		else:
			event = &"attack"
	elif state in [Fighter.State.GUARD, Fighter.State.BLOCK] \
			and _last_observed_state not in [Fighter.State.GUARD, Fighter.State.BLOCK]:
		event = &"guard"
	elif state == Fighter.State.DASH and _last_observed_state != Fighter.State.DASH:
		event = &"dash"
	elif y < 0 and _last_observed_y >= 0:
		event = &"jump"
	elif state == Fighter.State.FREE and absi(x - _last_observed_x) >= 2 \
			and _observed_frames % 8 == 0:
		var toward := signi(_last_observed_gap)
		if signi(x - _last_observed_x) == toward:
			event = &"approach"
		elif toward != 0:
			event = &"retreat"
	if event != &"":
		_record_habit_event(snapshot, event)
	_last_observed_x = x
	_last_observed_gap = gap
	_last_observed_state = state
	_last_observed_move = move
	_last_observed_y = y


func _record_habit_event(snapshot: Dictionary, event: StringName) -> void:
	var opponent: Dictionary = snapshot["opponent"]
	var bucket := _distance_bucket(absf(float(snapshot["gap"])))
	var key := "%d:%d:%d" % [int(opponent["kind"]), int(bool(opponent["spirit"])), bucket]
	if not _habit_by_bucket.has(key):
		_habit_by_bucket[key] = {}
	var counts: Dictionary = _habit_by_bucket[key]
	counts[event] = int(counts.get(event, 0)) + 1


func _distance_bucket(gap: float) -> int:
	if gap <= 55.0:
		return 0
	if gap <= 90.0:
		return 1
	if gap <= 130.0:
		return 2
	if gap <= 220.0:
		return 3
	return 4


func _opponent_probabilities(snapshot: Dictionary) -> Dictionary:
	var opponent: Dictionary = snapshot["opponent"]
	var bucket := _distance_bucket(absf(float(snapshot["gap"])))
	var key := "%d:%d:%d" % [int(opponent["kind"]), int(bool(opponent["spirit"])), bucket]
	var counts: Dictionary = _habit_by_bucket.get(key, {})
	var priors := {
		&"attack": 1.35,
		&"skill": 0.85,
		&"ultimate": 0.18,
		&"ranged": 0.75,
		&"guard": 1.00,
		&"jump": 0.55,
		&"dash": 0.55,
		&"approach": 1.00,
		&"retreat": 0.60,
	}
	var total := 0.0
	var observed := 0
	for action: StringName in priors:
		var count := int(counts.get(action, 0))
		observed += count
		total += float(count) + float(priors[action])
	var probabilities: Dictionary = {}
	var top_action: StringName = &"attack"
	var top_probability := 0.0
	for action: StringName in priors:
		var value := (float(counts.get(action, 0)) + float(priors[action])) / maxf(total, 0.001)
		probabilities[action] = value
		if value > top_probability:
			top_probability = value
			top_action = action
	probabilities[&"confidence"] = clampf(float(observed) / 12.0, 0.0, 1.0)
	probabilities[&"top"] = top_action
	return probabilities


func _choose_action(snapshot: Dictionary, now_tick: int) -> StringName:
	var me: Dictionary = snapshot["self"]
	var opponent: Dictionary = snapshot["opponent"]
	if int(me["state"]) != Fighter.State.FREE:
		last_trace = {"action": &"wait", "reason": "not_free"}
		return &"wait"

	var gap := absf(float(snapshot["gap"]))
	var attack_reach := float(me["attack_reach"])
	var master_mode := difficulty >= 4 and advanced_master
	var threat := _threat_strength(snapshot, now_tick if master_mode else -1)
	var vulnerable := _vulnerability(snapshot, now_tick if master_mode else -1)
	var hp01 := clampf(float(me["health"]) / 100.0, 0.0, 1.0)
	var profile_data := profile()
	var role := _role_strategy(me)
	var prediction := _opponent_probabilities(snapshot) if master_mode else {}
	if master_mode:
		var tactical := _master_tactical_action(snapshot, now_tick, gap, threat)
		if tactical != &"":
			last_trace = {
				"action": tactical,
				"reason": "master_tactical",
				"forecast": _forecast_attack(snapshot, now_tick),
				"prediction": prediction,
			}
			return tactical
	var scores: Dictionary = {}

	var approach := 0.42
	if gap > float(role["ideal_max"]):
		approach += clampf(gap / 420.0, 0.0, 0.30)
	else:
		approach -= 0.16
	if threat > 0.0:
		approach -= threat * 0.20
	approach += float(role["approach_bias"])
	scores[&"approach"] = approach

	if gap < 210.0:
		scores[&"retreat"] = clampf(
			(1.0 - hp01) * 0.22 + threat * 0.46,
			0.0,
			0.78
		)
		if gap < float(role["ideal_min"]):
			scores[&"retreat"] = float(scores[&"retreat"]) + float(role["retreat_bias"])
	if gap > 145.0:
		scores[&"dash"] = 0.38 + clampf(gap / 500.0, 0.0, 0.32)
	elif gap > float(role["ideal_max"]):
		scores[&"dash"] = 0.38 + float(role["dash_bias"])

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
		attack_score += float(role["attack_bias"])
		scores[&"attack"] = attack_score

	var skill_range := float(me["skill_reach"]) + 42.0
	if String(role["id"]) == "xuanling":
		skill_range = 150.0
	if int(me["energy"]) >= 50 \
			and gap <= skill_range:
		var skill_score := 0.40
		if int(me["kind"]) == 3 or bool(me["spirit"]):
			skill_score += 0.08
		if vulnerable > 0.0:
			skill_score += vulnerable * 0.08
		skill_score += float(role["skill_bias"])
		scores[&"skill"] = skill_score

	if int(me["energy"]) >= 100 \
			and gap <= float(me["ultimate_reach"]) + 48.0:
		var ultimate_score := 0.48 + float(profile_data["aggression"]) * 0.15
		if vulnerable > 0.0:
			ultimate_score += 0.12 + vulnerable * 0.10
		scores[&"ultimate"] = ultimate_score

	var ranged_score := _ranged_score(snapshot, gap)
	if ranged_score > 0.0:
		scores[&"ranged"] = ranged_score + float(role["ranged_bias"])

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
	if master_mode:
		_apply_habit_scores(scores, prediction, role)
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
	last_trace = {
		"action": best_action,
		"reason": "utility",
		"scores": scores,
		"prediction": prediction,
		"role": String(role["id"]),
	}
	return best_action


func _role_strategy(me: Dictionary) -> Dictionary:
	if bool(me["spirit"]):
		return {
			"id": "xuanling",
			"ideal_min": 92.0,
			"ideal_max": 210.0,
			"approach_bias": 0.02,
			"retreat_bias": 0.08,
			"dash_bias": 0.03,
			"attack_bias": -0.04,
			"skill_bias": 0.12,
			"ranged_bias": 0.08,
		}
	match int(me["kind"]):
		1:
			return {
				"id": "boxer",
				"ideal_min": 28.0,
				"ideal_max": 82.0,
				"approach_bias": 0.09,
				"retreat_bias": -0.03,
				"dash_bias": 0.07,
				"attack_bias": 0.16,
				"skill_bias": 0.03,
				"ranged_bias": 0.0,
			}
		2:
			return {
				"id": "naruto",
				"ideal_min": 105.0,
				"ideal_max": 350.0,
				"approach_bias": -0.02,
				"retreat_bias": 0.04,
				"dash_bias": 0.02,
				"attack_bias": 0.02,
				"skill_bias": 0.04,
				"ranged_bias": 0.14,
			}
		3:
			return {
				"id": "yanqiu",
				"ideal_min": 55.0,
				"ideal_max": 150.0,
				"approach_bias": 0.03,
				"retreat_bias": 0.05,
				"dash_bias": 0.04,
				"attack_bias": 0.03,
				"skill_bias": 0.07,
				"ranged_bias": 0.11,
			}
		_:
			return {
				"id": "zj",
				"ideal_min": 45.0,
				"ideal_max": 118.0,
				"approach_bias": 0.0,
				"retreat_bias": 0.0,
				"dash_bias": 0.0,
				"attack_bias": 0.0,
				"skill_bias": 0.0,
				"ranged_bias": 0.0,
			}


func _master_tactical_action(
	snapshot: Dictionary,
	now_tick: int,
	gap: float,
	threat: float
) -> StringName:
	var forecast := _forecast_attack(snapshot, now_tick)
	var me: Dictionary = snapshot["self"]
	var role_id := String(_role_strategy(me)["id"])
	if forecast.is_empty():
		var immediate_punish := _master_punish_action(snapshot, now_tick, gap)
		if immediate_punish != &"":
			return immediate_punish
	if not forecast.is_empty():
		var active_in := int(forecast["active_in"])
		var active_left := int(forecast["active_left"])
		var move := int(forecast["move"])
		var in_range := bool(forecast["in_range"])
		if in_range and active_in <= 3 and active_left > 0:
			var spec: Dictionary = forecast["spec"]
			if role_id == "boxer":
				if _roll_once(
					"master_boxer_guard:%d" % (now_tick / 4),
					0.88
				):
					return &"guard"
				return &"attack" if gap <= float(me["attack_reach"]) + 18.0 else &"approach"
			if move == 8 and gap > 76.0:
				return &"jump"
			if bool(spec.get("pierce", false)):
				return &"jump" if absf(float(snapshot["gap"])) > 48.0 else &"retreat"
			var defense_key := "master_defense:%d:%d:%d" % [
				move,
				now_tick / 4,
				_now_distance_bucket(snapshot),
			]
			if _roll_once(defense_key, 0.92):
				return &"guard"
			return &"retreat"
		if in_range and active_in < 0 and active_left <= 0:
			return _master_punish_action(snapshot, now_tick, gap)
	if threat >= 0.72 and gap < 92.0:
		if role_id == "boxer":
			return &""
		var prediction := _opponent_probabilities(snapshot)
		if float(prediction.get(&"attack", 0.0)) > 0.28:
			if _roll_once("master_anticipate:%d" % (now_tick / 6), 0.78):
				return &"guard"
	return &""


func _master_punish_action(
	snapshot: Dictionary,
	now_tick: int,
	gap: float
) -> StringName:
	var me: Dictionary = snapshot["self"]
	var opponent: Dictionary = snapshot["opponent"]
	var available := _punish_window(snapshot, now_tick)
	if available <= 0:
		return &""
	if not _roll_once("master_punish:%d:%d" % [now_tick / 3, available], 0.94):
		return &""
	var candidates: Array[Dictionary] = []
	var energy := int(me["energy"])
	var role_id := String(_role_strategy(me)["id"])
	if gap <= float(me["attack_reach"]) + 28.0 \
			and int(me["attack_start"]) <= available + 1:
		candidates.append({
			"action": &"attack",
			"score": (1.42 if role_id == "boxer" else 1.0) \
				+ minf(float(available), 12.0) * 0.015,
		})
	if energy >= 50 and gap <= float(me["skill_reach"]) + 42.0 \
			and int(me["skill_start"]) <= available + 1:
		candidates.append({
			"action": &"skill",
			"score": (1.08 if role_id == "boxer" else 1.35) \
				+ minf(float(available), 18.0) * 0.02,
		})
	if energy >= 100 and gap <= float(me["ultimate_reach"]) + 48.0 \
			and int(me["ultimate_start"]) + 3 <= available:
		candidates.append({
			"action": &"ultimate",
			"score": 1.85 + minf(float(available), 28.0) * 0.025,
		})
	if int(me["kind"]) == 2 and not bool(me["spirit"]) \
			and gap >= 90.0 and gap <= 360.0 \
			and int(me["ranged_start"]) <= available + 2:
		candidates.append({
			"action": &"ranged",
			"score": 1.10 + minf(float(available), 20.0) * 0.012,
		})
	if candidates.is_empty():
		return &""
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)
	return StringName(candidates[0]["action"])


func _punish_window(snapshot: Dictionary, now_tick: int) -> int:
	var opponent: Dictionary = snapshot["opponent"]
	var state := int(opponent["state"])
	if state in [Fighter.State.STUN, Fighter.State.BLOCK]:
		return maxi(0, int(opponent["lock"]))
	if state != Fighter.State.ATTACK:
		return 0
	if bool(opponent["contact"]) and bool(opponent["confirmed"]):
		return 0
	var age := _project_age(snapshot, now_tick)
	var spec: Dictionary = opponent["current"]
	var active_end := int(spec.get("start", 1)) + int(spec.get("active", 1))
	if age < active_end:
		return 0
	return maxi(0, int(spec.get("end", active_end)) - age)


func _forecast_attack(snapshot: Dictionary, now_tick: int) -> Dictionary:
	var opponent: Dictionary = snapshot["opponent"]
	if int(opponent["state"]) != Fighter.State.ATTACK:
		return {}
	var spec: Dictionary = opponent["current"]
	var age := _project_age(snapshot, now_tick)
	var start := int(spec.get("start", 1))
	var active := int(spec.get("active", 1))
	var active_end := start + active
	var reach := float(spec.get("reach", 58))
	var gap := absf(float(snapshot["gap"]))
	return {
		"move": int(opponent["move"]),
		"age": age,
		"active_in": start - age,
		"active_left": active_end - age,
		"in_range": gap <= reach + 38.0,
		"spec": spec,
	}


func _project_age(snapshot: Dictionary, now_tick: int) -> int:
	var opponent: Dictionary = snapshot["opponent"]
	var elapsed := maxi(0, now_tick - int(snapshot["tick"]))
	return int(opponent["age"]) + elapsed


func _now_distance_bucket(snapshot: Dictionary) -> int:
	return _distance_bucket(absf(float(snapshot["gap"])))


func _apply_habit_scores(
	scores: Dictionary,
	prediction: Dictionary,
	role: Dictionary
) -> void:
	if prediction.is_empty():
		return
	var confidence := float(prediction.get(&"confidence", 0.0))
	if confidence <= 0.0:
		return
	var attack_habit := float(prediction.get(&"attack", 0.0))
	var guard_habit := float(prediction.get(&"guard", 0.0))
	var retreat_habit := float(prediction.get(&"retreat", 0.0))
	var ranged_habit := float(prediction.get(&"ranged", 0.0))
	var jump_habit := float(prediction.get(&"jump", 0.0))
	scores[&"approach"] = float(scores.get(&"approach", 0.0)) \
		+ (retreat_habit - attack_habit * 0.45) * confidence * 0.12
	scores[&"guard"] = float(scores.get(&"guard", 0.0)) \
		+ attack_habit * confidence * 0.18
	scores[&"attack"] = float(scores.get(&"attack", 0.0)) \
		+ (retreat_habit + jump_habit - guard_habit) * confidence * 0.10
	scores[&"ranged"] = float(scores.get(&"ranged", 0.0)) \
		+ attack_habit * confidence * 0.08
	if String(role["id"]) == "boxer":
		scores[&"attack"] = float(scores.get(&"attack", 0.0)) + 0.08 * confidence
		scores[&"guard"] = maxf(
			0.0,
			float(scores.get(&"guard", 0.0)) - 0.04 * confidence
		)
	if ranged_habit > 0.20:
		scores[&"jump"] = maxf(
			float(scores.get(&"jump", 0.0)),
			0.34 + ranged_habit * confidence * 0.35
		)


func _threat_strength(snapshot: Dictionary, now_tick := -1) -> float:
	var opponent: Dictionary = snapshot["opponent"]
	if int(opponent["state"]) != Fighter.State.ATTACK:
		return 0.0
	var spec: Dictionary = opponent["current"]
	var age := _project_age(snapshot, now_tick) if now_tick >= 0 else int(opponent["age"])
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


func _vulnerability(snapshot: Dictionary, now_tick := -1) -> float:
	var opponent: Dictionary = snapshot["opponent"]
	var state := int(opponent["state"])
	if state in [Fighter.State.STUN, Fighter.State.BLOCK]:
		return 1.0
	if state in [Fighter.State.DOWN, Fighter.State.RISE]:
		return 0.65
	if state == Fighter.State.ATTACK:
		var spec: Dictionary = opponent["current"]
		var age := _project_age(snapshot, now_tick) if now_tick >= 0 else int(opponent["age"])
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
