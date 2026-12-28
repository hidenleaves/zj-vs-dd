extends RefCounted
## A pose sampler for the Xuanling fighter. All time comes from the duel.
## No input, hit tests, resource consumption, movement or signals back to gameplay.
const FoxHD = preload("res://scripts/presentation/fox_hd.gd")
const Fighter = preload("res://scripts/combat/fighter.gd")
const State = Fighter.State
const FRAMES: SpriteFrames = preload("res://assets/characters/xuanling/XuanlingNative.tres")
const MOVES := [&"idle", &"attack_1", &"attack_2", &"attack_3", &"cast", &"ultimate", &"air_kick"]
const CHAIN := {1:&"straight",2:&"upper",3:&"seal",4:&"seal",5:&"ultimate",7:&"chase",8:&"beam"}
const SHEETS := {
	&"chase_body": [preload("res://assets/characters/xuanling/combo/chase_body.png"),preload("res://assets/characters/xuanling/combo/chase_body_left.png")],
	&"straight": [preload("res://assets/characters/xuanling/combo/straight.png"),preload("res://assets/characters/xuanling/combo/straight_left.png")],
	&"upper": [preload("res://assets/characters/xuanling/combo/upper.png"),preload("res://assets/characters/xuanling/combo/upper_left.png")],
	&"seal": [preload("res://assets/characters/xuanling/combo/seal.png"),preload("res://assets/characters/xuanling/combo/seal_left.png")],
	&"chase": [preload("res://assets/characters/xuanling/combo/chase.png"),preload("res://assets/characters/xuanling/combo/chase_left.png")],
	&"beam": [preload("res://assets/characters/xuanling/combo/beam.png"),preload("res://assets/characters/xuanling/combo/beam_left.png")],
	&"fox": [preload("res://assets/characters/xuanling/combo/fox.png"),preload("res://assets/characters/xuanling/combo/fox_left.png")],
}
var using_sheet:=false
var custom_texture := AtlasTexture.new()
const PIVOT := Vector2(40,58)
const Y_GROUND := 280
var clip: StringName = &""
var animation: StringName = &"idle"
var frame := 0
var time := 0
var facing := 1
var _was_airborne := false
var _last_lock := 0
var _landing := 0
# Down art has ten poses. Contact still samples clip/frame via texture().
var down_visual:=-1
var _in_fall:=false
var _brace:=-1
const FALL_CONTACT:=[4,5,6,7,6,7,7,8,8,8,8,9]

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

func _free(p: Fighter) -> void:
	if not p.grounded:
		_landing = 0
		# The first visible ascent follows the jump impulse. Switch at the actual apex.
		if p.vy <= 0:
			_pose(&"jump_rise", p.vy+13)
		else:
			_pose(&"jump_fall", p.vy-1)
	elif p.moving:
		_landing = 0
		_pose(&"run",time+1 if clip==&"run" else 0,true)
	elif _landing > 0:
		_pose(&"land", 6-_landing)
		_landing -= 1
	else:
		_pose(&"idle",_next(&"idle"),true)

func advance(p: Fighter) -> void:
	using_sheet=false
	down_visual=_down_sample(p)
	facing = p.visual_facing
	if p.grounded and _was_airborne:
		_landing = 6
	_was_airborne = not p.grounded
	if p.state != State.FREE and not (p.state == State.ATTACK and p.move == 6):
		_landing = 0
	match p.state:
		State.ATTACK:
			if p.spirit and (CHAIN.has(p.move) or p.move==4):
				clip = &"seal" if p.move==4 else CHAIN[p.move]
				animation = clip if facing>0 else StringName(String(clip)+"_left")
				time = p.age-1
				var peak := int(p.moves[p.move].start)-1
				var key := 5 if p.move==2 else 4
				if p.move==7 and p.grounded and p.age>=18:
					_pose(&"land",p.age-18)
				else:
					frame = roundi(float(time)*key/peak) if time<peak else key+roundi(float(time-peak)*(14-key)/(p.moves[p.move].end-1-peak))
					frame = clampi(frame,0,14)
					var layer: StringName = &"chase_body" if clip==&"chase" and p.age<=12 else clip
					if p.move==5:
						layer=&"seal"
						frame=mini(6,time/2) if time<13 else (6+int(time/5)%3 if p.age<88 else mini(14,8+(p.age-88)/2))
					using_sheet=true
					custom_texture.atlas = SHEETS[layer][int(facing<0)]
					custom_texture.region = Rect2(frame%5*80,frame/5*64,80,64)
					custom_texture.filter_clip = true
			elif p.move == 6 and p.grounded and p.age >= p.moves[6].start + p.moves[6].active:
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
			_free(p)
	_last_lock = p.lock
	if p.spirit: FoxHD.track(self)

