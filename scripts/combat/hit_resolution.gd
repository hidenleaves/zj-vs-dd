extends RefCounted

const Meter=preload("res://scripts/combat/meter.gd")
const Fighter = preload("res://scripts/combat/fighter.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const ControlHistory = preload("res://scripts/combat/control_history.gd")

static func close_basic(a: Fighter, b: Fighter) -> bool:
	# The spirit's third normal is a remote summon even at point blank.
	return a.move in [1,2,3,6,7,10,11] and not (a.spirit and a.move == 3) \
		and absi(a.x-b.x) <= Fighter.PARRY_RANGE


static func resolve(duel) -> void:
	# Snapshot both contacts before mutating either defender.
	for i in 2:
		var a: Fighter = duel.players[i]
		var b: Fighter = duel.players[1-i]
		var box := a.strike()
		# Dash evades the ranged button only, through the final movement tick.
		var evaded := (a.move == 8 or (a.kind==8 and a.move==5)) and b.state == Fighter.State.DASH
		if duel.matrix_audit:
			duel.matrix_pre.append({"move": a.move, "age": a.age, "state": a.state,
				"grounded": a.grounded, "support": a.support_y, "y": a.y,
				"target_grounded": b.grounded, "target_support": b.support_y, "target_y": b.y,
				"strike": box, "hurt": b.hurt(), "eligible": not a.contact and not evaded})
		if not evaded and not a.contact and box.has_area() and box.intersects(b.hurt()):
			var point:=Pixels.contact(a,b,duel.poses[i],duel.poses[1-i],duel.tick,box.intersection(b.hurt()))
			if point==Pixels.MISS: continue
			var guard:bool= not a.moves[a.move].get("pierce",false) and b.state in [Fighter.State.GUARD,Fighter.State.BLOCK] and b.face == -a.face
			var melee := close_basic(a,b)
			var perfect_block:bool=guard and (b.guard_window>0 or (melee and b.re_guard_until>=duel.tick))
			duel.impacts.append({source=i, pos=point, blocked=guard,
				continued=b.state==Fighter.State.STUN,
				close_parry=perfect_block and melee,
				spec=a.moves[a.move], side=a.face, move=a.move, spirit=a.spirit,
				boxer=a.kind==1, shuriken=a.kind==2 and a.move==8, perfect=perfect_block})
	for p in duel.players:
		if p.works:p.works.intercept(duel)
	_collect_ink(duel)
	_resolve_contacts(duel)

static func _collect_ink(duel) -> void:
	# A direct hit wins over the same player's echo. Resolve both sides from one snapshot.
	for i in 2:
		var owner: Fighter = duel.players[i]
		var target: Fighter = duel.players[1-i]
		if target.state == Fighter.State.DASH:
			continue
		var endpoint:=owner.ink_box()
		var original:=endpoint
		if not endpoint.has_area():continue
		var hurt:=target.hurt()
		var area:=endpoint.intersection(hurt)
		var line:=PackedVector2Array()
		if owner.ink.swapped and owner.ink.age>=owner.ink.again:
			line=Fighter.Moves.RULES.yanqiu.stroke(owner.ink)
			for v in line:
				endpoint=endpoint.expand(Vector2i(v))
			area=endpoint.grow(7).intersection(hurt)
		if not area.has_area(): continue
		var direct := false
		for e in duel.impacts:
			if e.source == i: direct = true
		var mask := Pixels.body(target,duel.poses[1-i],duel.tick)
		var point := Pixels.MISS
		for y in range(area.position.y,area.end.y):
			for x in range(area.position.x,area.end.x):
				var px:=Vector2i(x,y)
				if not mask.call(px):continue
				if not line.is_empty() and not original.has_point(px):
					var close:=false
					for j in range(1,line.size()):
						if Geometry2D.get_closest_point_to_segment(Vector2(px),line[j-1],line[j]).distance_squared_to(Vector2(px))<=36.:
							close=true
							break
					if not close:continue
				point = px
				break
			if point != Pixels.MISS: break
		if point == Pixels.MISS: continue
		owner.ink.hit = true
		if direct: continue
		var block := target.state in [Fighter.State.GUARD,Fighter.State.BLOCK]
		duel.impacts.append({source=i,pos=point,blocked=block,perfect=block and target.guard_window>0,
			continued=target.state==Fighter.State.STUN,spec=owner.moves[8],side=owner.ink.face,
			move=8,spirit=false,echo=true})

static func _resolve_contacts(duel) -> void:
	# Commit both hit records before either receive() evaluates armor.
	for event in duel.impacts:
		var a: Fighter = duel.players[event.source]
		if event.get("echo",false):
			if duel.standard_rules:
				Meter.credit(a,event,duel.players[1-event.source].health>0,not a.ink.get("paid",false))
				a.ink.paid=true
			continue
		a.contact = true
		if a.kind == 4 and event.move == 8:
			a.resolve_fan_contact()
		a.confirmed = not event.blocked
		a.hits += 1
		a.last_hit = a.age
		if duel.standard_rules:Fighter.Cancel.arm(a,event)
		if a.kind==7:
			if duel.players[1-event.source].health>0:
				Fighter.Moves.RULES.shenbaiye.on_contact(a,event.blocked)
		elif duel.standard_rules:
			Meter.credit(a,event,duel.players[1-event.source].health>0,a.hits==1)
		elif not event.perfect and a.move not in [4,5,9] and (a.kind!=1 or a.hits==1):
			var gain := int(event.spec.get("hit_energy", 7 if a.kind == 1 else 10))
			a.energy = mini(100,a.energy + (3 if event.blocked else gain))
		if not event.blocked and a.kind == 5 and event.move in [1, 2, 3]:
			a.sword_intent = mini(2, a.sword_intent + 1)
			a.intent_ttl = 180
	for event in duel.impacts:
		var a: Fighter = duel.players[event.source]
		var spec: Dictionary = event.spec
		if a.kind == 5 and event.move == 4:
			spec = Fighter.Moves.RULES.qingya.wave_hit(a,spec)
			event.spec = spec
			a.wave_parried = event.perfect
		elif a.kind == 6 and event.move == 5:
			spec = Fighter.Moves.RULES.yanchi.combo_hit(a, spec)
			event.spec = spec
		elif a.kind == 7 and (event.move==4 or (event.move==3 and a.umbrella.phase==2)):
			spec = Fighter.Moves.RULES.shenbaiye.combo_hit(a,spec)
			event.spec = spec
		elif not event.get("echo",false) and a.hits < spec.get("hits",1):
			spec = spec.duplicate()
			spec.push = 0
			if (a.kind==3 and event.move==5) or (a.kind in [4,5] and event.move==5) \
					or (a.spirit and event.move==5) or (a.kind==1 and event.move==7):
				spec.knockdown = false
		elif a.spirit and event.move==5:
			spec = spec.duplicate()
			spec.stun = 17
			spec.pause = 4
		var defender:Fighter=duel.players[1-event.source]
		var before:=defender.health
		var repeat_parry: bool = defender.parry_until >= duel.tick
		var incoming:=Meter.incoming(defender,spec,event.move==5,a.hits,duel.standard_rules)
		var previous_meter:=defender.energy
		Meter.apply(defender,spec,event.side,event.blocked,event.get("perfect",false),event.move==5,incoming)
		event.meter_taken=defender.energy-previous_meter
		event.actual_damage=before-defender.health
		event.lethal=before>0 and defender.health==0
		# Only a fresh grounded hit can earn a landing link. Hit stop freezes both clocks.
		if event.move==6 and a.move==6 and not event.blocked and not event.continued and defender.grounded and defender.state==Fighter.State.STUN and not defender.fallen and a.y>=defender.y-80:
			var recovery:=int(spec.end)+1-a.age
			var fall:=0
			var y:=a.y
			var speed:=a.vy
			while y<defender.y and fall<24:
				y+=speed
				speed+=1
				fall+=1
			var first:=int(a.moves[1].start)
			defender.lock=maxi(defender.lock,mini(29,maxi(recovery,fall+1)+first+2))
			if absi(a.x-defender.x)<=int(a.moves[1].reach)+6:
				defender.recoil=signi(defender.recoil)*mini(absi(defender.recoil),maxi(0, int(a.moves[1].reach)-absi(a.x-defender.x)-5))
		if duel.standard_rules:
			var serial:int=int(a.ink.get("serial",a.action_serial)) if event.get("echo",false) else a.action_serial
			ControlHistory.accept(defender,ControlHistory.family(a,event.move),serial,event)
		if event.get("close_parry",false):
			if repeat_parry:
				event["guard_breakback"] = true
				a.interrupt_basic()
				if duel.poses[event.source] != null:
					duel.poses[event.source].advance(a)
			else:
				defender.parry_until = duel.tick + Fighter.PARRY_GAP
		if duel.matrix_audit:
			# Contact-scoped feedback only. Armor can take damage without entering STUN.
			event["matrix_damage"] = before-defender.health
			event["matrix_stun"] = defender.lock if defender.state == Fighter.State.STUN else 0
		a.dealt+=before-defender.health
		if duel.poses[1-event.source]!=null:
			duel.poses[1-event.source].advance(duel.players[1-event.source])
		duel.freeze = maxi(duel.freeze,spec.pause)
