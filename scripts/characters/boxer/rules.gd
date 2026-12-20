extends "res://scripts/characters/base_rules.gd"

static func configure(data: Dictionary) -> void:
	for id in data:
		data[id].start += 2
		data[id].reach += 13
		data[id].damage += 2
		data[id].end += 3
	data[1]={start=5,active=3,end=21,damage=5,stun=14,push=4,reach=57,link=2,pause=3}
	data[2]={start=6,active=3,end=21,damage=6,stun=20,push=1,reach=57,link=3,pause=4,launch=-5}
	data[3]={start=6,active=4,end=25,damage=7,stun=19,push=1,reach=62,link=7,pause=4}
	data[7]={start=4,active=20,end=32,damage=3,stun=10,push=39,reach=62,link=0,pause=1,hits=5,interval=4,knockdown=true}
	data[4]={start=7,active=9,end=36,damage=8,stun=23,push=0,reach=54,link=0,pause=3,launch=-11}
	data[9]={start=5,active=6,end=27,damage=10,stun=18,push=38,reach=54,link=0,pause=4,knockdown=true}
	data[5]={start=61,active=28,end=101,damage=42,stun=32,push=70,reach=640,link=0,pause=7,knockdown=true,pierce=true,cinematic=false}


static func strike(p, spec: Dictionary) -> Rect2i:
	if p.move==5:
		return Rect2i(p.x+p.face*(29+(p.age-61)*22)-29,p.y-61,58,58)
	if p.move in [4,9]:
		return Rect2i(p.x if p.face>0 else p.x-54,p.y-58,54,55)
	if p.move==3:
		return Rect2i(p.x if p.face>0 else p.x-spec.reach,p.y-60,spec.reach,57)
	return default_strike(p, spec)


static func on_begin(p, id: int, _connected:bool) -> void:
	if id==4:p.kick_origin_y=p.cast_y()

static func on_attack(p, _spec: Dictionary) -> void:
	if p.move==4:
		if p.confirmed:
			p.begin(9)
			p.vy=-11
			p.grounded=false
		elif not p.contact and p.age<=15:
			p.x=clampi(p.x+p.face*mini(12,maxi(0,(p.aim_x-p.x)*p.face-40)),32,p.right_wall)
			p.y=p.kick_origin_y-roundi(9*sin(PI*(p.age-1)/15.0))
			p.vy=0
			p.grounded=false
	if p.move in [1,2,3,7] and p.age<=p.moves[p.move].start:
		p.x=clampi(p.x+p.face*mini(2,maxi(0,(p.aim_x-p.x)*p.face-40)),32,p.right_wall)
