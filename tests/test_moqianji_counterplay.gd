extends SceneTree
## Exercise the live versus rules with player inputs. Focused counter cases
## also set the starting gap, energy and the first rearm timer.
const Duel = preload("res://scripts/combat/duel.gd")
const Match = preload("res://scripts/combat/match_config.gd")
const State = Duel.Fighter.State
const Net = preload("res://scripts/net/protocol.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)

func setup(side: int, slot: int, gap: int) -> Duel:
	var d := Duel.new()
	var pair := [[9], [slot]]
	if side: pair.reverse()
	check(Match.apply(d, Match.create(1, pair, 0, 1)), "valid selection")
	d.players[side].x = 320
	d.players[side].energy = 100
	d.players[1-side].x = 320 + gap * (1 - 2 * side)
	return d

func retaliation(side: int, slot: int, gap: int, move: int, close: bool) -> bool:
	var d := setup(side, slot, gap)
	var attacker = d.players[1-side]
	var blocked := false
	var countered := false
	for frame in 70:
		var guard: bool = attacker.state == State.ATTACK and attacker.move == move and attacker.age >= attacker.moves[move].start - 2
		var punch: bool = attacker.state == State.FREE or (attacker.state == State.ATTACK and attacker.move != move and attacker.age >= attacker.moves[attacker.move].start)
		var before := d.tick
		var input := [{guard=guard}, {attack=punch}]
		if side: input.reverse()
		d.advance(input)
		if d.tick == before: continue
		for event in d.impacts:
			if event.source != side and event.move == move:
				blocked = event.perfect and event.actual_damage == 0 and event.get("close_parry", false) == close
			elif event.get("tag", "") == "玄甲 · 震返":
				countered = event.actual_damage > 0
		if blocked: break
	return blocked and countered == close and (attacker.health < 100) == close

func response(side: int, move: int, gap: int, action: String, frame: int) -> Array:
	var d := setup(side, 1, gap)
	var hits := []
	for step in 180:
		var t := d.tick + 1
		var press := t == 1
		var counter := t >= frame
		var input := [
			{skill=press and move in [4,5], ultimate=press and move==5, ranged=press and move==8},
			{guard=counter and action=="guard", jump=t==frame and action=="jump",
			 axis=(1-2*side) if counter and action=="out" else 0, burst=t==frame and action=="dash"}
		]
		if side: input.reverse()
		d.advance(input)
		if d.tick != t: continue
		for event in d.impacts:
			if event.source==side and event.move==move:
				hits.append([t, event.actual_damage, event.perfect])
		if d.tick >= (72 if move == 5 else 90): break
	return hits

func trap_followup(side: int, gap: int, dash: bool) -> void:
	var d:=setup(side,1,gap)
	var p=d.players[side]
	var q=d.players[1-side]
	var tried_dash:=false
	var began:=false
	var trapped:=false
	var follow:=[]
	for frame in 300:
		var t:=d.tick+1
		var cmd:Dictionary={skill=true} if t==1 else {}
		if t>1 and not began and p.state==State.FREE:
			if absi(q.x-p.x)>50:
				cmd={axis=p.face,burst=dash and not tried_dash}
				tried_dash=true
			else:
				cmd={attack=true}
				began=true
		elif p.state==State.ATTACK and p.move in [1,2,3,7] and p.age==p.moves[p.move].link_start-2:
			cmd={attack=true}
		var input:=[cmd,{guard=t>=32}]
		if side:input.reverse()
		d.advance(input)
		if d.tick!=t:continue
		for e in d.impacts:
			if e.source!=side:continue
			if e.move==4:
				trapped=t==31 and e.actual_damage==10 and q.lock==120 and not e.blocked
			elif e.move==1 and follow.is_empty():
				follow=[e.blocked,e.continued]
		if t>=175:break
	var label:=str([side,gap,dash])
	check(trapped,"trap hit and hold "+label)
	check(follow==[false,true],"walk or dash into a true follow-up "+label)
	if gap==110 and dash:
		check(q.health==62,"reward a timed dash "+label)
		check(p.energy==95,"no full skill refund "+label)

func confirmed_string(side:int)->void:
	# The guard becomes ready between the first and second punch.
	var d:=setup(side,1,44)
	var owner=d.players[side]
	var attacker=d.players[1-side]
	owner.works.reset(owner,side)
	owner.works.cool=attacker.moves[1].start+1
	var hits:=[]
	for frame in 58:
		var press:bool=frame==0 or (attacker.move==1 and attacker.confirmed)
		var cmd:=[{},{attack=press}]
		if side:cmd.reverse()
		var before:=d.tick
		d.advance(cmd)
		if d.tick!=before:
			for e in d.impacts:
				if e.source!=side and not e.blocked:hits.append([e.move,e.continued])
		if hits.size()==2:break
	check(hits==[[1,false],[2,true]] and owner.works.health==100,"guard cannot break a confirmed string")

func punish_recovery(side:int)->void:
	var d:=setup(side,1,44)
	var p=d.players[side]
	var q=d.players[1-side]
	var punished:=false
	for frame in 38:
		var t:=d.tick+1
		var cmd:=[{attack=t==1},{guard=t>=3 and t<=7,attack=t==10}]
		if side:cmd.reverse()
		d.advance(cmd)
		if t!=d.tick:continue
		for e in d.impacts:
			if e.source!=side and not e.blocked and e.actual_damage>0:punished=true
		if punished:break
	check(punished and p.works.health==100 and q.health==100,"parry opens a punish without a free shield")

func piercing_wave(side:int)->void:
	# Let the automaton walk into the wave using its normal approach.
	var d:=setup(side,1,220)
	var p=d.players[side]
	var q=d.players[1-side]
	q.energy=100
	var partner_first:=false
	var body_hits:=0
	for frame in 180:
		var input:=[{guard=true},{skill=frame==0,ultimate=frame==0}]
		if side:input.reverse()
		var before:=d.tick
		d.advance(input)
		if d.tick==before:continue
		if p.works.health<p.works.max_health and p.health==p.max_health:
			partner_first=true
		for e in d.impacts:
			if e.source!=side and e.move==5:body_hits+=1
		if q.state==State.FREE and d.tick>10:break
	var power:int=q.moves[5].damage
	check(partner_first and p.works.health==p.works.max_health-power,"front automaton takes piercing damage once")
	check(body_hits==1 and p.health==p.max_health-power,"piercing wave continues past the automaton")


func autonomous_pursuit(side:int,upper_deck:bool)->void:
	# Use only player inputs on the widest stage. The owner never advances.
	var pair:=[[9],[1]]
	if side:pair.reverse()
	var d:=Duel.new()
	var wire:=Duel.new()
	var cfg:=Match.create(1,pair,5,1)
	check(Match.apply(d,cfg) and Match.apply(wire,Match.from_ticket(cfg.ticket)),"wide arena setup")
	var owner=d.players[side]
	var foe=d.players[1-side]
	var w=owner.works
	var hit_ticks:Array[int]=[]
	var min_sep:=1000
	var far_gap:=0
	var drift:=0
	var on_lane:=false
	var recall_at:=-1
	var synced:=true
	for frame in 850:
		var commands:=[{},{}]
		if upper_deck:
			if frame==0:commands[1-side]={jump=true}
		elif frame<130:
			commands=[{axis=-1},{axis=1}]
		if hit_ticks.size()==2 and recall_at<0 and d.freeze==0:
			recall_at=d.tick
			commands[side]={guard=true,ranged=true}
		var before:=d.tick
		d.advance(commands)
		var packed:=Net.pack_pair(Net.pack_input(commands[0]),Net.pack_input(commands[1]))
		wire.advance(Net.unpack_pair(packed))
		if Net.digest(d)!=Net.digest(wire):synced=false
		if d.tick==before:continue
		for e in d.impacts:
			if e.source==side and e.get("tag","")=="悟巧 · 撼拳":
				hit_ticks.append(d.tick)
				far_gap=absi(w.x-owner.x)
				on_lane=w.y==foe.support_y and (not upper_deck or w.y<0)
		if hit_ticks.size()==1 and w.cool>0:
			min_sep=mini(min_sep,absi(w.x-owner.x))
			drift=maxi(drift,absi(w.x-foe.x))
		if recall_at>=0 and d.tick>=recall_at+18:break
	var label:=str([side,upper_deck])
	print("PURSUIT ",label," hits=",hit_ticks," gap=",far_gap," target_gap_max=",drift," floor=",foe.support_y)
	check(synced,"remote input parity "+label)
	check(hit_ticks.size()==2 and foe.health==foe.max_health-12,"two unassisted blows "+label)
	check(far_gap>(380 if upper_deck else 800) and on_lane,"map-wide pursuit on same floor "+label)
	check(min_sep>260 and drift<=65,"hold position through rearm "+label)
	check(hit_ticks.size()==2 and hit_ticks[1]-hit_ticks[0]>=w.WARM,"respect rearm "+label)
	check(recall_at>=0 and w.action=="待命" and w.x==clampi(owner.x-owner.face*53,24,owner.right_wall+8),"remote manual recall "+label)


func follow_during_rearm(side:int)->void:
	var d:=setup(side,1,80)
	var owner=d.players[side]
	var foe=d.players[1-side]
	var w=owner.works
	var first:=-1
	var initial:=0
	var moved:=false
	var hits:=0
	for frame in 450:
		var commands:=[{},{}]
		if first>=0 and d.tick-first<36:
			commands[1-side]={axis=1-2*side}
		var before:=d.tick
		d.advance(commands)
		if before==d.tick:continue
		for e in d.impacts:
			if e.source==side and e.get("tag","")=="悟巧 · 撼拳":
				hits+=1
				if first==-1:
					first=d.tick
					initial=w.x
		if w.cool>0 and hits==1 and (w.x-initial)*(1-2*side)>48:moved=true
		if hits==2:break
	check(moved and hits==2 and foe.health==88,"follow a moving target while rearming "+str(side))


func autonomous_punch(side:int,block:int)->void:
	var d:=setup(side,1,120)
	var w=d.players[side].works
	var target=d.players[1-side]
	for frame in 190:
		var cmd:=[{},{}]
		if block==1 or (block==2 and w.action=="蓄拳" and w.age>=11):
			cmd[1-side]={guard=true}
		var before:=d.tick
		d.advance(cmd)
		if before==d.tick:continue
		for e in d.impacts:
			if e.source!=side or e.get("tag","")!="悟巧 · 撼拳":continue
			var tag:=str([side,block])
			check(e.blocked==(block!=0) and e.perfect==(block==2),"punch guard "+tag)
			check(e.actual_damage==[6,1,0][block] and target.lock==[17,9,6][block],"punch damage and lock "+tag)
			check(w.age==14 and w.cool==124 and e.spec.push==17 and e.spec.pause==4,"unchanged timing and push "+tag)
			print("PUNCH ",tag," damage=",e.actual_damage," lock=",target.lock," rearm=",w.cool)
			return
	check(false,"no autonomous punch "+str([side,block]))


func silk_duration(side:int,with_ape:bool)->void:
	var d:=setup(side,1,104)
	var p=d.players[side]
	var q=d.players[1-side]
	p.works.reset(p,side)
	if not with_ape:p.works.health=0
	var first:=-1
	var count:=0
	var follow:=false
	var elapsed:=0
	for i in 220:
		var t:=d.tick+1
		var input:=[{skill=t==1},{guard=true,axis=1-2*side}]
		if side:input.reverse()
		d.advance(input)
		if t!=d.tick:continue
		for e in d.impacts:
			if e.get("tag","")=="千络 · 缚足":
				first=t
				count+=1
				check(not e.blocked and not e.perfect and e.actual_damage==10,"full damage against guard")
			elif e.get("tag","")=="悟巧 · 撼拳":follow=true
		if first<0:continue
		elapsed=t-first
		if elapsed==120:
			check(q.state==State.GUARD,"guard available exactly after two seconds")
			break
		check(q.state==State.STUN and q.lock==120-elapsed,"web clock survives light follow-up")
	check(count==1 and first==31 and elapsed==120 and follow==with_ape,"one full-length bind")

func break_silk(side:int,slot:int,fire:int,blade:=false)->void:
	var gap:=270 if slot==4 else 140
	var deploy:=27 if slot==9 else 1
	var d:=setup(side,slot,gap)
	var peer:=setup(side,slot,gap)
	for duel in [d,peer]:
		duel.players[side].works.reset(duel.players[side],side)
		duel.players[side].works.health=0
		if slot==8:
			# Only the night form has a ranged move.
			var night=duel.players[1-side]
			night.umbrella.phase=night.Moves.RULES.shenbaiye.Phase.YELAN
			night.umbrella.ticks=240
		if slot==9:
			duel.players[1-side].works.reset(duel.players[1-side],1-side)
			duel.players[1-side].works.health=0
	var bot=d.players[side].works.spider
	var broke:=0
	var hits:=0
	var parity:=true
	for frame in 95:
		var t:=d.tick+1
		var input:=[{skill=t==deploy},{ranged=t==fire,guard=blade and t==fire}]
		if side:input.reverse()
		d.advance(input)
		peer.advance(Net.unpack_pair(Net.pack_pair(Net.pack_input(input[0]),Net.pack_input(input[1]))))
		parity=parity and Net.digest(d)==Net.digest(peer)
		if t!=d.tick:continue
		if bot.debris==bot.SHATTER:broke=t-deploy+1
		for e in d.impacts:
			if e.get("tag","")=="千络 · 缚足":hits+=1
		if t>deploy+51:break
	var label:=str([side,slot,fire,blade,broke,hits])
	check(parity,"synchronized spider "+label)
	check(broke>0 and broke<=31 and hits==0 and bot.bound_until==0,"ranged shatters spider "+label)
	if slot==3 and fire==25:check(broke==31,"last-tick counter wins")
	print("COUNTER_SILK ",label)

func spider_misses(side:int)->void:
	# An elevated shot, an ordinary punch and a bare skill press do not break it.
	for mode in ["high","basic","other"]:
		var d:=setup(side,3 if mode=="high" else 1,140)
		var owner=d.players[side]
		var foe=d.players[1-side]
		owner.works.reset(owner,side)
		owner.works.health=0
		foe.energy=100
		if mode=="high":
			foe.y=-78
			foe.support_y=-78
			d.platforms=[{x_from=foe.x-32,x_to=foe.x+32,y=-78}]
		for frame in 43:
			var t:=d.tick+1
			var input:=[{skill=t==1},{ranged=mode=="high" and t==10,attack=mode=="basic" and t==18,skill=mode=="other" and t==18}]
			if side:input.reverse()
			d.advance(input)
			check(owner.works.spider.debris==0,"no false positive "+mode)
			if d.tick==31:break
		if mode=="high":check(foe.health==100,"low web cannot catch an elevated opponent")
		if mode=="basic":check(foe.health==90,"melee cannot clear pursuit")

func run() -> void:
	for side in 2:
		spider_misses(side)
		silk_duration(side,false)
		silk_duration(side,true)
		for shot in [[2,9,false],[3,10,false],[3,25,false],[4,1,false],[5,10,false],[6,6,true],[7,8,false],[8,8,false],[9,1,false]]:
			break_silk(side,shot[0],shot[1],shot[2])
		for block in 3:autonomous_punch(side,block)
		follow_during_rearm(side)
		autonomous_pursuit(side,false)
		autonomous_pursuit(side,true)
		piercing_wave(side)
		punish_recovery(side)
		confirmed_string(side)
		trap_followup(side,110,false)
		trap_followup(side,110,true)
		trap_followup(side,155,true)
		check(retaliation(side, 1, 45, 1, true), "can retaliate on close punch")
		check(retaliation(side, 2, 139, 3, false), "no remote retaliation on summoned fox")
		check(retaliation(side, 5, 85, 3, false), "no remote retaliation on fan")
		check(retaliation(side, 8, 85, 3, false), "no remote retaliation on umbrella")
		check(response(side, 5, 119, "guard", 1) == [[32,1,false]], "ordinary guard stops capture")
		check(response(side, 5, 119, "guard", 29) == [[32,0,true]], "late parry stops capture")
		check(response(side, 5, 119, "dash", 28).is_empty(), "dash out of capture")
		check(response(side, 5, 119, "jump", 22).is_empty(), "jump out of capture")
		check(response(side, 4, 120, "guard", 1) == [[31,10,false]], "silk bypasses guard")
		check(response(side, 4, 120, "guard", 30) == [[31,10,false]], "silk bypasses perfect guard")
		check(response(side, 4, 120, "out", 8)==[[31,10,false]], "spider pursues a retreat")
		check(response(side, 4, 190, "out", 8).is_empty(), "finite pursuit range")
		check(response(side, 4, 120, "dash", 28).is_empty(), "dash through silk")
		check(response(side, 4, 120, "jump", 25).is_empty(), "jump over silk")
		check(response(side, 8, 170, "out", 9).is_empty(), "leave the locked blast area")
		check(response(side, 8, 170, "jump", 22).is_empty(), "jump above the explosion")
	print("MO_COUNTERPLAY checks=", checks, " failures=", failures)
	quit(int(failures > 0))
