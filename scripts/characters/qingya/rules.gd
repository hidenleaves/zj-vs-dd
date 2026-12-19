extends "res://scripts/characters/base_rules.gd"

static func configure(data: Dictionary) -> void:
	# 青崖剑使：三段连击积累剑意，风回斩消耗剑意强化；剑诀锁定落点后召下巨剑。
	data[1]={start=4,active=3,end=16,damage=6,stun=14,push=3,reach=60,link=2,pause=3}
	data[2]={start=5,active=3,end=20,damage=8,stun=16,push=4,reach=68,link=3,pause=4}
	data[3]={start=7,active=4,end=29,damage=12,stun=20,push=34,reach=78,link=0,pause=5}
	data[4]={start=9,active=5,end=38,damage=17,stun=23,push=46,reach=108,link=0,pause=6}
	data[5]={start=13,active=62,end=90,damage=8,hits=5,interval=12,knockdown=true,stun=16,push=28,reach=246,link=0,pause=4,cinematic=true}
	data[6]={start=4,active=6,end=22,damage=9,stun=14,push=18,reach=64,link=0,pause=4}
	data[8]={start=18,active=5,end=32,damage=14,stun=22,push=36,reach=640,link=0,pause=5,cooldown=80}


static func strike(p, spec: Dictionary) -> Rect2i:
	if p.move == 4:
		var width := int(spec.reach) + 10 * int(p.cast_intent)
		return Rect2i(p.x if p.face>0 else p.x-width,p.y-51,width,42)
	if p.move == 5:
		var height := 64 if p.move==4 else 76
		return Rect2i(p.x if p.face>0 else p.x-spec.reach,p.y-height,spec.reach,height)
	if p.move==8:
		return Rect2i(p.sword_mark.x - 15, p.sword_mark.y - 144, 30, 144 + p.sky_tip())
	return default_strike(p, spec)


# Tip and collision share the same discrete descent, including during hitstop.
static func sky_tip(age: int, moves: Dictionary) -> int:
	var t := age - int(moves[8].start)
	if t < -5:
		return -132
	if t < 2:
		return [-132, -127, -116, -96, -70, -38, -12][t + 5]
	return 0


static func on_begin(p, id: int, _connected: bool) -> void:
	if id == 8:
		p.sword_mark = Vector2i(p.aim_x, p.aim_y)
	if id == 4:
		p.cast_intent = p.sword_intent
		p.sword_intent = 0
		p.intent_ttl = 0


static func on_attack(p, _spec: Dictionary) -> void:
	if p.move==4 and p.age<=p.moves[p.move].start:
		p.x=clampi(p.x+p.face*mini(2,maxi(0,(p.aim_x-p.x)*p.face-42)),32,608)
