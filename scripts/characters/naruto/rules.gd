extends "res://scripts/characters/base_rules.gd"

static func configure(data: Dictionary) -> void:
	data[4]={start=8,active=5,end=34,damage=16,stun=19,push=38,reach=72,link=0,pause=5}
	data[1].reach=60
	data[2].reach=68
	data[3].reach=74
	data[1].end=16
	data[2].end=24
	data[3].end=24
	data[1].link_start=13
	data[1].link_end=18
	data[2].link_start=16
	data[2].link_end=26
	data[3].armor=true
	data[8]={start=7,active=24,end=39,cooldown=100,damage=7,stun=12,push=10,reach=392,link=0,pause=2}
	data[5]={start=13,active=25,end=40,damage=32,knockdown=true,stun=26,push=64,reach=640,link=0,pause=7,cinematic=true}


# Throw recovery unlocks a longer feint step. No invulnerability.
static func on_begin(p, id: int, _connected: bool) -> void:
	if id == 4 and p.rush_cooldown > 0:
		p.cast_intent = 1


static func on_attack(p, spec: Dictionary) -> void:
	if p.move == 4 and p.age < spec.start:
		var step_size := 4 + 6 * int(p.cast_intent)
		p.x = clampi(p.x + p.face * clampi((p.aim_x-p.x)*p.face-36,0,step_size),32,p.right_wall)


static func strike(p, spec: Dictionary) -> Rect2i:
	if p.move == 8:
		if p.contact: return Rect2i()
		var distance: int = 24 + (p.age - spec.start) * 16
		return Rect2i(p.x + p.face * distance - 17, p.y - 47, 35, 20)
	if p.move == 5:
		if p.contact: return Rect2i()
		var distance: int = 40 + (p.age - spec.start) * 25
		return Rect2i(p.x + p.face * distance - 30, p.y - 70, 60, 70)
	return default_strike(p, spec)
