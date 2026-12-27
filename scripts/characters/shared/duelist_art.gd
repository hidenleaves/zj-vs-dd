extends RefCounted
## Render-only sampler. The original, unchanged mask clock stays in CharacterAtlasMotion.
const BODY := preload("res://assets/characters/combat_green_atlas.png")
const TABLE := "res://assets/characters/combat_green_atlas.json"
# Numbers of wind-up and swing drawings, independent of move durations.
const PHASES := {1:[3,3], 2:[4,4], 3:[6,5], 4:[6,6], 5:[10,14], 6:[3,5], 8:[6,7]}
static var data: Dictionary = {}
var character_id: String
var clip: StringName
var frame: int
var facing: int
var pose_scale: float
var anchor: Vector2
var visual_offset: Vector2
var is_atlas_motion := true
var current: Dictionary
var _tex := AtlasTexture.new()
var effects: Dictionary
var _source: WeakRef
var extra_state:Dictionary={}
var extra_atlas:Texture2D
var _ground:Script
var _fall:Script
var _loaded_art:=false
func track_art(p):
	if not _loaded_art:
		var path:="res://scripts/characters/"+("xuanyi" if p.kind==4 else "qingya")+"/ground_art.gd"
		if ResourceLoader.exists(path):_ground=load(path)
		var recovery:="res://scripts/characters/shared/fall_study.gd"
		if ResourceLoader.exists(recovery):_fall=load(recovery)
		_loaded_art=true
	if _ground:_ground.track(self,p)
	if _fall:_fall.track(self,p)

var _overhead := false
const FanRecovery := preload("res://scripts/characters/xuanyi/air_recovery.gd")
const WRIST := preload("res://assets/characters/qingya/wrist_study.png")
var _last_basic := 0
var _linked_basic := false
var _can_link := false

# During chained attacks the next startup begins from the previous follow-through.
# Each pair points to a source attack and its zero-based drawing index.
const LINK_POSES := {
	"xuanyi": {2: [[1, 7]], 3: [[2, 10]]},
	"qingya": {2: [[1, 6], [1, 7]], 3: [[2, 8], [2, 9]]},
}

func texture() -> Texture2D:
	return _tex

func facing_scale(direction: int) -> float:
	return float(direction)

func effect_frame(key: StringName, progress: float) -> Dictionary:
	return _source.get_ref().effect_frame(key, progress)

# Keep the raised elbow and wrist pivot still. Only the fan turns about the grip.
const FAN_IDLE_FRAME := 9
const FAN_PERIOD := 46

func _sample_fan_idle(frames: Array, tick: int) -> void:
	frame = FAN_IDLE_FRAME
	current = frames[frame].duplicate()
	var phase := TAU * float(tick % FAN_PERIOD) / FAN_PERIOD
	# A slightly quicker inward stroke and a relaxed return.
	var turn := cos(phase + 0.12 * (1.0 - cos(phase)))
	current.angle = -66.0 + 10.0 * turn
	current.fan_width = 0.74 + 0.06 * turn

static func warm(id:String) -> bool:
	if data.is_empty() and FileAccess.file_exists(TABLE):
		var parsed=JSON.parse_string(FileAccess.get_file_as_string(TABLE))
		if parsed is Dictionary:
			data=parsed
	return data.has(id)


