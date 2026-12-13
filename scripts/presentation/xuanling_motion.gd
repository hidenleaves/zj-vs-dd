extends RefCounted
## A pose sampler for the optional ZJ appearance. All time comes from the duel.
## No input, hit tests, resource consumption, movement or signals back to gameplay.
const Fighter = preload("res://scripts/combat/fighter.gd")
const State = Fighter.State
const FRAMES: SpriteFrames = preload("res://assets/characters/xuanling/XuanlingNative.tres")
const MOVES := [&"idle", &"attack_1", &"attack_2", &"attack_3", &"cast", &"ultimate", &"air_kick"]
const PIVOT := Vector2(40,58)
const Y_GROUND := 280
var clip: StringName = &""
var animation: StringName = &"idle"
var frame := 0
var time := 0
var facing := 1
var _was_airborne := false
var _last_lock := 0
var _last_x := 0
var _landing := 0
var _running_back := false

# Prefix sums are short (25 cells maximum). Cache both the timing and the selected cell.
static var _frames_at_tick: Dictionary = {}

static func _lookup(key: StringName) -> PackedInt32Array:
	if not _frames_at_tick.has(key):
		var ids := PackedInt32Array()
		for i in FRAMES.get_frame_count(key):
			for j in int(FRAMES.get_frame_duration(key,i)):
				ids.append(i)
		_frames_at_tick[key] = ids
	return _frames_at_tick[key]

func _pose(key: StringName, at: int, loop: bool = false) -> void:
	clip = key
	animation = key if facing > 0 else StringName(String(key) + "_left")
	var ids := _lookup(key)
	time = posmod(at,ids.size()) if loop else clampi(at,0,ids.size()-1)
	frame = ids[time]

func _next(key: StringName) -> int:
	return time + 1 if clip == key else 0

func _free(p: Fighter,dx: int) -> void:
	if p.y < 0:
		_landing = 0
		# The first visible ascent follows the jump impulse. Switch at the actual apex.
		if p.vy <= 0:
			_pose(&"jump_rise", p.vy+13)
		else:
			_pose(&"jump_fall", p.vy-1)
	elif p.moving:
		_landing = 0
		if dx != 0:
			_running_back = dx * p.face < 0
		var stride := (-1 if _running_back else 1) if dx else 0
		_pose(&"run",time+stride if clip==&"run" else 0,true)
	elif _landing > 0:
		_pose(&"land", 6-_landing)
		_landing -= 1
	else:
		_pose(&"idle",_next(&"idle"),true)

func advance(p: Fighter) -> void:
	facing = p.face
	var dx := p.x-_last_x
	_last_x = p.x
	if p.y == 0 and _was_airborne:
		_landing = 6
	_was_airborne = p.y < 0
	if p.state != State.FREE and not (p.state == State.ATTACK and p.move == 6):
		_landing = 0
	match p.state:
		State.ATTACK:
			if p.move == 6 and p.y == 0 and p.age >= p.moves[6].start + p.moves[6].active:
				_pose(&"land",6-_landing)
				_landing = maxi(0,_landing-1)
			else:
				_pose(MOVES[p.move],p.age-1)
		State.DASH:
			facing = p.direction
			_pose(&"dash",6-p.dash)
		State.GUARD:
			_pose(&"guard",_next(&"guard"))
		State.BLOCK:
			_pose(&"guard",13)
		State.STUN:
			_pose(&"hurt",0 if p.lock > _last_lock else _next(&"hurt"))
		State.DOWN:
			_pose(&"down",roundi((18-p.lock)*23.0/17.0))
		State.RISE:
			_pose(&"rise",10-p.lock)
		State.KO:
			_pose(&"down",23)
		_:
			_free(p,dx)
	_last_lock = p.lock

func texture() -> Texture2D:
	return FRAMES.get_frame_texture(animation,frame)

static func display_x(x: int) -> int:
	# Reserve a 2-pixel camera-shake margin. This offset is purely visual.
	return clampi(x,41,599)
