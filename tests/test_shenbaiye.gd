extends SceneTree
## Run in Godot 4.8 with --headless --script res://tests/test_shenbaiye.gd
const Duel=preload("res://scripts/combat/duel.gd")
const F=Duel.Fighter
const DRAW_DELAY = 35 # 24 slow callbacks (7 playable) and 18 stopped.
const M=preload("res://scripts/combat/match_config.gd")
const Net=preload("res://scripts/net/protocol.gd")
const R=preload("res://scripts/characters/shenbaiye/rules.gd")
var failures:=0
var checks:=0

func _initialize():call_deferred("run")

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		if failures<30:printerr("FAIL ",label)
		failures+=1

func setup(side:=0,slot:=0,night:=false,gap:=44,stage:=0) -> Duel:
	var pair:=[[8],[slot]]
	if side:pair.reverse()
	var d:=Duel.new()
	check(M.apply(d,M.create(1,pair,stage,1)),"config")
	d.players[0].x=200
	d.players[1].x=200+gap
	# Damage fixtures require a passive defender, with no separate counterattacks.
	if d.players[1-side].works:d.players[1-side].works.passive=true
	if night:
		var p:F=d.players[side]
		for i in 7:p.receive(d.players[1-side].moves[1],-p.face,true,true)
		for i in 34+DRAW_DELAY:d.advance([{},{}])
		check(p.umbrella.phase==2 and p.umbrella.units==R.CAP and p.umbrella.ticks==720,"awake")
	return d

func run():
	awakening_clock()
	check(footwork(),"day footwork input parity")
	contact_meter()
	check(resource_loop()==true,"resource cases finished")
	check(boundaries()==true,"timing cases finished")
	check(blocked_volley()==true,"guarded volley")
	check(escape()==true,"day escape vs night string")
	check(timed_actions()==true,"night actions and timeout")
	check(broken_cast()==true,"interrupted flower releases its target")
	check(capture_protection()==true,"respect airborne and armor protection")
	check(shift_defense()==true,"guard without parry on awakening")
	for side in 2:
		for night in [false,true]:
			for slot in M.Roster.COUNT:
				check(chain(side,slot,night)==true,"chain cases finished")
				check(dance(side,slot,night)==true,"dance cases finished")
			for response in ["block","miss","corner"]:
				check(dance(side,0,night,response)==true,"dance "+response)
		check(terminal(side)==true,"night ending")
		check(cut_through(side)==true,"night cut and guard")
		check(puppet_cut(side)==true,"only crossing a fighter")
	check(sync()==true,"net scenario")
	for mode in [1,3]:
		for side in 2:check(played_cycle(mode,side)==true,"input-only loop "+str([mode,side]))
	print("SHENBAIYE checks=",checks," failures=",failures)
	quit(int(failures>0))

