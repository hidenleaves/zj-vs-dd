extends RefCounted

const Fighter = preload("res://scripts/combat/fighter.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")

static func spawn(duel) -> void:
	for i in 2:
		var owner:Fighter=duel.players[i]
		if owner.spirit and owner.state==Fighter.State.ATTACK and owner.move==4 and owner.age==owner.moves[4].start:
			duel.wolves[i]={x=owner.x,face=owner.face,hp=30,age=0,count=0,hit=-1,attack=0,spec=owner.moves[4]}


static func advance(duel, i: int) -> void:
	var w:Dictionary=duel.wolves[i]
	var enemy:Fighter=duel.players[1-i]
	w.age+=1
	var hitbox:=enemy.strike()
	if hitbox.has_area() and w.hit!=duel.tick-enemy.age and hitbox.intersects(Rect2i(w.x-20,-32,40,32)):
		var area:=hitbox.intersection(Rect2i(w.x-20,-32,40,32))
		if Pixels.contact(enemy,duel.players[i],duel.poses[1-i],duel.poses[i],duel.tick,area,true)!=Pixels.MISS:
			w.hit=duel.tick-enemy.age
			w.hp-=enemy.moves[enemy.move].damage
	if w.age >= 180 or w.hp<=0 or (w.count==3 and w.attack>=23):
		duel.wolves[i]={}
		return
	var gap:int=enemy.x-w.x
	if w.attack==0:
		w.face=1 if gap>=0 else -1
		w.x+=clampi(gap-w.face*32,-5,5)
		if absi(gap)<82 and w.age>=6: w.attack=1
	else:
		w.attack+=1
		if w.attack<=10: w.x+=clampi(gap-w.face*16,-7,7)
		if w.attack==11:
			w.count+=1
			var jaw:=Rect2i(w.x+(5 if w.face==1 else -34),-39,29,24)
			var area:=jaw.intersection(enemy.hurt())
			var target:=Pixels.body(enemy,duel.poses[1-i],duel.tick)
			for y in range(area.position.y,area.end.y):
				for x in range(area.position.x,area.end.x):
					if not target.call(Vector2i(x,y)): continue
					var blocked:bool=enemy.state in [Fighter.State.GUARD,Fighter.State.BLOCK] and enemy.face==-w.face
					var perfect_block:bool=blocked and enemy.guard_window>0
					duel.impacts.append({source=i,pos=Vector2i(x,y),blocked=blocked,perfect=perfect_block,continued=enemy.state==Fighter.State.STUN,spec=w.spec,side=w.face,move=4,spirit=true})
					enemy.receive(w.spec,w.face,blocked,perfect_block)
					duel.freeze=maxi(duel.freeze,w.spec.pause)
					return
		if w.attack>=15 and w.attack<=24: w.x=clampi(w.x-w.face*4,20,620)
		if w.attack>=36: w.attack=0
