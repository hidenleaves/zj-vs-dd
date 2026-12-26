extends "res://scripts/characters/base_rules.gd"

const HIT_COUNT := 8
const GAP := 14
const DROP_X := 40
const SLAM_T := (HIT_COUNT - 1) * GAP
const SKILL_HIT := 20
const LAUNCH_WINDOW := 4
const ULT_END := 127
const CONTACT_STOPS := [4, 5, 2, 2, 2, 3, 4, 8]
const SKILL_FALL := [2, 3, 5, 10, 16, 24, 34]
const SPIN_OFFSETS := [0, -5, 5, -4, 4, 0, 0]
const SLAM_HEIGHTS := [90, 95, 99, 102, 104, 105, 106, 106, 105, 103, 98, 90, 76, 48, 6]
const SLAM_CLEARANCE := [0, 5, 11, 18, 26, 34, 41, 47, 52, 56, 58, 46, 32, 24, 24]

static func combo_time(p) -> int:
	if not p.confirmed or p.hits == 0:
		return p.age - p.moves[5].start
	return p.age - p.last_hit + (p.hits - 1) * GAP

static func configure(data:Dictionary)->void:
	data[1].reach=62
	data[2].reach=65
	data[3]={start=6,active=4,end=23,damage=5,stun=17,push=3,reach=68,link=7,pause=4}
	data[7]={start=7,active=4,end=30,damage=8,stun=21,push=40,reach=72,link=0,pause=5}
	data[4]={start=SKILL_HIT,active=6,end=41,damage=17,stun=23,push=48,reach=58,knockdown=true,link=0,pause=7}
	data[5]={start=13,active=SLAM_T+LAUNCH_WINDOW,end=ULT_END,damage=4,hits=HIT_COUNT,interval=GAP,stun=22,push=56,reach=75,knockdown=true,link=0,pause=4,cinematic=true}
	data[8]={start=14,active=6,end=38,damage=12,stun=19,push=32,reach=124,link=0,pause=5,cooldown=78}

static func on_begin(p,id:int,_connected:bool)->void:
	p.spear_counter=id==8 and p.command==p.GUARD_RANGED

static func on_attack(p,spec:Dictionary)->void:
	if p.move==8 and p.spear_counter:
		if p.age<=6:p.x=clampi(p.x-6*p.face,32,p.right_wall)
		elif p.age in [11,12,13,14]:p.x=clampi(p.x+10*p.face,32,p.right_wall)
	elif p.move==7 and p.age in [5,6,7]:
		p.x=clampi(p.x+4*p.face,32,p.right_wall)
	elif p.move==4:
		if p.age==3:
			p.grounded=false
			p.vy=-12
		if p.age == SKILL_HIT - 7:
			# Lock the lane once. A moving opponent can still leave it.
			p.face = 1 if p.aim_x >= p.x else -1
			p.x = clampi(p.aim_x - p.face * DROP_X, 32, p.right_wall)
			p.y = p.aim_y - 124
			p.vy = 0
			p.grounded=false
		elif p.age > SKILL_HIT - 7 and p.age <= SKILL_HIT:
			# Pass through overhead one-way decks, then sweep the last
			# 30 pixels with normal floor collision on the impact lane.
			p.y += SKILL_FALL[p.age - SKILL_HIT + 6]
			p.grounded = false
			p.vy = 0
		elif p.age == SKILL_HIT + 1 and not p.grounded:
			p.vy = 30
	elif p.move == 5 and p.age == spec.start + LAUNCH_WINDOW + 1 and not p.confirmed:
		p.age = ULT_END - 10


static func combo_hit(p, spec: Dictionary) -> Dictionary:
	var hit := spec.duplicate()
	hit.pause = CONTACT_STOPS[p.hits - 1]
	# Preserve the former four-hit reward of 20 meter for the defender.
	hit.victim_meter = 2 if p.hits % 2 else 3
	if p.hits < HIT_COUNT:
		hit.push = 0
		hit.knockdown = false
	return hit


# Each crest follows a hit. Apply only the difference to the previous
# tick's captured position so a passing roof cannot rebase the whole move.
static func _lift(t: int) -> int:
	if t < GAP:
		return mini(90, t * 10)
	if t <= SLAM_T - GAP:
		var beat := t % GAP
		return 90 + mini(beat, GAP - beat)
	return SLAM_HEIGHTS[t - SLAM_T + GAP]


static func choreograph(p, b) -> void:
	if p.move != 5 or not p.confirmed or p.hits >= HIT_COUNT:
		return
	if b.state != b.State.STUN:
		# Unbroken armor releases the capture. Lethal hits stay in STUN until recovery.
		p.confirmed = false
		p.age = ULT_END - 10
		return
	var t := combo_time(p)
	if t < 1 or t > SLAM_T:
		return
	b.juggled = false
	b.fallen = false
	b.grounded = false
	b.y = p.aim_y + _lift(t - 1) - _lift(t)
	b.vy = 20 if t == SLAM_T else 0
	if t < 5:
		return
	p.grounded = false
	p.vy = 22 if t == SLAM_T else 0
	var distance := DROP_X
	if t < 10:
		# Load the rear leg, then cut back across the gap in four frames.
		distance = mini(112, absi(p.x - b.x) + 14)
		p.y = mini(p.y, b.y + (10 - t) * 14)
	elif t < GAP:
		distance += (GAP - t) * 18
		p.y = b.y
	elif t <= SLAM_T - GAP:
		var beat := t % GAP
		distance += mini(beat, GAP - beat)
		var i := t / GAP - 1
		var offset: int = SPIN_OFFSETS[i]
		p.y = b.y + offset + (SPIN_OFFSETS[i+1] - offset) * beat / GAP
	else:
		# Pivot over the target, align the shaft, then descend along a
		# single vertical line. The next tick uses normal floor collision.
		p.y = b.y - SLAM_CLEARANCE[t - SLAM_T + GAP]
	p.x = clampi(b.x - p.face * distance, 32, p.right_wall)

static func strike(p,spec:Dictionary)->Rect2i:
	if p.move==5:
		if p.hits == 0 and p.age >= spec.start + LAUNCH_WINDOW:
			return Rect2i()
		if p.hits > 0:
			if not p.confirmed or p.age - p.last_hit not in [0, GAP]:
				return Rect2i()
			if p.hits == 1 and p.age == p.last_hit:
				return default_strike(p, spec)
			return Rect2i(p.x + p.face * DROP_X - 18, p.y - 43, 36, 67)
	if p.move==4:return Rect2i(p.x-15,p.y-38,73,65) if p.face>0 else Rect2i(p.x-58,p.y-38,73,65)
	if p.move==8 and p.spear_counter:return Rect2i(p.x if p.face>0 else p.x-72,p.y-45,72,36)
	return default_strike(p,spec)
