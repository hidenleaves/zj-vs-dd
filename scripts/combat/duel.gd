extends RefCounted

const Fighter = preload("res://scripts/combat/fighter.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
var poses := [null,null]
var players := [Fighter.new(160), Fighter.new(480)]
var freeze := 0
var tick := 0
var result := ""
var impacts: Array = []

func _init() -> void:
	players[1].face = -1

func advance(inputs: Array) -> void:
	if result != "":
		return
	for i in 2:
		players[i].buffer(inputs[i])
	if freeze > 0:
		freeze -= 1
		return
	tick += 1
	impacts.clear()
	var side := 1 if players[0].x <= players[1].x else -1
	for i in 2:
		players[i].aim_x = players[1-i].x
		players[i].aim_y = players[1-i].y
	for i in 2:
		players[i].advance(inputs[i],side if i == 0 else -side)
	var left: Fighter = players[0 if side == 1 else 1]
	var right: Fighter = players[1 if side == 1 else 0]
	if absi(left.y-right.y) < 52 and right.x-left.x < 40:
		left.x = clampi(floori((left.x+right.x)*0.5)-20,32,568)
		right.x = left.x+40
	for i in 2:
		if players[i].spirit:
			if poses[i]==null: poses[i]=Pixels.Motion.new()
			poses[i].advance(players[i])
		else:
			poses[i]=null
	# Snapshot both contacts before mutating either defender.
	for i in 2:
		var a: Fighter = players[i]
		var b: Fighter = players[1-i]
		var box := a.strike()
		if not a.contact and box.has_area() and box.intersects(b.hurt()):
			var point:=Pixels.contact(a,b,poses[i],poses[1-i],tick,box.intersection(b.hurt()))
			if point==Pixels.MISS: continue
			var guard := b.state in [Fighter.State.GUARD,Fighter.State.BLOCK] and b.face == -a.face
			impacts.append({source=i, pos=point, blocked=guard,
				continued=b.state==Fighter.State.STUN,
				spec=a.moves[a.move], side=a.face, move=a.move, spirit=a.spirit})
	for event in impacts:
		var a: Fighter = players[event.source]
		a.contact = true
		a.confirmed = not event.blocked
		a.hits += 1
		a.last_hit = a.age
		if a.move not in [4,5]:
			a.energy = mini(100,a.energy+10)
		var spec: Dictionary = event.spec
		if a.hits < spec.get("hits",1):
			spec = spec.duplicate()
			spec.push = 0
			if a.spirit and event.move==5:
				spec.knockdown = false
		elif a.spirit and event.move==5:
			spec = spec.duplicate()
			spec.stun = 17
			spec.pause = 4
		var defender:Fighter=players[1-event.source]
		var before:=defender.health
		defender.receive(spec,event.side,event.blocked)
		a.dealt+=before-defender.health
		if poses[1-event.source]!=null:
			poses[1-event.source].advance(players[1-event.source])
		freeze = maxi(freeze,spec.pause)
	if not players[0].health or not players[1].health:
		for p in players:
			p.command = 0
			p.ttl = 0
		result = "DRAW" if players[0].health == players[1].health else ("P1 WINS" if players[0].health else "P2 WINS")
