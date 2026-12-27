extends SceneTree
## The real hit resolves now. Only the fall and result wait for cast recovery.
const Duel = preload("res://scripts/combat/duel.gd")
const Match = preload("res://scripts/combat/match_config.gd")
const Dummy = preload("res://scripts/combat/training_dummy.gd")
const F = Duel.Fighter
const CAST := {attack=true, ultimate=true}
const MASH := {attack=true, jump=true, axis=1, burst=true, guard=true}

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	for slot in Match.Roster.COUNT:
		for side in 2:
			check(first_hit(slot,side) == true, "first hit %s P%d" % [Match.Roster.IDS[slot],side+1])
	check(last_tick() == true, "relay lethal on the final playable tick")
	check(guard_chip() == true, "guard damage")
	check(startup_armor() == true, "lethal contact during startup armor")
	check(training() == true, "training dummy")
	check(trade() == true, "simultaneous ultimates")
	print("ULTIMATE_DEFERRED_KO fighters=%d sides=2 failures=%d" % [Match.Roster.COUNT,failures])
	quit(1 if failures else 0)

func setup(teams: Array, side := 0) -> Duel:
	var d := Duel.new()
	check(Match.apply(d,Match.create(teams[0].size(),teams,0,1)), "valid sealed match")
	d.players[0].x = 275
	d.players[1].x = 323
	d.players[side].energy = 100
	d.players[1-side].health = 1
	return d

func first_hit(slot: int, side: int) -> bool:
	var teams := [[slot],[0]]
	if side: teams.reverse()
	var d := setup(teams,side)
	var caster: F = d.players[side]
	var target: F = d.players[1-side]
	if caster.kind==7:
		# Only the awakened form can spend the finisher. A full legacy energy
		# bar in this fixture does not grant the switch or skip its recovery.
		for i in 7:caster.receive(target.moves[1],-caster.face,true,true)
		for i in 90:
			d.advance([{},{}])
			if caster.umbrella.phase==2:break
		check(caster.umbrella.phase==2 and caster.umbrella.units==200 and caster.umbrella.ticks==720,"defense awakened Yelan")
	var name: String = Match.Roster.IDS[slot] + " P" + str(side+1)
	var lethal := -1
	var fall := -1
	var meter := 0
	var windows := 0
	var damage := 0
	for frame in 900:
		var before := d.tick
		var prev := d.finisher_left
		var commands := [CAST if frame==0 else {},MASH if lethal>=0 else {}]
		if side: commands.reverse()
		d.advance(commands)
		if prev == 0 and d.finisher_left > 0: windows += 1
		if d.tick != before:
			for hit in d.impacts:
				damage += hit.actual_damage
		if target.health > 0: continue
		if lethal < 0:
			lethal = d.tick
			meter = target.energy
			check(caster.hits == 1 and damage == 1, name+" fatal first contact")
		if target.state == F.State.KO and fall < 0:
			fall = d.tick
			check(fall > lethal and caster.state != F.State.ATTACK, name+" cast ended before KO")
			check(target.lock == F.KO_FALL_FRAMES and d.finisher_left == 0, name+" full fall budget")
		if fall < 0:
			if target.state != F.State.STUN or d.pending_result != "" or d.result != "":
				printerr(name, " premature settlement tick=", d.tick, " state=", target.state)
				return false
		if d.result != "":
			check(target.state == F.State.DOWN and d.tick-fall >= F.KO_FALL_FRAMES, name+" complete KO")
			check(damage == 1 and caster.dealt == 1 and target.energy == meter, name+" no double reward")
			var id: String = Match.Roster.IDS[slot]
			var supported := Match.Roster.CARD_TICKS.has(id) or id in ["qingya","yanqiu"]
			check(windows == int(supported), name+" one supported finisher")
			print(name, " zero=",lethal," fall=",fall," settled=",d.tick," hits=",caster.hits)
			return fall > lethal and d.result == "P%d WINS" % (side+1)
	return false

func last_tick() -> bool:
	# Calibrate against a real contact, including the cast's cinematic release.
	var teams := [[7,1,5],[0,6,2]]
	var reference := setup(teams)
	for frame in 150:
		reference.advance([CAST if frame==0 else {},{}])
		if reference.players[1].health == 0: break
	var d := setup(teams)
	d.relay.remaining = reference.tick
	var target: F = d.players[1]
	for frame in 800:
		d.advance([CAST if frame==0 else {},{}])
		if d.relay.serial > 0:
			check(target.state == F.State.DOWN, "no early substitution")
			check(d.relay.bouts.size() == 1 and d.relay.bouts[0].reason == "ko" and d.relay.bouts[0].move == 5, "KO wins over clock")
			check(d.relay.current(0).kills == 1 and d.relay.current(0).damage == 1, "relay credited once")
			check(d.relay.current(0).best == 8, "relay and HUD count the same eight contacts")
			return d.relay.cursor == [0,1] and d.players[1].health > 0 and d.pending_result == ""
	return false

func guard_chip() -> bool:
	var d := setup([[7],[0]])
	var stops:=0
	for frame in 540:
		d.advance([CAST if frame==0 else {},{guard=true}])
		if d.finisher_left > 0:stops+=1
		if d.players[1].health == 0 and d.players[0].state == F.State.ATTACK:
			if d.players[1].state != F.State.BLOCK: return false
		if d.result != "": return stops==Match.Roster.CARD_TICKS.yanchi and d.result == "P1 WINS" and d.players[1].state == F.State.DOWN
	return false

func startup_armor() -> bool:
	var d := setup([[7],[3]])
	var a: F = d.players[0]
	var b: F = d.players[1]
	a.begin(5)
	a.age = a.moves[5].start - 1
	b.begin(3)
	for frame in 600:
		d.advance([{},MASH])
		if a.health < a.max_health: return false
		if b.health == 0 and a.state == F.State.ATTACK and b.state != F.State.STUN: return false
		if d.result != "": return d.result == "P1 WINS" and a.hits == 8
	return false

func training() -> bool:
	var d := setup([[7],[0]])
	var dummy := Dummy.new(d.players[1].x)
	dummy.health = 1
	d.players[1] = dummy
	for frame in 350:
		d.advance([CAST if frame==0 else {},{}])
		if dummy.health <= 0 or d.pending_result != "" or d.finisher_left > 0: return false
	return d.result == "" and dummy.health == 100 and dummy.chain_hits == 8

func trade() -> bool:
	var d := setup([[0],[0]])
	d.players[0].health = 1
	d.players[1].energy = 100
	for frame in 400:
		d.advance([CAST,CAST] if frame==0 else [{},{}])
		if d.finisher_left > 0: return false
		if d.result != "":
			return d.result == "DRAW" and d.players[0].state == F.State.DOWN and d.players[1].state == F.State.DOWN
	return false
