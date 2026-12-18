extends RefCounted

# Frames are one-based. A zero link ends a chain.
const TABLE := {
	1: {start=4, active=3, end=18, damage=6, stun=14, push=3, reach=49, link=2, pause=3},
	2: {start=5, active=3, end=21, damage=8, stun=16, push=4, reach=57, link=3, pause=4},
	3: {start=7, active=4, end=31, damage=12, stun=20, push=36, reach=66, link=0, pause=6},
	4: {start=10, active=5, end=39, damage=18, stun=23, push=50, reach=99, link=0, pause=7},
	5: {start=13, active=6, end=47, damage=16, hits=2, interval=3, knockdown=true, stun=26, push=64, reach=124, link=0, pause=9, cinematic=true},
	6: {start=4, active=6, end=22, damage=9, stun=13, push=20, reach=55, link=0, pause=4}
}

static func default_strike(p, spec: Dictionary) -> Rect2i:
	return Rect2i(p.x if p.face > 0 else p.x-spec.reach, p.y-49, spec.reach, 64 if p.move == 6 else 37)


static func configure(_data: Dictionary) -> void:
	pass


static func on_begin(_p, _id: int, _connected: bool) -> void:
	pass


static func on_attack(_p, _spec: Dictionary) -> void:
	pass