func awakening_clock()->void:
	# P1, P2 and simultaneous draws. A pose cannot be advanced by the
	# rendering client while the server is holding the same simulation tick.
	for mask in [1,2,3]:
		var d:=setup(0,8,false,214)
		for i in 2:
			if mask & (1<<i):R._set_units(d.players[i],R.CAP)
		var slow:=0
		var held:=0
		var snapshot:=[]
		for frame in 1+R.SHIFT_TICKS+DRAW_DELAY:
			var input:=[{},{}]
			for i in 2:
				if not (mask & (1<<i)):input[i]={jump=frame==0}
			d.advance(input)
			check(d.ultimate_event==0 and d.ultimate_event_player==-1 and d.finisher_left==0,"draw is not an attack")
			if d.cinematic.is_empty():continue
			check(d.awakening_mask()==mask,"correct awakening side")
			if d.cinematic.phase==&"slow":
				slow+=1
				continue
			var sample:=[d.tick]
			for i in 2:
				var p:F=d.players[i]
				sample.append_array([p.x,p.y,p.vy,p.age,p.umbrella.shift,p.umbrella.ticks,d.poses[i].time])
				if mask & (1<<i):
					check(p.umbrella.shift==16 and p.umbrella.ticks==0,"stop at red silhouette")
			if held==0:snapshot=sample
			check(sample==snapshot and d.freeze==18-held,"world locked")
			held+=1
		check(slow==24 and held==18 and d.tick==29,"one slow, one stop")
		check(d.cinematic.is_empty() and d.freeze==0,"draw releases")
		for i in 2:
			if mask & (1<<i):check(d.players[i].umbrella.ticks==720,"all twelve seconds remain")
	# Real ultimates preempt a draw. Never look up a guard as an attack.
	for start in [R.DRAW_CUE,R.DRAW_CUE+2]:
		# Use a cinematic cast outside its hit range so a hit cannot mask recovery.
		var d:=setup(0,M.Roster.IDS.find("yanchi"),false,214)
		R._set_units(d.players[0],R.CAP)
		d.players[1].energy=100
		for frame in start:d.advance([{},{}])
		var before:=d.tick
		d.advance([{}, {skill=true,ultimate=true}])
		if start>R.DRAW_CUE:
			check(d.tick==before and d.awakening_mask()==1 and d.players[1].command==5,"slow buffers a single cast tap")
			for wait in Duel.CINEMATIC_SLOW_STEP:
				if d.tick!=before:break
				d.advance([{},{}])
		check(d.tick==before+1 and d.players[1].age==1,"cast on first playable tick")
		check(d.ultimate_event==1 and d.ultimate_event_player==1 and d.awakening_mask()==0,"real cast has priority")
		check(d.cinematic.get("player",-1)==1,"opposing cast owns the camera")
		for frame in 120:d.advance([{},{}])
		check(d.cinematic.is_empty() and d.players[0].umbrella.phase==R.Phase.YELAN,"cast and shift recover")

func contact_meter()->void:
	check(R.amount_text(0)=="0" and R.amount_text(5)=="0.5" and R.amount_text(199)=="19.9" and R.amount_text(200)=="20","gauge precision")
	for side in 2:
		for mode in ["hit","block","parry","whiff","trade"]:
			var d:=setup(side,8,false,190 if mode=="whiff" else 44)
			var a:F=d.players[side]
			var b:F=d.players[1-side]
			var events:=0
			for t in 44:
				var input:=[{attack=t==12},{attack=mode=="trade" and t==12,guard=mode=="block" or (mode=="parry" and t>=12)}]
				if side:input.reverse()
				var before:=d.tick
				d.advance(input)
				if d.tick!=before:events+=d.impacts.size()
				if events:
					var gain:int={"hit":6,"block":4,"parry":4,"trade":11,"whiff":0}[mode]
					var received:int={"hit":5,"block":5,"parry":30,"trade":11,"whiff":0}[mode]
					check(a.umbrella.units==gain and b.umbrella.units==received,"contact and freeze "+str([mode,side,t,a.umbrella.units,b.umbrella.units]))
			check(events==(0 if mode=="whiff" else 2 if mode=="trade" else 1),"contact count "+mode)
			if mode=="whiff":check(a.umbrella.units==0 and b.umbrella.units==0,"no whiff meter")
		var full:=setup(side)
		var p:F=full.players[side]
		R._set_units(p,195)
		for t in 60+DRAW_DELAY:
			var input:=[{attack=t==0},{}]
			if side:input.reverse()
			full.advance(input)
			if p.state==F.State.ATTACK and p.confirmed:
				check(p.umbrella.phase==0 and p.umbrella.units==200,"cap without interrupt")
		check(p.umbrella.phase==2 and p.umbrella.units==200,"hit awakens after recovery")
		var series:=setup(side,8)
		for t in 300:
			var input:=[{attack=t%30==0},{}]
			if side:input.reverse()
			series.advance(input)
		check(series.players[side].umbrella.units==60 and series.players[1-side].umbrella.units==50,"ten hits without rounding loss")

