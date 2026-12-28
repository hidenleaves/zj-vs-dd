extends "res://scripts/characters/xuanling/motion.gd"
const BOX=preload("res://assets/characters/boxer/Boxer_native.tres")
const INDEX=[&"idle",&"attack_1",&"attack_2",&"attack_3",&"cast",&"ultimate",&"air_kick",&"ultimate",&"idle",&"attack_3"]
const FLOW := ["res://assets/characters/boxer/hd/flow.png", "res://assets/characters/boxer/left/hd/flow.png"]
const CELL := Vector2(160, 128)
const BRACE := [12, 13, 13, 14, 15, 15]
const BREATHE := [16, 17, 18, 19, 18, 17]
const CHARGE := 20
const RETRACT := 28
const PIVOT_KICK := 30
const FLYING_KICK := 32
const FLIP := 48
var _battle_frames: SpriteFrames
var _flow: Array[Texture2D] = [null, null]
var _move := 0
var _stride_tick := 0
var _block_tick := -1
var _came_from: StringName
var _tumble := -1
var _kick_touch := -1

const BoxerHD=preload("res://scripts/presentation/boxer_hd.gd")
func advance(p:Fighter)->void:
	_advance_native(p)
	if Engine.has_meta(&"hd_action_sheets") and (_move!=1 or p.age<=1) and has_meta(&"_checked_jab"):
		remove_meta(&"_checked_jab")
	BoxerHD.track(self)

func _advance_native(p:Fighter)->void:
	facing=p.visual_facing
	# Visual follow-through only. Keep the native hurt animation for contact.
	if p.state==State.STUN and p.fallen:
		_tumble=mini(3,_tumble+1) if not p.grounded else maxi(_tumble,2)
	elif p.state==State.DOWN and _tumble>=0:
		_tumble=mini(9,3+maxi(0,18-p.lock)/2)
	else:
		_tumble=-1
	var key:StringName=&"idle"
	match p.state:
		State.ATTACK: key=INDEX[p.move]
		State.STUN: key=&"hurt"
		State.GUARD,State.BLOCK: key=&"guard"
		State.DASH: key=&"dash"
		State.DOWN,State.KO: key=&"down"
		State.RISE: key=&"rise"
		_:
			if not p.grounded: key=&"jump_rise" if p.vy<0 else &"jump_fall"
			elif p.moving: key=&"run"
	if key != clip or time == -1:
		_came_from = clip
	_stride_tick = (_stride_tick + 1) % 24 if key == &"run" and clip == key else 0
	_move = p.move if p.state == State.ATTACK else 0
	if _move!=6 or not p.grounded:
		_kick_touch=-1
	elif _kick_touch<0 or p.age==1:
		_kick_touch=p.age
	_block_tick = _block_tick + 1 if p.state == State.BLOCK else -1
	time=p.age-1 if p.state==State.ATTACK else _next(key)
	clip=key
	animation=StringName(String(key)+("_left" if facing<0 else ""))
	if p.state==State.ATTACK and p.move in [4,5,9]:
		if p.move==4:
			animation=&"attack_3" if facing>0 else &"attack_3_left"
			frame=clampi(6+maxi(0,p.age-15)/2,6,13)
		elif p.move==9: frame=clampi(5+p.age/3,5,13)
		else:
			animation=&"cast" if facing>0 else &"cast_left"
			frame=mini(8,p.age/3) if p.age<61 else mini(18,11+(p.age-61)/3)
		return
	if p.state==State.ATTACK and p.move in [1,2,3,7]:
		var delta:=p.age-int(p.moves[p.move].start)
		var peak:int=[0,3,5,7,0,0,0,4][p.move]
		if delta<0: frame=maxi(0,peak+delta)
		elif p.move==7:
			frame=mini(24,4+delta)
		else: frame=mini(BOX.get_frame_count(animation)-1,peak+maxi(0,delta-2)/2)
		return
	var t:=time
	for j in BOX.get_frame_count(animation):
		frame=j
		t-=int(BOX.get_frame_duration(animation,j))
		if t<0: return
	if BOX.get_animation_loop(animation): time=-1

func texture()->Texture2D:
	return BOX.get_frame_texture(animation,frame)

