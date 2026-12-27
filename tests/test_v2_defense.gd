extends SceneTree
const D=preload("res://scripts/combat/duel.gd")
const Net=preload("res://scripts/net/protocol.gd")
const Match=preload("res://scripts/combat/match_config.gd")
const F=D.Fighter
const B=D.Defense
const S=F.State
const U=F.Moves.RULES.shenbaiye
var checks:=0
var failed:=0

func check(ok:bool,case_name:String):
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",case_name)


func _initialize():
	for side in 2:
		for method in ["edges","timing","constraints","special","turn","combat","trade"]:
			check(call(method,side)==true,"%s P%d"%[method,side+1])
	print("DEFENSE checks=",checks," failures=",failed)
	quit(int(failed>0))


func ring(i:int,slot:=1,rival:=1,reach:=50)->D:
	var d:=D.new()
	var ids:=[[slot],[rival]]
	if i==1:ids.reverse()
	check(Match.apply(d,Match.create(1,ids,0,1)),"seal")
	d.players[0].x=246
	d.players[1].x=246+reach
	return d

func step(d:D,i:int,ours:Dictionary={},theirs:Dictionary={},wire:=false):
	var actions:=[ours,theirs]
	if i==1:actions.reverse()
	if wire:actions=Net.unpack_pair(Net.pack_pair(Net.pack_input(actions[0]),Net.pack_input(actions[1])))
	d.advance(actions)

func stun(p,charge:=50,ticks:=35):
	p.state=S.STUN
	p.lock=ticks
	p.energy=charge


func edges(i:int):
	var d:=ring(i)
	var p:F=d.players[i]
	stun(p,49)
	step(d,i,{burst=true})
	check(p.energy==49 and p.state==S.STUN and p.break_at<0,"49 refused")
	p.energy=50
	step(d,i,{burst=true})
	check(p.energy==50 and p.state==S.STUN,"no implicit trigger on refill")
	step(d,i)
	d.freeze=4
	step(d,i,{burst=true,attack=true})
	check(p.break_requested and p.energy==50,"store press in hit stop")
	for k in 3:step(d,i)
	check(p.energy==50 and p.break_requested and d.tick==3,"unchanged during hit stop")
	step(d,i)
	check(p.energy==0 and p.state==S.FREE and p.command==0 and p.break_at==4 and p.break_left==18,"consume once; clear attack")
	for k in 18:step(d,i)
	check(p.energy==0 and p.break_left==0 and p.state==S.FREE,"one charge")
	d=ring(i)
	p=d.players[i]
	p.cooldown=3
	step(d,i,{burst=true})
	stun(p,100)
	for k in 5:step(d,i,{burst=true})
	check(p.energy==100 and p.break_at<0,"held from neutral refused")
	step(d,i)
	step(d,i,{burst=true})
	check(p.energy==50 and p.break_at==d.tick,"new input after hit")
	return true


func timing(i:int):
	var d:=ring(i)
	var p:F=d.players[i]
	var a:F=d.players[1-i]
	var x0:=a.x
	stun(p,100)
	p.control_history["a"]=Vector2i(1,4)
	step(d,i,{burst=true})
	check(a.state==S.STUN and a.health==100 and a.energy==50 and p.control_history.is_empty(),"repel never deals damage")
	for k in range(1,19):
		step(d,i,{axis=-p.face} if k==1 else {})
		check((p.hurt().has_area())==(k==18),"protection expiry %d"%k)
		if k<=7:check((a.state==S.FREE)==(k==7),"attacker free at +7")
		if k==1:check(p.moving,"defender free at +1")
	check(absi(a.x-x0)==36,"shove 36")
	print("P",i+1," advantage=6 protect=18 displacement=",absi(a.x-x0))
	d=ring(i,1,1,97)
	p=d.players[i]
	a=d.players[1-i]
	stun(p)
	step(d,i,{burst=true})
	check(a.state==S.FREE and p.break_left>0,"radius outside")
	step(d,i,{attack=true})
	check(p.hurt().has_area() and p.state==S.ATTACK and p.break_left==0,"counterattack ends protection")
	d=ring(i,1,1,96)
	stun(d.players[i])
	step(d,i,{burst=true})
	check(d.players[1-i].state==S.STUN,"radius inclusive")
	return true