func resource_loop()->bool:
	for perfect in [false,true]:
		var d:=setup()
		var p:F=d.players[0]
		check(not p.can_ranged() and p.energy==0 and p.umbrella.units==0,"no day ranged or opening energy")
		for i in (7 if perfect else 40):
			p.receive(d.players[1].moves[1],-1,true,perfect)
			check(p.umbrella.units==mini(200,(i+1)*(30 if perfect else 5)),"independent guard awards")
		var hp:=p.health
		var seen:=0
		for frame in 56+DRAW_DELAY:
			var before:=d.tick
			d.advance([{skill=true} if frame<14 else {},{}])
			if p.umbrella.phase==1 and before!=d.tick:
				check(p.umbrella.shift==seen and not p.strike().has_area(),"clean shift")
				seen+=1
		check(seen==28 and p.umbrella.phase==2 and p.energy==100 and p.health==hp,"one forced shift")
		check(p.perfect_guard_frames()==6 and p.can_ranged(),"night window")
		p.begin(1)
		check(p.umbrella.units==R.CAP,"night basic keeps full meter")
		p.receive(d.players[1].moves[1],-1,true,true)
		p.receive(d.players[1].moves[1],-1,false)
		check(p.umbrella.units==R.CAP and p.energy==100,"no meter change on guard or hurt")
	var d:=setup()
	var p:F=d.players[0]
	p.receive(d.players[1].moves[1],-1,false)
	check(p.umbrella.units==5 and p.energy==2,"hurt gives half a point")
	for i in 36:d.advance([{},{}])
	for i in 18:p.receive(d.players[1].moves[1],-1,true)
	for i in 12:d.advance([{},{}])
	d.advance([{skill=true},{}])
	check(p.state==F.State.FREE and p.umbrella.units==95,"no overdraft")
	p.receive(d.players[1].moves[1],-1,true)
	for i in 12:d.advance([{},{}])
	d.advance([{skill=true},{}])
	check(p.state==F.State.ATTACK and p.move==4 and p.umbrella.units==0,"flower costs ten exactly")
	return true

func boundaries()->bool:
	for night in [false,true]:
		for offset in [0,1]:
			var d:=setup(0,0,night)
			var p:F=d.players[0]
			var source:F=d.players[1]
			var n:=6 if night else 9
			for i in n+offset:
				var start:bool=i==n+offset-source.moves[1].start
				d.advance([{guard=true},{attack=true} if start else {}])
			check(d.impacts.size()==1 and d.impacts[0].perfect==(offset==0),"guard window "+str([n,offset]))
			if not night:check(p.umbrella.units==(30 if offset==0 else 5),"guard event")
			for i in 3:d.advance([{},{}])
			check(p.umbrella.units==(200 if night else 30 if offset==0 else 5),"no hitstop duplicate")
	var d:=setup(0,0,true)
	var p:F=d.players[0]
	var origin:=p.x
	for frame in 4:d.advance([{axis=-1},{}])
	check(origin-p.x==15,"125% night walk")
	for frame in 715:d.advance([{},{}])
	check(p.umbrella.phase==2 and p.umbrella.ticks==1,"night before timeout")
	d.advance([{attack=true},{}])
	check(p.umbrella.phase==3 and p.umbrella.units==0,"timeout wins over new attack")
	for frame in 28:d.advance([{},{}])
	check(p.umbrella.phase==0 and p.energy==0 and not p.can_ranged(),"returned")
	return true

func chain(side:int,slot:int,night:bool)->bool:
	var d:=setup(side,slot,night)
	var p:F=d.players[side]
	var target:F=d.players[1-side]
	var hit_ticks:=[]
	var hand:=p.face
	var start_tick:=d.tick
	var sent:=[]
	var damage:=[]
	var exits:=[]
	for frame in 200:
		var press:=frame==0
		if p.state==F.State.ATTACK and p.moves[p.move].link and p.age==p.moves[p.move].start and not sent.has(p.move):
			sent.append(p.move)
			press=true
		var input:=[{attack=true} if press else {},{}]
		if side:input.reverse()
		var before:int=d.tick
		d.advance(input)
		if before==d.tick:continue
		for e in d.impacts:
			damage.append(e.actual_damage)
			if p.move!=3 or p.hits==1:hit_ticks.append(d.tick-start_tick)
			if not e.continued:exits.append(p.move)
		if p.state==F.State.FREE:break
	var label:=str([side,slot,night,damage,hit_ticks,exits])
	check(damage==([4,4,2,3,5,6,8] if night else [2,1,2,1,2,2]),"normal chain "+label)
	check(exits==([1] if night else [1,7,10,11]),"escape windows "+label)
	check(hit_ticks==([4,12,21,31,39,51] if night else [6,18,32,54,78,106]),"hit spacing "+label)
	check(p.umbrella.units==(R.CAP if night else 36),"normal meter "+label)
	if night:check(hand==-p.face and (target.x-p.x)*p.face>0,"side swap "+label)
	return true

