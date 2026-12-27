extends RefCounted

const Fighter = preload("res://scripts/combat/fighter.gd")
const AIParams = preload("res://scripts/combat/ai_params.gd")

const Roster = preload("res://scripts/characters/roster.gd")
const Profiles = preload("res://scripts/combat/ai/profiles.gd")
const Habits = preload("res://scripts/combat/ai/opponent_habits.gd")
const PROFILE := Profiles.PROFILE
const Pursuit = preload("res://scripts/combat/ai/ledge_pursuit.gd")
const Spacing = preload("res://scripts/combat/ai/spacing.gd")
const Umbrella = preload("res://scripts/combat/ai/shenbaiye.gd")
var ledge_pursuit := Pursuit.new()
var spacing := Spacing.new()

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
var habits := Habits.new()
var last_trace: Dictionary = {}
var decision_counts: Dictionary = {}
var trace_counts: Dictionary = {}
var collect_telemetry := false
var last_reaction: Dictionary = {}
var _params: Dictionary = {}
var _params_injected := false
var _generic_profile_active := false
var _is_xuanling_active := false
var _use_active_profile := false
var _active_profile_cache: Dictionary = {}
var _pg_release_tick := -1
var _pg_press_start := -1
var _pg_press_end := -1
var _pg_attack_key := ""
var _pg_attempt := false


func _init(p_seat := 1, p_difficulty := 1, seed_value := 1) -> void:
	seat = clampi(p_seat, 0, 1)
	difficulty = clampi(p_difficulty, 0, PROFILE.size() - 1)
	rng.seed = maxi(1, seed_value)
	_params = AIParams.defaults().duplicate(true)
	habits.params = _params


func configure_params(overrides: Dictionary, generic_profile := false) -> void:
	_params = AIParams.merge(overrides)
	habits.params = _params
	_params_injected = true
	_generic_profile_active = generic_profile
	_active_profile_cache = {}


func clear_params() -> void:
	_params = AIParams.defaults().duplicate(true)
	habits.params = _params
	_params_injected = false
	_generic_profile_active = false
	_is_xuanling_active = false
	_use_active_profile = false
	_active_profile_cache = {}


func _p(key: String) -> Variant:
	if _params.has(key):
		return _params[key]
	return AIParams.default_value(key)


func _pf(key: String) -> float:
	return float(_p(key))


func _pi(key: String) -> int:
	return int(_p(key))


func _refresh_active_mode(duel) -> void:
	var spirit := duel != null and bool(duel.players[seat].spirit)
	_is_xuanling_active = _params_injected and not _generic_profile_active and spirit
	_use_active_profile = _is_xuanling_active or (_params_injected and _generic_profile_active)
	if _is_xuanling_active:
		_active_profile_cache = {
			"name": "玄玲-PSO",
			"reaction": _pi("profile.reaction"),
			"decision_min": _pi("profile.decision_min"),
			"decision_max": _pi("profile.decision_max"),
			"defense": _pf("profile.defense"),
			"combo": _pf("profile.combo"),
			"punish": _pf("profile.punish"),
			"mistake": _pf("profile.mistake"),
			"habit": _pf("profile.habit"),
			"aggression": _pf("profile.aggression"),
		}
	elif _params_injected and _generic_profile_active:
		_active_profile_cache = {
			"name": "对手-随机",
			"reaction": _pi("behavior.reaction"),
			"decision_min": _pi("behavior.decision_min"),
			"decision_max": _pi("behavior.decision_max"),
			"defense": _pf("behavior.defense"),
			"combo": _pf("behavior.combo"),
			"punish": _pf("behavior.punish"),
			"mistake": _pf("behavior.mistake"),
			"habit": _pf("behavior.habit"),
			"aggression": _pf("behavior.aggression"),
		}
	else:
		_active_profile_cache = {}


func reset(seed_value := 1) -> void:
	ledge_pursuit = Pursuit.new()
	spacing = Spacing.new()
	rng.seed = maxi(1, seed_value)
	_queue.clear()
	_last_tick = -1
	_next_decision_tick = 0
	_last_action = &"wait"
	_last_axis = 0
	_intent_until = 0
	_chain_key = ""
	_chain_allowed = false
	habits.reset()
	last_trace.clear()
	decision_counts.clear()
	trace_counts.clear()
	_pg_release_tick = -1
	_pg_press_start = -1
	_pg_press_end = -1
	_pg_attack_key = ""
	_pg_attempt = false


func profile() -> Dictionary:
	if _use_active_profile:
		return _active_profile_cache
	return PROFILE[difficulty]


static func profile_for(level: int) -> Dictionary:
	return PROFILE[clampi(level, 0, PROFILE.size() - 1)]


var relay_serial:=0
func fight_input(duel) -> Dictionary:
	if duel!=null and duel.relay:
		if relay_serial!=duel.relay.serial:
			relay_serial=duel.relay.serial
			_queue.clear()
			ledge_pursuit=Pursuit.new()
			spacing=Spacing.new()
			_last_action=&"wait"
			_last_axis=0
			_next_decision_tick=0
			_intent_until=0
			_chain_key=""
			_chain_allowed=false
		if duel.relay.ready>0:return {}
	var raw := think(duel)
	if duel == null or _queue.is_empty():
		return raw
	var actor:Fighter=duel.players[seat]
	if _queue.size()<_reaction_frames()+1:return raw
	var seen:Dictionary=_queue[0]
	var distance:=absi(int(seen.opponent.x)-actor.x)
	if actor.state==Fighter.State.ATTACK and actor.move==6 and actor.confirmed and actor.grounded and actor.age>=actor.moves[6].end-2 and distance<=actor.moves[1].reach+10:
		return {"attack":true}
	if actor.state==Fighter.State.FREE and actor.grounded:
		var enemy:Dictionary=seen.opponent
		if enemy.state==Fighter.State.ATTACK and enemy.move==6 and distance<=66:
			if enemy.contact==false and enemy.grounded and int(enemy.age)>=14 and distance<=actor.moves[1].reach:
				return {"attack":true}
			if not enemy.grounded and enemy.vy>=0 and enemy.age<10 and raw.get("axis",0)==0:
				return {"guard":true}
		if actor.kind==3 and not actor.ink.is_empty() and not actor.ink.swapped and actor.ink.age>actor.ink.strike and (int(seen.opponent.x)-actor.x)*(int(seen.opponent.x)-int(actor.ink.x))<0:
			return {"ranged":true}
		if actor.kind==8:
			if actor.works.repairing():return {"axis":raw.get("axis",0)}
			if actor.works.bird.state==actor.works.Bird.BROKEN and raw.get("ranged",false) and distance<290:
				return {}
		if actor.kind==8 and actor.works.operational() and not raw.get("skill",false):
			if actor.works.cool>60 and actor.works.wind_cd==0 and distance>190:
				return {"guard":true,"attack":true}
			if actor.works.recall_cd==0 and absi(actor.works.x-actor.x)>145 and distance<80:
				return {"guard":true,"ranged":true}
		if actor.kind==6 and raw.get("ranged",false) and distance<65:
			return {"guard":true,"ranged":true}
		if actor.kind==5 and raw.get("ranged",false) and distance>260 and absi(actor.y-int(seen.opponent.y))<25:
			return {"guard":true,"ranged":true}
		if actor.kind!=Umbrella.KIND and duel.relay and actor.health<28+5*int(duel.relay.cursor[seat]>duel.relay.cursor[1-seat]) and actor.energy==100 and distance<110 and raw.get("skill",false):
			return {"skill":true,"ultimate":true}
	var adjusted := ledge_pursuit.steer(duel, seat, difficulty, raw, seen.opponent)
	var navigating := ledge_pursuit.active or adjusted != raw
	if not navigating:
		adjusted = spacing.steer(duel, seat, _queue[0]["opponent"], raw)
	if collect_telemetry and adjusted != raw:
		last_reaction = {
			"phase": "navigation",
			"reason": "separate_floors" if navigating else "adjust_spacing",
			"target": ledge_pursuit.target if navigating else spacing.focus.x,
			"input": adjusted.duplicate(),
		}
	return adjusted


