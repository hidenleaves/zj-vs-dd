extends RefCounted
## Optional deterministic utility for a high-commitment boxer cast, not a learned model.
const Fighter = preload("res://scripts/combat/fighter.gd")
const START := 61
const ACTIVE := 28
const SPEED := 22
const INITIAL_FRONT := 58
const HURT_HALF := 17
const TAKEN_COST := 0.8
const ENERGY_COST := 0.07
const INTERRUPT_COST := 8.0
const WHIFF_COST := 5.0
const KO_BONUS := 12.0
const MIN_EXPECTED_REWARD := 2.0

static func result(allow: bool, why: StringName, score := 0.0, eta := -1) -> Dictionary:
	return {"allow": allow, "reason": why, "score": score, "eta": eta}

static func decide(own: Dictionary, observed: Dictionary, now_tick: int, expected_delay := 1) -> Dictionary:
	if int(own.get("kind", -1)) != 1 or int(own.get("state", -1)) != Fighter.State.FREE:
		return result(false, &"own_not_free_boxer")
	if int(own.get("energy", 0)) != 100 or not bool(own.get("grounded", false)):
		return result(false, &"own_not_ready")
	if int(own.get("command", 0)) != 0 or int(own.get("ttl", 0)) != 0:
		return result(false, &"own_buffer_occupied")
	var tick := int(observed.get("tick", now_tick))
	var delay := now_tick - tick
	var foe: Dictionary = observed.get("opponent", {})
	if delay != expected_delay or foe.is_empty():
		return result(false, &"missing_one_tick_observation" if expected_delay==1 else &"missing_expected_observation")
	if not observed.get("platforms", []).is_empty() or int(own.get("y", 0)) != 0:
		return result(false, &"unsupported_platform_geometry")
	var foe_x := int(foe.get("x", own.get("x", 0)))
	var dx := foe_x - int(own.get("x", 0))
	var gap := absi(dx)
	# First overlap of the horizontal coarse boxes for a stationary target.
	# Drawn from Fighter.strike(), not nominal reach. This is not a hit prediction.
	var eta := START + maxi(0, ceili(float(gap - INITIAL_FRONT - HURT_HALF + 1) / SPEED))
	if eta >= START + ACTIVE:
		return result(false, &"outside_projectile_path", 0.0, eta)
	var state := int(foe.get("state", -1))
	if state in [Fighter.State.DOWN, Fighter.State.RISE]:
		return result(false, &"ordinary_wakeup_precedes_projectile", 0.0, eta)
	if absi(int(foe.get("y", 0))) > 12 or absi(int(foe.get("vy", 0))) > 2:
		return result(false, &"elevated_or_moving_vertically", 0.0, eta)
	if gap < 270:
		return result(false, &"startup_interrupt_risk", 0.0, eta)
	if int(foe.get("kind", -1)) == 2:
		# Move 8 is active only while the caster stays ATTACK; do not ignore
		# an observed in-flight projectile or a funded faster ultimate.
		if state == Fighter.State.ATTACK and int(foe.get("move", 0)) in [5, 8]:
			return result(false, &"observed_ranged_attack", 0.0, eta)
		if int(foe.get("energy", 100)) >= 100:
			return result(false, &"faster_funded_ultimate", 0.0, eta)
		# 427 px conservative flying shuriken envelope plus a one-tick margin.
		# Longer startup still lets Naruto advance: this remains a pressure bet.
		if gap <= 437 or int(foe.get("health", 100)) > 42:
			return result(false, &"faster_ranged_counter_risk", 0.0, eta)
	if state != Fighter.State.GUARD:
		return result(false, &"no_observed_guard_pressure", 0.0, eta)
	var back_wall := int(observed.get("right_wall",608)) - foe_x if dx > 0 else foe_x - 32
	if back_wall > 52:
		return result(false, &"target_has_retreat_room", 0.0, eta)
	# Guard/corner is a risky pressure cue, never a guaranteed punish.
	# A confirmed-offense reward comes from actual simulation, not this prior.
	var health := float(foe.get("health", 100))
	var lethal := health <= 42.0
	var range_safety := clampf(float(gap - 270) / 250.0, 0.0, 1.0)
	# Handwritten priors, not empirical probabilities. Refit only after logged A/B.
	var p_hit := (0.50 if lethal else 0.28) + 0.08 * range_safety
	var p_interrupt := 0.28 - 0.12 * range_safety
	var p_whiff := 1.0 - p_hit - p_interrupt
	var expected_taken := 7.0 - 4.0 * range_safety
	var gross := minf(42.0, health) + (KO_BONUS if lethal else 0.0)
	var score := p_hit * gross - expected_taken * TAKEN_COST - 100.0 * ENERGY_COST
	score -= p_interrupt * INTERRUPT_COST + p_whiff * WHIFF_COST
	var allowed := score >= MIN_EXPECTED_REWARD
	var decision := result(allowed, &"corner_guard_pressure" if allowed else &"low_expected_return", score, eta)
	decision.merge({"p_hit_prior": p_hit, "p_interrupt_prior": p_interrupt, "p_whiff_prior": p_whiff})
	return decision


static func reward(outcome: Dictionary) -> float:
	# Count first projectile contact damage only, not ordinary hits in the same window.
	var damage := float(outcome.get("damage", 0.0))
	var taken := float(outcome.get("taken", 0.0))
	var spent := float(outcome.get("spent", 0.0))
	var score := damage - taken * TAKEN_COST - spent * ENERGY_COST
	if damage > 0.0 and bool(outcome.get("ko", false)):
		score += KO_BONUS
	if bool(outcome.get("interrupted", false)):
		score -= INTERRUPT_COST
	elif bool(outcome.get("whiff", false)):
		score -= WHIFF_COST
	if damage > 0.0 and bool(outcome.get("wakeup_contact", false)):
		score += 3.0
	return score
