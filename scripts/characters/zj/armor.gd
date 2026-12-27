extends RefCounted
## Read-only ZJ costume. The contact atlas and the piston calculation live in
## ContactPixels. Ordinary gameplay, intros, trophies and the lobby sample here.
const FILE:="res://assets/characters/zj/chassis.png"
const VOLTS:="res://assets/characters/zj/volts.png"
const RECT:=Rect2(-32,-61,64,64)
const RUN:=[4,5,6,10,11,16,17,18,7,19]
const IDLE:=[0,0,1,1,2,2,3,3,2,0]
const CUFFS:=[Vector2(12,-32),Vector2(14,-43),Vector2(12,-33),
		Vector2(10,-36),Vector2(10,-31),Vector2(10,-28),Vector2(7,-29)]
const FIRING:=[24,25,26,27,42,43,23]
const CHAMBER:=[0,20,21,22,41,40,14]
const READY:=[0,24,23,26,42,43,27]
# Negative frame keys select the separate impact strip, keeping piston IDs
# and ContactPixels independent from the read-only armor presentation.
const COLLAPSE:="res://assets/characters/zj/collapse.png"
const CRUMPLE:=[0,0,1,1,2,2,3,3,4,4,5,6,7,8,9,10,11,12,13,13,14,15,15,16,16,17,17,17,17,17]
static var _collapse:Texture2D
static var _sheet:Texture2D
static var _volts:Texture2D

static func volts()->Texture2D:
	if not _volts:_volts=load(VOLTS) as Texture2D
	return _volts

static func sheet(frame:int=0)->Texture2D:
	if frame<0:
		if not _collapse:_collapse=load(COLLAPSE) as Texture2D
		return _collapse
	if not _sheet:_sheet=load(FILE) as Texture2D
	return _sheet

static func cell(frame:int)->Rect2:
	if frame<0:frame=-1-frame
	return Rect2(frame%8*128,frame/8*128,128,128)

static func standby(tick:int)->int:
	return IDLE[(tick/8)%IDLE.size()]

static func salute(tick:int)->int:
	if tick<26:return 39
	if tick<40:return 32
	if tick<60:return 33
	if tick<90:return 34
	if tick<103:return 33
	if tick<164:return 35
	if tick<184:return 33
	return 32

static func pose(p,tick:int,victory:bool,tip:Vector2)->int:
	if victory:return salute(tick)
	match p.state:
		p.State.DASH:
			return 36 if p.dash==6 else 37 if p.dash>=2 else 38
		p.State.GUARD:return 12
		p.State.BLOCK:return 13 if p.lock>=3 else 12
		p.State.STUN:
			if p.fallen:
				if not p.grounded:return _tumble(p.vy)
				# Feet lose support, then the rear hand and hip catch the shell.
				return -1-clampi(10-p.lock,0,9)
			return 28 if p.lock>3 or p.ko_held else 21
		p.State.KO:
			if not p.grounded:return _tumble(p.vy)
			return -1-CRUMPLE[clampi(p.KO_FALL_FRAMES-p.lock,0,CRUMPLE.size()-1)]
		p.State.DOWN:
			# Live knockdowns spend their first ticks on the backplate and rebound.
			if p.health>0:return -1-clampi(10+18-p.lock,10,17)
			return -1-17
		p.State.RISE:
			return -1-(24+clampi(10-p.lock,0,7)) if p.lock>2 else 39
		p.State.ATTACK:return attack(p,tip)
	if not p.grounded:return 14 if p.vy< -6 else 25 if p.vy<0 else 15
	if p.moving:return RUN[(tick/3)%RUN.size()]
	return standby(tick)

static func _tumble(vy:int)->int:
	# Neither an airborne stun nor a lethal launch can show a grounded pose.
	return -1-(18+clampi((vy+13)/5,0,5))

static func attack(p,tip:Vector2)->int:
	var move:int=p.move
	if move<1 or move>6:return 23
	var spec:Dictionary=p.moves[move]
	var wait:int=spec.start-p.age
	var after:int=p.age-spec.start-spec.active
	if wait>1:
		if move==5 and wait<=6:return 23
		if move==3 and wait>4:return 36
		return CHAMBER[move]
	if after<=8:
		var key:int=READY[move]
		if move==5 and after<0 and wait>=-2:key=42
		# During retraction, put back the drawn fist as soon as the wrist
		# would otherwise double back over its own forearm.
		if tip.x>=20.:return 48+FIRING.find(key)
		if after<=6:return key
	if not p.grounded:return 15
	if move==3 and after<12:return 22
	if move in [4,5] and after<14:return 23
	return 39 if spec.end-p.age>=2 else 0

static func cuff(frame:int)->Vector2:
	return CUFFS[frame-48]

static func ankle(frame:int)->Vector2:
	return Vector2(12,-19) if frame==50 else Vector2(6,-17)
