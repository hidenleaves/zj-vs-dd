extends RefCounted

const Fighter = preload("res://scripts/combat/fighter.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const Naruto=preload("res://scripts/presentation/naruto.gd")
const Boxer=preload("res://scripts/presentation/boxer_motion.gd")
var wolves:=[{},{}]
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
		if players[i].spirit or players[i].kind!=0:
			if poses[i]==null: poses[i]=Naruto.new() if players[i].kind==2 else (Boxer.new() if players[i].kind==1 else Pixels.Motion.new())
			poses[i].advance(players[i])
		else:
			poses[i]=null
	for i in 2:
		var owner:Fighter=players[i]
		if owner.spirit and owner.state==Fighter.State.ATTACK and owner.move==4 and owner.age==11:
			wolves[i]={x=owner.x,face=owner.face,hp=30,age=0,count=0,hit=-1,attack=0,spec=owner.moves[4]}
	# Snapshot both contacts before mutating either defender.
	for i in 2:
		var a: Fighter = players[i]
		var b: Fighter = players[1-i]
		var box := a.strike()
		if not a.contact and box.has_area() and box.intersects(b.hurt()):
			var point:=Pixels.contact(a,b,poses[i],poses[1-i],tick,box.intersection(b.hurt()))
			if point==Pixels.MISS: continue
			var guard:bool= not a.moves[a.move].get("pierce",false) and b.state in [Fighter.State.GUARD,Fighter.State.BLOCK] and b.face == -a.face
			impacts.append({source=i, pos=point, blocked=guard,
				continued=b.state==Fighter.State.STUN,
				spec=a.moves[a.move], side=a.face, move=a.move, spirit=a.spirit,
				boxer=a.kind==1, shuriken=a.kind==2 and a.move==8})
	for event in impacts:
		var a: Fighter = players[event.source]
		a.contact = true
		a.confirmed = not event.blocked
		a.hits += 1
		a.last_hit = a.age
		if a.move not in [4,5] and (a.kind!=1 or a.hits==1):
			a.energy = mini(100,a.energy+10)
		var spec: Dictionary = event.spec
		if a.hits < spec.get("hits",1):
			spec = spec.duplicate()
			spec.push = 0
			if (a.spirit and event.move==5) or (a.kind==1 and event.move==7):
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
	for i in 2:
		if not wolves[i].is_empty(): _wolf(i)
	if not players[0].health or not players[1].health:
		for p in players:
			p.command = 0
			p.ttl = 0
		result = "DRAW" if players[0].health == players[1].health else ("P1 WINS" if players[0].health else "P2 WINS")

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
					impacts.append({source=i,pos=Vector2i(x,y),blocked=blocked,continued=enemy.state==Fighter.State.STUN,spec=w.spec,side=w.face,move=4,spirit=true})
					enemy.receive(w.spec,w.face,blocked)
					freeze=maxi(freeze,w.spec.pause)
					return
		if w.attack>=15 and w.attack<=24: w.x=clampi(w.x-w.face*4,20,620)
		if w.attack>=36: w.attack=0
