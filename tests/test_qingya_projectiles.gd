extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const Protocol = preload("res://scripts/net/protocol.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)


func _initialize():
	for side in 2:
		check_chord(side)
		for mode in ["blade","dash","wave","guard","perfect","far","intent","wall","release","wall_guard"]:
			run_case(side,mode)
	print("QINGYA_PROJECTILES cases=20 + chord boundaries failures=",failures)
	quit(1 if failures else 0)


func check_chord(side: int) -> void:
	for delay in range(-1,5):
		var d := Duel.new()
		var a = d.players[side]
		a.select(5)
		var keys := [{},{}]
		for t in range(-1,5):
			keys[side] = {guard=t==delay,ranged=t==0}
			d.advance(keys)
			if t == 0: check(a.move==8 and a.age==1,"instant startup")
		check(a.flying_sword==(delay<=3) and a.age==5,"chord edge "+str(delay))
	for cd in [1,6,7]:
		var d := Duel.new()
		var a = d.players[side]
		a.select(5)
		a.rush_cooldown=cd
		var keys := [{},{}]
		for t in cd+1:
			keys[side]={guard=true,ranged=t==0}
			d.advance(keys)
			if t<cd: check(a.state==a.State.GUARD,"guard until ready")
		check(a.flying_sword==(cd<7),"cooldown boundary")

func run_case(side: int, mode: String) -> void:
	var d := Duel.new()
	var a = d.players[side]
	var b = d.players[1-side]
	a.select(5)
	var blade := mode in ["blade","dash"]
	var distance := 576 if mode in ["blade","far"] else 530 if mode in ["wall","wall_guard"] else 200
	a.x = 32 if side==0 else 608
	b.x = a.x + distance*a.face
	var origin: int = b.x
	var low := 0
	var hits := 0
	var last_tick := -1
	if mode=="intent":
		a.sword_intent=2
		a.intent_ttl=90
	for frame in 96:
		var keys := [{},{}]
		keys[side] = {guard=blade and frame<30,ranged=blade and frame==3,skill=not blade and frame==3}
		keys[1-side] = {guard=mode in ["guard","wall_guard"] or (mode=="release" and hits==0) or (mode=="perfect" and frame>=14),burst=mode=="dash" and frame==22,axis=0}
		var tick := d.tick
		d.advance(keys)
		if d.tick==tick: continue
		if frame==3 and blade:
			check(a.move==8 and a.flying_sword and not a.can_ranged(),"guard cast shares cooldown")
			var hash_before := Protocol.digest(d)
			a.flying_sword=false
			check(hash_before!=Protocol.digest(d),"flight serialized")
			a.flying_sword=true
		for e in d.impacts:
			if last_tick>=0: check(d.tick-last_tick==5,"wave cadence")
			last_tick=d.tick
			hits+=1
			check(frame>=15,"no instant hit")
		low=mini(low,b.y)
	var travel: int = absi(b.x-origin)
	check(hits==(0 if mode=="dash" else 1 if blade or mode=="perfect" else 3),mode+" hit count "+str(hits))
	match mode:
		"blade": check(b.health==86,"edge to edge blade")
		"dash": check(b.health==100,"dash evades blade")
		"far": check(b.health==83,"edge to edge wave")
		"wave": check(b.health==83 and travel==252 and low < -75,"wave launch")
		"guard": check(b.health==97 and travel==180 and low==0,"block push")
		"perfect": check(b.health==100 and travel==48 and low==0,"perfect push")
		"intent": check(b.health==75 and a.sword_intent==0,"intent consumed")
		"release": check(b.health==87 and travel==252 and low < -75,"release after first block")
		"wall_guard": check(b.health==97 and travel==46 and low==0,"wall blocks all pulses")
		"wall": check(travel==46 and low < -75,"wall clips push only")