func dance(side:int,slot:int,night:bool,response:="hit")->bool:
	var d:=setup(side,slot,night,260 if response=="miss" else 49)
	var p:F=d.players[side]
	var b:F=d.players[1-side]
	if not night:R._set_units(p,R.FLOWER_COST)
	if response=="corner":
		b.x=32 if side else b.right_wall
		p.x=b.x-46*p.face
	var low:=0
	var damage:=[]
	for frame in 150:
		var input:=[{skill=true} if frame==0 else {},{guard=response=="block"}]
		if side:input.reverse()
		var before:int=d.tick
		d.advance(input)
		low=mini(low,b.y)
		if before!=d.tick:
			for e in d.impacts:damage.append(e.actual_damage)
		if p.state==F.State.FREE:break
	var label:=str([side,slot,night,response,damage,low])
	if response=="hit" or response=="corner":
		check(damage==(R.SHADOW if night else R.FLOWER),"dance "+label)
		if not night:check(low<=-60 and b.grounded,"lift and release "+label)
	else:
		check(damage.size()==int(response=="block") and low==0,"no capture "+label)
	check(p.umbrella.units==(R.CAP if night else 4 if response=="block" else 0 if response=="miss" else 42),"skill cost "+label)
	return true

func terminal(side:int)->bool:
	for gap in [48,300]:
		var d:=setup(side,0,true,gap)
		var p:F=d.players[side]
		var b:F=d.players[1-side]
		var start_tick:=d.tick
		var crossed:=false
		var initial_face:=p.face
		for t in 160:
			var input:=[{skill=true,ultimate=true} if t in [0,135] else {},{}]
			if side:input.reverse()
			d.advance(input)
			if t==0:
				check(p.state==F.State.ATTACK and p.move==5 and p.umbrella.finish_damage==20,"one draw")
			if p.state==F.State.ATTACK and p.confirmed and p.age==p.last_hit+1:
				crossed=(p.x-b.x)*initial_face>0 and p.face==initial_face
		check(crossed,"close and long-range crossing")
		check(b.health==80,"finisher damage "+str([side,gap,b.health]))
		check(d.ultimate_event==1 and not R.can_start(p,5),"no second draw on hit or miss")
		check(p.umbrella.ticks==720-(d.tick-start_tick) and p.umbrella.units==R.CAP,"no early return")
		check(R.can_start(p,1) and R.can_start(p,4) and p.can_ranged(),"basic, shadow and moon still available")
		for t in 840:
			d.advance([{},{}])
			if p.umbrella.phase==R.Phase.BAILU:break
		check(p.umbrella.phase==R.Phase.BAILU and p.umbrella.units==0,"return after full night")
		R._set_units(p,R.CAP)
		for t in 1+R.SHIFT_TICKS+DRAW_DELAY:d.advance([{},{}])
		check(R.can_start(p,5) and p.umbrella.ticks==720,"fresh draw on next awakening")
	var d:=setup(side,0,true,208)
	var p:F=d.players[side]
	for t in 90:
		var input:=[{ranged=true} if t==0 else {},{}]
		if side:input.reverse()
		d.advance(input)
		if t==0:check(not p.can_ranged(),"moon keeps cooldown")
	check(d.players[1-side].health==92 and p.umbrella.units==R.CAP and p.can_ranged(),"moon hit and recovery")
	return true