func sample(m, p) -> void:
	if data.is_empty():
		warm(m.character_id)
	if _source == null:
		_source = weakref(m)
		_tex.filter_clip = true
	_overhead=false
	extra_atlas=null
	character_id = m.character_id
	clip = m.clip
	frame = m.frame
	facing = m.facing
	effects = m.effects
	visual_offset = m.visual_offset
	var actor: Dictionary = data[character_id]
	var clips: Dictionary = actor.clips
	if p.kind == 5 and p.state == p.State.ATTACK and p.move == 8:
		clip = &"idle"
		frame = [0, 4, 2, 0][clampi((p.age-1)/8,0,3)]
	elif clip == &"run":
		# Two simulation ticks per picture. Five source pixels per step at 1.2x.
		frame = (int(m.time) / 2) % 12
		visual_offset = Vector2((1.5 if m.time % 2 == 0 else -1.5) * facing, 0)
	elif clip == &"guard":
		var tick := int(m.time)
		frame = tick / 2 if tick < 6 else [3, 4, 5, 4][((tick - 6) / 5) % 4]
	elif clip == &"hurt":
		if p.fallen:
			clip=&"down"
			frame=1 if character_id=="qingya" and (p.grounded or p.vy>=-6) else 0
		else:
			frame = mini(5, int(m.time) / 2)
	elif clip == &"dash":
		frame = clampi(6 - int(p.dash), 0, 5)
	elif clip == &"jump":
		frame = clampi(roundi((float(p.vy) + 14.0) * 5.0 / 24.0), 0, 5)
	elif clip == &"down":
		frame = 5 if p.health == 0 else clampi(m.down_age+int(character_id=="qingya"), 0, 5)
	elif clip == &"rise":
		frame = _phase(10 - p.lock, 10, 8)
	elif clip == &"ko":
		frame = mini(int(m.time) / 3, 9)
	elif p.state == p.State.ATTACK and p.move in PHASES:
		var spec: Dictionary = p.moves[p.move]
		var recovery := int(spec.start) + int(spec.active)
		var split: Array = PHASES[int(p.move)]
		var first := int(split[0])
		var release := first + int(split[1])
		# The casting and release artwork share a continuous timeline.
		if p.move == 5:
			clip = &"ultimate_pose" if p.age < spec.start else &"ultimate_fx"
			if p.age >= spec.start:
				first = 0
				release = int(split[1])
		var total := (clips[String(clip)] as Array).size()
		if p.age < spec.start:
			frame = _phase(p.age - 1, spec.start - 1, first)
		elif p.age < recovery:
			frame = first + _phase(p.age - spec.start, spec.active, release - first)
		else:
			frame = release + _phase(p.age - recovery, spec.end - recovery, total - release)
	var frames: Array = clips[String(clip)]
	frame = clampi(frame, 0, frames.size() - 1)
	current = frames[frame]
	if character_id == "xuanyi" and clip == &"idle":
		if p.fan.is_empty():
			_sample_fan_idle(frames, int(m.time))
		else:
			frame = clampi(int(p.fan.back) - 22, 0, FAN_IDLE_FRAME)
			current = frames[frame]
	var basic := int(p.move) if p.state == p.State.ATTACK and p.move in [1, 2, 3] else 0
	if basic != _last_basic:
		_linked_basic = _can_link and basic > 1 and _last_basic == basic - 1
		_last_basic = basic
	_can_link = basic in [1, 2] and p.age < int(p.moves[basic].end) - 2
	if _linked_basic:
		var poses: Array = LINK_POSES[character_id][basic]
		if frame < poses.size():
			var source: Array = poses[frame]
			current = clips["attack_%d" % source[0]][source[1]]
	if character_id=="qingya" and p.state==p.State.ATTACK and p.move in [1,2,3,4]:
		_sword_flow(p,clips)
	if character_id=="qingya":_release_sword(p,clips)
	if character_id=="xuanyi":FanRecovery.sample(self,p,clips)
	if _ground:_ground.sample(self,p,clips)
	if _fall:_fall.sample(self,p,clips)
	var r: Array = current.rect
	_tex.atlas = extra_atlas if extra_atlas else WRIST if _overhead else BODY
	_tex.region = Rect2(r[0], r[1], r[2], r[3])
	anchor = Vector2(current.anchor[0], current.anchor[1])
	pose_scale = float(actor.scales[String(clip)])

