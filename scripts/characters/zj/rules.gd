extends "res://scripts/characters/base_rules.gd"

static func configure(data: Dictionary) -> void:
	data[1].reach = 59
	data[2].reach = 66
	data[4].start = 7
	data[4].reach = 114
	data[4].end = 32


# A short servo step commits before the piston extends. Braking on contact
# keeps the pilot close enough to pressure without crossing the target.
static func on_attack(p, spec: Dictionary) -> void:
	if p.move == 4 and p.age < spec.start:
		p.x = clampi(p.x + p.face * clampi((p.aim_x-p.x)*p.face-56, 0, 6), 32, p.right_wall)


static func strike(p, spec: Dictionary) -> Rect2i:
	return default_strike(p, spec)
