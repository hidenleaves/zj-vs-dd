extends SceneTree
const Duel = preload("res://scripts/combat/duel.gd")
const F = Duel.Fighter
const Hits = preload("res://scripts/combat/hit_resolution.gd")
const Protocol = preload("res://scripts/net/protocol.gd")
var failures := 0

func check(ok: bool, label: String):
	if not ok:
		printerr("FAIL ",label)
		failures+=1

func _initialize():
	for side in 2:
		for mode in ["fresh","held","late","distance","rapid","released","normal"]:
			probe(side,mode)
	var d := Duel.new()
	var a = d.players[0]
	var b = d.players[1]
	a.x=300
	b.x=372
	for m in [1,2,3,6,7,10,11,4,5,8,9]:
		a.move=m
		check(Hits.close_basic(a,b)==(m in [1,2,3,6,7,10,11]),"move "+str(m))
	a.move=3
	a.spirit=true
	check(not Hits.close_basic(a,b),"summon")
	a.spirit=false
	b.x=373
	check(not Hits.close_basic(a,b),"distance boundary")
	var h := Protocol.digest(d)
	b.parry_until=30
	check(Protocol.digest(d)!=h,"streak hashed")
	print("CLOSE_PARRY failures=",failures)
	quit(1 if failures else 0)

func probe(side:int, mode:String):
	var d := Duel.new()
	var a = d.players[side]
	var b = d.players[1-side]
	a.select(1 if mode=="rapid" else 0)
	a.x=300
	b.x=300+45*a.face
	var first := -1
	var second := -1
	var triggered := false
	var count := 0
	if mode=="rapid": a.begin(7)
	for frame in 110:
		var k := [{},{}]
		var elapsed := d.tick-first
		if mode!="rapid":
			var chain := mode not in ["late","distance"]
			k[side]={attack=d.tick==0 or (chain and a.state==F.State.ATTACK and a.move==1 and a.contact) or (not chain and d.tick==40)}
		var hold := first<0 or mode=="held" or (elapsed>=2 and mode!="released")
		if mode=="normal" and first>=0: hold=false
		k[1-side]={guard=hold}
		if mode=="distance" and d.tick==13: b.x=a.x+95*a.face
		if mode=="distance" and d.tick==20: b.x=a.x+45*a.face
		var prev := d.tick
		d.advance(k)
		if d.tick==prev: continue
		if d.impacts.is_empty(): continue
		var e:Dictionary=d.impacts[0]
		count+=1
		if first<0:
			first=d.tick
			check(e.perfect and a.state==F.State.ATTACK,mode+" first")
		else:
			second=d.tick
			triggered=e.get("guard_breakback",false)
			if triggered:
				check(a.state==F.State.STUN and a.lock==24 and a.command==0,mode+" interrupt")
				check(b.health==100 and a.health==100 and a.energy==50,mode+" resources")
				for n in 23:
					while d.freeze>0:d.advance([{},{}])
					d.advance([{},{}])
				check(a.state==F.State.STUN and a.lock==1,mode+" lock")
				d.advance([{},{}])
				check(a.state==F.State.FREE and b.parry_until<0,mode+" recovery")
			break
	check(count==2 and triggered==(mode in ["fresh","rapid"]),str([mode,side,first,second,triggered]))