# Sword-hand path only. Contact continues to sample CharacterAtlasMotion.
# Rows choose a drawing with an actual grip at that height, then set
# blade angle and exposed fraction. No per-render accumulation.
const LIFT := [
	["cast",0,118,.04],["over",1,179,1.],["attack_1",9,-105,1.],
	["attack_1",3,-35,1.],["attack_1",4,-12,1.],["attack_1",5,8,1.]
]
const CROWN := [
	["attack_2",8,-63,1.],["attack_1",9,-87,1.],["attack_3",2,-112,1.],
	["over",0,-119,1.],["over",1,-104,1.],["over",2,-82,1.],
	["attack_1",9,-54,1.],["attack_3",7,-29,1.]
]
const RETURN_BLADE := [
	["attack_1",8,-25,1.],["attack_1",9,-50,1.],["attack_1",9,-80,1.],
	["over",2,-120,1.],["over",1,-176,1.],["over",2,123,.78],
	["over",1,118,.52],["cast",0,117,.10],["attack_1",0,117,0.],
	["attack_1",0,117,0.],["idle",0,20,0.]
]
const ARC := [
	["cast",0,118,.06],["over",1,119,.52],["over",0,178,1.],
	["over",1,-149,1.],["over",2,-111,1.],["attack_1",9,-80,1.],
	["attack_1",8,-55,1.],["cast",5,-40,1.],["cast",4,-32,1.],
	["cast",3,-27,1.],["cast",2,-20,1.],["attack_1",8,-16,1.],
	["attack_1",3,-12,1.],["cast",7,-6,1.]
]
func _sword_flow(p,clips:Dictionary)->void:
	var age:=int(p.age)
	var left:=int(p.moves[p.move].end)-age
	var key:Array=[]
	if p.move==1 and age<=LIFT.size():
		key=LIFT[maxi(0,age-1)]
	elif p.move==3 and _linked_basic and age<=CROWN.size():
		key=CROWN[maxi(0,age-1)]
	elif p.move==4 and age<=ARC.size():
		key=ARC[maxi(0,age-1)]
	elif p.move==4 and left>=1 and left<=10:
		key=RETURN_BLADE[11-left]
	elif p.move in [1,2,3] and left>=1 and left<=11 and age>=int(p.moves[p.move].start)+int(p.moves[p.move].active):
		key=RETURN_BLADE[11-left]
		if p.move==1 and age==7:key=["attack_1",8,-20,1.]
		if p.move==1 and age==8:key=["over",3,-80,1.]
		if p.move==2 and age in [8,9,10]:key=["attack_2",8,-61,1.]
	if not key.is_empty():_apply_key(key,clips)

# Transient display only. Updated by the pose clock, never by a draw call.
# A held block and its hit reactions share a single pending return.
# Only append a landing to a dive that was airborne. A grounded replay
# scrub (or an action restored after landing) has no pending flight.
var in_flight := false
var _jumping := false
var fan_landing := -1
var fan_low := false
var _return_pending := false
var _landed_at := -1
func track_flight(p)->void:
	if p.state==p.State.ATTACK and p.move==6:
		if p.age<=1:in_flight=_jumping
		if not p.grounded:in_flight=true
	else:
		in_flight=false
	_jumping=p.state==p.State.FREE and not p.grounded
	if p.kind!=4:return
	if p.state==p.State.ATTACK and p.move==6:
		if p.age<=1 or not p.grounded:fan_landing=-1
		_return_pending=in_flight
		if in_flight and p.grounded and int(p.moves[6].end)-int(p.age)<8:
			if fan_landing<0:
				fan_low=p.age>=21
				# A late touchdown can follow an already folded fan.
				if p.age in [19,20]:fan_landing=1
			fan_landing=mini(7,fan_landing+1)
	elif _return_pending and p.state==p.State.FREE and not p.moving:
		if p.grounded:
			if fan_landing<0:fan_low=true
			fan_landing+=1
			if fan_landing>7:
				fan_landing=-1
				_return_pending=false
	else:
		fan_landing=-1
		_return_pending=false