func think(duel) -> Dictionary:
	if duel == null or duel.result != "":
		return {}
	_refresh_active_mode(duel)
	if collect_telemetry:
		last_reaction = {}
	var now := int(duel.tick)
	if now != _last_tick:
		_last_tick = now
		_queue.append(_capture(duel))
		var delay := _reaction_frames()
		while _queue.size() > delay + 1:
			_learn(_queue.pop_front())
	if _queue.size() < _reaction_frames() + 1:
		if collect_telemetry:
			last_reaction = {
				"phase": "warming_up",
				"queue_size": _queue.size(),
				"required_queue": _reaction_frames() + 1,
			}
		return {}

	var observed: Dictionary = _queue[0]
	var perfect_input := _perfect_guard_input(observed, now, duel)
	if not perfect_input.is_empty():
		if collect_telemetry:
			last_reaction = {
				"phase": "perfect_guard",
				"action": "guard",
				"reason": "perfect_guard",
				"attempt": _pg_attempt,
				"press_start": _pg_press_start,
				"press_end": _pg_press_end,
				"release_tick": _pg_release_tick,
				"input": perfect_input.duplicate(true),
			}
		return perfect_input
	# Keep guard held for its intended duration; otherwise stale observations
	# make the AI drop guard immediately after starting it.
	if _last_action == &"guard" and now <= _intent_until:
		var current_state := int(duel.players[seat].state)
		if current_state in [Fighter.State.GUARD, Fighter.State.BLOCK]:
			if collect_telemetry:
				last_reaction = {
					"phase": "holding_guard",
					"action": "guard",
					"reason": "guard_intent_active",
					"intent_until": _intent_until,
				}
			return _current_input(now, false, observed)
	# A parry can change the whole move set inside the observation delay.
	# Re-read only our own stance and hit confirms, never the live opponent.
	var decision_observed := _decision_snapshot(observed, duel) if duel.players[seat].kind==Umbrella.KIND else observed
	var chain := _chain_input(decision_observed)
	if not chain.is_empty():
		if collect_telemetry:
			last_reaction = {
				"phase": "chain",
				"action": "attack",
				"reason": "confirmed_chain_or_special_followup",
				"input": chain.duplicate(true),
			}
		return chain

	# Reaction delay applies to the opponent's public state. The AI still knows
	# its own current state immediately, so guard/attack transitions are not
	# delayed by a stale copy of itself.
	if duel.players[seat].kind!=Umbrella.KIND:
		decision_observed = _decision_snapshot(observed, duel)
	if now < _next_decision_tick:
		if collect_telemetry:
			last_reaction = {
				"phase": "holding_intent",
				"action": String(_last_action),
				"reason": "waiting_for_decision_interval",
				"next_decision_tick": _next_decision_tick,
				"intent_until": _intent_until,
			}
		return _current_input(now, false, decision_observed)

	_next_decision_tick = now + _decision_interval(decision_observed)
	var action := _choose_action(decision_observed, now)
	decision_counts[action] = int(decision_counts.get(action, 0)) + 1
	var trace_reason := StringName(last_trace.get("reason", "unknown"))
	trace_counts[trace_reason] = int(trace_counts.get(trace_reason, 0)) + 1
	_last_action = action
	_intent_until = now + _intent_duration(action)
	if action == &"guard" and decision_observed.self.kind == Umbrella.KIND and decision_observed.self.phase == Umbrella.BAILU:
		# Short umbrella taps on the normal decision cadence. The open
		# frame before a new decision also makes these reads punishable.
		_intent_until = mini(_intent_until, _next_decision_tick - 2)
	if collect_telemetry:
		last_reaction = {
			"phase": "decided",
			"action": String(action),
			"reason": String(last_trace.get("reason", "unknown")),
			"next_decision_tick": _next_decision_tick,
			"intent_until": _intent_until,
			"trace": last_trace.duplicate(true),
		}
	return _current_input(now, true, decision_observed)


