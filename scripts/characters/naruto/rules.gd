extends "res://scripts/characters/base_rules.gd"

static func configure(data: Dictionary) -> void:
	data[1].reach=68
	data[2].reach=74
	data[3].reach=74
	data[1].end=16
	data[2].end=24
	data[3].end=24
	data[1].link_start=17
	data[1].link_end=18
	data[2].link_start=25
	data[2].link_end=26
	data[1].armor=true
	data[2].armor=true
	data[3].armor=true
	data[8]={start=7,active=24,end=35,damage=8,stun=12,push=10,reach=392,link=0,pause=2}
	data[5]={start=13,active=25,end=40,damage=32,knockdown=true,stun=26,push=64,reach=640,link=0,pause=7,cinematic=true}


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
