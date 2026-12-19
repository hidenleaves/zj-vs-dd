extends SceneTree
const Duel = preload("res://scripts/combat/duel.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const Protocol = preload("res://scripts/net/protocol.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _initialize():
	var d = Duel.new()
	var a = d.players[0]
	a.select(2)
	var initial: int
	a.begin(8)
	check(not a.can_ranged(), "throw cannot repeat")
	a.begin(4)
	check(a.cast_intent == 1, "extended chase during cooldown")
	initial = Protocol.digest(d)
	a.rush_cooldown -= 1
	check(initial != Protocol.digest(d), "cooldown affects digest")
	a.begin(3)
	a.age = a.moves[3].start
	a.receive(a.moves[1],1,false)
	check(a.state == a.State.STUN, "no armor on active frame")
	var table := []
	for slot in 7:
		for plan in ["J","JL","LJ","L","U","burst","miss"]:
			for side in 2:
				var record := probe(slot,plan,side)
				table.append(record)
				if plan == "miss":
					if slot == 6:
						check(record.damage == 17, "wave travels across the arena")
					elif slot == 5:
						check(record.damage == 18 and record.hits.size() == 3, "fan locks distant target")
					elif slot == 2:
						check(record.damage == 18 and record.hits.size() == 3, "wolf pursues distant idle target")
					else:
						check(record.damage == 0 and record.hits.is_empty(), "distant L misses")
				elif plan in ["J","U","L"]:
					check(record.damage > 0, str(record))
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		var file := FileAccess.open(args[0],FileAccess.WRITE)
		file.store_string(JSON.stringify(table))
		file.close()
	print("V2_PROBES ",table.size()," failures=",failures)
	quit(1 if failures else 0)


func probe(slot: int, plan: String, side: int) -> Dictionary:
	var d = Duel.new()
	var p = d.players[side]
	var target = d.players[1-side]
	p.select(Roster.KINDS[slot],slot==2)
	target.select(1)
	p.energy = 100
	p.x = 280 if side == 0 else 360
	target.x = p.x + 41 * p.face
	if plan == "miss":
		p.x = 32 if side == 0 else 608
		target.x = 640 - p.x
	var casts := []
	var hits := []
	var best := 0
	var chain := 0
	var free_at := -1
	for frame in 235:
		var keys := [{},{}]
		if frame == 0:
			keys[side] = {attack=plan in ["J","JL","burst"],skill=not plan in ["J","JL","burst"],ultimate=plan=="U"}
		elif p.state == p.State.ATTACK and p.moves[p.move].link and p.confirmed:
			var cancel: bool = plan == "JL" and p.move == (2 if slot == 4 else 1)
			keys[side] = {attack=not cancel,skill=cancel}
		elif p.state == p.State.FREE and free_at < 0:
			free_at = frame
			keys[side] = {attack=plan=="LJ",skill=plan=="burst",ultimate=plan=="burst"}
		var prev = d.tick
		var hp = target.health
		d.advance(keys)
		if d.tick == prev: continue
		if p.state==p.State.ATTACK and p.age==1: casts.append(p.move)
		for event in d.impacts:
			if event.source != side: continue
			hits.append([d.tick,event.move,hp-target.health])
			chain = hp-target.health + (chain if event.get("continued",false) else 0)
			best = maxi(best,chain)
			hp = target.health
	return {id=Roster.IDS[slot],side=side,plan=plan,damage=100-target.health,continuous=best,hits=hits,casts=casts,first_free=free_at}