func _perfect_guard_input(observed: Dictionary, now: int, duel) -> Dictionary:
	# Finish a previously scheduled guard release / re-press first.
	if now == _pg_release_tick:
		return {"axis": 0}
	if _pg_press_start >= 0 and now >= _pg_press_start and now <= _pg_press_end:
		_last_action = &"guard"
		_intent_until = maxi(_intent_until, _pg_press_end)
		return {"guard": true}
	if not _params_injected:
		return {}
	var me: Fighter = duel.players[seat]
	var current_state := int(me.state)
	if current_state not in [Fighter.State.FREE, Fighter.State.GUARD]:
		return {}
	var forecast := _forecast_attack(observed, now)
	if forecast.is_empty() or not bool(forecast.get("in_range", false)):
		return {}
	var active_in := int(forecast.get("active_in", 99))
	var active_left := int(forecast.get("active_left", 0))
	if active_left <= 0 or active_in < 1:
		return {}
	var max_lead := int(Fighter.PERFECT_GUARD_FRAMES)
	var currently_guarding := current_state == Fighter.State.GUARD
	if currently_guarding:
		# Holding guard already means no fresh guard_pressed edge; release one
		# tick early so the next tick's press opens the 6-frame perfect window.
		if active_in < 2 or active_in > max_lead + 1:
			return {}
	else:
		if active_in > max_lead:
			return {}
	var opponent_snapshot: Dictionary = observed.get("opponent", {})
	var attack_start_est := int(observed.get("tick", now)) - int(opponent_snapshot.get("age", 0))
	var attack_key := "%d:%d" % [int(forecast.get("move", 0)), attack_start_est]
	if attack_key != _pg_attack_key:
		_pg_attack_key = attack_key
		var chance := clampf(
			_pf("perfect.chance") + float(profile()["defense"]) * _pf("perfect.weight"),
			0.0,
			1.0
		)
		var reaction_type := _opponent_attack_type(observed)
		chance *= clampf(_reaction_scale(reaction_type, "guard_prob_scale"), 0.5, 1.5)
		_pg_attempt = rng.randf() < clampf(chance, 0.0, 1.0)
	if not _pg_attempt:
		return {}
	if currently_guarding:
		_pg_release_tick = now
		_pg_press_start = now + 1
		_pg_press_end = now + 1 + maxi(1, active_left)
		return {"axis": 0}
	_pg_press_start = now
	_pg_press_end = now + maxi(1, active_left)
	_last_action = &"guard"
	_intent_until = maxi(_intent_until, _pg_press_end)
	return {"guard": true}


func _decision_snapshot(observed: Dictionary, duel) -> Dictionary:
	if duel == null or seat >= duel.players.size():
		return observed
	var out := observed.duplicate(true)
	var me: Fighter = duel.players[seat]
	out["self"] = _fighter_snapshot(me)
	out["self_grounded"] = me.grounded
	out["self_support_y"] = int(me.support_y)
	out["self_air_used"] = me.air_used
	out["self_dash"] = int(me.dash)
	out["self_cooldown"] = int(me.cooldown)
	out["self_x"] = int(me.x)
	out["self_on_platform"] = int(me.support_y) < 0
	out["corner_dist_left"] = int(me.x) - 32
	out["right_wall"] = me.right_wall
	out["corner_dist_right"] = me.right_wall - int(me.x)
	var opponent: Dictionary = out.get("opponent", {})
	if opponent.has("x"):
		out["gap"] = int(opponent["x"]) - int(me.x)
	return out


func _capture(duel) -> Dictionary:
	var me: Fighter = duel.players[seat]
	var opponent: Fighter = duel.players[1 - seat]
	var platforms: Array = duel.platforms if duel.platforms != null else []
	var self_on_platform := int(me.support_y) < 0
	var opponent_on_platform := int(opponent.support_y) < 0
	var self_under_platform := false
	var platform_edge_dist := 9999.0
	for platform: Dictionary in platforms:
		var x_from := int(platform.get("x_from", 0))
		var x_to := int(platform.get("x_to", 0))
		var py := int(platform.get("y", 0))
		if self_on_platform and int(me.support_y) == py and me.x >= x_from and me.x <= x_to:
			platform_edge_dist = minf(float(me.x - x_from), float(x_to - me.x))
		if py < 0 and int(me.support_y) > py and me.x >= x_from and me.x <= x_to:
			self_under_platform = true
	var self_has_wolves := false
	var wolves_value: Variant = duel.get("wolves")
	if typeof(wolves_value) == TYPE_ARRAY:
		var wolves: Array = wolves_value
		if seat < wolves.size() and typeof(wolves[seat]) == TYPE_DICTIONARY:
			self_has_wolves = not (wolves[seat] as Dictionary).is_empty()
	var map_value: Variant = duel.get("map_id")
	var map_id := 0
	if typeof(map_value) == TYPE_INT or typeof(map_value) == TYPE_FLOAT:
		map_id = clampi(int(map_value), 0, 5)
	return {
		"tick": int(duel.tick),
		"gap": int(opponent.x - me.x),
		"self": _fighter_snapshot(me),
		"opponent": _fighter_snapshot(opponent),
		"self_grounded": me.grounded,
		"opponent_grounded": opponent.grounded,
		"self_support_y": int(me.support_y),
		"opponent_support_y": int(opponent.support_y),
		"self_air_used": me.air_used,
		"opponent_air_used": opponent.air_used,
		"self_dash": int(me.dash),
		"self_cooldown": int(me.cooldown),
		"opponent_dash": int(opponent.dash),
		"opponent_cooldown": int(opponent.cooldown),
		"self_summon_age": int(me.summon_age),
		"self_x": int(me.x),
		"opponent_x": int(opponent.x),
		"self_has_wolves": self_has_wolves,
		"map_id": map_id,
		"platforms": platforms.duplicate(true),
		"platform_count": platforms.size(),
		"self_on_platform": self_on_platform,
		"opponent_on_platform": opponent_on_platform,
		"self_under_platform": self_under_platform,
		"platform_edge_dist": platform_edge_dist,
		"corner_dist_left": int(me.x) - 32,
		"right_wall": me.right_wall,
		"corner_dist_right": me.right_wall - int(me.x),
	}


func _reaction_frames() -> int:
	return int(profile()["reaction"])


func _opponent_role_id(snapshot: Dictionary) -> String:
	var opponent: Dictionary = snapshot["opponent"]
	if bool(opponent.get("spirit", false)):
		return "xuanling"
	var id := Roster.character_id(int(opponent.get("kind", -1)), false)
	return "default" if id in ["unknown","moqianji"] else id


func _opponent_attack_type(snapshot: Dictionary) -> String:
	var opponent: Dictionary = snapshot.get("opponent", {})
	if opponent.is_empty() or int(opponent.get("state", -1)) != Fighter.State.ATTACK:
		return ""
	var spec: Dictionary = opponent.get("current", {})
	var move := int(opponent.get("move", 0))
	var kind := int(opponent.get("kind", 0))
	var spirit := bool(opponent.get("spirit", false))
	if bool(spec.get("pierce", false)):
		return "pierce"
	if kind in [4,5] and move == 8:
		return "rush"
	if move == 8:
		return "low_wave" if spirit else "projectile"
	if spirit and move == 4:
		return "summon"
	if spirit and move == 7:
		return "rush"
	if spirit and move == 3:
		return "air"
	if move == 5:
		return "ultimate"
	if kind == 1 and move in [4, 9]:
		return "rush"
	if int(spec.get("hits", 1)) > 1:
		return "multi_hit"
	if int(spec.get("active", 1)) > 20:
		return "ultimate"
	if int(opponent.get("y", 0)) < -10 or not bool(opponent.get("grounded", true)):
		return "air"
	return "melee"