func cut_through(side:int)->bool:
	for stage in [0,5]:
		for response in ["hit","block","perfect","jump"]:
			for corner in [false,true]:
				var a:=setup(side,0,true,44,stage)
				var b:=setup(side,0,true,44,stage)
				var p:F=a.players[side]
				var foe:F=a.players[1-side]
				var dir:=p.face
				var label:=str([side,stage,response,corner])
				var contacts:=0
				var crossed:=false
				for duel in [a,b]:
					duel.players[0].x=32 if corner else 89
					duel.players[1].x=p.right_wall-(0 if corner else 89)
				var origin:=p.x
				for frame in 112:
					var guard:bool=response=="block" or (response=="perfect" and p.age>=7)
					var inputs:=[{skill=frame==0,ultimate=frame==0},{guard=guard,jump=response=="jump" and frame==0}]
					if side:inputs.reverse()
					var tick:=a.tick
					a.advance(inputs)
					b.advance(Net.unpack_pair(Net.pack_pair(Net.pack_input(inputs[0]),Net.pack_input(inputs[1]))))
					if Net.digest(a)!=Net.digest(b):
						check(false,"night cut sync "+str([label,frame]))
						return false
					if a.tick==tick:continue
					for e in a.impacts:
						contacts+=1
						check(e.source==side and e.move==5 and e.blocked==guard and e.perfect==(response=="perfect"),"guard before cross "+label)
						check(p.strike().position.x==0 and p.strike().end.x==p.right_wall+32,"stage-wide line "+label)
					if p.state==F.State.ATTACK and p.contact and p.age==p.last_hit+1:
						crossed=(p.x-foe.x)*dir>=40 and p.face==dir
						check(p.confirmed==(response=="hit"),"guard does not confirm damage "+label)
						check(mini(p.x,foe.x)>=32 and maxi(p.x,foe.x)<=p.right_wall,"wall "+label)
				check(contacts==int(response!="jump") and crossed==(response!="jump"),"contact and crossing "+label)
				check(foe.health=={"hit":80,"block":98,"perfect":100,"jump":100}[response],"damage "+label)
				check(p.x==origin if response=="jump" else (p.x-foe.x)*dir>=40,"final order "+label)
				check(a.ultimate_event==1 and not R.can_start(p,5),"one draw "+label)
	return true

func puppet_cut(side:int)->bool:
	var d:=setup(side,M.Roster.IDS.find("moqianji"),true,300,5)
	var p:F=d.players[side]
	var b:F=d.players[1-side]
	b.works.passive=false
	var origin:=p.x
	for frame in 82:
		var inputs:=[{skill=frame==0,ultimate=frame==0},{jump=frame==0}]
		if side:inputs.reverse()
		d.advance(inputs)
	return p.contact and not p.umbrella.cut_hit and p.x==origin and b.health==b.max_health and b.works.health==b.works.max_health-R.FINISH_DAMAGE

func blocked_volley()->bool:
	# First sword lands on playable tick nine, the last perfect-guard tick.
	# Holding guard through the four remaining strikes earns ordinary blocks.
	var d:=setup(0,6)
	var p:F=d.players[0]
	var foe:F=d.players[1]
	foe.energy=100
	var contacts:=0
	for t in 230:
		var before:=d.tick
		d.advance([{guard=true},{skill=true,ultimate=true} if t==0 else {}])
		if before!=d.tick:
			for e in d.impacts:
				check(e.blocked and e.perfect==(contacts==0),"volley contact "+str(contacts))
				contacts+=1
		check(p.umbrella.units==(contacts*5+25 if contacts else 0),"one award per distinct contact")
	return contacts==5 and p.health==96

func footwork()->bool:
	for side in 2:
		for test in ["close","normal","tip","late","stop","corner","jab","corner_jab"]:
			var gap:=73 if test=="tip" else 48 if test=="normal" else 44
			var slot:=M.Roster.IDS.find("xuanyi") if test=="tip" else 0
			var d:=setup(side,slot,false,gap)
			var peer:=setup(side,slot,false,gap)
			var p:F=d.players[side]
			if test.begins_with("corner"):
				for game in [d,peer]:
					game.players[side].x=p.right_wall-2 if side else 34
					game.players[1-side].x=game.players[side].x+p.face*gap
			var origin:=p.x
			var sign_x:=p.face
			var hits:=[]
			var peaks:=[0,0,0]
			var sent:=[]
			var previous:=origin
			var ok:=true
			for t in 200:
				var press:=t==0
				if p.state==F.State.ATTACK and p.moves[p.move].link and not sent.has(p.move):
					var spec:Dictionary=p.moves[p.move]
					var at:int=spec.link_start-1 if test=="late" else spec.start
					if p.age==at and (test!="stop" or p.move!=3):
						press=true
						sent.append(p.move)
				var cmds:=[{attack=press},{attack=test.ends_with("jab") and hits.size()>=3}]
				if side:cmds.reverse()
				var before:=d.tick
				d.advance(cmds)
				peer.advance(Net.unpack_pair(Net.pack_pair(Net.pack_input(cmds[0]),Net.pack_input(cmds[1]))))
				if Net.digest(d)!=Net.digest(peer):return false
				if before==d.tick:continue
				var offset:=(origin-p.x)*sign_x
				ok=ok and offset>=0 and p.x>=32 and p.x<=p.right_wall and absi(previous-p.x)<=7 and p.hurt().has_area()
				previous=p.x
				if hits.size() in [3,4,5]:
					var i:=hits.size()-3
					peaks[i]=maxi(peaks[i],offset-hits.back())
				for e in d.impacts:
					if e.source==side:hits.append(offset)
				if p.state!=F.State.ATTACK:break
			var label:=str([side,test,hits,peaks])
			check(ok and hits.slice(0,3)==[0,0,0],"bounded, vulnerable steps "+label)
			if test=="stop":
				check(hits.size()==3 and p.x==origin,"no retreat on three taps "+label)
			elif test=="corner_jab":
				check(hits.size()==3 and p.health<100,"cornered jab can punish "+label)
			else:
				check(hits.size()==6 and p.health==100,"six contacts "+label)
				if test=="corner":
					check(absi(p.x-origin)==2,"corner clips retreat "+label)
				elif test in ["close","normal","jab"]:
					check(peaks==[78-gap,11,9] and absi(p.x-origin)==89-gap,"three separate steps and finish "+label)
	return true

