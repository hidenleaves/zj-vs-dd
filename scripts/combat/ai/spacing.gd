extends RefCounted
## Non-story duels only. Stop repeating short-range attacks against a stationary
## opponent outside their pixel contact range. Use the normal delayed observation.
const Fighter = preload("res://scripts/combat/fighter.gd")
const Pursuit = preload("res://scripts/combat/ai/ledge_pursuit.gd")
var since := -1
var idle_since := -1
var self_hp := -1
var focus := Vector2i.ZERO
var hp := -1
var last_tick := -1
var misses := 0
var last_swing := -1
var adjustments := 0


func steer(duel, seat: int, foe: Dictionary, raw: Dictionary) -> Dictionary:
	var now: int = duel.tick
	var me: Fighter = duel.players[seat]
	var goal := Vector2i(foe.x, foe.support_y)
	# A stationary opponent can be attacking or guarding. Track their feet
	# independently of those poses and restart on movement or actual contact.
	var planted: bool = foe.grounded and foe.state in [
		Fighter.State.FREE, Fighter.State.ATTACK, Fighter.State.GUARD
	]
	if now < last_tick or not planted or self_hp != me.health \
			or absi(focus.x - goal.x) > 6 or focus.y != goal.y or hp != foe.health:
		since = now
		idle_since = now
		self_hp = me.health
		focus = goal
		hp = foe.health
		misses = 0
		last_swing = -1
	if foe.state != Fighter.State.FREE:
		idle_since = now
	last_tick = now
	if not planted or not me.grounded \
			or absi(me.support_y - goal.y) >= Pursuit.MELEE_STEP \
			or duel.freeze > 0 or not duel.cinematic.is_empty() \
			or duel.result != "" or duel.pending_result != "":
		return raw
	if me.state == Fighter.State.ATTACK:
		if me.confirmed or me.contact:
			misses = 0
			since = now
			idle_since = now
			return raw
		var spec: Dictionary = me.moves[me.move]
		var started := now - me.age
		if me.move in [1, 2, 3] and me.age >= spec.start + spec.active and started != last_swing:
			last_swing = started
			misses += 1
	elif me.state not in [Fighter.State.FREE, Fighter.State.GUARD]:
		return raw
	# Let deliberate openers and the spirit's remote third hit play out.
	# Against an active opponent preserve intended blocks. Sustained misses
	# should still prompt a step in during a recovery or between guard taps.
	var idle := now - idle_since
	var quiet := now - since
	var waiting := idle >= 210 or (idle >= 90 and misses >= 2)
	if not waiting:
		if quiet < 156 or (misses < 2 and quiet < 270) or raw.get("guard", false):
			return raw
		if foe.state == Fighter.State.ATTACK and foe.age < foe.current.start + foe.current.active:
			return raw
	var gap := goal.x - me.x
	if absi(gap) > 42:
		adjustments += 1
		return {"axis": signi(gap)}
	if me.state == Fighter.State.FREE and now - since >= 210:
		adjustments += 1
		return {"attack": true}
	return raw