func _reaction_bias(type: String, key: String) -> float:
	if type.is_empty():
		return 0.0
	var param := "reaction.%s.%s" % [type, key]
	return float(_p(param)) if _params.has(param) else 0.0


func _reaction_scale(type: String, key: String) -> float:
	if type.is_empty():
		return 1.0
	var param := "reaction.%s.%s" % [type, key]
	return float(_p(param)) if _params.has(param) else 1.0


func _matchup_value(snapshot: Dictionary, key: String) -> float:
	var role_id := _opponent_role_id(snapshot)
	var base := float(_p("matchup.default.%s" % key))
	if role_id == "default":
		return base
	return base + float(_p("matchup.%s.%s" % [role_id, key]))


func _map_id(snapshot: Dictionary) -> int:
	return clampi(int(snapshot.get("map_id", 0)), 0, 5)


func _map_value(snapshot: Dictionary, key: String) -> float:
	var map_id := _map_id(snapshot)
	return float(_p("map.%s" % key)) + float(_p("map.%d.%s" % [map_id, key]))


func _decision_interval(snapshot: Dictionary) -> int:
	var low := int(profile()["decision_min"])
	var high := int(profile()["decision_max"])
	return rng.randi_range(low, high)


func _fighter_snapshot(p: Fighter) -> Dictionary:
	var current: Dictionary = p.moves.get(p.move, {})
	var snapshot := {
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
		"grounded": p.grounded,
		"support_y": int(p.support_y),
		"dash": int(p.dash),
		"cooldown": int(p.cooldown),
		"summon_age": int(p.summon_age),
		"guard_window": p.guard_window,
		"ink_cooldown": p.ink_cooldown,
		"ink": p.ink.duplicate(true),
		"sword_intent": p.sword_intent,
		"can_ranged": p.can_ranged(),
		"bird_broken": p.works != null and p.works.bird.state == p.works.Bird.BROKEN,
		"attack_reach": int(p.moves.get(1, {}).get("reach", 50)),
		"attack_start": int(p.moves.get(1, {}).get("start", 4)),
		"skill_reach": _skill_distance(p),
		"unarmed": not p.fan.is_empty(),
		"skill_start": int(p.moves.get(4, {}).get("start", 10)),
		"ultimate_reach": int(p.moves.get(5, {}).get("reach", 120)),
		"ultimate_start": int(p.moves.get(5, {}).get("start", 13)),
		"ranged_start": int(p.moves.get(8, {}).get("start", 7)),
		"current": current.duplicate(true),
	}
	if p.kind == Umbrella.KIND:
		var stance: Dictionary = p.umbrella
		snapshot.phase = stance.phase
		snapshot.units = stance.units
		snapshot.ticks = stance.ticks
		snapshot.can_finish = Umbrella.Rules.can_start(p, 5)
	return snapshot


func _learn(snapshot: Dictionary) -> void:
	habits.learn(snapshot)


# Effective opening distance including pre-contact travel, not the broad phase.
func _skill_distance(p) -> int:
	if p.spirit:
		return 216
	match p.kind:
		0: return int(p.moves[4].reach) + 22
		1: return 136
		2: return 96 if p.rush_cooldown > 0 else 60
		3: return 133
		4: return int(p.moves[4].reach)
		5: return int(p.moves[4].reach)
	return int(p.moves[4].reach)


