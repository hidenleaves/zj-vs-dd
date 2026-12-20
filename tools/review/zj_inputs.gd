extends RefCounted
## Optional input-only capture controller for ZJ. It reacts to current fighter
## poses and confirmed hits. No health, energy, time or opponent edits.
const Wire = preload("res://scripts/net/protocol.gd")
const Fighter = preload("res://scripts/combat/fighter.gd")
var tapped := {}
var last_guard := false


func press(duel, bot) -> Dictionary:
	var raw: Dictionary = bot.fight_input(duel)
	var keys := _choice(duel, duel.players[0], duel.players[1], raw)
	var out := Wire.unpack_input(Wire.pack_input(keys))
	# Repeated button edges need a release between taps.
	for key in ["attack", "skill", "burst", "jump", "ultimate", "ranged"]:
		if not out[key]:
			continue
		if duel.tick - int(tapped.get(key, -101)) < 5:
			out[key] = false
		else:
			tapped[key] = duel.tick
	if out.ultimate and not out.skill:
		out.ultimate = false
	assert(Wire.valid(Wire.pack_input(out)))
	last_guard = out.guard
	return out


func _choice(duel, me: Fighter, foe: Fighter, raw: Dictionary) -> Dictionary:
	var gap := absi(foe.x - me.x)
	var axis := signi(foe.x - me.x)
	if duel.freeze > 0 or not duel.cinematic.is_empty():
		return {"guard": last_guard}
	if me.state == Fighter.State.ATTACK:
		if me.move in [1, 2] and me.confirmed and me.age <= me.moves[me.move].start + 7:
			if me.move == 2 and me.energy >= 50:
				return {"skill": true}
			return {"attack": true}
		return {}
	# Delegate airborne inputs and routes to higher ground to the normal CPU.
	if not me.grounded or absi(me.y - foe.y) > 24:
		return raw
	if me.state not in [Fighter.State.FREE, Fighter.State.GUARD, Fighter.State.BLOCK]:
		return {}
	if foe.state == Fighter.State.ATTACK:
		var move: Dictionary = foe.moves[foe.move]
		var close := gap < int(move.get("reach", 100)) + 25
		if foe.age >= 2 and foe.age < move.start + move.active and (close or foe.move in [5, 8]):
			return {"guard": true}
	if foe.state in [Fighter.State.KO, Fighter.State.DOWN, Fighter.State.RISE]:
		return {"axis": axis} if gap > 45 else {}
	if gap <= 64:
		return {"attack": true}
	if gap <= 130 and me.energy >= 50:
		return {"skill": true}
	return {"axis": axis, "burst": gap >= 111 and me.cooldown == 0}