func escape()->bool:
	for night in [false,true]:
		var d:=setup(0,0,night)
		var p:F=d.players[0]
		var blocked:=[]
		var linked:=[]
		for t in 190:
			var press:=t==0
			if p.state==F.State.ATTACK and p.moves[p.move].link and p.confirmed and not linked.has(p.move):
				press=true
				linked.append(p.move)
			var before:=d.tick
			d.advance([{attack=true} if press else {},{guard=t>6}])
			if before!=d.tick:
				for e in d.impacts:
					if e.blocked:blocked.append(p.move)
			if p.state==F.State.FREE:break
		if night:check(blocked.is_empty() and d.players[1].health==68,"night stays linked")
		else:check(blocked==[7] and d.players[1].health==94,"white fourth is blockable")
	return true

func timed_actions()->bool:
	# Repeated lunges close the gap. Hitstop does not consume playable time.
	var duel:=setup(0,0,true,300)
	var actor:F=duel.players[0]
	var start:=duel.tick
	var casts:=0
	for frame in 900:
		if duel.tick==start+719:break
		var fire:=actor.state==F.State.FREE and casts<5
		var before:=duel.tick
		var remaining:int=actor.umbrella.ticks
		duel.advance([{skill=fire},{}])
		if duel.tick==before:check(actor.umbrella.ticks==remaining,"hitstop preserves time")
		if fire and actor.state==F.State.ATTACK and actor.move==4:casts+=1
	check(casts==5 and actor.umbrella.units==R.CAP,"five consecutive skills without spending")
	check(duel.tick==start+719 and actor.umbrella.ticks==1,"skills do not shorten or extend night")
	duel.advance([{skill=true},{}])
	check(actor.umbrella.phase==R.Phase.RETURNING and not actor.command,"no skill on expiry")
	# Start on the final legal input tick. Timeout must prevent links without
	# dropping the remaining hits, the projectile or the recovery.
	for id in [1,4,5,6,8]:
		var d:=setup(0,0,true)
		var p:F=d.players[0]
		p.umbrella.ticks=2
		if id==6:
			p.grounded=false
			p.y=-15
		d.advance([{attack=id in [1,6],skill=id in [4,5],ultimate=id==5,ranged=id==8},{}])
		check(p.state==F.State.ATTACK and p.move==id and p.umbrella.ticks==1 and p.umbrella.units==R.CAP,"final action "+str(id))
		var prior:=p.age
		for t in 180:
			d.advance([{attack=true},{}])
			if p.umbrella.phase==R.Phase.RETURNING:break
			if p.state==F.State.ATTACK:prior=p.age
		check(prior==p.moves[id].end and p.move==id and p.umbrella.phase==R.Phase.RETURNING,"complete recovery "+str(id))
		if id==4:check(d.players[1].health==70 and p.hits==8,"all eight hits after timeout")
		if id==5:check(d.players[1].health==80 and d.ultimate_event==1,"finisher after timeout")
		if id==8:check(d.players[1].health==92,"moon after timeout")
	return true

