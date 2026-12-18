extends RefCounted

const Fighter = preload("res://scripts/combat/fighter.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const Naruto=preload("res://scripts/presentation/naruto.gd")
const Yanqiu = preload("res://scripts/presentation/yanqiu.gd")
const CharacterAtlasMotion = preload("res://scripts/presentation/character_atlas_motion.gd")

static func motion_for(p: Fighter):
	if p.kind == 4: return CharacterAtlasMotion.new("xuanyi")
	if p.kind == 5: return CharacterAtlasMotion.new("qingya")
	if p.kind == 3: return Yanqiu.new()
	if p.kind == 2: return Naruto.new()
	if p.kind == 1: return Boxer.new()
	return Pixels.Motion.new() if p.spirit else null

const Boxer=preload("res://scripts/presentation/boxer_motion.gd")
var wolves:=[{},{}]
var poses := [null,null]
var players := [Fighter.new(160), Fighter.new(480)]
var freeze := 0
var tick := 0
var result := ""
var pending_result := ""
var ko_slow_clock := 0
var impacts: Array = []
# Headless diagnostics only; normal games leave this disabled.
var matrix_audit := false
var matrix_pre: Array[Dictionary] = []
var cinematic := {}
var ultimate_event := 0
var ultimate_event_player := -1
var guard_held := [false,false]
var platforms: Array = []
var map_id := 0

const CINEMATIC_SLOW_FRAMES := 24
const CINEMATIC_SLOW_STEP := 3
const CINEMATIC_STOP_FRAMES := 18
const KO_SLOW_STEP := 3

func _init() -> void:
	players[1].face = -1

func advance(inputs: Array) -> void:
	if result != "":
		return
	if pending_result != "":
		ko_slow_clock += 1
		if ko_slow_clock%KO_SLOW_STEP!=0:
			return
		inputs=[{},{}]
	# Buffer once per physical input. Only playable ticks consume guard edges and TTL.
	for i in 2:
		players[i].buffer(inputs[i])
	if not _clock_ready():
		return
	var prepared:Array=[]
	for i in 2:
		var guard_now:=bool(inputs[i].get("guard",false)) and not bool(inputs[i].get("skill",false))
		var prepared_input:Dictionary=inputs[i].duplicate()
		prepared_input.guard=guard_now
		prepared_input.guard_pressed=guard_now and not guard_held[i]
		guard_held[i]=guard_now
		prepared.append(prepared_input)
	inputs=prepared
	tick += 1
	impacts.clear()
	if matrix_audit:
		matrix_pre.clear()
	var side := 1 if players[0].x <= players[1].x else -1
	var was_dashing := [
		players[0].state==Fighter.State.DASH or players[0].dash>0,
		players[1].state==Fighter.State.DASH or players[1].dash>0,
	]
	for i in 2:
		players[i].aim_x = players[1-i].x
		players[i].aim_y = players[1-i].y
		if players[i].kind == 5:
			# Project the target onto the nearest floor below their feet.
			var target: Fighter = players[1-i]
			players[i].aim_y = target.support_y if target.grounded else 0
			for ledge: Dictionary in platforms:
				if target.x > ledge.x_from and target.x < ledge.x_to and ledge.y >= target.y:
					players[i].aim_y = mini(players[i].aim_y, int(ledge.y))
	for i in 2:
		players[i].advance(inputs[i],side if i == 0 else -side,platforms)
	# Exchanges can cross the opponent without a dash.
	for p in players:
		if p.kind == 3 and p.state == Fighter.State.ATTACK and p.move == 8 and p.age == 1 and not p.ink.is_empty() and p.ink.swapped:
			side = 1 if players[0].x <= players[1].x else -1
			break
	var left: Fighter = players[0 if side == 1 else 1]
	var right: Fighter = players[1 if side == 1 else 0]
	var dash_phase: bool = was_dashing[0] or was_dashing[1]
	if not dash_phase and absi(left.y-right.y) < 52 and right.x-left.x < 40:
		left.x = clampi(floori((left.x+right.x)*0.5)-20,32,568)
		right.x = left.x+40
	for i in 2:
		if players[i].spirit or players[i].kind!=0:
			if poses[i]==null: poses[i]=motion_for(players[i])
			poses[i].advance(players[i])
		else:
			poses[i]=null
	if pending_result != "":
		_settle_ko()
		return
	for i in 2:
		var owner:Fighter=players[i]
		if owner.spirit and owner.state==Fighter.State.ATTACK and owner.move==4 and owner.age==11:
			wolves[i]={x=owner.x,face=owner.face,hp=30,age=0,count=0,hit=-1,attack=0,spec=owner.moves[4]}
	# Snapshot both contacts before mutating either defender.
	for i in 2:
		var a: Fighter = players[i]
		var b: Fighter = players[1-i]
		var box := a.strike()
		# Dash evades the ranged button only, through the final movement tick.
		var evaded := a.move == 8 and b.state == Fighter.State.DASH
		if matrix_audit:
			matrix_pre.append({"move": a.move, "age": a.age, "state": a.state,
				"grounded": a.grounded, "support": a.support_y, "y": a.y,
				"target_grounded": b.grounded, "target_support": b.support_y, "target_y": b.y,
				"strike": box, "hurt": b.hurt(), "eligible": not a.contact and not evaded})
		if not evaded and not a.contact and box.has_area() and box.intersects(b.hurt()):
			var point:=Pixels.contact(a,b,poses[i],poses[1-i],tick,box.intersection(b.hurt()))
			if point==Pixels.MISS: continue
			var guard:bool= not a.moves[a.move].get("pierce",false) and b.state in [Fighter.State.GUARD,Fighter.State.BLOCK] and b.face == -a.face
			var perfect_block:bool=guard and b.guard_window>0
			impacts.append({source=i, pos=point, blocked=guard,
				continued=b.state==Fighter.State.STUN,
				spec=a.moves[a.move], side=a.face, move=a.move, spirit=a.spirit,
				boxer=a.kind==1, shuriken=a.kind==2 and a.move==8, perfect=perfect_block})
	_collect_ink()
	_resolve_contacts()
	for i in 2:
		if not wolves[i].is_empty():
			_wolf(i)
	if not players[0].health or not players[1].health:
		cinematic = {}
		wolves = [{},{}]
		for p in players:
			p.ink.clear()
			p.fan.clear()
			p.command = 0
			p.ttl = 0
		pending_result = "DRAW" if players[0].health == players[1].health else ("P1 WINS" if players[0].health else "P2 WINS")
		ko_slow_clock = 0
		_settle_ko()
		return
	_update_ultimate_event()

func _clock_ready() -> bool:
	if not cinematic.is_empty():
		if cinematic.phase==&"slow":
			cinematic.age+=1
			if cinematic.age>=cinematic.total:
				_begin_time_stop()
				return false
			if cinematic.age%CINEMATIC_SLOW_STEP!=0:
				return false
		else:
			cinematic.age+=1
			var caster:Fighter=players[int(cinematic.player)]
			var progress:=clampf(float(cinematic.age)/cinematic.total,0.0,1.0)
			caster.age=clampi(
				int(cinematic.start_age)+roundi((int(cinematic.release)-int(cinematic.start_age))*progress),
				int(cinematic.start_age),
				int(cinematic.release)
			)
			freeze=maxi(0,freeze-1)
			if cinematic.age>=cinematic.total:
				cinematic={}
				freeze=0
			return false
	if freeze > 0:
		freeze -= 1
		return false
	return true

func _collect_ink() -> void:
	# A direct hit wins over the same player's echo. Resolve both sides from one snapshot.
	for i in 2:
		var owner: Fighter = players[i]
		var target: Fighter = players[1-i]
		if target.state == Fighter.State.DASH:
			continue
		var area := owner.ink_box().intersection(target.hurt())
		if not area.has_area(): continue
		var direct := false
		for e in impacts:
			if e.source == i: direct = true
		var mask := Pixels.body(target,poses[1-i],tick)
		var point := Pixels.MISS
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				if mask.call(Vector2i(x,y)):
					point = Vector2i(x,y)
					break
			if point != Pixels.MISS: break
		if point == Pixels.MISS: continue
		owner.ink.hit = true
		if direct: continue
		var block := target.state in [Fighter.State.GUARD,Fighter.State.BLOCK]
		impacts.append({source=i,pos=point,blocked=block,perfect=block and target.guard_window>0,
			continued=target.state==Fighter.State.STUN,spec=owner.moves[8],side=owner.ink.face,
			move=8,spirit=false,echo=true})

func _resolve_contacts() -> void:
	# Commit both hit records before either receive() evaluates armor.
	for event in impacts:
		var a: Fighter = players[event.source]
		if event.get("echo",false): continue
		a.contact = true
		if a.kind == 4 and event.move == 8:
			a.resolve_fan_contact(event.blocked)
		a.confirmed = not event.blocked
		a.hits += 1
		a.last_hit = a.age
		if a.move not in [4,5] and (a.kind!=1 or a.hits==1):
			a.energy = mini(100,a.energy+10)
		if not event.blocked and a.kind == 5 and event.move in [1, 2, 3]:
			a.sword_intent = mini(2, a.sword_intent + 1)
			a.intent_ttl = 180
	for event in impacts:
		var a: Fighter = players[event.source]
		var spec: Dictionary = event.spec
		if a.kind == 5 and event.move == 4 and a.cast_intent > 0:
			spec = spec.duplicate()
			spec.damage = int(spec.damage) + 6 * int(a.cast_intent)
		if not event.get("echo",false) and a.hits < spec.get("hits",1):
			spec = spec.duplicate()
			spec.push = 0
			if (a.kind==3 and event.move==5) or (a.kind in [4,5] and event.move==5) \
					or (a.spirit and event.move==5) or (a.kind==1 and event.move==7):
				spec.knockdown = false
		elif a.spirit and event.move==5:
			spec = spec.duplicate()
			spec.stun = 17
			spec.pause = 4
		var defender:Fighter=players[1-event.source]
		var before:=defender.health
		defender.receive(spec,event.side,event.blocked,event.get("perfect",false))
		if matrix_audit:
			# Contact-scoped feedback only. Armor can take damage without entering STUN.
			event["matrix_damage"] = before-defender.health
			event["matrix_stun"] = defender.lock if defender.state == Fighter.State.STUN else 0
		a.dealt+=before-defender.health
		if poses[1-event.source]!=null:
			poses[1-event.source].advance(players[1-event.source])
		freeze = maxi(freeze,spec.pause)

func _settle_ko() -> void:
	for p in players:
		if p.health == 0 and p.state != Fighter.State.DOWN:
			return
	result = pending_result
	pending_result = ""
	ko_slow_clock = 0

func _update_ultimate_event() -> void:
	if not cinematic.is_empty():
		var caster: Fighter = players[cinematic.player]
		if caster.state != Fighter.State.ATTACK or caster.move != 5:
			cinematic = {}
	var starters: Array[int] = []
	for i in 2:
		var p: Fighter = players[i]
		if p.state == Fighter.State.ATTACK and p.move == 5 and p.age == 1:
			starters.append(i)
	if starters.is_empty():
		return
	ultimate_event += 1
	# Never advance just one fighter in a simultaneous cast.
	ultimate_event_player = starters[0] if starters.size() == 1 else -1
	if ultimate_event_player < 0 or not cinematic.is_empty():
		return
	var i := ultimate_event_player
	var p: Fighter = players[i]
	var spec:Dictionary=p.moves[p.move]
	if not bool(spec.get("cinematic",false)):
		return
	cinematic={
		player=i,
		phase=&"slow",
		age=0,
		total=CINEMATIC_SLOW_FRAMES,
		start_age=p.age,
		release=maxi(p.age+1,int(spec.start)),
	}

func _begin_time_stop() -> void:
	var caster:Fighter=players[int(cinematic.player)]
	var duration:=CINEMATIC_STOP_FRAMES
	cinematic.phase=&"stop"
	cinematic.age=0
	cinematic.total=duration
	cinematic.start_age=caster.age
	cinematic.release=maxi(caster.age,int(caster.moves[caster.move].start))
	freeze=maxi(freeze,duration)

func _wolf(i:int):
	var w:Dictionary=wolves[i]
	var enemy:Fighter=players[1-i]
	w.age+=1
	var hitbox:=enemy.strike()
	if hitbox.has_area() and w.hit!=tick-enemy.age and hitbox.intersects(Rect2i(w.x-20,-32,40,32)):
		var area:=hitbox.intersection(Rect2i(w.x-20,-32,40,32))
		if Pixels.contact(enemy,players[i],poses[1-i],poses[i],tick,area,true)!=Pixels.MISS:
			w.hit=tick-enemy.age
			w.hp-=enemy.moves[enemy.move].damage
	if w.hp<=0 or (w.count==3 and w.attack>=23):
		wolves[i]={}
		return
	var gap:int=enemy.x-w.x
	if w.attack==0:
		w.face=1 if gap>=0 else -1
		w.x+=clampi(gap-w.face*32,-5,5)
		if absi(gap)<82 and w.age>=10: w.attack=1
	else:
		w.attack+=1
		if w.attack<=10: w.x+=clampi(gap-w.face*16,-7,7)
		if w.attack==11:
			w.count+=1
			var jaw:=Rect2i(w.x+(5 if w.face==1 else -34),-39,29,24)
			var area:=jaw.intersection(enemy.hurt())
			var target:=Pixels.body(enemy,poses[1-i],tick)
			for y in range(area.position.y,area.end.y):
				for x in range(area.position.x,area.end.x):
					if not target.call(Vector2i(x,y)): continue
					var blocked:bool=enemy.state in [Fighter.State.GUARD,Fighter.State.BLOCK] and enemy.face==-w.face
					var perfect_block:bool=blocked and enemy.guard_window>0
					impacts.append({source=i,pos=Vector2i(x,y),blocked=blocked,perfect=perfect_block,continued=enemy.state==Fighter.State.STUN,spec=w.spec,side=w.face,move=4,spirit=true})
					enemy.receive(w.spec,w.face,blocked,perfect_block)
					freeze=maxi(freeze,w.spec.pause)
					return
		if w.attack>=15 and w.attack<=24: w.x=clampi(w.x-w.face*4,20,620)
		if w.attack>=36: w.attack=0
