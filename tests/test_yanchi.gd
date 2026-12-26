extends SceneTree
const D=preload("res://scripts/combat/duel.gd")
const M=preload("res://scripts/combat/match_config.gd")
const Net=preload("res://scripts/net/protocol.gd")
const YMotion=preload("res://scripts/characters/yanchi/motion.gd")
const Rules=preload("res://scripts/characters/yanchi/rules.gd")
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
			for test in ["chain","ranged","counter","skill","ultimate","extended","outside","miss","block","finish","finish_mid","finish_first"]:
				trial(opponent,side,test)
	for map_id in Net.MAP_COUNT:
		for side in 2:
			for move in [4,5]:
				for raised in [false,true]:
					vertical_hit(map_id,side,move,raised)
	launcher_boundaries()
	meter_and_armor()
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
	# Keep the original retreat, back turn, counterthrust and recovery cels
	# independent of the new forward spear and spinning ultimate sheets.
	for side in 2:
		var team:=[[7],[0]]
		if side:team.reverse()
		var duel=D.new()
		check(M.apply(duel,M.create(1,team,0,1)),"counter slot")
		duel.players[0].x=160
		duel.players[1].x=450
		var actor=duel.players[side]
		var seen_ages:={}
		for tick in 50:
			var inputs:=[{guard=true,ranged=true} if tick==0 else {},{}]
			if side:inputs.reverse()
			duel.advance(inputs)
			if actor.state!=actor.State.ATTACK:continue
			var pose=duel.poses[side]
			var expected:=15 if actor.age<6 else 16 if actor.age<13 else 17 if actor.age<23 else 11
			check(actor.spear_counter and pose.frame==expected and pose.rig.form<0,"counter cel "+str([side,actor.age]))
			seen_ages[actor.age]=true
		check(seen_ages.size()==actor.moves[8].end,"full counter playback")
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

func vertical_hit(map_id:int,side:int,move:int,raised:bool):
	runs += 1
	var d = D.new()
	var pair := [[7],[0]]
	if side: pair.reverse()
	check(M.apply(d,M.create(1,pair,map_id,1)),"stage config")
	var a = d.players[side]
	var b = d.players[1-side]
	var ledge:Dictionary = d.platforms[0]
	var floor_y:int = ledge.y if raised else 0
	# Exercise the walls and both ends of an actual one-way platform.
	b.x = 32 if side else b.right_wall
	if raised:
		b.x = maxi(32,ledge.x_from+12) if side else mini(b.right_wall,ledge.x_to-12)
	a.x = b.x - a.face * 48
	for p in [a,b]:
		p.y = floor_y
		p.support_y = floor_y
	a.energy = 100
	var label := str([map_id,side,move,raised])
	var aligned := 0
	var landed := false
	for frame in 228:
		var before:int = d.tick
		var inputs := [{},{}]
		if frame == 0:inputs[side] = {skill=true} if move == 4 else {attack=true,ultimate=true}
		d.advance(inputs)
		if d.tick == before: continue
		var age:int = a.age if move == 4 else Rules.combo_time(a)
		var end:int = 20 if move == 4 else 98
		if a.state == a.State.ATTACK and age >= end - 4 and age <= end:
			check(a.x+a.face*40 == b.x,"vertical line "+label)
			var rig=d.poses[side].rig
			check(is_equal_approx(rig.angle,PI/2) and rig.grip.x==Rules.DROP_X,"vertical shaft "+label)
			check(absf(rig.grip.y+rig.ahead)<=2.0,"point on contact line "+label)
			aligned += 1
			if age == end:
				check(a.y == floor_y-30 and not d.impacts.is_empty(),"contact height "+label)
		if aligned == 5 and a.grounded and not landed:
			check(a.y == floor_y and a.age-a.last_hit <= 2,"landing "+label)
			landed = true
		check(a.y <= 0 and b.y <= 0,"floor "+label)
	check(landed and aligned == 5 and b.health == (83 if move==4 else 68),"drop "+label)

func launcher_boundaries():
	# Simultaneous casts can contact at 13. A late catch at 16 must
	# still have room for every follow-up in the active window.
	for first in [13,16,17]:
		runs += 1
		var d = D.new()
		check(M.apply(d,M.create(1,[[7],[0]],0,1)),"launch config")
		var a = d.players[0]
		var b = d.players[1]
		a.x = 220
		b.x = 268
		a.energy = 100
		a.begin(5)
		a.age = first-1
		var drawn:={}
		for tick in 165:
			d.advance([{},{}])
			if a.state!=a.State.ATTACK:continue
			var rig=d.poses[0].rig
			if rig.form>=0 and rig.form<16:
				drawn[rig.form]=true
				check(rig.grip==rig.GRIP[rig.form],"hand socket "+str(rig.form))
		check(drawn.size()==(16 if first<=16 else 0),"all four flourishes require contact")
		check(a.hits == (8 if first <= 16 else 0) and a.state == a.State.FREE,"launcher age "+str(first))

