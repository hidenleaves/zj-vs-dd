extends "res://scripts/characters/base_rules.gd"

static func configure(data: Dictionary) -> void:
	data[1]={start=5,active=3,end=17,damage=5,stun=15,push=2,reach=54,link=2,pause=3}
	data[2]={start=6,active=4,end=20,damage=7,stun=18,push=3,reach=60,link=3,pause=4}
	data[3]={start=7,active=4,end=29,damage=12,stun=21,push=38,reach=65,link=0,pause=6}
	data[4]={start=9,active=4,end=30,damage=15,stun=22,push=42,reach=59,link=0,pause=5}
	data[5]={start=14,active=10,end=43,damage=16,stun=21,push=54,reach=130,link=0,pause=6,hits=2,interval=7,knockdown=true,cinematic=true}
	data[6]={start=5,active=6,end=22,damage=8,stun=13,push=20,reach=53,link=0,pause=4}
	data[8]={start=30,active=3,end=12,damage=8,stun=11,push=12,reach=76,link=0,pause=3,cooldown=180}


static func strike(p, spec: Dictionary) -> Rect2i:
	if p.move == 8 and not p.ink.is_empty() and p.ink.swapped:
		return Rect2i()
	if p.move == 5 and p.age >= spec.start + 3 and not p.confirmed:
		return Rect2i()
	return default_strike(p, spec)


static func ink_box(ink: Dictionary, moves: Dictionary) -> Rect2i:
	if ink.is_empty() or ink.hit or ink.age < ink.strike or ink.age >= ink.strike + moves[8].active:
		return Rect2i()
	var width: int = moves[8].reach
	return Rect2i(ink.x if ink.face > 0 else ink.x-width,-36,width,10)


static func on_begin(p, id: int, _connected: bool) -> void:
	if id == 8:
		if p.ink.is_empty():
			p.ink = {x=p.x,face=p.face,age=1,hit=false,swapped=false,strike=p.moves[8].start,again=0,expiry=p.moves[8].cooldown}
			p.ink_cooldown = p.moves[8].cooldown
		else:
			var destination: int = p.ink.x
			p.ink.x = p.x
			p.ink.face = p.face
			p.x = destination
			p.face = 1 if p.aim_x >= p.x else -1
			p.ink.swapped = true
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
			p.ink.expiry = maxi(int(p.ink.expiry),int(p.ink.again) + 1)


static func on_attack(p, spec: Dictionary) -> void:
	if p.move == 4 and p.age <= spec.start:
		p.x = clampi(p.x + p.face * clampi((p.aim_x-p.x)*p.face-40,0,8),32,608)
