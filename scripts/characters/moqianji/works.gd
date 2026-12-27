extends RefCounted
# One private mechanism set per fighter, on either side. No references back to the duel survive a tick.
const Sequence=preload("res://scripts/characters/moqianji/four.gd")
const Bird=preload("res://scripts/characters/moqianji/bird.gd")
const Spider=preload("res://scripts/characters/moqianji/spider.gd")
const Rules=preload("res://scripts/characters/moqianji/rules.gd")
const WARM=124
const COVER_TICKS:=144
var seq:=Sequence.new()
var bird:=Bird.new()
var x:=113
var y:=0
var face:=1
var health:=100
var max_health:=100
var cool:=0
var sleep_ticks:=0
var wind_cd:=0
var recall_cd:=0
var guard_cd:=0
var action:="跟随"
var age:=0
var from:=0
var goal:=0
var stagger:=0
var warn:=""
var warn_time:=0
var cues:Array=[]
var spider:=Spider.new()
var start_x:=0
var start_q:=0
var partner_origin:=0
var cast_face:=1
var lightning:=0
var retaliation:=0
var cast:=false
var passive:=false # stationary practice targets have no autonomous partner
var seat:=-1
var order:=0
var start_y:=0
var victim_y:=0
var floor_y:=0
var from_y:=0
var goal_y:=0

# Chords ride the exact same input bits on touch, controller and keyboard.
# Remember a single edge even when it arrives during hit stop.
func buffer(input:Dictionary)->bool:
	if repairing():
		order=0
		return true
	if not input.get("guard",false) or input.get("skill",false):return false
	if input.get("ranged",false):order=1
	elif input.get("attack",false):order=2
	else:return false
	return true

static func _arrows(flight)->Array:
	var arrows:=[]
	for m in flight.missiles:
		arrows.append([m.id,Vector2i(m.tip*256.),Vector2i(m.v*256.)])
	return arrows

func snapshot()->Array:
	return [seat,passive,x,y,face,health,max_health,cool,sleep_ticks,wind_cd,recall_cd,guard_cd,
			action,age,from,goal,stagger,order,
			spider.snapshot(),start_x,start_q,start_y,victim_y,partner_origin,
			floor_y,from_y,goal_y,cast_face,retaliation,cast,bird.snapshot(),
			seq.t,seq.ape,seq.confirmed,seq.mode,seq.playing,seq.bird.t,seq.bird.count,seq.bird.pause,
			seq.bird.playing,seq.bird.aim_x,roundi(seq.bird.shift*256.),roundi(seq.bird.forward*256.),
			_arrows(seq.bird)]

func _support(d,at:int,level:int)->int:
	for ledge in d.platforms:
		if ledge.y==level and at>ledge.x_from and at<ledge.x_to:return level
	return 0

var damage:=0

func note(label:String,duration:=43):
	warn=label
	warn_time=duration

func _switch(state:String):
	action=state
	age=0
	from=x
	from_y=y

func repairing()->bool:return bird.state==Bird.REPAIR

func operational()->bool:return health>0 and sleep_ticks==0
func ready()->bool:return operational() and cool==0 and action in ["跟随","进击","架势","待命"] and guard_cd==0

func reset(p,index:int):
	seat=index
	health=p.max_health
	max_health=health
	x=clampi(p.x-55*p.face,23,p.right_wall+9)
	face=p.face
	y=p.support_y
	bird=Bird.new()
	spider=Spider.new()
	bird.face=p.face
	bird.orbit_side=1-2*index
	bird.pos=bird.orbit(p,0)


func inherit_companion(p,index:int,previous) -> void:
	# The bird is a recoverable weapon. Only the independently living
	# companion persists, never the old web, pilot orders or queued damage.
	reset(p,index)
	max_health=previous.max_health
	health=clampi(previous.health,0,max_health)
	if health==0:_switch("损毁")

