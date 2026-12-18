extends RefCounted
## Receives delayed observations only. No access to live fighters or the input queue.
const Fighter = preload("res://scripts/combat/fighter.gd")
const AIParams = preload("res://scripts/combat/ai_params.gd")
var params: Dictionary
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


func reset() -> void:
	_observed_frames = 0
	_observed_attacks = 0
	_observed_guards = 0
	_observed_gap = _pf("habit.observed_gap_init")
	_common_move_counts.clear()
	_last_learned_attack_tick = -1
	_habit_by_bucket.clear()
	_last_observed_x = 0
	_last_observed_gap = 0
	_last_observed_state = -1
	_last_observed_move = -1
	_last_observed_y = 0


func _p(key: String) -> Variant:
	if params.has(key):
		return params[key]
	return AIParams.default_value(key)


func _pf(key: String) -> float:
	return float(_p(key))


func _pi(key: String) -> int:
	return int(_p(key))


func learn(snapshot: Dictionary) -> void:
	var opponent: Dictionary = snapshot["opponent"]
	_observed_frames += 1
	_observed_gap = lerpf(
		_observed_gap,
		absf(float(snapshot["gap"])),
		_pf("habit.observed_gap_ema")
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
	elif state == Fighter.State.FREE and absi(x - _last_observed_x) >= _pi("habit.approach_retreat_min_dx") \
			and _observed_frames % maxi(1, _pi("habit.approach_retreat_sample_interval")) == 0:
		var toward := signi(_last_observed_gap)
		if signi(x - _last_observed_x) == toward:
			event = &"approach"
		elif toward != 0:
			event = &"retreat"
	if event != &"":
		record_habit_event(snapshot, event)
	_last_observed_x = x
	_last_observed_gap = gap
	_last_observed_state = state
	_last_observed_move = move
	_last_observed_y = y


func record_habit_event(snapshot: Dictionary, event: StringName) -> void:
	var opponent: Dictionary = snapshot["opponent"]
	var bucket := distance_bucket(absf(float(snapshot["gap"])))
	var key := "%d:%d:%d" % [int(opponent["kind"]), int(bool(opponent["spirit"])), bucket]
	if not _habit_by_bucket.has(key):
		_habit_by_bucket[key] = {}
	var counts: Dictionary = _habit_by_bucket[key]
	counts[event] = int(counts.get(event, 0)) + 1


func distance_bucket(gap: float) -> int:
	if gap <= _pf("habit.distance_bucket_0"):
		return 0
	if gap <= _pf("habit.distance_bucket_1"):
		return 1
	if gap <= _pf("habit.distance_bucket_2"):
		return 2
	if gap <= _pf("habit.distance_bucket_3"):
		return 3
	return 4


func opponent_probabilities(snapshot: Dictionary) -> Dictionary:
	var opponent: Dictionary = snapshot["opponent"]
	var bucket := distance_bucket(absf(float(snapshot["gap"])))
	var key := "%d:%d:%d" % [int(opponent["kind"]), int(bool(opponent["spirit"])), bucket]
	var counts: Dictionary = _habit_by_bucket.get(key, {})
	var priors := {
		&"attack": _pf("habit.prior_attack"),
		&"skill": _pf("habit.prior_skill"),
		&"ultimate": _pf("habit.prior_ultimate"),
		&"ranged": _pf("habit.prior_ranged"),
		&"guard": _pf("habit.prior_guard"),
		&"jump": _pf("habit.prior_jump"),
		&"dash": _pf("habit.prior_dash"),
		&"approach": _pf("habit.prior_approach"),
		&"retreat": _pf("habit.prior_retreat"),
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
	probabilities[&"confidence"] = clampf(float(observed) / maxf(1.0, _pf("habit.confidence_denom")), 0.0, 1.0)
	probabilities[&"top"] = top_action
	return probabilities


func apply_habit_scores(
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
		+ (retreat_habit - attack_habit * _pf("habit.habit_approach_attack_weight")) \
		* confidence * _pf("habit.habit_approach_retreat_weight")
	scores[&"guard"] = float(scores.get(&"guard", 0.0)) \
		+ attack_habit * confidence * _pf("habit.habit_guard_attack_weight")
	scores[&"attack"] = float(scores.get(&"attack", 0.0)) \
		+ (retreat_habit + jump_habit - guard_habit) * confidence \
		* _pf("habit.habit_attack_retreat_weight")
	scores[&"ranged"] = float(scores.get(&"ranged", 0.0)) \
		+ attack_habit * confidence * _pf("habit.habit_ranged_attack_weight")
	if String(role["id"]) == "boxer":
		scores[&"attack"] = float(scores.get(&"attack", 0.0)) \
			+ _pf("habit.habit_boxer_attack_bonus") * confidence
		scores[&"guard"] = maxf(
			0.0,
			float(scores.get(&"guard", 0.0)) \
				- _pf("habit.habit_boxer_guard_penalty") * confidence
		)
	if ranged_habit > _pf("habit.habit_ranged_jump_threshold"):
		scores[&"jump"] = maxf(
			float(scores.get(&"jump", 0.0)),
			_pf("habit.habit_ranged_jump_base") \
				+ ranged_habit * confidence * _pf("habit.habit_ranged_jump_weight")
		)


func bonus(weight: float) -> float:
	if _observed_frames <= 0:
		return 0.0
	var attack_rate := float(_observed_attacks) * _pf("habit.attack_rate_scale") / float(_observed_frames)
	var guard_rate := float(_observed_guards) / float(_observed_frames)
	var pattern := clampf(
		attack_rate * _pf("habit.pattern_attack_weight") \
			+ guard_rate * _pf("habit.pattern_guard_weight"),
		0.0,
		_pf("habit.pattern_cap")
	)
	return weight * pattern
