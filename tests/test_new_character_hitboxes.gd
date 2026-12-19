extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const CombatFx = preload("res://scripts/presentation/combat_fx.gd")
const EXPECTED_PHASES := {
	4: {4: [10, 12], 6: [4, 6]},
	5: {4: [9, 30], 6: [4, 6]},
}

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred(&"run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func peak_strike(kind: int, move: int, start_x := 180) -> Rect2i:
	var duel := Duel.new()
	var p = duel.players[0]
	p.select(kind)
	p.x = start_x
	p.face = 1
	p.energy = 100
	p.begin(move)
	p.aim_x = p.x + 120 if kind==4 and move==4 else p.x
	var spec: Dictionary = p.moves[move]
	p.age = int(spec.start) + maxi(0, int(spec.active) - 1) / 2
	return p.strike()


func simulate(kind: int, move: int, defender_x: int, defender_y: int, mode: String) -> Dictionary:
	var duel := Duel.new()
	var p = duel.players[0]
	var target = duel.players[1]
	p.select(kind)
	target.select(1)
	p.x = 180
	p.y = 0
	p.face = 1
	p.energy = 100
	target.x = defender_x
	target.y = defender_y
	target.face = -1
	target.health = 100
	target.grounded = defender_y == 0
	if mode == "down":
		target.state = target.State.DOWN
		target.lock = 30
	elif mode == "jump":
		target.grounded = false
		target.vy = -14
	elif mode == "guard":
		target.state = target.State.GUARD
		target.guard_window = 8
	p.begin(move)
	p.aim_x = p.x + 120 if kind==4 and move==4 else p.x
	var spec: Dictionary = p.moves[move]
	var events: Array = []
	var active_ages: Array[int] = []
	var observed_tick := -1
	for _tick in int(spec.end) + int(spec.get("pause", 0)) + 3:
		var input2 := {guard = true} if mode == "guard" else {}
		var before_health := int(target.health)
		var before_tick := int(duel.tick)
		duel.advance([{}, input2])
		if int(duel.tick) == before_tick:
			continue
		if p.strike().has_area():
			active_ages.append(int(p.age))
		if int(duel.tick) != observed_tick:
			observed_tick = int(duel.tick)
			for contact: Dictionary in duel.impacts:
				var copy: Dictionary = contact.duplicate(true)
				copy["health_delta"] = before_health - int(target.health)
				events.append(copy)
	return {
		"events": events,
		"active_ages": active_ages,
		"health": int(target.health),
	}


func run() -> void:
	for kind in [4, 5]:
		for move in [4, 6]:
			var probe_duel := Duel.new()
			var probe = probe_duel.players[0]
			probe.select(kind)
			var spec: Dictionary = probe.moves[move]
			check(
				int(spec.start) == EXPECTED_PHASES[kind][move][0]
				and int(spec.active) == EXPECTED_PHASES[kind][move][1],
				"kind %d move %d logical timing remains unchanged" % [kind, move]
			)
			var peak := peak_strike(kind, move)
			check(peak.has_area(), "kind %d move %d has active peak hitbox" % [kind, move])
			var near_x := peak.position.x + 24
			var edge_x := peak.end.x + 8
			var far_x := peak.end.x + 80
			var near := simulate(kind, move, near_x, 0, "normal")
			var edge := simulate(kind, move, edge_x, 0, "normal")
			var far := simulate(kind, move, far_x, 0, "normal")
			var jump := simulate(kind, move, near_x, -80, "jump")
			var down := simulate(kind, move, near_x, 0, "down")
			var guard := simulate(kind, move, near_x, 0, "guard")
			check(not near.events.is_empty(), "kind %d move %d hits at close range" % [kind, move])
			check(not edge.events.is_empty(), "kind %d move %d hits at max valid edge" % [kind, move])
			if kind in [4,5] and move == 4:
				check(not far.events.is_empty(), "travelling wave reaches beyond mid-screen")
			else:
				check(far.events.is_empty(), "kind %d move %d misses beyond its edge" % [kind, move])
			if kind == 4 and move == 4:
				check(not jump.events.is_empty(), "fan tracks a high jump")
			else:
				check(jump.events.is_empty(), "kind %d move %d misses a high jump" % [kind, move])
			check(down.events.is_empty(), "kind %d move %d cannot hit a downed target" % [kind, move])
			check(not guard.events.is_empty() and bool(guard.events[0].get("blocked", false)), "kind %d move %d is blocked in guard" % [kind, move])

		var logical_box := peak_strike(kind, 6)
		check(logical_box.end.y > 0, "kind %d move 06 logical box still records the legacy below-floor tail" % kind)
		var duel := Duel.new()
		var p = duel.players[0]
		p.select(kind)
		p.x = 180
		p.face = 1
		p.energy = 100
		p.begin(6)
		p.aim_x = p.x
		var move6: Dictionary = p.moves[6]
		p.age = int(move6.start) + maxi(0, int(move6.active) - 1) / 2
		check(CombatFx.attack_bounds(p).end.y <= 280.0, "kind %d move 06 visual bounds are clipped to the floor" % kind)

	print("NEW_CHARACTER_HITBOXES checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
