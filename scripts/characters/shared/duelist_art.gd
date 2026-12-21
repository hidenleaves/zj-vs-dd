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
		frame = mini(5, int(m.time) / 2)
	elif clip == &"dash":
		frame = clampi(6 - int(p.dash), 0, 5)
	elif clip == &"jump":
		frame = clampi(roundi((float(p.vy) + 14.0) * 5.0 / 24.0), 0, 5)
	elif clip == &"down":
		frame = 5 if p.health == 0 else clampi(m.down_age, 0, 5)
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
	var r: Array = current.rect
	_tex.atlas = BODY
	_tex.region = Rect2(r[0], r[1], r[2], r[3])
	anchor = Vector2(current.anchor[0], current.anchor[1])
	pose_scale = float(actor.scales[String(clip)])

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