func _down_sample(p:Fighter)->int:
	var falling:=p.state in [State.KO,State.DOWN] or (p.state==State.STUN and p.fallen)
	if not falling:
		_in_fall=false
		_brace=-1
		return -1
	if not p.grounded:
		_in_fall=true
		_brace=-1
		return 1 if p.vy < -8 else (2 if p.vy<2 else 3)
	if p.state==State.DOWN and p.health==0:return 9
	if _in_fall:
		_brace=mini(_brace+1,FALL_CONTACT.size()-1)
		return FALL_CONTACT[_brace]
	if p.state==State.KO:
		var phase:=clampi(Fighter.KO_FALL_FRAMES-p.lock,0,29)
		return _lookup(&"down")[roundi(phase*23.0/29.0)]
	return -1

func down_texture(hd:SpriteFrames=null)->Texture2D:
	var key:=&"down" if facing>0 else &"down_left"
	if hd and hd.has_animation(key) and hd.get_frame_count(key)>down_visual:
		var cel:=hd.get_frame_texture(key,down_visual)
		if cel and cel.get_size()==Vector2(320,256):return cel
	return FRAMES.get_frame_texture(key,down_visual)

func texture() -> Texture2D:
	if using_sheet:
		return custom_texture
	return FRAMES.get_frame_texture(animation,frame)

static func pose_x(p:Fighter) -> int:
	var origin:=display_x(p.x,p.right_wall)
	if p.kind==2 and p.state==State.ATTACK and p.move != 5:
		return origin+p.face*roundi(20*smoothstep(1,p.moves[p.move].start,p.age)*(1-smoothstep(p.moves[p.move].start+3,p.moves[p.move].end,p.age)))
	if p.kind==1 and p.state==State.ATTACK and p.move in [4,9]: return origin+p.face*13
	if p.kind==1 and p.state==State.ATTACK and p.move in [1,2,3,6,7]:
		var m:Dictionary=p.moves[p.move]
		var amount:=minf(31 if p.move==6 else 20,maxf(0,(p.aim_x-p.x)*p.face-(35 if p.move in [1,3] else 26 if p.move==7 else 22)))
		return origin+p.face*roundi(amount*smoothstep(1,m.start,p.age)*(1-smoothstep(m.start+m.active,m.start+m.active+6,p.age)))
	if p.state!=State.ATTACK or not p.spirit or p.move not in [1,2,7]: return origin
	var spec:Dictionary=p.moves[p.move]
	var wind:=clampf((p.age-1.0)/(spec.start-1),0,1)
	var recovery:=clampf((p.age-spec.start-spec.active+1.0)/6.0,0,1)
	var reach:=16 if p.move==1 else (32 if p.move==2 else 11)
	var limit:=maxi(0,(p.aim_x-p.x)*p.face-(30 if p.move==1 else 24))
	var start:=mini(16,maxi(0,limit-6)) if p.move==2 else 0
	var shift:=lerpf(start,mini(reach,limit),smoothstep(0,1,wind))
	return display_x(p.x+p.face*roundi(shift*(1-smoothstep(0,1,recovery))),p.right_wall)

static func display_x(x: int, wall:=608) -> int:
	# Reserve a 2-pixel camera-shake margin. This offset is purely visual.
	return clampi(x,41,wall-9)
