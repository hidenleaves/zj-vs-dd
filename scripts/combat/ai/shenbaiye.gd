extends RefCounted
## Only delayed observations of the rival and the fighter's own resources.
## No live duel, input history or combat mutation is available to this policy.
const Fighter = preload("res://scripts/combat/fighter.gd")
const Rules = preload("res://scripts/characters/shenbaiye/rules.gd")
const State = Fighter.State
const KIND := 7
const BAILU := Rules.Phase.BAILU
const YELAN := Rules.Phase.YELAN

static func link_chance(me: Dictionary, combo: float) -> float:
	# White has gaps after the third touch. Red is a fast linked string.
	if me.phase == YELAN:
		return 0.92 + 0.08 * combo
	return 0.50 + 0.50 * combo if me.move in [1,2] else 0.55 * combo

static func followup(me: Dictionary) -> Dictionary:
	if me.move == 2:
		# Start the night with six cuts, then link a quicker skill off the
		# second hit in the last six seconds. White still breaks pressure.
		if me.phase == YELAN and me.ticks > 0 and me.ticks <= Rules.NIGHT_TICKS / 2:
			return {"skill":true}
		if me.phase == BAILU and me.units >= Rules.FLOWER_COST and me.units < 15 * Rules.POINT and me.health < 25:
			return {"skill":true}
	return {"attack":true}

static func choose(snapshot: Dictionary, profile: Dictionary, rng: RandomNumberGenerator) -> StringName:
	var me: Dictionary = snapshot.self
	if me.phase not in [BAILU, YELAN] or (me.phase == YELAN and me.ticks <= 0):
		return &"wait"
	# Hold a defensive input through blockstun and the last few frames
	# before standing up. Never force a guard during the actual stun.
	if me.state in [State.BLOCK,State.STUN,State.RISE] and me.lock <= profile.decision_min:
		return &"guard"
	if me.state not in [State.FREE, State.GUARD]:
		return &"wait"
	var rival: Dictionary = snapshot.opponent
	var gap := absi(snapshot.gap)
	var level := absi(me.y - rival.y) <= 30
	if not me.grounded:
		return &"attack" if level and gap < 53 and not me.air_used else &"approach"
	if not level:
		return &"guard" if gap < 65 and not rival.grounded and rival.vy >= 0 else &"approach"
	var strike: Dictionary = rival.current
	var attacking: bool = rival.state == State.ATTACK and rival.age < strike.get("start", 0) + strike.get("active", 0)
	var threat: bool = attacking and gap <= int(strike.get("reach", 0)) + 20
	if threat and strike.get("pierce", false):
		return &"jump" if gap > 72 else &"retreat"
	if me.phase == BAILU:
		# Holding the umbrella is a prediction at close range. If the rival
		# waits, break the stand-off with a short string or a step in.
		var guard_band := maxi(104, rival.attack_reach + 3 * profile.reaction)
		if rival.can_ranged or rival.move == 8:
			guard_band += 18
		var anticipate: bool = gap <= guard_band and rival.state in [State.FREE, State.DASH, State.ATTACK]
		var projectile: bool = rival.state == State.ATTACK and rival.move == 8 and gap <= 275
		if (threat or projectile) and rng.randf() < 0.78 + 0.22 * profile.defense:
			return &"guard"
		var cornered := mini(snapshot.corner_dist_left, snapshot.corner_dist_right) < 58
		if me.units >= Rules.FLOWER_COST and me.units < Rules.CAP and gap <= me.skill_reach:
			var needs_space: bool = me.units < 15 * Rules.POINT and (me.health <= 25 or (cornered and me.health < 50))
			if needs_space or rival.health <= 10:
				return &"skill"
		if anticipate and rng.randf() < 0.65 + 0.30 * profile.defense:
			return &"guard"
		if gap <= me.attack_reach + 3:
			if not cornered and gap < 46 and rng.randf() < profile.mistake:
				return &"retreat"
			return &"attack"
		return &"dash" if gap > 200 and me.cooldown == 0 else &"approach"

	var guarded: bool = rival.state in [State.GUARD, State.BLOCK]
	# The delayed picture can still show the last hit of our own launcher
	# as a standing stun. Give it time to resolve before the next draw.
	var knocked_away: bool = me.confirmed and me.move in [4,11] and rival.state == State.STUN
	var protected: bool = knocked_away or rival.state in [State.DOWN, State.RISE, State.KO]
	if rival.state == State.RISE and rival.lock < profile.reaction:
		protected = false
	# Keep the single draw for a likely knockout or the final 1.2 seconds.
	var kill: bool = rival.health <= Rules.FINISH_DAMAGE
	var last_chance: bool = me.ticks < 72
	if not protected and me.can_finish and gap <= me.ultimate_reach and (kill or last_chance):
		if not guarded or me.ticks < 32:
			return &"ultimate"
	if threat and rng.randf() < profile.defense:
		return &"guard"
	if protected:
		return &"approach" if gap > me.attack_reach else &"wait"
	# Outside a confirmed link, dash slash punishes an exposed recovery.
	if not guarded and gap <= me.skill_reach and rival.state == State.ATTACK:
		if not attacking and rng.randf() < profile.punish:
			return &"skill"
	if gap <= me.attack_reach + 16:
		return &"attack"
	if gap >= 105 and gap < 260 and me.can_ranged and not guarded and rng.randf() < profile.aggression:
		return &"ranged"
	return &"dash" if gap > 95 and me.cooldown == 0 else &"approach"