func prepare(d,index:int):
	if passive:return
	if seat<0:reset(d.players[index],index)
	var command:=order
	order=0
	var p=d.players[seat]
	var q=d.players[1-seat]
	cues.clear()
	warn_time=maxi(0,warn_time-1)
	lightning=maxi(0,lightning-1)
	guard_cd=maxi(0,guard_cd-1)
	if p.kind!=8 or p.health<=0:return
	spider.advance(d,p,q,cues)
	if p.state==p.State.ATTACK and p.move==8 and p.age==1 and bird.state==Bird.READY:
		bird.launch(p,d.tick)
	cast=p.state==p.State.ATTACK and p.move==5
	if cast:
		# The active roster for the sequence is sealed at wind-up, not after a reboot.
		if sleep_ticks>0:
			sleep_ticks-=1
			if sleep_ticks==0:
				cool=0
				_switch("待命")
		if p.age==1:
			seq.begin(0,operational(),true)
			start_x=p.x
			start_y=p.y
			start_q=q.x
			cast_face=p.face
			partner_origin=x
			if operational():y=p.y
			spider.cancel()
			if operational():_switch("待命")
		if seq.ape and p.age<=32:
			var u:=smoothstep(1,30,p.age)
			x=roundi(lerpf(partner_origin,clampi(p.x-p.face*63,23,p.right_wall+8),u))
			y=p.y-(roundi(70.*4.*u*(1.-u)) if absi(partner_origin-p.x+p.face*63)>42 else 0)
			face=p.face
		return
	if repairing() or not operational() or p.state in [p.State.DOWN,p.State.KO,p.State.RISE]:return
	if command==1 and recall_cd==0 and action not in ["硬直","追击"]:
		recall_cd=60
		_switch("召回")
		cues.append(["catch_fan",-10.,1.24])
		note("悟巧 · 归位")
	if command==2 and wind_cd==0 and p.grounded and p.state in [p.State.FREE,p.State.GUARD] and cool>0:
		p.guard_window=0
		p.begin(11)
		wind_cd=130
		cues.append(["charged",-14.,1.22])

func intercept(d):
	if passive:return
	var p=d.players[seat]
	var q=d.players[1-seat]
	spider.check_ranged(q,cues)
	if q.kind==8 and q.move==5:return
	if p.kind!=8 or not operational() or p.health==0 or cast or q.contact or q.state!=q.State.ATTACK:return
	var box:Rect2i=q.strike()
	if not box.has_area():return
	var direct:Dictionary={}
	for e in d.impacts:
		if e.source!=seat:direct=e
	# A fresh melee opener may be intercepted. Never break confirmed hitstun
	# or redirect the spirit's remote summon to a nearby guard.
	var committed:bool=p.state==p.State.ATTACK and p.age>=p.moves[p.move].start
	var shield:bool=not direct.is_empty() and not direct.blocked and not direct.continued \
			and q.move in [1,2,3,7,10,11] and not (q.spirit and q.move==3) \
			and not repairing() and not committed and ready() and absi(x-p.x)<74 and absi(y-p.y)<30 and p.grounded
	var struck:=box.intersects(Rect2i(x-21,y-43,42,43))
	if not direct.is_empty() and not shield and q.move!=5:return
	if not shield and not struck:return
	if shield:d.impacts.erase(direct)
	# The piercing wave overloads the automaton on contact. Only the
	# fighter may consume the wave and confirm a hit on its owner.
	var s:Dictionary=q.moves[q.move]
	if shield or (direct.is_empty() and not s.get("pierce",false)):
		q.contact=true
		q.last_hit=q.age
		q.hits+=1
		q.confirmed=false
		if q.kind!=7 and q.move!=5 and (not d.standard_rules or q.hits==1):q.energy=mini(100,q.energy+2)
		if q.kind==4 and q.move==8:q.resolve_fan_contact()
	health=maxi(0,health-int(s.damage))
	stagger+=int(s.damage)
	if shield:
		x=clampi(p.x+24*p.face,20,p.right_wall+12)
		cool=COVER_TICKS
		guard_cd=22
		note("悟巧 · 护主")
	_switch("硬直")
	y=_support(d,x,p.support_y if shield else floor_y)
	d.freeze=maxi(d.freeze,3)
	cues.append(["steel",-8.,.89])
	if health==0:
		_switch("损毁")
		note("悟巧，歇会儿。剩下的，我来。",153)
		cues.append(["lock",-7.,.56])
	elif stagger>=24:
		stagger=0
		sleep_ticks=181
		_switch("瘫痪")
		note("悟巧 · 机关过载",65)
		cues.append(["steel",-10.,.6])