func _choose_action(snapshot: Dictionary, now_tick: int) -> StringName:
	var me: Dictionary = snapshot["self"]
	var opponent: Dictionary = snapshot["opponent"]
	if me.kind == Umbrella.KIND:
		var choice := Umbrella.choose(snapshot, profile(), rng)
		last_trace = {"action": choice, "reason": "umbrella", "phase": me.phase, "units": me.units}
		return choice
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
	var role_id := String(role["id"])
	var reaction_type := _opponent_attack_type(snapshot)
	var map_id := _map_id(snapshot)
	var platforms: Array = snapshot.get("platforms", [])
	var self_on_platform := bool(snapshot.get("self_on_platform", false))
	var opponent_airborne := not bool(opponent.get("grounded", true))
	var near_corner := float(snapshot.get("corner_dist_left", 999)) < 110.0 \
		or float(snapshot.get("corner_dist_right", 999)) < 110.0
	var ideal_min := float(role["ideal_min"]) + _matchup_value(snapshot, "ideal_min_offset") \
		+ _pf("map.spacing_offset_min") + _pf("map.%d.spacing_min_offset" % map_id)
	var ideal_max := float(role["ideal_max"]) + _matchup_value(snapshot, "ideal_max_offset") \
		+ _pf("map.spacing_offset_max") + _pf("map.%d.spacing_max_offset" % map_id)
	if ideal_max <= ideal_min:
		ideal_max = ideal_min + 1.0
	var prediction := habits.opponent_probabilities(snapshot) if master_mode else {}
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

	var approach := _pf("utility.approach_base")
	if gap > ideal_max:
		approach += clampf(
			gap / maxf(1.0, _pf("utility.approach_far_gap_scale")),
			0.0,
			_pf("utility.approach_far_gap_cap")
		)
	else:
		approach -= _pf("utility.approach_in_range_penalty")
	if threat > 0.0:
		approach -= threat * _pf("utility.approach_threat_penalty")
	approach += float(role["approach_bias"]) + _matchup_value(snapshot, "approach_bias")
	if platforms.size() > 0 and not self_on_platform:
		approach += _pf("map.stay_ground_bias")
	scores[&"approach"] = approach

	if gap < _pf("utility.retreat_max_gap"):
		var retreat_score := clampf(
			(1.0 - hp01) * _pf("utility.retreat_hp_weight") + threat * _pf("utility.retreat_threat_weight"),
			0.0,
			_pf("utility.retreat_cap")
		)
		if gap < ideal_min:
			retreat_score += float(role["retreat_bias"])
		retreat_score += _matchup_value(snapshot, "retreat_bias") \
			+ _reaction_bias(reaction_type, "retreat_bias")
		if self_on_platform and float(snapshot.get("platform_edge_dist", 9999.0)) < 40.0:
			retreat_score += _pf("map.edge_retreat_bias")
		if bool(snapshot.get("self_has_wolves", false)):
			retreat_score += _pf("xuanling.wolves_keep_range_weight")
		if bool(snapshot.get("self_under_platform", false)):
			retreat_score += _pf("map.under_platform_bias")
		scores[&"retreat"] = retreat_score
	if gap > _pf("utility.dash_far_threshold"):
		var dash_score := _pf("utility.dash_base") + clampf(
			gap / maxf(1.0, _pf("utility.dash_far_gap_scale")),
			0.0,
			_pf("utility.dash_far_gap_cap")
		)
		dash_score += _matchup_value(snapshot, "dash_bias")
		if near_corner:
			dash_score += _pf("map.corner_escape_bias")
		scores[&"dash"] = dash_score
	elif gap > ideal_max:
		var dash_mid := _pf("utility.dash_base") + float(role["dash_bias"]) \
			+ _matchup_value(snapshot, "dash_bias")
		if near_corner:
			dash_mid += _pf("map.corner_escape_bias")
		scores[&"dash"] = dash_mid

	if gap <= attack_reach + _pf("utility.attack_reach_margin"):
		var attack_score := _pf("utility.attack_base") \
			+ float(profile_data["aggression"]) * _pf("utility.attack_aggression_weight")
		attack_score += clampf(
			1.0 - gap / maxf(1.0, attack_reach + _pf("utility.attack_proximity_denom_margin")),
			0.0,
			1.0
		) * _pf("utility.attack_proximity_weight")
		if _is_guard(opponent):
			attack_score -= _pf("utility.attack_vs_guard_penalty")
		if vulnerable > 0.0:
			var punish_key := "%d:%d:%d" % [
				int(opponent["move"]),
				int(opponent["age"]),
				int(opponent["state"]),
			]
			if _roll_once(punish_key, float(profile_data["punish"])):
				attack_score += _pf("utility.attack_punish_bonus_base") \
					+ vulnerable * _pf("utility.attack_punish_bonus_vuln")
		attack_score += float(role["attack_bias"]) + _matchup_value(snapshot, "attack_bias") \
			+ _reaction_bias(reaction_type, "attack_bias")
		if self_on_platform:
			attack_score += _pf("map.high_ground_attack_bias") \
				+ _pf("map.high_ground_advantage_bias")
		if near_corner:
			attack_score += _pf("map.corner_counter_bias")
		if bool(snapshot.get("self_has_wolves", false)):
			attack_score += _pf("xuanling.wolves_pressure_weight")
		if opponent_airborne:
			attack_score += _pf("map.anti_air_bias") + _pf("map.air_attack_bias")
			if float(opponent.get("vy", 0)) > 0.0:
				attack_score += _pf("map.landing_punish_bias")
		scores[&"attack"] = attack_score

	var skill_range := float(me["skill_reach"])
	if role_id == "xuanling":
		skill_range = maxf(218.0, _pf("xuanling.skill_range"))
	if int(me["energy"]) >= _pi("utility.skill_energy_min") \
			and gap <= skill_range and not snapshot.get("self_has_wolves",false):
		var skill_score := _pf("utility.skill_base")
		if bool(me["spirit"]) and gap < 120 and not snapshot.get("self_has_wolves",false):
			skill_score += 0.09
		if int(me["kind"]) == 3 or bool(me["spirit"]):
			skill_score += _pf("xuanling.skill_spirit_bonus")
		if int(me["kind"]) == 5:
			skill_score += 0.08 * float(me.get("sword_intent", 0))
		if vulnerable > 0.0:
			skill_score += vulnerable * _pf("utility.skill_vulnerable_weight")
		if int(me["kind"]) == 1 and gap > attack_reach and gap < 120:
			skill_score += 0.21
		if int(me["kind"]) == 3 and not me["ink"].is_empty() and gap > 70:
			skill_score += 0.15
		if int(me["kind"]) == 4 and me.get("unarmed",false):
			skill_score -= 0.3
		skill_score += float(role["skill_bias"]) + _matchup_value(snapshot, "skill_bias")
		scores[&"skill"] = skill_score

	if int(me["energy"]) >= _pi("utility.ultimate_energy_min") \
			and gap <= float(me["ultimate_reach"]) + _pf("utility.ultimate_reach_margin"):
		var ultimate_score := _pf("utility.ultimate_base") \
			+ float(profile_data["aggression"]) * _pf("utility.ultimate_aggression_weight")
		if vulnerable > 0.0:
			ultimate_score += _pf("utility.ultimate_vulnerable_base") \
				+ vulnerable * _pf("utility.ultimate_vulnerable_weight")
		ultimate_score += _pf("role.ultimate_bias") + _matchup_value(snapshot, "ultimate_bias")
		scores[&"ultimate"] = ultimate_score

	var ranged_score := _ranged_score(snapshot, gap)
	if ranged_score > 0.0:
		var ranged_total := ranged_score + float(role["ranged_bias"]) \
			+ _matchup_value(snapshot, "ranged_bias")
		ranged_total += _pf("map.%d.ranged_bias" % map_id)
		ranged_total *= _pf("map.ranged_weight")
		if self_on_platform:
			ranged_total += _pf("map.high_ground_ranged_bias")
		scores[&"ranged"] = ranged_total

	var defense_scale := clampf(1.0 + _matchup_value(snapshot, "defense_bias"), 0.1, 2.0)
	var guard_score_bonus := _reaction_bias(reaction_type, "guard_bias")
	var jump_score_bonus := _reaction_bias(reaction_type, "jump_bias") \
		+ _matchup_value(snapshot, "jump_bias") + _pf("map.%d.jump_bias" % map_id)
	if reaction_type == "projectile":
		guard_score_bonus += _matchup_value(snapshot, "anti_projectile_bias")
		jump_score_bonus += _matchup_value(snapshot, "anti_projectile_bias")
	elif reaction_type == "rush" or reaction_type == "pierce":
		guard_score_bonus += _matchup_value(snapshot, "anti_rush_bias")
		jump_score_bonus += _matchup_value(snapshot, "anti_rush_bias")
	elif reaction_type == "summon":
		guard_score_bonus += _matchup_value(snapshot, "anti_summon_bias")
		jump_score_bonus += _matchup_value(snapshot, "anti_summon_bias")
	if bool(snapshot.get("self_under_platform", false)) and reaction_type == "projectile":
		guard_score_bonus += _pf("map.platform_cover_bias")

	if threat > 0.0:
		var defense_chance := clampf(
			float(profile_data["defense"]) * (_pf("utility.defense_habit_base") + habits.bonus(float(profile()["habit"])))
				* _reaction_scale(reaction_type, "guard_prob_scale") * defense_scale,
			0.0,
			_pf("utility.defense_chance_cap")
		)
		var threat_key := "%d:%d" % [
			int(opponent["move"]),
			int(snapshot["tick"]) / maxi(1, _pi("utility.threat_key_tick_div")),
		]
		if _roll_once("guard:" + threat_key, defense_chance):
			var guard_score := _pf("utility.defense_guard_score_base") \
				+ threat * _pf("utility.defense_guard_score_threat") + guard_score_bonus
			if near_corner:
				guard_score += _pf("map.corner_guard_bias")
			scores[&"guard"] = guard_score
		if int(opponent["move"]) == 8 and gap > _pf("utility.ranged_jump_gap_min"):
			scores[&"jump"] = (_pf("utility.ranged_jump_score_base") \
				+ threat * _pf("utility.ranged_jump_score_threat")) * _pf("map.jump_weight") \
				+ jump_score_bonus
		elif jump_score_bonus > 0.0 and not scores.has(&"jump"):
			scores[&"jump"] = (0.20 + jump_score_bonus) * _pf("map.jump_weight")
	elif gap < attack_reach + _pf("utility.anticipation_reach_margin"):
		# Stronger agents sometimes pre-empt rather than waiting for an active hitbox.
		var anticipation := _pf("utility.anticipation_base") \
			+ float(profile_data["defense"]) * _pf("utility.anticipation_defense_weight")
		if rng.randf() < anticipation:
			var anticipation_score := _pf("utility.anticipation_guard_score") + guard_score_bonus
			if near_corner:
				anticipation_score += _pf("map.corner_guard_bias")
			scores[&"guard"] = anticipation_score

	var platform_seek_bias := _pf("map.platform_seek_bias")
	if platform_seek_bias > 0.0 and platforms.size() > 0 and not self_on_platform \
			and not scores.has(&"jump"):
		scores[&"jump"] = (0.20 + platform_seek_bias) * _pf("map.jump_weight") + jump_score_bonus
	if self_on_platform and float(snapshot.get("platform_edge_dist", 9999.0)) < 40.0:
		var edge_jump := _pf("map.edge_jump_bias")
		if edge_jump > 0.0 and not scores.has(&"jump"):
			scores[&"jump"] = (0.20 + edge_jump) * _pf("map.jump_weight")

	scores[&"wait"] = _pf("utility.wait_base")
	if master_mode:
		habits.apply_habit_scores(scores, prediction, role)
	if scores.is_empty():
		return &"approach"

	var best_action: StringName = &"wait"
	var best_score := -1000.0
	var mistake := float(profile_data["mistake"])
	for action: StringName in scores:
		if action == &"guard" and bool(scores[action] <= 0.0):
			continue
		var score := float(scores[action])
		score += rng.randf_range(
			-mistake * _pf("utility.mistake_noise_neg"),
			mistake * _pf("utility.mistake_noise_pos")
		)
		if action == _last_action and score > 0.0:
			score += _pf("utility.repeat_action_bonus")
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
	return Profiles.role_strategy(me, _params)