func constraints(i:int):
	var d:=ring(i,1,6)
	var p:F=d.players[i]
	var a:F=d.players[1-i]
	stun(p)
	a.energy=100
	a.begin(5)
	check(B.eligible(d,i) and not d.can_project_combo(1-i),"unconfirmed ult still escapable")
	step(d,i,{burst=true})
	check(p.energy==0 and a.state==S.STUN,"interrupt windup")
	d=ring(i,1,6)
	p=d.players[i]
	a=d.players[1-i]
	stun(p)
	a.energy=100
	a.begin(5)
	a.confirmed=true
	a.hits=1
	a.age=a.moves[5].start
	a.contact=true
	a.last_hit=a.age
	check(not B.eligible(d,i),"confirmed denial at sample")
	step(d,i,{burst=true})
	check(p.state==S.STUN and p.energy==50 and not p.break_requested,"confirmed lock")
	d=ring(i)
	p=d.players[i]
	p.state=S.BLOCK
	p.lock=5
	p.parry_until=22
	step(d,i,{burst=true})
	check(p.energy==50 and p.state==S.DASH and d.guard_step_side==i,"parry step is free")
	d=ring(i)
	stun(d.players[i])
	d.standard_rules=false
	step(d,i,{burst=true})
	check(d.players[i].energy==50,"chapter untouched")
	d.standard_rules=true
	d.players[i].ko_held=true
	check(not B.eligible(d,i),"no post-lethal escape")
	d.players[i].ko_held=false
	d.pending_result="DRAW"
	check(not B.eligible(d,i),"no post-result escape")
	return true


func special(i:int):
	var d:=ring(i,8)
	var p:F=d.players[i]
	stun(p)
	U._set_units(p,99)
	check(not B.eligible(d,i),"9.9 unavailable")
	U._set_units(p,105)
	step(d,i,{burst=true})
	check(p.umbrella.units==5 and p.energy==2,"exact noninteger gauge")
	d=ring(i,8)
	p=d.players[i]
	U._set_units(p,200)
	p.umbrella.phase=U.Phase.YELAN
	p.umbrella.ticks=444
	stun(p,100)
	step(d,i,{burst=true})
	check(p.umbrella.units==100 and p.umbrella.ticks==443 and B.charges(p)==1,"night cost, fixed timer")
	d=ring(i,1,9)
	p=d.players[i]
	var a:F=d.players[1-i]
	a.works.reset(a,1-i)
	a.works.passive=true
	var body:int=a.works.x
	a.works.spider.bound_until=62
	stun(p)
	step(d,i,{burst=true})
	check(a.works.spider.bound_until==0 and a.works.x==body and a.works.health==100,"release spider, do not hit unit")
	d=ring(i,1,5,222)
	p=d.players[i]
	a=d.players[1-i]
	a.begin(4)
	a.age=10
	a.hits=1
	a.confirmed=true
	a.last_hit=a.age
	stun(p)
	p.juggled=true
	p.fallen=true
	p.grounded=false
	p.vy=-6
	p.y=-41
	var start:=p.x
	step(d,i,{burst=true})
	check(not a.confirmed and p.x==start and not p.juggled and not p.fallen and p.vy>=0,"clear remote tether and lift")
	d=ring(i,1,6)
	p=d.players[i]
	a=d.players[1-i]
	a.begin(4)
	a.age=11
	stun(p)
	step(d,i,{burst=true})
	check(a.state==S.ATTACK and a.age==12,"wave not dispelled")
	return true


func turn(i:int):
	for block in [false,true]:
		var d:=ring(i)
		var p:F=d.players[i]
		var q:F=d.players[1-i]
		var face:=p.face
		step(d,i,{guard=true})
		if block:
			p.state=S.BLOCK
			p.lock=3
		q.x=p.x-face*52
		for k in 6:
			step(d,i,{guard=true})
			check(p.face==face and p.guard_behind==k+1,"delay tick %d"%k)
		step(d,i,{guard=true})
		check(p.face==-face and p.guard_window==0 and p.guard_behind==0,"auto turn is normal guard")
	var d:=ring(i)
	var p:F=d.players[i]
	var a:F=d.players[1-i]
	var dir:=p.face
	step(d,i,{guard=true})
	a.x=p.x-dir*50
	step(d,i,{guard=true})
	step(d,i)
	step(d,i,{guard=true})
	check(p.face==-dir and p.guard_window==p.perfect_guard_frames(),"manual tap retains parry")
	p.grounded=false
	p.y=-45
	p.state=S.FREE
	step(d,i,{guard=true})
	check(p.state!=S.GUARD,"no air guard")
	return true


func combat(i:int):
	for slot in D.Roster.COUNT:
		var d:=ring(i,slot,1,44)
		var wire:=ring(i,slot,1,44)
		var p:F=d.players[i]
		if p.kind==7:
			for sim in [d,wire]:U._set_units(sim.players[i],120)
		if p.works:
			for sim in [d,wire]:sim.players[i].works.passive=true
		var used:=false
		for k in 48:
			var us:={}
			var them:={attack=k==0}
			if not used and p.state==S.STUN:
				us.burst=true
				used=true
			step(d,i,us,them)
			step(wire,i,us,them,true)
			check(Net.digest(d)==Net.digest(wire),"input parity %d frame %d"%[slot,k])
		check(used and p.break_at>0 and p.health<100,"real hit and release "+D.Roster.IDS[slot])
	return true


func trade(i:int):
	var d:=ring(i)
	for p in d.players:stun(p)
	step(d,i,{burst=true},{burst=true})
	for p in d.players:
		check(p.state==S.FREE and p.break_left==18 and p.energy==0,"symmetric double breakout")
	return true
