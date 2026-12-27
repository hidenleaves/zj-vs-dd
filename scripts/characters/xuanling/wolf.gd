extends RefCounted

const Fighter = preload("res://scripts/combat/fighter.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const Movement = preload("res://scripts/motion.gd")

static func spawn(duel) -> void:
	for i in 2:
		var owner:Fighter=duel.players[i]
		if owner.spirit and owner.state==Fighter.State.ATTACK and owner.move==4 and owner.age==owner.moves[4].start:
			duel.wolves[i]={x=owner.x,face=owner.face,hp=30,age=0,count=0,hit=-1,attack=0,spec=owner.moves[4]}
			duel.wolves[i].serial=owner.action_serial
			duel.wolves[i].bonus=owner.flow.get("bonus",0)
			if owner.cast_y()<0:
				duel.wolves[i].y=owner.cast_y()
				duel.wolves[i].vy=0

# Keep only integer state in the network snapshot. A wolf leaving an awning
# uses the fighter's exact gravity, one-way landing and platform boundaries.
static func _drop(w:Dictionary,floors:Array)->void:
	if int(w.get("y",0))>=0:return
	var body:=Movement.new(w.x)
	body.y=w.y
	body.vy=w.vy
	body.grounded=false
	body.step(0,false,false,w.face,floors)
	w.y=body.y
	w.vy=body.vy


static func advance(duel, i: int) -> void:
	var w:Dictionary=duel.wolves[i]
	var enemy:Fighter=duel.players[1-i]
	w.age+=1
	var hitbox:=enemy.strike()
	var hurt:=Rect2i(w.x-20,int(w.get("y",0))-32,40,32)
	if hitbox.has_area() and w.hit!=duel.tick-enemy.age and hitbox.intersects(hurt):
		var area:=hitbox.intersection(hurt)
		if Pixels.contact(enemy,duel.players[i],duel.poses[1-i],duel.poses[i],duel.tick,area,true)!=Pixels.MISS:
			w.hit=duel.tick-enemy.age
			w.hp-=enemy.moves[enemy.move].damage
	if w.age >= 180 or w.hp<=0 or (w.count==3 and w.attack>=23):
		duel.wolves[i]={}
		return
	var gap:int=enemy.x-w.x
	_drop(w,duel.platforms)
	if w.attack==0:
		w.face=1 if gap>=0 else -1
		w.x+=clampi(gap-w.face*32,-7,7)
		if absi(gap)<82 and w.age>=6: w.attack=1
	else:
		w.attack+=1
		if w.attack<=8: w.x+=clampi(gap-w.face*16,-7,7)
		if w.attack==9:
			w.count+=1
			var jaw:=Rect2i(w.x+(5 if w.face==1 else -34),int(w.get("y",0))-39,29,24)
			var area:=jaw.intersection(enemy.hurt())
			var target:=Pixels.body(enemy,duel.poses[1-i],duel.tick)
			for y in range(area.position.y,area.end.y):
				for x in range(area.position.x,area.end.x):
					if not target.call(Vector2i(x,y)): continue
					var blocked:bool=enemy.state in [Fighter.State.GUARD,Fighter.State.BLOCK] and enemy.face==-w.face
					var perfect_block:bool=blocked and enemy.guard_window>0
					duel.impacts.append({source=i,pos=Vector2i(x,y),blocked=blocked,perfect=perfect_block,continued=enemy.state==Fighter.State.STUN,spec=w.spec,side=w.face,move=4,spirit=true})
					var event:Dictionary=duel.impacts.back()
					event.skill_bonus=w.get("bonus",0)
					var hp_before:int=enemy.health
					var old_meter:int=enemy.energy
					var incoming:int=duel.Contacts.Meter.incoming(enemy,w.spec,false,1,duel.standard_rules)
					if duel.standard_rules:
						duel.Contacts.Meter.credit(duel.players[i],event,hp_before>0,not w.get("paid",false))
						w.paid=true
					duel.Contacts.Meter.apply(enemy,w.spec,w.face,blocked,perfect_block,false,incoming)
					event.actual_damage=hp_before-enemy.health
					event.lethal=hp_before>0 and enemy.health==0
					event.meter_taken=enemy.energy-old_meter
					if duel.standard_rules:
						duel.Contacts.ControlHistory.accept(enemy,"xuanling/4",w.get("serial",0),duel.impacts.back())
					duel.freeze=maxi(duel.freeze,w.spec.pause)
					return
		if w.attack>=15 and w.attack<=24: w.x=clampi(w.x-w.face*4,20,enemy.right_wall+12)
		if w.attack>=36: w.attack=0