func _master_tactical_action(
	snapshot: Dictionary,
	now_tick: int,
	gap: float,
	threat: float
) -> StringName:
	var forecast := _forecast_attack(snapshot, now_tick)
	var me: Dictionary = snapshot["self"]
	var role_id := String(_role_strategy(me)["id"])
	var reaction_type := _opponent_attack_type(snapshot)
	var guard_scale := clampf(_reaction_scale(reaction_type, "guard_prob_scale"), 0.1, 2.0)
	var jump_scale := clampf(_reaction_scale(reaction_type, "jump_prob_scale"), 0.1, 2.0)
	if forecast.is_empty():
		var immediate_punish := _master_punish_action(snapshot, now_tick, gap)
		if immediate_punish != &"":
			return immediate_punish
		# Pre-emptive guard for close neutral/dashing opponents: with a 5-frame
		# reaction delay, fast attacks (4-8 startup frames) cannot always be guarded on
		# reaction alone; holding guard in threat range is the human-like answer.
		var opponent_snapshot: Dictionary = snapshot["opponent"]
		var opponent_state := int(opponent_snapshot.get("state", -1))
		if opponent_state in [Fighter.State.FREE, Fighter.State.DASH]:
			var opponent_reach := float(opponent_snapshot.get("attack_reach", 50.0))
			if gap <= opponent_reach + _pf("utility.anticipation_reach_margin"):
				var preempt_chance := clampf(
					_pf("utility.anticipation_base")
					+ float(profile()["defense"]) * _pf("utility.anticipation_defense_weight"),
					0.0,
					1.0
				)
				preempt_chance *= clampf(1.0 + _matchup_value(snapshot, "defense_bias"), 0.1, 2.0)
				if _roll_once(
					"master_preempt:%d" % (now_tick / maxi(1, _pi("utility.threat_key_tick_div"))),
					clampf(preempt_chance, 0.0, 1.0)
				):
					return &"guard"
	if not forecast.is_empty():
		var active_in := int(forecast["active_in"])
		var active_left := int(forecast["active_left"])
		var move := int(forecast["move"])
		var in_range := bool(forecast["in_range"])
		if in_range and active_in <= _pi("master.in_range_active_in_max") and active_left > 0:
			var spec: Dictionary = forecast["spec"]
			var defense_roll_chance := clampf(_pf("master.defense_roll") * guard_scale, 0.0, 1.0)
			if role_id == "boxer":
				if _roll_once(
					"master_boxer_guard:%d" % (now_tick / 4),
					clampf(_pf("master.boxer_guard_chance") * guard_scale, 0.0, 1.0)
				):
					return &"guard"
				return &"attack" if gap <= float(me["attack_reach"]) + _pf("master.confirm_reach_margin") else &"approach"
			if move == 8 and gap > _pf("master.ranged_jump_gap"):
				var move8_chance := clampf(_pf("master.move8_jump_chance") * jump_scale, 0.0, 1.0)
				if move8_chance >= 1.0 or _roll_once(
					"master_move8:%d" % (now_tick / 4),
					move8_chance
				):
					return &"jump"
				return &"guard" if _roll_once(
					"master_defense:%d:%d:%d" % [move, now_tick / 4, _now_distance_bucket(snapshot)],
					defense_roll_chance
				) else &"retreat"
			if bool(spec.get("pierce", false)):
				if absf(float(snapshot["gap"])) > _pf("master.pierce_jump_gap"):
					var pierce_chance := clampf(_pf("master.pierce_jump_chance") * jump_scale, 0.0, 1.0)
					if pierce_chance >= 1.0 or _roll_once(
						"master_pierce:%d" % (now_tick / 4),
						pierce_chance
					):
						return &"jump"
					return &"retreat"
				return &"retreat"
			var defense_key := "master_defense:%d:%d:%d" % [
				move,
				now_tick / 4,
				_now_distance_bucket(snapshot),
			]
			if _roll_once(defense_key, defense_roll_chance):
				return &"guard"
			return &"retreat"
		if in_range and active_in < 0 and active_left <= 0:
			return _master_punish_action(snapshot, now_tick, gap)
	if threat >= _pf("master.threat_threshold") and gap < _pf("master.anticipate_gap"):
		if role_id == "boxer":
			return &""
		var prediction := habits.opponent_probabilities(snapshot)
		if float(prediction.get(&"attack", 0.0)) > _pf("master.prediction_attack_min"):
			if _roll_once(
				"master_anticipate:%d" % (now_tick / 6),
				clampf(_pf("master.anticipate_roll") * guard_scale, 0.0, 1.0)
			):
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
	var punish_chance := clampf(
		_pf("master.punish_roll") * clampf(1.0 + _matchup_value(snapshot, "punish_bias"), 0.1, 2.0),
		0.0,
		1.0
	)
	if not _roll_once("master_punish:%d:%d" % [now_tick / 3, available], punish_chance):
		return &""
	var candidates: Array[Dictionary] = []
	var energy := int(me["energy"])
	var role_id := String(_role_strategy(me)["id"])
	if gap <= float(me["attack_reach"]) + _pf("master.punish_attack_reach_margin") \
			and int(me["attack_start"]) <= available + _pi("master.punish_start_margin"):
		candidates.append({
			"action": &"attack",
			"score": (_pf("master.punish_attack_boxer_base") if role_id == "boxer" else _pf("master.punish_attack_score_base")) \
				+ minf(float(available), _pf("master.punish_attack_time_cap")) * _pf("master.punish_attack_time_weight"),
		})
	if energy >= _pi("utility.skill_energy_min") \
			and gap <= float(me["skill_reach"]) + _pf("master.punish_skill_reach_margin") \
			and int(me["skill_start"]) + (ceili(maxf(0,gap-52)/32.) if role_id=="qingya" else 0) <= available + _pi("master.punish_start_margin"):
		candidates.append({
			"action": &"skill",
			"score": (_pf("master.punish_skill_boxer_base") if role_id == "boxer" else _pf("master.punish_skill_score_base")) \
				+ minf(float(available), _pf("master.punish_skill_time_cap")) * _pf("master.punish_skill_time_weight"),
		})
	if energy >= _pi("utility.ultimate_energy_min") \
			and gap <= float(me["ultimate_reach"]) + _pf("master.punish_ultimate_reach_margin") \
			and int(me["ultimate_start"]) + _pi("master.punish_ultimate_start_margin") <= available:
		candidates.append({
			"action": &"ultimate",
			"score": _pf("master.punish_ultimate_score_base") \
				+ minf(float(available), _pf("master.punish_ultimate_time_cap")) * _pf("master.punish_ultimate_time_weight"),
		})
	if int(me["kind"]) == 2 and not bool(me["spirit"]) \
			and bool(me["can_ranged"]) and gap >= _pf("master.punish_ranged_gap_min") and gap <= _pf("master.punish_ranged_gap_max") \
			and int(me["ranged_start"]) <= available + 2:
		candidates.append({
			"action": &"ranged",
			"score": _pf("master.punish_ranged_score_base") \
				+ minf(float(available), _pf("master.punish_ranged_time_cap")) * _pf("master.punish_ranged_time_weight"),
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
	var active_end := int(spec.get("start", _pi("punish.default_start"))) \
		+ int(spec.get("active", _pi("punish.default_active")))
	if age < active_end:
		return 0
	return maxi(0, int(spec.get("end", active_end)) - age)


func _forecast_attack(snapshot: Dictionary, now_tick: int) -> Dictionary:
	var opponent: Dictionary = snapshot["opponent"]
	if int(opponent["state"]) != Fighter.State.ATTACK:
		return {}
	var spec: Dictionary = opponent["current"]
	var age := _project_age(snapshot, now_tick)
	var start := int(spec.get("start", _pi("threat.default_start")))
	var active := int(spec.get("active", _pi("threat.default_active")))
	var active_end := start + active
	var reach := float(spec.get("reach", _pf("master.forecast_default_reach")))
	if opponent["move"] == 4 and not opponent["spirit"]:
		reach = float(opponent["skill_reach"])
	var gap := absf(float(snapshot["gap"]))
	return {
		"move": int(opponent["move"]),
		"age": age,
		"active_in": start - age,
		"active_left": active_end - age,
		"in_range": gap <= reach + _pf("master.forecast_reach_margin"),
		"spec": spec,
	}


func _project_age(snapshot: Dictionary, now_tick: int) -> int:
	var opponent: Dictionary = snapshot["opponent"]
	var elapsed := maxi(0, now_tick - int(snapshot["tick"]))
	return int(opponent["age"]) + elapsed


func _now_distance_bucket(snapshot: Dictionary) -> int:
	return habits.distance_bucket(absf(float(snapshot["gap"])))


func _threat_strength(snapshot: Dictionary, now_tick := -1) -> float:
	var opponent: Dictionary = snapshot["opponent"]
	if int(opponent["state"]) != Fighter.State.ATTACK:
		return 0.0
	var spec: Dictionary = opponent["current"]
	var age := _project_age(snapshot, now_tick) if now_tick >= 0 else int(opponent["age"])
	var start := int(spec.get("start", _pi("threat.default_start")))
	var active := int(spec.get("active", _pi("threat.default_active")))
	if age < start - _pi("threat.age_before_start") \
			or age > start + active + _pi("threat.age_after_active"):
		return 0.0
	var reach := float(spec.get("reach", _pf("threat.default_reach")))
	var gap := absf(float(snapshot["gap"]))
	if gap > reach + _pf("threat.reach_margin"):
		return 0.0
	if age < start:
		return clampf(
			_pf("threat.pre_start_base") + float(start - age) * _pf("threat.pre_start_rate"),
			0.0,
			_pf("threat.pre_start_cap")
		)
	return clampf(
		_pf("threat.active_base") - float(age - start) / float(maxi(1, active + _pi("threat.active_window_pad"))),
		_pf("threat.active_min"),
		_pf("threat.active_max")
	)


func _vulnerability(snapshot: Dictionary, now_tick := -1) -> float:
	var opponent: Dictionary = snapshot["opponent"]
	var state := int(opponent["state"])
	if state in [Fighter.State.STUN, Fighter.State.BLOCK]:
		return _pf("vulnerable.stun_block")
	if state in [Fighter.State.DOWN, Fighter.State.RISE]:
		return _pf("vulnerable.down_rise")
	if state == Fighter.State.ATTACK:
		var spec: Dictionary = opponent["current"]
		var age := _project_age(snapshot, now_tick) if now_tick >= 0 else int(opponent["age"])
		var end := int(spec.get("end", _pi("vulnerable.default_end")))
		var start := int(spec.get("start", _pi("vulnerable.default_start")))
		var active := int(spec.get("active", _pi("vulnerable.default_active")))
		if age > start + active:
			return clampf(
				float(age - end + _pf("vulnerable.recovery_pad")) \
					/ maxf(1.0, _pf("vulnerable.recovery_divisor")),
				_pf("vulnerable.recovery_min"),
				_pf("vulnerable.recovery_max")
			)
	return 0.0


func _ranged_score(snapshot: Dictionary, gap: float) -> float:
	var me: Dictionary = snapshot["self"]
	var ink: Dictionary = me["ink"]
	if int(me["kind"]) == 3:
		if not ink.is_empty() and not bool(ink.get("swapped", false)) and bool(me["can_ranged"]):
			if gap < 72.0 and absf(float(me["x"]) - float(ink.get("x", me["x"]))) > 32.0:
				return 0.88
		if int(me["ink_cooldown"]) == 0 and gap >= 54.0 and gap <= 205.0:
			return 0.81
		return 0.0
	if int(me["kind"]) == 2 and not bool(me["spirit"]):
		if bool(me["can_ranged"]) and gap >= 105.0 and gap <= 360.0:
			return 0.72
		return 0.0
	if int(me["kind"]) == 4:
		if bool(me["can_ranged"]) and gap >= 38.0 and gap <= 168.0:
			return 0.74
		return 0.0
	if int(me["kind"])==8:
		if not me.can_ranged:return 0.0
		if me.get("bird_broken",false):
			# A three-second refit needs space. Never choose it as a melee punish.
			return .63 if gap>=290 and int(snapshot.opponent.state)!=Fighter.State.ATTACK else 0.0
		return .79 if gap>=80 else 0.0
	if int(me["kind"]) == 6:
		return 0.78 if bool(me["can_ranged"]) and gap>=44 and gap<=124 else 0.0
	if int(me["kind"]) == 5:
		if bool(me["can_ranged"]) and gap >= 32.0:
			return 0.76
		return 0.0
	if bool(me["spirit"]) and gap > _pf("xuanling.ranged_gap_min") \
			and gap < _pf("xuanling.ranged_gap_max"):
		return _pf("xuanling.ranged_score") + (0.18 if snapshot.get("self_has_wolves",false) else 0.0)
	return 0.0


func _chain_input(snapshot: Dictionary) -> Dictionary:
	var me: Dictionary = snapshot["self"]
	# Only the summoner can turn two deliberately short jabs into a remote trap.
	if me["spirit"] and int(me["state"]) == Fighter.State.ATTACK and me["move"] in [1,2] \
			and not me["contact"] and me["age"] >= 6 and absf(snapshot["gap"]) < 136 \
			and (snapshot.get("self_has_wolves",false) or me["energy"] < 50):
		return {"attack":true}
	if int(me["state"]) != Fighter.State.ATTACK or not bool(me["confirmed"]):
		return {}
	var move := int(me["move"])
	var spec: Dictionary = me["current"]
	if int(spec.get("link", 0)) == 0:
		return {}
	if me.kind == Umbrella.KIND:
		if me.phase == Umbrella.YELAN and me.ticks <= 0:
			return {}
		var link_start := int(spec.link_start)
		if me.age < link_start-3 or me.age >= spec.link_end:
			return {}
		var link_key := "umbrella:%d:%d:%d" % [me.phase, move, _last_tick - int(me.age)]
		if _chain_key != link_key:
			_chain_key = link_key
			_chain_allowed = rng.randf() < Umbrella.link_chance(me,profile().combo)
		return Umbrella.followup(me) if _chain_allowed else {}
	var key := "%d:%d:%d" % [move, int(me["hits"]), int(me["age"]) / 3]
	if key != _chain_key:
		_chain_key = key
		var combo_chance := clampf(
			float(profile()["combo"]) + _matchup_value(snapshot, "combo_bias"),
			0.0,
			1.0
		)
		if bool(me["spirit"]) and move == 3:
			combo_chance = clampf(combo_chance * _pf("xuanling.move3_chain_chance_scale"), 0.0, 1.0)
		_chain_allowed = rng.randf() < combo_chance
	if not _chain_allowed:
		return {}
	if int(me["kind"])==8 and move in [1,2,3,7]:return {"attack":true}
	if int(me["kind"]) == 0 and not me["spirit"] and move in [1,2]:
		return {"attack": true}
	if int(me["kind"]) == 1 and move == 1 and int(me["energy"]) >= 50:
		return {"skill": true}
	if int(me["kind"]) == 3 and move in [3,10]:
		return {"attack": true}
	if int(me["kind"]) == 3 and move == 2 and int(me["energy"]) >= 50 and not me["ink"].is_empty():
		return {"skill": true}
	if int(me["kind"]) == 1 and move in [1, 2, 3]:
		return {"attack": true}
	if bool(me["spirit"]) and move in [1, 2, 3]:
		return {"attack": true}
	if int(me["kind"]) in [2,6] and move in [1, 2, 3]:
		return {"attack": true}
	if int(me["kind"]) == 3 and move in [1, 2]:
		return {"attack": true}
	if int(me["kind"]) in [4, 5] and move in [1, 2]:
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
				if snapshot["self"]["kind"] == 5 and abs(gap)>150 and abs(snapshot["self"]["y"]-snapshot["opponent"]["y"])<20:
					result.guard = true
		_:
			result.axis = 0
	return result


func _intent_duration(action: StringName) -> int:
	match action:
		&"guard":
			if _is_xuanling_active or (_params_injected and _generic_profile_active):
				return _pi("intent.guard_hold_frames")
			return 10 + difficulty * 2
		&"dash":
			return _pi("intent.dash_frames")
		&"jump":
			return _pi("intent.jump_frames")
		&"attack":
			return _pi("intent.attack_frames")
		&"skill":
			return _pi("intent.skill_frames")
		&"ultimate":
			return _pi("intent.ultimate_frames")
		&"ranged":
			return _pi("intent.ranged_frames")
		_:
			return _pi("intent.default_frames")


func _roll_once(key: String, chance: float) -> bool:
	if key.is_empty():
		return rng.randf() < chance
	if key == _chain_key:
		return _chain_allowed
	# Reuse the combo cache only for combo keys. Other decisions remain independent.
	return rng.randf() < chance


func _is_guard(snapshot: Dictionary) -> bool:
	return int(snapshot["state"]) in [Fighter.State.GUARD, Fighter.State.BLOCK]
