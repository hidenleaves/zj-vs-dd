extends "res://scripts/characters/base_rules.gd"

static func configure(data: Dictionary) -> void:
	# 青崖剑使：三段连击积累剑意，风回斩消耗剑意强化；剑诀锁定落点后召下巨剑。
	data[1]={start=4,active=3,end=16,damage=6,stun=14,push=3,reach=60,link=2,pause=3}
	data[2]={start=5,active=3,end=20,damage=8,stun=16,push=4,reach=68,link=3,pause=4}
	data[3]={start=7,active=4,end=29,damage=12,stun=20,push=34,reach=78,link=0,pause=5}
	data[4]={start=9,active=30,end=44,damage=17,hits=3,interval=5,stun=30,push=252,reach=640,launch=-13,guard_push=60,perfect_push=48,wave=true,link=0,pause=6}
	data[5]={start=13,active=62,end=90,damage=8,hits=5,interval=12,knockdown=true,stun=16,push=28,reach=246,link=0,pause=4,cinematic=true}
	data[6]={start=4,active=6,end=22,damage=9,stun=14,push=18,reach=64,link=0,pause=4}
	data[8]={start=18,active=5,end=32,damage=14,stun=22,push=36,reach=640,link=0,pause=5,cooldown=80}


const PRESSURE_SPEED := 12
const WAVE_SPEED := 32
const BLADE_SPEED := 52
const BLADE_FRAMES := 13


# Horizontal swept intervals overlap even at maximum speed.
static func projectile(p, elapsed: int, blade: bool) -> Rect2i:
	var speed := BLADE_SPEED if blade else WAVE_SPEED
	var width := 60 if blade else 46
	if p.right_wall>608:
		# Reserve the remaining hit intervals even at the opposite wall.
		var wave:Dictionary=p.moves[4]
		var travel:=BLADE_FRAMES-1 if blade else int(wave.active)-1-(int(wave.hits)-1)*int(wave.interval)
		speed=maxi(speed,ceili(float(p.right_wall-32)/travel))
		width=maxi(width,speed+8)
	if blade:width=roundi(width*1.13)
	var front := 52 + speed * elapsed
	if not blade and p.hits > 0:
		# After first contact slow to the push speed. Never track a dodging target.
		var first := int(p.last_hit) - (int(p.hits)-1)*int(p.moves[4].interval)
		front = 52 + speed*(first-int(p.moves[4].start)) + PRESSURE_SPEED*(int(p.age)-first)
		front = mini(front, (p.right_wall-p.x if p.face>0 else p.x-32)+20)
	var left := int(p.x) + (front-width if p.face>0 else -front)
	return Rect2i(left, p.y-(40 if blade else 92),width,14 if blade else 90)


# The configured damage is the budget for the entire wave.
static func wave_hit(p, spec: Dictionary) -> Dictionary:
	var hit := spec.duplicate()
	var total := int(spec.damage)+4*int(p.cast_intent)
	var last: bool = p.hits == spec.hits
	var step := PRESSURE_SPEED*int(spec.interval)
	hit.damage = total-2*(total/3) if last else total/3
	hit.push = maxi(0,int(spec.push)-2*step) if last else step
	if not last:
		hit.erase("launch")
		hit.stun = spec.interval
		hit.block_lock = spec.interval
		hit.pause = 2
	return hit


static func strike(p, spec: Dictionary) -> Rect2i:
	if p.move == 4:
		return projectile(p,p.age-spec.start,false)
	if p.move == 5:
		var height := 76
		return Rect2i(p.x if p.face>0 else p.x-spec.reach,p.y-height,spec.reach,height)
	if p.move==8:
		if p.flying_sword:
			return projectile(p,p.age-spec.start,true)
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
		p.x=clampi(p.x+p.face*mini(2,maxi(0,(p.aim_x-p.x)*p.face-42)),32,p.right_wall)
