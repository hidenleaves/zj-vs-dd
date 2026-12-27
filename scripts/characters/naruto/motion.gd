extends "res://scripts/characters/xuanling/motion.gd"
const ART=[preload("res://assets/characters/naruto/right.png"),preload("res://assets/characters/naruto/left.png")]
const MOTION = [
	preload("res://assets/characters/naruto/motion.png"),
	preload("res://assets/characters/naruto/motion_left.png")
]
const COMBO = [
	preload("res://assets/characters/naruto/combo.png"),
	preload("res://assets/characters/naruto/combo_left.png")
]
const BASIC_ATTACK_START = [0,9,30]
const BASIC_ATTACK_SOURCE_FRAMES = [9,21,11]
const IDLE_TICKS = [6,5,5,4,4,4,5,6,7,5,4,4,4,4,5,6]
var elapsed := 0

func _idle_frame() -> int:
	var cursor := elapsed % 78
	for i in IDLE_TICKS.size():
		if cursor < IDLE_TICKS[i]:
			return i
		cursor -= IDLE_TICKS[i]
	return 0

func _skill_frame(p: Fighter) -> int:
	var spec: Dictionary = p.moves[p.move]
	var t: int = p.age - spec.start
	if p.move == 4:
		if t < 0: return 41 + clampi(p.age - 1, 0, 8)
		if t < spec.active: return 50 + t
		return 55 + clampi(t - spec.active, 0, 6) if t < 13 else 64 + clampi((t - 13) / 2, 0, 7)
	if t < 0: return 84 + clampi(p.age - 1, 0, 11)
	if t < 6: return 96
	if t < 11: return 97
	return 98

func _ranged_frame(p: Fighter) -> int:
	var spec: Dictionary = p.moves[p.move]
	if p.age < spec.start:
		return 3 if p.age < 3 else 5
	if p.age < spec.start + 5:
		return 5
	return 0

func _basic_attack_frame(p: Fighter) -> int:
	var index := clampi(p.move-1,0,2)
	var total := int(p.moves[p.move].end)
	var source_frames := int(BASIC_ATTACK_SOURCE_FRAMES[index])
	var progress := clampi(p.age-1,0,total-1)
	var source_index := roundi(float(progress)*(source_frames-1)/maxf(total-1,1))
	return BASIC_ATTACK_START[index]+source_index

# The collision sample keeps using frame 78. Reuse existing hit, fall and
# floor drawings on the display only. The KO clock can be slowed by finishers.
const KO_DRAW := [72,73,74,77,76,78]
const KO_TICKS := [0,2,4,6,8,9]
var ko_cel := -1
var _ko_sheet := AtlasTexture.new()

func battle_texture(p:Fighter)->Texture2D:
	if p.state!=State.KO or ko_cel<0:return texture()
	_ko_sheet.atlas=MOTION[int(facing<0)]
	_ko_sheet.region=Rect2(ko_cel%8*240,ko_cel/8*112,240,112)
	_ko_sheet.filter_clip=true
	return _ko_sheet

var previous_lock := 0

func advance(p: Fighter) -> void:
	facing = p.visual_facing
	ko_cel=-1
	if p.state==State.KO:
		if not p.grounded:
			ko_cel=76 if p.vy<0 else 77
		else:
			var beat:=maxi(0,p.KO_FALL_FRAMES-p.lock)
			for n in KO_TICKS.size():
				if beat<KO_TICKS[n]:break
				ko_cel=KO_DRAW[n]
	var next := &"pose"
	if p.state in [State.GUARD, State.BLOCK]:
		next = &"guard"
	elif p.state == State.STUN:
		next = &"hurt"
		if p.lock >= previous_lock:
			elapsed = -1
	elif p.state in [State.DOWN, State.KO]:
		next = &"down"
	elif p.state == State.RISE:
		next = &"rise"
	previous_lock = p.lock
	if p.state == State.FREE and p.grounded:
		next = &"run" if p.moving else &"idle"
	elif p.state == State.DASH:
		next = &"run"
	elif p.state == State.ATTACK and p.move in [4,5]:
		next = &"skill"
	elif p.state == State.ATTACK and p.move == 8:
		next = &"ranged"
	elif p.state == State.ATTACK and p.move in [1,2,3]:
		next = &"basic_attack"
	elif p.state == State.ATTACK and p.move == 6:
		var attack_spec: Dictionary = p.moves[p.move]
		if p.age >= int(attack_spec.start)+int(attack_spec.active)+2:
			next = &"recovery"
	elapsed = elapsed + 1 if animation == next else 0
	animation = next
	time = p.age if p.state == State.ATTACK else elapsed
	match animation:
		&"guard": frame = 83
		&"hurt":
			if not p.grounded:
				frame = 76 if p.vy < 0 else 77
			elif p.fallen and p.lock <= 3:
				frame = 77
			else:
				frame = 75 if p.lock <= 3 else 72 + mini(2, elapsed / 2)
		&"down": frame = 78
		&"rise": frame = 79 + clampi(5 - p.lock, 0, 3)
		&"idle": frame = _idle_frame()
		&"run": frame = 16 + (elapsed / 2) % 16
		&"skill": frame = _skill_frame(p)
		&"ranged": frame = _ranged_frame(p)
		&"basic_attack": frame = _basic_attack_frame(p)
		&"recovery": frame = 0
		_:
			frame = 3
			if p.state == State.ATTACK:
				var d := p.age - int(p.moves[p.move].start)
				if d >= 0: frame = 11 if d > 8 else [0,5,6,7,8,9,4][p.move]
			elif p.state == State.FREE and p.vy < 0:
				frame = 4
	using_sheet = animation not in [&"pose",&"ranged"]
	if animation == &"basic_attack":
		custom_texture.atlas = COMBO[int(facing < 0)]
		custom_texture.region = Rect2(frame%8*240,frame/8*128,240,128)
	else:
		custom_texture.atlas = (MOTION if using_sheet else ART)[int(facing < 0)]
		custom_texture.region = Rect2(frame%8*240,frame/8*112,240,112) if using_sheet else Rect2(frame%4*80,frame/4*64,80,64)
	custom_texture.filter_clip = true

func texture() -> Texture2D:
	return custom_texture
