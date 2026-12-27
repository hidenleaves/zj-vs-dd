extends "res://scripts/characters/base_rules.gd"

static func configure(data: Dictionary) -> void:
	data[1]={start=5,active=3,end=17,damage=5,stun=15,push=2,reach=64,link=2,pause=3}
	data[2]={start=6,active=4,end=20,damage=7,stun=18,push=3,reach=69,link=3,pause=4}
	# IDs 4–8 remain reserved for skill, ultimate, air and ranged actions.
	data[3]={start=7,active=4,end=23,damage=4,stun=18,push=2,reach=72,link=10,pause=3}
	data[10]={start=7,active=4,end=24,damage=3,stun=20,push=1,reach=72,link=11,pause=5}
	data[11]={start=10,active=4,end=32,damage=5,stun=21,push=38,reach=78,link=0,pause=6}
	data[4]={start=7,active=5,end=28,damage=15,stun=22,push=42,reach=59,link=0,pause=5}
	data[5]={start=25,active=24,end=58,damage=16,stun=24,push=54,reach=640,link=0,pause=6,hits=2,interval=21,knockdown=true,cinematic=true}
	data[6]={start=5,active=6,end=22,damage=8,stun=13,push=20,reach=53,link=0,pause=4}
	data[8]={start=30,active=3,end=12,damage=8,stun=11,push=12,reach=76,link=0,pause=3,cooldown=180}


static func strike(p, spec: Dictionary) -> Rect2i:
	if p.move == 8 and not p.ink.is_empty() and p.ink.swapped:
		return Rect2i()
	if p.move == 4 and p.cast_intent > 0:
		var width: int = spec.reach + p.cast_intent
		return Rect2i(p.x if p.face > 0 else p.x-width,p.y-40,width,31)
	if p.move == 5:
		if p.age >= spec.start + 3 and (not p.confirmed or p.age < p.last_hit+spec.interval):
			return Rect2i()
		# World coordinates relative to the floor, independent of camera and facing.
		return Rect2i(0,-280,p.right_wall+32,360)
	return default_strike(p, spec)


static func ink_box(ink: Dictionary, moves: Dictionary) -> Rect2i:
	if ink.is_empty() or ink.hit or ink.age < ink.strike or ink.age >= ink.strike + moves[8].active:
		return Rect2i()
	var width: int = moves[8].reach
	return Rect2i(ink.x if ink.face > 0 else ink.x-width,int(ink.get("y",0))-36,width,10)


static func stroke(ink:Dictionary)->PackedVector2Array:
	var line:=PackedVector2Array()
	if not ink.has("destination"):return line
	var start:=Vector2(ink.x,int(ink.get("y",0))-31)
	var finish:=Vector2(ink.destination)
	var bend:=minf(14.,start.distance_to(finish)*.11)
	for j in 17:
		var u:=j/16.
		line.append(start.lerp(finish,u)-Vector2(0,sin(u*PI)*bend))
	return line

static func on_begin(p, id: int, _connected: bool) -> void:
	# A live seal may fund one long stroke instead of a return. Cooldown persists.
	if id == 4 and not p.ink.is_empty() and not p.ink.swapped:
		p.cast_intent = 76
		p.ink.clear()
	if id == 8:
		if p.ink.is_empty():
			var offset := clampi(absi(p.aim_x-p.x)-52,0,156)
			p.ink = {x=clampi(p.x+p.face*offset,32,p.right_wall),face=p.face,age=1,hit=false,swapped=false,strike=p.moves[8].start,again=0,expiry=p.moves[8].cooldown}
			p.ink.serial=p.action_serial
			if p.raised_casts:p.ink.y=p.y
			p.ink_cooldown = p.moves[8].cooldown
		else:
			var destination: int = p.ink.x
			p.ink.x = p.x
			p.ink.face = p.face
			p.x = destination
			if p.ink.has("y"):
				# The echo stays where the exchange began. Gravity handles
				# destinations over the edge just like walking off a roof.
				var end_y:int=p.ink.y
				p.ink.y=p.y
				p.y=end_y
				p.support_y=end_y
				p.vy=0
				p.grounded=true
			p.face = 1 if p.aim_x >= p.x else -1
			p.ink.swapped = true
			p.ink.destination = Vector2i(p.x,p.y-31)
			# Early exchange accelerates the first sweep. Never stack both hits.
			if p.ink.age <= p.ink.strike:
				p.ink.strike = p.ink.age
				p.ink.again = p.ink.age + 8
			else:
				# Once the base sweep is spent, exchange adds one delayed echo only.
				p.ink.strike = p.ink.age + 8
				p.ink.again = p.ink.strike
				p.ink.hit = false
			# A last-frame exchange may finish its one echo after the base window.
			p.ink.expiry = maxi(int(p.ink.expiry),int(p.ink.again) + int(p.moves[8].active) + 4)


static func on_attack(p, spec: Dictionary) -> void:
	if p.move == 4 and p.cast_intent == 0 and p.age <= spec.start:
		p.x = clampi(p.x + p.face * clampi((p.aim_x-p.x)*p.face-40,0,11),32,p.right_wall)