# Mirror summons can trade. Queue only contacts found after direct-hit interruptions.
# Drain in the same playable tick, before checking either fighter's health for KO.
var _pending:Array[Callable]=[]

func _hit(d,point:Vector2i,tag:String,power:int,hold:int,push:int,stop:int,dir:int,move_id:int,launched:=false):
	if d.players[seat].health<=0:return
	if move_id!=5 and d.players[1-seat].works:
		_pending.append(_apply_hit.bind(point,tag,power,hold,push,stop,dir,move_id,launched))
		return
	_apply_hit(d,point,tag,power,hold,push,stop,dir,move_id,launched)

func resolve_pending(d):
	for hit in _pending:hit.call(d)
	_pending.clear()
	if spider.bound_until>0 and seat>=0:spider.keep_hold(d.players[1-seat],d.tick)

func _apply_hit(d,point:Vector2i,tag:String,power:int,hold:int,push:int,stop:int,dir:int,move_id:int,launched:=false):
	var p=d.players[seat]
	var q=d.players[1-seat]
	var final:=move_id==5
	if q.break_left>0:return
	if q.health<=0 and not final:return
	if not final and q.state in [q.State.DOWN,q.State.KO,q.State.RISE]:return
	var silk:=tag==Spider.TAG
	# A mirror bird may destroy the spider during the other seat's commit.
	if silk and not spider.caught:return
	var block:bool=not final and not silk and q.state in [q.State.GUARD,q.State.BLOCK] and q.face==-dir
	var perfect:bool=block and q.guard_window>0
	var spec:Dictionary={damage=power,stun=hold,push=push,pause=stop,link=0,fixed_stun=true}
	if silk:spec.silk=true
	if launched:spec.knockdown=true
	var last:int=q.health
	var continued:bool=q.state==q.State.STUN
	var old_meter:int=q.energy
	var old_active:int=p.energy
	# The shared ultimate opener was counted by the normal contact resolver.
	# Subsequent mechanism contacts draw from the same limited budget.
	var incoming:int=d.Contacts.Meter.incoming(q,spec,false,1,d.standard_rules)
	if final and d.standard_rules:
		var budget:int=d.Contacts.Meter.SUPER_BUDGET-d.Contacts.Meter.profile(q).y
		incoming=1 if p.hits<=budget and last>0 else 0
	d.Contacts.Meter.apply(q,spec,dir,block,perfect,final,incoming)
	if d.poses[1-seat]!=null:d.poses[1-seat].advance(q)
	var delta:int=last-q.health
	if final:
		p.hits+=1
		p.last_hit=p.age
		p.dealt+=delta
		damage+=delta
	# A web or its defensive counterpart must not pay for the next trap.
	elif not perfect and move_id!=4:
		p.energy=mini(100,p.energy+(2 if block else 5))
	d.impacts.append({source=seat,spirit=false,boxer=false,shuriken=false,continued=continued,move=move_id,side=dir,pos=point,blocked=block,perfect=perfect,spec=spec,actual_damage=delta,lethal=last>0 and q.health==0,tag=tag})
	d.impacts.back().meter_taken=q.energy-old_meter
	d.impacts.back().meter_gain=p.energy-old_active
	if d.standard_rules:
		# A companion strike is independent of the pilot's basic attack.
		var key:="moqianji/5" if final else "moqianji/web" if silk else "moqianji/counter" if move_id==4 else "moqianji/unit/"+str(move_id)
		d.Contacts.ControlHistory.accept(q,key,p.action_serial if final else d.tick,d.impacts.back())
	if silk and q.health>0:spider.bound_until=d.tick+q.lock if q.lock>0 else 0
	d.freeze=maxi(d.freeze,stop)
	if not final:
		cues.append(["guard_light_1" if block else "boxer_heavy_2" if power>5 else "zj_light_1",-8.,1.32 if move_id==8 else .94])
		if not block:note(tag,31)

