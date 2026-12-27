extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const Match = preload("res://scripts/combat/match_config.gd")
const Wire = preload("res://scripts/net/protocol.gd")
const F = Duel.Fighter
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 15: printerr("GUARD_STEP FAIL ", label)

func _initialize() -> void:
	for side in 2:
		for slot in Match.Roster.COUNT:
			for team in [false, true]:
				exercise(side, slot, team, 0, 0)
				exercise(side, slot, team, 0, 1-2*side)
				if Match.Roster.IDS[slot]=="moqianji":
					exercise(side,slot,team,0,0,true)
					exercise(side,slot,team,0,1-2*side,true)
		for wait in range(1, 7):
			exercise(side, 1, false, wait, 0)
		for mode in ["unsealed", "ordinary", "expired", "cooldown", "attack", "repeat", "counter"]:
			edge(side, mode)
		handoff(side)
	print("GUARD_STEP checks=",checks," failures=",failures)
	quit(int(failures > 0))

func setup_match(side: int, slot: int, team: bool, session: int) -> Duel:
	var d := Duel.new()
	var teams := [[0,1,2],[0,1,2]] if team else [[0],[0]]
	teams[side] = [slot, (slot+1)%Match.Roster.COUNT, (slot+2)%Match.Roster.COUNT] if team else [slot]
	if session >= 0:
		check(Match.apply(d, Match.create(teams[0].size(), teams, 0, 1, session)), "match setup")
	d.players[0].x = 300
	d.players[1].x = 345
	return d

func advance(d: Duel, side: int, intent: Dictionary, attack: bool, server: Duel=null) -> void:
	var pair := [{},{}]
	pair[side] = intent
	pair[1-side] = {attack=attack}
	var snapshot := pair.duplicate(true)
	d.advance(pair)
	check(snapshot == pair, "physical input mutated")
	if server:
		var packed := Wire.pack_pair(Wire.pack_input(pair[0]),Wire.pack_input(pair[1]))
		server.advance(Wire.unpack_pair(packed))
		check(Wire.digest(d) == Wire.digest(server) and d.guard_step_side == server.guard_step_side,
			"local and room simulation differ")

func block(d: Duel, side: int, server: Duel=null) -> bool:
	for n in 10:
		advance(d, side, {guard=true}, n==0, server)
		if not d.impacts.is_empty():
			return d.impacts[0].get("close_parry", false)
	return false

func exercise(side: int, slot: int, team: bool, wait: int, axis: int, cooling:=false) -> void:
	var d := setup_match(side, slot, team, 0)
	var server := setup_match(side, slot, team, 91)
	var tag := str([side, slot, team, wait, axis, cooling])
	if cooling:
		d.players[side].works.retaliation=30
		server.players[side].works.retaliation=30
	check(block(d, side, server), tag+" first perfect block")
	var defender:F = d.players[side]
	var counter:=defender.works!=null and not cooling
	# Xuanjia fires on the parry frame, before the dash input. It repels the
	# attacker. Check that event explicitly, then isolate the cost of stepping.
	if counter:
		check(d.impacts.size()==2 and d.impacts[1].get("tag")=="玄甲 · 震返" and d.impacts[1].actual_damage==5,tag+" armor retaliation on block only")
	var hp:int=d.players[1-side].health
	check(hp==(95 if counter else 100),tag+" baseline health at block")
	var start_x:=defender.x
	var enemy_x:int=d.players[1-side].x
	var tick := d.tick
	var face := defender.face
	var energy := defender.energy
	var expected := axis if axis else face
	check(d.freeze>0 and defender.lock==6, tag+" hit stop")
	var pressed := false
	for n in 14:
		var press := not pressed and (wait==0 or (d.freeze==0 and d.tick-tick+1==wait))
		var intent := {guard=true, burst=press, axis=axis if press else 0}
		var frozen := d.freeze>0
		advance(d, side, intent, false, server)
		pressed = pressed or press
		if frozen and pressed:
			check(defender.state==F.State.BLOCK and defender.ttl==1 and d.tick==tick, tag+" retained tap")
		if d.guard_step_side >= 0:break
	check(d.guard_step_side==side and d.tick==tick+maxi(1,wait), tag+" step start")
	check(defender.state==F.State.DASH and defender.direction==expected and defender.cooldown==F.DASH_COOLDOWN, tag+" normal dash")
	check(defender.parry_until<0 and defender.command==0 and defender.ttl==0, tag+" spent streak")
	for n in 7:
		advance(d, side, {}, false, server)
		check(d.guard_step_side==-1, tag+" duplicate step")
	check(defender.energy==energy and defender.health==100 and d.players[1-side].health==hp, tag+" no free damage or meter")
	if counter:
		check((d.players[1-side].x-enemy_x)*face==29 and (defender.x-start_x)*expected==70,tag+" full dash, attacker pushed away")
	else:
		check((defender.x-d.players[1-side].x)*expected>0, tag+" crossed or retreated")

func edge(side: int, mode: String) -> void:
	var d := setup_match(side, 0, false, -1 if mode=="unsealed" else 0)
	var defender:F = d.players[side]
	var attacker:F = d.players[1-side]
	if mode=="ordinary":
		for n in 9: advance(d, side, {guard=true}, false)
	if mode=="counter":
		attacker.select(1)
		attacker.begin(7)
	check(block(d, side)==(mode!="ordinary"), mode+" guard classification")
	while d.freeze>0:advance(d, side, {guard=true}, false)
	if mode=="repeat":
		var broken := false
		for n in 23:
			advance(d, side, {guard=n>=2}, attacker.move==1)
			if not d.impacts.is_empty() and d.impacts[0].get("guard_breakback",false):
				broken = true
				break
		check(broken and attacker.state==F.State.STUN and attacker.lock==F.PARRY_STUN, "second parry preserved")
		return
	if mode=="cooldown":defender.cooldown=2
	if mode=="expired":
		for n in 6:advance(d, side, {guard=true},false)
	advance(d, side, {guard=true,burst=true,attack=mode=="attack"},false)
	if mode=="counter":
		check(d.guard_step_side==side, "dash out of first flurry")
		for n in 7:advance(d,side,{},false)
		check(defender.health<100, "melee can still punish a step")
	else:
		check(d.guard_step_side==-1 and defender.state!=F.State.DASH,mode+" should not step")
		if mode=="attack":check(defender.command==1,"do not overwrite an attack")
		if mode=="ordinary":check(defender.health==99,"normal guard chip unchanged")

func handoff(side: int) -> void:
	var d := setup_match(side, 0, true, 0)
	var server := setup_match(side, 0, true, 91)
	check(block(d, side, server), "relay first perfect block")
	# Both fighters have full health. Expire the round on the dash tick.
	d.relay.remaining = 1
	server.relay.remaining = 1
	advance(d, side, {guard=true,burst=true}, false, server)
	for n in 12:
		if d.relay.ready>0:break
		advance(d, side, {guard=true}, false, server)
	check(d.relay.ready==Duel.BoutClock.ENTRANCE and d.relay.cursor==[1,1], "equal timeout brings in both reserves")
	check(Wire.locked(server,0)==d.relay.ready,"server waits through both gestures after a tie")
	check(d.guard_step_side==-1 and d.guard_steps_enabled, "no stale dash cue on handoff")
	for p in d.players:
		check(p.command==0 and p.parry_until<0 and p.dash==0, "no stale input after handoff")
