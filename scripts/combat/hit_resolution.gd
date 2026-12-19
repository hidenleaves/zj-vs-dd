extends RefCounted

const Fighter = preload("res://scripts/combat/fighter.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")

static func resolve(duel) -> void:
	# Snapshot both contacts before mutating either defender.
	for i in 2:
		var a: Fighter = duel.players[i]
		var b: Fighter = duel.players[1-i]
		var box := a.strike()
		# Dash evades the ranged button only, through the final movement tick.
		var evaded := a.move == 8 and b.state == Fighter.State.DASH
		if duel.matrix_audit:
			duel.matrix_pre.append({"move": a.move, "age": a.age, "state": a.state,
				"grounded": a.grounded, "support": a.support_y, "y": a.y,
				"target_grounded": b.grounded, "target_support": b.support_y, "target_y": b.y,
				"strike": box, "hurt": b.hurt(), "eligible": not a.contact and not evaded})
		if not evaded and not a.contact and box.has_area() and box.intersects(b.hurt()):
			var point:=Pixels.contact(a,b,duel.poses[i],duel.poses[1-i],duel.tick,box.intersection(b.hurt()))
			if point==Pixels.MISS: continue
			var guard:bool= not a.moves[a.move].get("pierce",false) and b.state in [Fighter.State.GUARD,Fighter.State.BLOCK] and b.face == -a.face
			var perfect_block:bool=guard and b.guard_window>0
			duel.impacts.append({source=i, pos=point, blocked=guard,
				continued=b.state==Fighter.State.STUN,
				spec=a.moves[a.move], side=a.face, move=a.move, spirit=a.spirit,
				boxer=a.kind==1, shuriken=a.kind==2 and a.move==8, perfect=perfect_block})
	_collect_ink(duel)
	_resolve_contacts(duel)

static func _collect_ink(duel) -> void:
	# A direct hit wins over the same player's echo. Resolve both sides from one snapshot.
	for i in 2:
		var owner: Fighter = duel.players[i]
		var target: Fighter = duel.players[1-i]
		if target.state == Fighter.State.DASH:
			continue
		var area := owner.ink_box().intersection(target.hurt())
		if not area.has_area(): continue
		var direct := false
		for e in duel.impacts:
			if e.source == i: direct = true
		var mask := Pixels.body(target,duel.poses[1-i],duel.tick)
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
		duel.impacts.append({source=i,pos=point,blocked=block,perfect=block and target.guard_window>0,
			continued=target.state==Fighter.State.STUN,spec=owner.moves[8],side=owner.ink.face,
			move=8,spirit=false,echo=true})

static func _resolve_contacts(duel) -> void:
	# Commit both hit records before either receive() evaluates armor.
	for event in duel.impacts:
		var a: Fighter = duel.players[event.source]
		if event.get("echo",false): continue
		a.contact = true
		if a.kind == 4 and event.move == 8:
			a.resolve_fan_contact(event.blocked)
		a.confirmed = not event.blocked
		a.hits += 1
		a.last_hit = a.age
		if not event.perfect and a.move not in [4,5,9] and (a.kind!=1 or a.hits==1):
			a.energy = mini(100,a.energy + (3 if event.blocked else (7 if a.kind == 1 else 10)))
		if not event.blocked and a.kind == 5 and event.move in [1, 2, 3]:
			a.sword_intent = mini(2, a.sword_intent + 1)
			a.intent_ttl = 180
	for event in duel.impacts:
		var a: Fighter = duel.players[event.source]
		var spec: Dictionary = event.spec
		if a.kind == 5 and event.move == 4 and a.cast_intent > 0:
			spec = spec.duplicate()
			spec.damage = int(spec.damage) + 4 * int(a.cast_intent)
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
		var defender:Fighter=duel.players[1-event.source]
		var before:=defender.health
		defender.receive(spec,event.side,event.blocked,event.get("perfect",false))
		if duel.matrix_audit:
			# Contact-scoped feedback only. Armor can take damage without entering STUN.
			event["matrix_damage"] = before-defender.health
			event["matrix_stun"] = defender.lock if defender.state == Fighter.State.STUN else 0
		a.dealt+=before-defender.health
		if duel.poses[1-event.source]!=null:
			duel.poses[1-event.source].advance(duel.players[1-event.source])
		duel.freeze = maxi(duel.freeze,spec.pause)