func broken_cast()->bool:
	var d:=setup()
	var p:F=d.players[0]
	var b:F=d.players[1]
	R._set_units(p,R.FLOWER_COST)
	for t in 60:
		d.advance([{skill=true} if t==0 else {},{}])
		if p.hits>=3:break
	check(not b.grounded,"caught")
	p.receive(b.moves[1],-1,false)
	for t in 90:d.advance([{},{}])
	return b.grounded and p.hits==3 and b.health==96 and p.umbrella.units==23

func capture_protection()->bool:
	for night in [false,true]:
		for armor in [false,true]:
			var d:=setup(0,3 if armor else 0,night)
			var p:F=d.players[0]
			var b:F=d.players[1]
			if not night:R._set_units(p,R.FLOWER_COST)
			var start:int=p.moves[4].start
			for t in 90:
				if t==start-2:
					if armor:b.begin(3)
					else:
						b.grounded=false
						b.y=-10
						b.vy=-1
				d.advance([{skill=true} if not t else {},{}])
			check(p.hits==1 and b.health==(95 if night else 99) and b.grounded,"no capture "+str([night,armor,p.hits,b.health]))
	return true

func shift_defense()->bool:
	var d:=setup()
	var p:F=d.players[0]
	var b:F=d.players[1]
	for i in 7:p.receive(b.moves[1],-1,true,true)
	for i in 7:d.advance([{},{}])
	check(p.umbrella.phase==1 and p.state==F.State.GUARD,"shift starts after block stun")
	for i in 40+DRAW_DELAY:d.advance([{guard=true,attack=true},{attack=true} if i==0 else {}])
	check(p.umbrella.phase==2 and p.umbrella.units==R.CAP and p.health==99,"front hit chips, no perfect guard or regeneration")
	return true

func sync()->bool:
	var a:=setup(0,1,true)
	var b:=setup(0,1,true)
	for t in 180:
		var input:=[{skill=true} if t==0 else {},{}]
		a.advance(input)
		var pair:=Net.pack_pair(Net.pack_input(input[0]),Net.pack_input(input[1]))
		b.advance(Net.unpack_pair(pair))
		if Net.digest(a)!=Net.digest(b):return false
	b.players[0].umbrella.units+=1
	return Net.digest(a)!=Net.digest(b)

# Exercise both room layouts from a fresh selection. Only starting distance
# is arranged. All meter, transformations and damage must come from inputs.
func played_cycle(mode:int,side:int)->bool:
	var teams:=[[8],[0]] if mode==1 else [[8,4,5],[0,6,7]]
	if side:teams.reverse()
	var a:=Duel.new()
	var b:=Duel.new()
	var cfg:=M.create(mode,teams,0,3)
	if not M.apply(a,cfg) or not M.apply(b,M.from_ticket(cfg.ticket)):return false
	for d in [a,b]:
		d.players[0].x=200
		d.players[1].x=244
	var p:F=a.players[side]
	var phases:=[0]
	var guard_count:=0
	var night_start:=-1
	for t in 450+DRAW_DELAY+R.NIGHT_TICKS:
		var tap:=t<280 and t%40==0
		var fire:=t==300+DRAW_DELAY
		var input:=[{guard=t<280 and t%40<5,skill=fire,ultimate=fire},{attack=tap}]
		if side:input.reverse()
		var before:=a.tick
		a.advance(input)
		var packed:=Net.pack_pair(Net.pack_input(input[0]),Net.pack_input(input[1]))
		b.advance(Net.unpack_pair(packed))
		if Net.digest(a)!=Net.digest(b):return false
		if p.umbrella.phase!=phases.back():
			phases.append(p.umbrella.phase)
			if p.umbrella.phase==R.Phase.YELAN:night_start=a.tick
			if p.umbrella.phase==R.Phase.RETURNING:check(a.tick-night_start==720,"night duration in "+str([mode,side]))
		if a.tick!=before:
			for event in a.impacts:
				if event.perfect:guard_count+=1
	check(guard_count==7 and p.health==100,"seven tapped parries")
	check(phases==[0,1,2,3,0] and p.energy==0,"complete loop "+str(phases))
	return a.players[1-side].health==80
