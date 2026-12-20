extends "res://scripts/characters/base_rules.gd"

static func configure(data: Dictionary) -> void:
	data[1] = {start=5,active=3,end=19,damage=5,stun=16,push=3,reach=53,link=2,pause=3}
	data[2] = {start=6,active=3,end=24,damage=6,stun=33,push=5,reach=61,link=3,pause=5}
	data[3] = {start=12,active=5,end=30,damage=7,stun=17,push=4,reach=150,link=7,pause=5,launch=-11}
	data[5] = {start=16,active=72,end=103,damage=4,hits=8,interval=9,stun=11,push=32,reach=240,link=0,pause=0,knockdown=true,cinematic=true}
	data[7] = {start=7,active=6,end=29,damage=10,stun=18,push=45,reach=50,link=0,pause=6,knockdown=true}
	data[8] = {start=9,active=6,end=38,damage=8,stun=14,push=24,reach=220,link=0,pause=4}
	data[4]={start=8,active=1,end=23,damage=6,stun=13,push=9,reach=40,link=0,pause=2}


static func strike(p, spec: Dictionary) -> Rect2i:
	if p.move==4: return Rect2i()
	if p.move==3:
		return Rect2i(p.summon_x-42,p.summon_y-132,84,132)
	if p.move==5:
		return Rect2i(p.x if p.face>0 else p.x-spec.reach,p.cast_y()-108,spec.reach,108)
	if p.move==8:
		return Rect2i(p.x+14 if p.face>0 else p.x-spec.reach,p.cast_y()-51,spec.reach-14,10)
	return default_strike(p, spec)


static func on_begin(p, id: int, connected: bool) -> void:
	if id==3:
		p.summon_y = p.cast_y()
		p.summon_x = p.aim_x if absi(p.aim_x-p.x)<=150 and (p.aim_x-p.x)*p.face>=0 else clampi(p.x+p.face*106,32,p.right_wall)
	if id==7:
		p.tracking = connected and p.aim_y<0
		p.kick_origin = p.x
		p.kick_origin_y = p.cast_y()
		p.summon_age = p.age-1
		if p.tracking:
			p.face = 1 if p.aim_x>=p.x else -1


static func on_attack(p, _spec: Dictionary) -> void:
	if p.move==2 and p.confirmed and p.age>=8 and p.age<=13:
		p.x = clampi(p.x-p.face*[5,9,13,13,9,5][p.age-8],32,p.right_wall)
	if p.move==7 and not p.tracking and p.age<=15:
		var t: float = (p.age-1)/14.0
		p.x = clampi(p.kick_origin+p.face*roundi(80*t*t*(3-2*t)),32,p.right_wall)
		p.y = p.kick_origin_y-roundi(22.0*4*t*(1-t))
		p.vy = 0
		p.grounded=false
	elif p.move==7 and p.age<=8:
		var t := clampf((p.age-1)/6.0,0,1)
		var ease := t*t*(3-2*t)
		p.x = clampi(roundi(lerpf(p.kick_origin,p.aim_x-p.face*42,ease)),32,p.right_wall)
		p.y = mini(0,roundi(lerpf(p.kick_origin_y,p.aim_y,ease)))
		p.vy = 0
		p.grounded=false
