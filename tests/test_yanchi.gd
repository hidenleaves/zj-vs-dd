extends SceneTree
const D=preload("res://scripts/combat/duel.gd")
const M=preload("res://scripts/combat/match_config.gd")
const Net=preload("res://scripts/net/protocol.gd")
const YMotion=preload("res://scripts/characters/yanchi/motion.gd")
var failures:=0
var runs:=0
func _init():call_deferred("run")
func check(ok:bool,label:String):
	if not ok:
		failures+=1
		print("FAIL ",label)
func run():
	for opponent in M.Roster.COUNT:
		for side in 2:
			for test in ["chain","ranged","counter","skill","ultimate","miss","block","finish"]:
				trial(opponent,side,test)
	var ticket=M.create(3,[[7,1,2],[0,4,6]],0,2,13)
	check(M.valid(ticket) and M.from_ticket(ticket.ticket)==ticket,"relay network ticket")
	var loader=load("res://scripts/select/match_loader.gd").new()
	check(await loader.prepare(self,ticket),"six resources")
	var relay=D.new()
	check(M.apply(relay,ticket),"relay apply")
	for role in [6,1,0]:
		check(relay.players[0].kind==role,"relay order")
		relay.players[0].health=0
		relay.players[0].state=D.Fighter.State.DOWN
		relay.pending_result="P2 WINS"
		relay.ko_slow_clock=2
		relay._settle_ko()
		relay.relay.settle(relay)
		for tick in D.Relay.READY:relay.advance([{},{}])
	check(relay.result=="P2 WINS","relay result")
	var evade=D.new()
	M.apply(evade,M.create(1,[[7],[7]],0,1))
	evade.players[0].x=180
	evade.players[1].x=220
	evade.advance([{guard=true,ranged=true},{attack=true}])
	for tick in 48:evade.advance([{},{}])
	check(evade.players[0].health==100 and evade.players[1].health==88,"counter avoids jab then hits")
	visual_state_checks()
	print("YANCHI runs=",runs," failures=",failures)
	quit(int(failures>0))

func visual_state_checks():
	var motion=YMotion.new()
	var counter=D.new()
	check(M.apply(counter,M.create(1,[[7],[7]],0,1)),"counter visual config")
	counter.players[0].x=180
	counter.players[1].x=220
	counter.advance([{guard=true,ranged=true},{attack=true}])
	motion.advance(counter.players[0])
	var anchor:int=motion.cast_x
	var shifted:=0.0
	for tick in 14:
		counter.advance([{},{}])
		motion.advance(counter.players[0])
		shifted=maxf(shifted,absf(float(counter.players[0].x-anchor)))
	check(shifted>=24.0 and motion.cast_x==anchor,"counter afterimage stays at launch")

	var landing_motion=YMotion.new()
	var drop=D.new()
	check(M.apply(drop,M.create(1,[[7],[0]],0,1)),"landing visual config")
	drop.players[0].x=200
	drop.players[1].x=400
	drop.advance([{skill=true},{guard=true}])
	landing_motion.advance(drop.players[0])
	var landing_at:=-1
	var seen:=0
	for tick in 58:
		drop.advance([{axis=0},{guard=true}])
		landing_motion.advance(drop.players[0])
		if landing_motion.landing_age>=0:
			if landing_at<0:landing_at=landing_motion.landing_age
			seen+=1
			if seen>=5:break
	check(landing_at>=18 and landing_motion.landing_age==landing_at,"landing frost snapshots once")
func trial(opponent:int,side:int,test:String):
	runs+=1
	var pair:=[[7],[opponent]]
	if side:pair.reverse()
	var cfg=M.create(1,pair,0,1)
	var local=D.new()
	var remote=D.new()
	var distance:=112 if test=="ranged" else 198 if test in ["skill","miss"] else 48
	for duel in [local,remote]:
		check(M.apply(duel,cfg),"config")
		duel.players[0].x=200
		duel.players[1].x=200+distance
		duel.players[side].energy=100
		if test=="finish":duel.players[1-side].health=30
	var a=local.players[side]
	var b=local.players[1-side]
	var min_y:=0
	var far:=0
	var stopped:=0
	var combo:=[]
	for t in 340 if test=="finish" else 175:
		var cmd:={}
		if t==0:
			match test:
				"chain":cmd={attack=true}
				"ranged":cmd={ranged=true}
				"counter":cmd={guard=true,ranged=true}
				"skill":cmd={skill=true}
				_:cmd={attack=true,ultimate=true}
		elif test=="chain" and a.move in [1,2,3] and a.age==5:cmd={attack=true}
		var inputs:=[cmd,{guard=test=="block"}]
		if side:inputs.reverse()
		var packed:=Net.pack_pair(Net.pack_input(inputs[0]),Net.pack_input(inputs[1]))
		local.advance(inputs)
		remote.advance(Net.unpack_pair(packed))
		if Net.digest(local)!=Net.digest(remote):
			check(false,"sync "+test+str([side,opponent,t]))
			break
		if a.move>0 and not combo.has(a.move):combo.append(a.move)
		min_y=mini(min_y,b.y)
		far=maxi(far,absi(a.x-b.x))
		if local.finisher_left>0:stopped+=1
	var label:=test+str([side,opponent,b.health,combo,min_y,stopped])
	match test:
		"chain":check(combo==[1,2,3,7] and b.health==78,label)
		"ranged":check(b.health==88,label)
		"counter":check(far>=78 and b.health==88,label)
		"skill":check(b.health==83 and a.grounded,label)
		"ultimate":check(b.health==68 and min_y<=-80 and b.grounded,label)
		"block","miss":check(b.health>=99 and min_y==0,label)
		"finish":check(b.health==0 and stopped==180,label)