var _release := -1
var _after_guard := false
var _from_air := false
const LAND_BLADE := [
	["attack_3",13,16,1.],["attack_3",14,-1,1.],["attack_1",8,-25,1.],
	["attack_1",9,-52,1.],["over",3,-85,1.],["over",2,-126,1.],
	["over",1,-176,1.],["over",2,123,.78],["over",1,118,.52],
	["cast",0,117,.10],["attack_1",0,117,0.]
]
func track_return(p)->void:
	if p.state in [p.State.GUARD,p.State.BLOCK]:
		_after_guard=true
		_from_air=false
		_release=-1
		return
	var dive:bool=p.state==p.State.ATTACK and p.move==6
	var seal:bool=p.state==p.State.ATTACK and p.move==8
	var resting:bool=p.state==p.State.FREE and p.grounded and not p.moving
	if dive:
		_after_guard=false
		var recover:int=int(p.moves[6].start)+int(p.moves[6].active)
		if not _from_air or not p.grounded or p.age<=1:
			_release=-1
			_landed_at=-1
		_from_air=true
		if p.grounded and p.age>=recover:
			if _landed_at<0:_landed_at=int(p.age) if in_flight else recover
			_release=clampi(int(p.age)-_landed_at,0,LAND_BLADE.size())
	elif _after_guard and (resting or seal):
		_release+=1
		if _release>=RETURN_BLADE.size():_after_guard=false
	elif _from_air and resting:
		_release+=1
		if _release>=LAND_BLADE.size():_from_air=false
	elif not (_from_air and p.state==p.State.FREE and not p.grounded):
		_after_guard=false
		_from_air=false
		_release=-1

func _release_sword(p,clips:Dictionary)->void:
	if _from_air and _release<0 and (clip==&"air" or clip==&"jump"):
		# No foreshortening until the blade actually meets the scabbard.
		current=current.duplicate()
		current.exposed=1.
		current.visual_sword="drawn"
		# A high platform can arrest the dive before the active frames end.
		if clip==&"air" and p.grounded:current.anchor=[int(current.anchor[0]),108]
		if clip==&"air" and p.age>=10:
			current.angle=[70,59,44,32,23][clampi(p.age-10,0,4)]
		return
	if _release<0:return
	var key:Array
	if _from_air and (_release<LAND_BLADE.size() or clip==&"air"):
		key=LAND_BLADE[mini(_release,LAND_BLADE.size()-1)]
	elif _after_guard and _release<RETURN_BLADE.size():
		key=RETURN_BLADE[_release]
		if p.state==p.State.ATTACK and p.move==8:
			# Keep the off-hand lifted as the main hand leaves the hilt.
			if _release==8:key=["cast",0,117,0.]
			if _release>=9:key=["idle",0,20,0.]
	else:
		return
	_apply_key(key,clips)
	current.visual_sword="sheathing" if current.exposed>0. else "sheathed"
	current.return_tick=_release
	clip=&"attack_3" if key[0]=="over" else StringName(key[0])
	frame=key[1]

func _apply_key(key:Array,clips:Dictionary)->void:
	if key[0]=="over":
		current=clips.attack_3[2].duplicate()
		current.hand=[[82,11],[89,9],[96,11],[102,15]][key[1]]
		current.rect=[key[1]*192,0,192,128]
		current.near_arm=[[76,17],[current.hand[0],5],[current.hand[0]+5,11],[87,30],[90,43],[80,53],[72,34]]
		_overhead=true
	else:
		current=clips[key[0]][key[1]].duplicate()
	current.angle=key[2]
	current.exposed=key[3]
	if key[3]<1. and key[3]>0.:
		# Only the aligned draw can show a fraction of a blade. Anchor
		# the cropped end at the exact throat using the equipped blade ratio.
		var axis:=Vector2.RIGHT.rotated(deg_to_rad(float(key[2])))
		var end:Vector2=Vector2(current.hand[0],current.hand[1])+axis*(8.+roundf(34.*key[3]))*1.132
		current.back=[end.x,end.y]
		current.sheath_angle=key[2]-180.

func _phase(elapsed: int, duration: int, count: int) -> int:
	return roundi(clampf(float(elapsed) / maxi(1, duration - 1), 0.0, 1.0) * (count - 1))


# Keep a short, per-fighter trail in world space. Repeated draws during hitstop
# must not advance the trail or emit more petals.
var fan_path: Array[Vector2] = []
var _fan_tick := -1

func trace_fan(tick: int, center: Vector2) -> void:
	if tick < _fan_tick or tick - _fan_tick > 3:
		fan_path.clear()
	if tick == _fan_tick and not fan_path.is_empty():
		fan_path[0] = center
		return
	_fan_tick = tick
	fan_path.push_front(center)
	if fan_path.size() > 11:
		fan_path.pop_back()