# Limit just the extra reach of the drawing. The contact sampler still uses pose_x().
static func battle_x(p: Fighter) -> int:
	var x := pose_x(p)
	if p.state != State.ATTACK or p.move not in [1, 2, 3, 4, 6, 7, 9]:
		return x
	var root := display_x(p.x, p.right_wall)
	var distance := (display_x(p.aim_x, p.right_wall) - root) * p.face
	var clearance := 31 if p.move == 2 else 35
	var step := (x - root) * p.face
	# The next attack begins at age 1, while the previous lunge is still extended.
	if p.move in [2, 3, 7]:
		var carry := clampi(distance - (31 if p.move == 3 else 35), 0, 16)
		step = roundi(lerpf(carry, step, smoothstep(1, 4, p.age)))
	step = mini(step, maxi(0, distance - clearance))
	# Don't chase the enemy as the last strike knocks them away.
	if p.move == 7 and p.age > 20:
		step = mini(step, roundi(6 * (1.0 - smoothstep(20, 25, p.age))))
	elif p.move == 9:
		step = mini(step, roundi(5 * (1.0 - smoothstep(5, 13, p.age))))
	elif p.move == 4:
		step = roundi(step * smoothstep(1, 5, p.age) * (1.0 - smoothstep(15, 22, p.age)))
	return root + p.face * step

# Supplemental cels are sampled by the renderer only, never by texture().
func _inbetween(index: int) -> Texture2D:
	var side := int(facing < 0)
	if _flow[side] == null:
		_flow[side] = load(FLOW[side])
	custom_texture.atlas = _flow[side]
	custom_texture.region = Rect2(Vector2(index % 8, index / 8) * CELL, CELL)
	return custom_texture

func _art(key: StringName, index: int) -> Texture2D:
	return _battle_frames.get_frame_texture(StringName(String(key) + "_left") if facing < 0 else key, index)

func battle_texture() -> Texture2D:
	if _battle_frames == null:
		_battle_frames = load("res://assets/characters/boxer/Boxer_hd.tres")
	if _tumble>=0:
		return _art(&"down",_tumble)
	if clip == &"run":
		return _inbetween(_stride_tick / 2) if _stride_tick % 2 else _art(&"run", _stride_tick / 2)
	if clip == &"guard":
		if _block_tick >= 0 and _block_tick < BRACE.size():
			return _inbetween(BRACE[_block_tick])
		if time >= 10:
			return _inbetween(BREATHE[((time - 10) / 6) % BREATHE.size()])
	if clip == &"idle" and time >= 0 and time < 5:
		if _came_from == &"guard":
			return _art(&"guard", 4 - time)
		if _came_from == &"jump_fall":
			return _art(&"land", time / 2)
	match _move:
		1:
			if time >= 5:
				return _art(&"attack_1", mini(7, 4 + (time - 5) / 3))
		2:
			if time >= 0 and time < 2:
				return _inbetween(RETRACT + time)
			if time >= 6:
				return _art(&"attack_2", mini(9, 6 + (time - 6) / 3))
		3:
			if time >= 0 and time < 2:
				return _inbetween(PIVOT_KICK + time)
			if time >= 6:
				return _art(&"attack_3", mini(13, 8 + (time - 5) / 3))
		4:
			if time < 16:
				return _inbetween(FLYING_KICK + maxi(0, time))
			return _art(&"attack_3", mini(13, 11 + (time - 16) / 3))
		5:
			if time >= 24 and time < 56:
				return _inbetween(CHARGE + (time - 24) / 4)
			if time >= 56 and time < 60:
				return _art(&"cast", 9 + (time - 56) / 2)
			if time >= 60:
				return _art(&"cast", mini(18, 11 + (time - 60) / 4))
		6:
			# The strike can land at different ages depending on the jump.
			# Keep the airborne mask clock and only plant the visible foot.
			if _kick_touch>=0:
				if time<11:
					return _art(&"attack_3", [3,3,4,4,5,6,7,8,8,9,10][time])
				var contact_age:=time+1-maxi(12,_kick_touch)
				if contact_age==0:
					return _art(&"air_kick",9)
				return _art(&"land",mini(2,(contact_age-1)/3))
			if frame==9:
				return _art(&"air_kick",8)
		7:
			if time >= 20:
				return _art(&"ultimate", mini(24, 21 + (time - 20) / 3))
		9:
			if time < 16:
				return _inbetween(FLIP + maxi(0, time))
			if time < 23:
				return _art(&"jump_fall", 4 + (time - 16) / 3)
			return _art(&"land", mini(2, (time - 23) / 2))
	return _battle_frames.get_frame_texture(animation, frame)