func meter_and_armor():
	for response in ["none","near_cap","full","guard","perfect","armor"]:
		runs += 1
		var d = D.new()
		check(M.apply(d,M.create(1,[[7],[3]],0,1)),"meter config")
		var a = d.players[0]
		var b = d.players[1]
		a.x = 220
		b.x = 268
		a.energy = 100
		b.energy = {"near_cap":99,"full":100}.get(response,0)
		a.begin(5)
		a.age = 12
		if response == "armor": b.begin(3)
		if response == "guard":
			d.guard_held[1] = true
			b.state = b.State.GUARD
		var awards := []
		for frame in 185:
			var before:int = d.tick
			d.advance([{}, {guard=response in ["guard","perfect"]}])
			if before != d.tick and not d.impacts.is_empty() and d.impacts[0].source == 0:
				awards.append(b.energy)
		match response:
			"none":check(awards == [2,5,7,10,12,15,17,20],"defense meter budget")
			"near_cap","full":check(awards == [100,100,100,100,100,100,100,100],"meter ceiling")
			"guard","perfect":check(awards == [0] and b.health == (99 if response=="guard" else 100),"blocked meter "+response)
			"armor":check(awards == [2] and b.health==96 and a.hits==1 and not a.confirmed,"armor releases capture")
		b.state = b.State.FREE
		b.energy = 0
		b.receive(a.moves[1],1,false)
		check(b.energy == 5,"normal meter unchanged")

func trial(opponent:int,side:int,test:String):
	runs+=1
	var pair:=[[7],[opponent]]
	if side:pair.reverse()
	var cfg=M.create(1,pair,0,1)
	var local=D.new()
	var remote=D.new()
	var distance:=112 if test=="ranged" else 198 if test in ["skill","miss"] else 48
	# The 75px launcher must pick up every idle silhouette at 88px.
	# At 92px even the 17px hurtbox edge no longer overlaps.
	if test=="extended":distance=88
	if test=="outside":distance=92
	for duel in [local,remote]:
		check(M.apply(duel,cfg),"config")
		duel.players[0].x=200
		duel.players[1].x=200+distance
		# Measure the idle body in isolation. Live interception is covered in test_moqianji.
		if duel.players[1-side].works:duel.players[1-side].works.passive=true
		duel.players[side].energy=100
		if test.begins_with("finish"):
			duel.players[1-side].health={"finish":30,"finish_mid":12,"finish_first":4}[test]
	var a=local.players[side]
	var b=local.players[1-side]
	var min_y:=0
	var far:=0
	var stopped:=0
	var combo:=[]
	var ages:=[]
	var stops:=[]
	var card_tick:=-1
	var lethal_hit:=0
	var fall_tick:=-1
	var initial_hp:int=b.health
	for t in 520 if test.begins_with("finish") else 220:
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
		var before:int = local.tick
		var hp_before:int = b.health
		local.advance(inputs)
		remote.advance(Net.unpack_pair(packed))
		if Net.digest(local)!=Net.digest(remote):
			check(false,"sync "+test+str([side,opponent,t]))
			break
		if a.move>0 and not combo.has(a.move):combo.append(a.move)
		min_y=mini(min_y,b.y)
		far=maxi(far,absi(a.x-b.x))
		if local.tick != before and a.move == 5 and not local.impacts.is_empty() and local.pending_result == "":
			var event:Dictionary = local.impacts[0]
			ages.append(a.age)
			stops.append(local.freeze)
			check(event.spec.knockdown == (a.hits==8),"knockdown timing "+test)
			if not event.blocked:check(event.actual_damage == mini(hp_before,4),"per-hit damage "+test)
			if hp_before>0 and b.health==0:lethal_hit=a.hits
		if b.health==0 and a.state==a.State.ATTACK:
			check(b.state==b.State.STUN and local.pending_result=="" and local.result=="","hold reaction "+test)
		if b.state==b.State.KO and fall_tick<0:
			fall_tick=local.tick
			check(a.state==a.State.FREE and b.lock==b.KO_FALL_FRAMES and a.hits==8,"full recovery before KO "+test)
		if local.finisher_left>0:
			if card_tick<0:card_tick=local.tick
			check(local.tick==card_tick and b.health==0 and local.result=="","card freezes KO "+test)
			stopped+=1
		if test in ["block","miss","outside"] and t==80:
			check(a.state == a.State.FREE and not a.confirmed,"early recovery "+test)
	var label:=test+str([side,opponent,b.health,combo,min_y,stopped])
	match test:
		"chain":check(combo==[1,2,3,7] and b.health==78,label)
		"ranged":check(b.health==88,label)
		"counter":check(far>=78 and b.health==88,label)
		"skill":check(b.health==83 and a.grounded,label)
		"ultimate","extended":
			check(b.health==68 and min_y<=-100 and b.grounded and a.grounded and a.state==a.State.FREE,label)
			check(ages==[14,28,42,56,70,84,98,112] and stops==[4,5,2,2,2,3,4,8],"rhythm "+label)
		"block","miss":check(b.health>=99 and min_y==0,label)
		"outside":check(a.hits==0 and b.health==100 and min_y==0,label)
		"finish","finish_mid","finish_first":
			check(b.health==0 and stopped==180 and local.result==("P1 WINS" if not side else "P2 WINS"),label)
			check(lethal_hit=={"finish":8,"finish_mid":3,"finish_first":1}[test],"lethal contact "+label)
			check(ages==[14,28,42,56,70,84,98,112] and a.dealt==initial_hp and a.hits==8,"full cast "+label)
			check(fall_tick>card_tick and local.tick-fall_tick==b.KO_FALL_FRAMES,"complete fall "+label)