func _companion(d):
	var p=d.players[seat]
	var q=d.players[1-seat]
	age+=1
	if health<=0:return
	if sleep_ticks>0:
		sleep_ticks-=1
		if sleep_ticks==0:
			_switch("跟随")
			cool=0
			cues.append(["lock",-11.,1.4])
			note("悟巧 · 重启")
		return
	cool=maxi(0,cool-1)
	recall_cd=maxi(0,recall_cd-1)
	wind_cd=maxi(0,wind_cd-1)
	if p.state==p.State.ATTACK and p.move==11 and p.age==17:
		cool=0
		cues.append(["lock",-8.,1.27])
		note("快速上弦")
	var dist:int=absi(q.x-x)
	var back:int=clampi(p.x-p.face*53,24,p.right_wall+8)
	if action=="硬直":
		if age>11:_switch("跟随")
		return
	if action=="追击":
		var u:=clampf(age/16.,0.,1.)
		x=roundi(lerpf(from,goal,u))
		y=roundi(lerpf(from_y,goal_y,u)-29.*u-4.*u*(1.-u)*57.+29.*smoothstep(16,28,age))
		if age==16 and absi(q.x-(x+face*30))<27 and absi(q.y-y)<36:
			_hit(d,Vector2i(q.x,q.y-29),"悟巧 · 空接",6,16,35,5,face,10,true)
		if age>=28:_switch("架势")
		return
	if action=="召回":
		var u:=clampf(age/17.,0.,1.)
		x=roundi(lerpf(from,back,u))
		y=roundi(lerpf(from_y,_support(d,back,p.support_y),u)-4.*u*(1.-u)*53.)
		if age>=17:_switch("待命")
		return
	if action=="待命" and age<50:return
	if action=="蓄拳":
		if age==12:
			cues.append(["swing",-12.,.92])
			x=clampi(x+face*9,24,p.right_wall+8)
		if age==14:
			if (q.x-x)*face in range(0,51) and absi(q.y-y)<=42:
				_hit(d,Vector2i(q.x,q.y-26),"悟巧 · 撼拳",6,17,17,4,face,1)
			cool=WARM
		if age>=24:_switch("架势")
		return
	# Keep pursuing the opponent through rearming. Only a recall order
	# routes the automaton back to the owner during normal play.
	if q.x!=x:face=signi(q.x-x)
	var desired:=clampi(q.x-face*32,24,p.right_wall+8)
	var lane:int=q.support_y if dist<=110 else 0
	if lane<0:
		# Near a ledge, step onto the target's deck instead of stopping
		# directly below its edge at the usual punching distance.
		for ledge in d.platforms:
			if ledge.y==lane and q.x>ledge.x_from and q.x<ledge.x_to:
				desired=clampi(desired,ledge.x_from+1,ledge.x_to-1)
				break
	floor_y=_support(d,x,lane)
	y+=clampi(floor_y-y,-5,6)
	var wait_for_chain:bool=p.state==p.State.ATTACK and p.move in [1,2,3,7,10]
	var protective:bool=absi(p.x-q.x)<85 and (q.state==q.State.ATTACK or wait_for_chain)
	if cool==0 and not protective and dist<=45 and absi(q.y-y)<=41 and q.state not in [q.State.DOWN,q.State.RISE,q.State.DASH]:
		_switch("蓄拳")
		return
	var remaining:=absi(x-desired)
	if remaining<=2 and floor_y==lane:
		action="架势"
		return
	var v:=3 if remaining>160 else 2 if remaining>90 else 1
	x+=clampi(desired-x,-v,v)
	action="进击"


func _range(d):
	var p=d.players[seat]
	var q=d.players[1-seat]
	if not bird.advance(p,q,d.tick,cues):return
	if q.works:q.works.spider.check_blast(bird.burst_at,bird.BLAST_RADIUS,q.works.cues)
	if bird.overlaps(q):
		var s:Dictionary=p.moves[8]
		_hit(d,bird.burst_at,"青鸢 · 俯爆",s.damage,s.stun,s.push,s.pause,bird.burst_face,8)

