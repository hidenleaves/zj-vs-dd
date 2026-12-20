extends "res://scripts/characters/base_rules.gd"

static func configure(data: Dictionary) -> void:
	# 赤宸公子·玄一：扇术中距离压制，技能可多段命中，旋扇掷出后沿空中弧线返回。
	data[1]={start=4,active=3,end=17,damage=6,stun=14,push=4,reach=58,link=2,pause=3}
	data[2]={start=5,active=4,end=21,damage=8,stun=16,push=6,reach=64,link=3,pause=4}
	data[3]={start=7,active=5,end=31,damage=12,stun=21,push=36,reach=74,link=0,pause=5}
	data[4]={start=10,active=12,end=43,damage=6,hits=3,interval=4,stun=13,push=0,reach=640,pull=true,link=0,pause=3}
	data[5]={start=14,active=58,end=86,damage=8,hits=5,interval=12,knockdown=true,stun=16,push=30,reach=248,link=0,pause=4,cinematic=true}
	data[6]={start=4,active=6,end=22,damage=9,stun=14,push=18,reach=62,link=0,pause=4}
	data[8]={start=9,active=16,end=33,damage=14,stun=60,fixed_stun=true,push=34,reach=294,link=0,pause=5,cooldown=72}


static func strike(p, spec: Dictionary) -> Rect2i:
	if p.move == 4:
		# Target-local strike, not a screen-wide damage box.
		return Rect2i(p.aim_x-18,p.aim_y-56,36,56)
	if p.move == 5:
		var height := 62 if p.move==4 else 72
		return Rect2i(p.x if p.face>0 else p.x-spec.reach,p.y-height,spec.reach,height)
	if p.move == 8:
		if not p.fan_visible_in_flight() or p.fan.back >= 0 or p.contact:
			return Rect2i()
		return Rect2i(p.fan.x - p.FAN_RADIUS, p.fan.y - p.FAN_RADIUS, p.FAN_RADIUS * 2, p.FAN_RADIUS * 2)
	return default_strike(p, spec)


const PULL_GAP := 44


# Called after both movement steps, so tracking has no seat-order bias.
static func track_fan(p, target, platforms: Array) -> void:
	if p.age > p.moves[4].start + p.moves[4].active - 1:
		return
	if p.x != target.x:
		p.face = 1 if target.x > p.x else -1
	if p.confirmed and target.state == target.State.STUN and p.hits < 3:
		var remaining := (3-int(p.hits))*int(p.moves[4].interval) - (int(p.age)-int(p.last_hit)) + 1
		if remaining > 0:
			var distance := mini(PULL_GAP,absi(target.x-p.x))
			var goal := clampi(p.x+p.face*distance,32,p.right_wall)
			target.x = roundi(lerpf(target.x,goal,1.0/remaining))
			target.y = roundi(lerpf(target.y,p.y,1.0/remaining))
			target.vy = 0
			target.support_y = target.y
			target.grounded = target.y == 0 or target._supported_by_platform(platforms)
	p.aim_x = target.x
	p.aim_y = target.y


static func resolve_fan_contact(p) -> void:
	if p.fan.is_empty() or p.fan.back >= 0 or p.fan.lost > 0:
		return
	# Both a body hit and a guard deflect the fan back to its owner.
	p.fan.back = 0

static func fan_visible_in_flight(p) -> bool:
	return not p.fan.is_empty() and p.fan.lost == 0

static func _advance_fan(p) -> void:
	if p.fan.is_empty():
		return
	if p.fan.lost > 0:
		p.fan.lost -= 1
		if p.fan.lost == 0:
			p.fan.clear()
		return
	p.fan.ticks += 1
	if p.fan.back < 0:
		if p.state != p.State.ATTACK or p.move != 8 or p.contact or p.fan.ticks >= p.moves[8].active or p.fan.x in [12, 628]:
			p.fan.lost = p.FAN_LOST_TICKS
		else:
			var travel := int(p.moves[8].reach - 24) / (int(p.moves[8].active) - 1)
			p.fan.x = clampi(p.fan.x + p.fan.face * travel, 12, 628)
	if p.fan.back >= 0:
		p.fan.back += 1
		if p.fan.back >= p.FAN_RETURN_TICKS:
			p.fan.clear()


static func on_attack(p, spec: Dictionary) -> void:
	# Recover six ticks after the final pull, leaving seven ticks to follow up.
	if p.move == 4 and p.confirmed and p.hits == spec.hits and p.age - p.last_hit >= 6:
		p.state = p.State.FREE
	if p.move == 8 and p.age == spec.start:
		p.fan = {x=clampi(p.x + p.face * 24, 12, 628), y=p.y - 31, face=p.face, ticks=0, back=-1, lost=0}
		if p.command == 1:
			p.command = 0
			p.ttl = 0