func _web(d):
	var p=d.players[seat]
	var q=d.players[1-seat]
	if spider.t>0 and spider.t<Spider.DEPLOY and (p.state!=p.State.ATTACK or p.move!=4):
		spider.cancel()
	if spider.t==Spider.CATCH and spider.caught:
		var s:Dictionary=p.moves[4]
		_hit(d,spider.target,Spider.TAG,s.damage,s.stun,0,s.pause,spider.face,4)
	if spider.bound_until>0:spider.keep_hold(q,d.tick)

func _summit(d):
	var p=d.players[seat]
	var q=d.players[1-seat]
	if p.age==32:
		seq.mode=0 if p.confirmed else (2 if p.contact else 1)
		start_q=q.x
		victim_y=q.y
		if p.confirmed:
			spider.bound_until=0
			damage=3
			note("天工禁术 · 四象归一",70)
		else:
			p.moves[5].end=71
			note("封阵被挡" if p.contact else "封阵落空",36)
	seq.freeze=0
	seq.step()
	cues.append_array(seq.cues)
	d.freeze=maxi(d.freeze,seq.freeze)
	if not seq.confirmed:return
	var u:=smoothstep(32.,72.,seq.t)
	var end_x:int=clampi(start_x,32 if cast_face>0 else 248,p.right_wall-216 if cast_face>0 else p.right_wall)
	p.x=roundi(lerpf(start_x,end_x,u))
	p.y=roundi(lerpf(start_y,0.,u))
	p.vy=0
	p.grounded=p.y==0
	p.support_y=0
	q.x=roundi(lerpf(start_q,p.x+cast_face*seq.x*.5,u))
	q.y=roundi(lerpf(victim_y,seq.y*.5,u))
	q.support_y=0
	q.vy=0
	q.grounded=q.y==0
	q.recoil=0
	q.lock=2 if seq.t>=310 else 55
	q.guard_window=0
	q.state=q.State.STUN
	if seq.t>=299:
		q.fallen=true
		if not q.ko_held:q.state=q.State.DOWN
	if seq.t>=Sequence.END and not q.ko_held:
		q.state=q.State.RISE
		q.lock=10
		q.fallen=false
	if seq.t>32 and not seq.hits.is_empty() and seq.hits.back()[1]==seq.t:
		var type:String=seq.hits.back()[0]
		var power:int={"羽刃":2,"悟巧":3,"撼山":6,"机关炮":10 if seq.t==271 else 4}[type]
		_hit(d,Vector2i(q.x,q.y-30),type,power,55,0,seq.freeze,cast_face,5)
	if seq.ape and seq.t>=313:
		x=clampi(p.x-63*cast_face,22,p.right_wall+8)
		y=0
		cool=67
		face=cast_face

func commit(d):
	if passive:return
	var p=d.players[seat]
	var q=d.players[1-seat]
	if p.kind!=8 or p.health<=0:
		bird.cancel_dive()
		spider.cancel()
		cast=false
		return
	# Continue the refit clock through hitstun. Never interrupt a captured ultimate.
	var captured:bool=q.state==q.State.ATTACK and q.move==5 and q.confirmed
	if captured:
		bird.cancel_dive()
		spider.cancel()
	_range(d)
	if cast and p.state==p.State.ATTACK and p.move==5:
		_summit(d)
		return
	cast=false
	if q.health<=0:return
	if captured and q.kind==8:
		return
	for e in d.impacts:
		if not e.has("tag") and e.source==seat and e.move==10 and not e.blocked and ready() and absi(x-q.x)<=194:
			_switch("追击")
			face=p.face
			goal=clampi(q.x+p.face*6,22,p.right_wall+8)
			goal_y=_support(d,goal,q.support_y)
			cool=WARM
			cues.append(["leap",-12.,1.1])
		if not e.has("tag") and e.source!=seat and e.get("close_parry",false) and e.move in [1,2,3,7] and retaliation==0:
			retaliation=74
			lightning=18
			_hit(d,Vector2i(q.x,q.y-30),"玄甲 · 震返",5,18,29,5,p.face,4)
			break
	retaliation=maxi(0,retaliation-1)
	_companion(d)
	_web(d)
