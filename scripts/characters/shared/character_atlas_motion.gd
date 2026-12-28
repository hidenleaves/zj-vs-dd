extends RefCounted
## Pose sampler for the two green-sheet characters. Combat state stays in Fighter/Duel.

const Fighter = preload("res://scripts/combat/fighter.gd")
const State = Fighter.State
const ATLAS: Texture2D = preload("res://assets/characters/combat_green_contact.png")
const DATA_PATH := "res://assets/characters/combat_green_contact.json"
const FX_ATLAS: Texture2D = preload("res://assets/characters/combat_green_fx_atlas.png")
const FX_DATA_PATH := "res://assets/characters/combat_green_fx_atlas.json"
const ATTACK_FRAME_HOLD_TICKS := 6
const RUN_BOB_OFFSETS: Array[float] = [
	0.0, -0.5, -1.5, -2.0, -1.5, -0.5,
	0.0, -0.5, -1.5, -2.0, -1.5, -0.5,
]
const RUN_FRAME_HOLD_TICKS := {
	"xuanyi": [3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3],
	"qingya": [2, 1, 2, 1, 2, 2, 2, 1, 2, 1, 2, 2],
}

static var _catalog: Dictionary = {}
static var _fx_catalog: Dictionary = {}

var character_id := ""
var clips: Dictionary = {}
var scales: Dictionary = {}
var effects: Dictionary = {}
var effect_scales: Dictionary = {}
var clip: StringName = &"idle"
var animation: StringName = &"idle"
var frame := 0
var time := 0
var down_age := 0
var facing := 1
var native_facing := 1.0
var visual_offset := Vector2.ZERO
var using_sheet := false
var is_atlas_motion := true
var anchor := Vector2.ZERO
var pose_scale := 1.0
var _texture := AtlasTexture.new()


func _init(id := "xuanyi") -> void:
	_texture.filter_clip = true
	configure(id)


static func _load_catalog() -> void:
	if not _catalog.is_empty():
		return
	if not FileAccess.file_exists(DATA_PATH):
		push_error("Character atlas data missing: %s" % DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if parsed is Dictionary:
		var parsed_dictionary: Dictionary = parsed as Dictionary
		_catalog = parsed_dictionary.duplicate(true)


static func _load_fx_catalog() -> void:
	if not _fx_catalog.is_empty():
		return
	if not FileAccess.file_exists(FX_DATA_PATH):
		push_error("Character effect atlas data missing: %s" % FX_DATA_PATH)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FX_DATA_PATH))
	if parsed is Dictionary:
		var parsed_dictionary: Dictionary = parsed as Dictionary
		_fx_catalog = parsed_dictionary.duplicate(true)


func configure(id: String) -> void:
	_load_catalog()
	_load_fx_catalog()
	character_id = id
	native_facing = 1.0
	var entry: Dictionary = _catalog.get(id, {}) as Dictionary
	clips = entry.get("clips", {}) as Dictionary
	scales = entry.get("scales", {}) as Dictionary
	var fx_entry: Dictionary = _fx_catalog.get(id, {}) as Dictionary
	effects = fx_entry.get("clips", {}) as Dictionary
	effect_scales = fx_entry.get("scales", {}) as Dictionary
	time = 0
	_select_frame(&"idle", 0)


func _select_frame(next_clip: StringName, index: int, loop := false) -> void:
	var key := String(next_clip)
	if not clips.has(key):
		key = "idle"
	next_clip = StringName(key)
	var entries: Array = clips.get(key, []) as Array
	if entries.is_empty():
		return
	frame = posmod(index, entries.size()) if loop else clampi(index, 0, entries.size() - 1)
	var item: Dictionary = entries[frame] as Dictionary
	var rect: Array = item.get("rect", [0, 0, 1, 1]) as Array
	var pivot: Array = item.get("anchor", [0.5, 0.0]) as Array
	_texture.atlas = ATLAS
	_texture.region = Rect2(
		float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3])
	)
	anchor = Vector2(float(pivot[0]), float(pivot[1]))
	pose_scale = float(scales.get(key, 1.0))
	clip = next_clip
	animation = next_clip


func _next_time(next_clip: StringName) -> int:
	time = time + 1 if clip == next_clip else 0
	return time


func _run_phase_for_tick(stride_tick: int, frame_count: int) -> int:
	var schedule: Array = RUN_FRAME_HOLD_TICKS.get(character_id, RUN_FRAME_HOLD_TICKS["xuanyi"]) as Array
	var cycle_ticks := 0
	for hold in schedule:
		cycle_ticks += int(hold)
	var cursor := posmod(stride_tick, maxi(1, cycle_ticks))
	var accumulated := 0
	for phase in schedule.size():
		var hold := int(schedule[phase])
		if cursor < accumulated + hold:
			return phase % maxi(1, frame_count)
		accumulated += hold
	return 0


func _attack_frame(p: Fighter, clip_name: StringName) -> void:
	var spec: Dictionary = p.moves[p.move]
	var total := maxi(1, int(spec.end) - 1)
	var entries: Array = clips.get(String(clip_name), []) as Array
	var count := maxi(1, entries.size())
	var visible_count := mini(count, maxi(2, floori(float(total) / float(ATTACK_FRAME_HOLD_TICKS))))
	var progress := float(p.age - 1) / float(total)
	var index := _reduced_frame_index(count, visible_count, progress)
	_next_time(clip_name)
	_select_frame(clip_name, index)


func _reduced_frame_index(source_count: int, visible_count: int, progress: float) -> int:
	if source_count <= 1:
		return 0
	var shown := clampi(visible_count, 2, source_count)
	var slot := clampi(floori(clampf(progress, 0.0, 0.9999) * float(shown)), 0, shown - 1)
	return roundi(float(slot) * float(source_count - 1) / float(shown - 1))


var hd_actor:WeakRef
var hd_fan_relax:=0
var hd_fan_load:=-1
var hd_combo_from:=0
var hd_pivot_cut:=false
var hd_defend_in:=-1
var hd_cycle_bias:=0
var hd_lead:=0
var hd_carry:=false
var hd_end:=-1
var hd_guard:=0
var hd_turn:=-1
var hd_phase:=-1
var hd_age:=6
func advance(p: Fighter) -> void:
	var previous=clip
	if character_id in ["qingya","xuanyi"] and (hd_actor==null or hd_actor.get_ref()!=p):hd_actor=weakref(p)
	if character_id=="xuanyi" and Engine.has_meta("hd_action_sheets"):
		if previous==&"guard" and p.state==State.FREE:hd_fan_relax=clampi(time,0,5)
		if p.state==State.BLOCK:hd_fan_load=mini(hd_fan_load+1,5)
		else:hd_fan_load=-1
	# Remember only the outgoing display pose at a real input transition.
	if character_id=="qingya" and p.state==State.ATTACK and p.age==1:
		hd_combo_from=0
		if (p.move==2 and previous==&"attack_1") or (p.move==3 and previous==&"attack_2"):
			hd_combo_from=time+1
	var prior_step=posmod(time+hd_cycle_bias,24)
	if character_id=="qingya":
		if p.state==State.GUARD and previous==&"run" and hd_phase==12 and hd_age<5:
			hd_defend_in=0
		elif p.state==State.GUARD and hd_defend_in in [0,1,2,3,4]:
			hd_defend_in+=1
		else:hd_defend_in=-1
	if character_id=="qingya":
		if p.state in [State.GUARD,State.BLOCK]:
			hd_guard=6
			hd_end=-1
			hd_carry=false
		elif p.state==State.FREE:
			if previous==&"dash" and hd_carry and not p.moving:hd_end=0
			elif hd_end>=0:hd_end=hd_end+1 if hd_end<8 and not p.moving else -1
			hd_carry=false
			hd_guard=maxi(0,hd_guard-1)
		else:
			hd_end=-1
			if p.state==State.ATTACK and p.move==1:
				if p.age==1:hd_carry=hd_guard>0
			elif p.state==State.DASH:
				if previous!=&"dash":hd_carry=hd_guard>0
			else:hd_carry=false
			hd_guard=0
	if character_id=="qingya":
		if (p.state==State.ATTACK and p.age==1) or (p.state==State.DASH and previous!=&"dash"):
			hd_pivot_cut=previous==&"run" and hd_phase==12 and hd_age<5
		elif p.state not in [State.DASH,State.ATTACK]:
			hd_pivot_cut=false
	var last_side=facing
	hd_turn=-1
	_art.track_flight(p)
	_art.track_art(p)
	if character_id=="qingya":_art.track_return(p)
	facing = p.visual_facing
	visual_offset = Vector2.ZERO
	using_sheet = false
	var next_clip: StringName = &"idle"
	var explicit_index := -1
	match p.state:
		State.ATTACK:
			match p.move:
				1:
					next_clip = &"attack_1"
				2:
					next_clip = &"attack_2"
				3:
					next_clip = &"attack_3"
				4:
					next_clip = &"cast"
				5:
					var ultimate_total := maxi(1, int(p.moves[5].end) - 1)
					var ultimate_transition := maxi(
						1,
						int(p.moves[5].start) + (int(p.moves[5].interval) if p.kind in [4,5] else floori(float(p.moves[5].active) * 0.36))
					)
					var pose_entries: Array = clips.get("ultimate_pose", []) as Array
					var burst_entries: Array = clips.get("ultimate_fx", []) as Array
					time += 1
					if p.age < ultimate_transition and not pose_entries.is_empty():
						next_clip = &"ultimate_pose"
						var pose_visible := mini(
							pose_entries.size(),
							maxi(2, floori(float(ultimate_transition - 1) / float(ATTACK_FRAME_HOLD_TICKS)))
						)
						explicit_index = _reduced_frame_index(
							pose_entries.size(),
							pose_visible,
							clampf(float(p.age - 1) / maxf(1.0, float(ultimate_transition - 1)), 0.0, 0.9999)
						)
					elif not burst_entries.is_empty():
						next_clip = &"ultimate_fx"
						var burst_visible := mini(
							burst_entries.size(),
							maxi(2, floori(float(ultimate_total - ultimate_transition + 1) / float(ATTACK_FRAME_HOLD_TICKS)))
						)
						explicit_index = _reduced_frame_index(
							burst_entries.size(),
							burst_visible,
							clampf(
								float(p.age - ultimate_transition + 1)
								/ maxf(1.0, float(ultimate_total - ultimate_transition + 1)),
								0.0,
								0.9999
							)
						)
					else:
						next_clip = &"ultimate_pose"
						explicit_index = (time / 5) % maxi(1, pose_entries.size())
				6:
					next_clip = &"air"
				8:
					if p.kind == 5:
						# The caster stays upright while the summoned blade falls.
						next_clip = &"idle"
						explicit_index = (p.age - 1) / 8
						_next_time(next_clip)
					else:
						next_clip = &"ranged"
				_:
					next_clip = &"attack_3"
			if next_clip in [&"attack_1", &"attack_2", &"attack_3", &"cast", &"air", &"ranged"]:
				_attack_frame(p, next_clip)
				return
		State.GUARD, State.BLOCK:
			next_clip = &"guard"
			var guard_entries: Array = clips.get("guard", []) as Array
			explicit_index = (_next_time(next_clip) / 6) % maxi(1, guard_entries.size())
		State.DASH:
			facing = p.direction
			next_clip = &"dash"
			var dash_entries: Array = clips.get("dash", []) as Array
			var n := maxi(1, dash_entries.size())
			var dash_progress := clampf(float(7 - maxi(p.dash, 0)) / 7.0, 0.0, 1.0)
			var dash_visible := mini(n, maxi(2, ceili(7.0 / 4.0)))
			explicit_index = _reduced_frame_index(n, dash_visible, dash_progress)
			_next_time(next_clip)
		State.STUN:
			next_clip = &"hurt"
			var hurt_entries: Array = clips.get("hurt", []) as Array
			explicit_index = (_next_time(next_clip) / 3) % maxi(1, hurt_entries.size())
		State.DOWN:
			next_clip = &"down"
			down_age = down_age + 1 if clip == next_clip else 0
			var down_entries: Array = clips.get("down", []) as Array
			explicit_index = clampi(8 - p.lock, 0, maxi(0, down_entries.size() - 1))
		State.RISE:
			next_clip = &"rise"
			var rise_entries: Array = clips.get("rise", []) as Array
			explicit_index = clampi(10 - p.lock, 0, maxi(0, rise_entries.size() - 1))
		State.KO:
			next_clip = &"ko"
			var ko_entries: Array = clips.get("ko", []) as Array
			explicit_index = clampi((_next_time(next_clip) / 4), 0, maxi(0, ko_entries.size() - 1))
		_:
			if not p.grounded:
				next_clip = &"jump"
				var jump_entries: Array = clips.get("jump", []) as Array
				var nj := maxi(1, jump_entries.size())
				explicit_index = clampi(roundi(float(p.vy + 14) * float(nj - 1) / 24.0), 0, nj - 1)
				_next_time(next_clip)
			elif p.moving:
				next_clip = &"run"
				var run_entries: Array = clips.get("run", []) as Array
				var stride_tick := _next_time(next_clip)
				var stride_phase := _run_phase_for_tick(stride_tick, run_entries.size())
				explicit_index = stride_phase
				visual_offset.y = RUN_BOB_OFFSETS[stride_phase % RUN_BOB_OFFSETS.size()]
			else:
				next_clip = &"idle"
				var idle_entries: Array = clips.get("idle", []) as Array
				explicit_index = (_next_time(next_clip) / 8) % maxi(1, idle_entries.size())
	_select_frame(next_clip, maxi(0, explicit_index))
	if character_id=="xuanyi" and p.grounded and p.state==State.FREE and next_clip in [&"idle",&"run"]:
		hd_age=mini(8,hd_age+1)
		if previous!=next_clip or last_side!=facing:
			hd_age=0
			hd_phase=-1
			if previous in [&"idle",&"run"]:
				if last_side!=facing:
					hd_phase=(4 if next_clip==&"idle" else 12 if previous==&"run" else 16)
				else:hd_phase=8 if next_clip==&"run" else 0
			hd_lead=prior_step
			hd_cycle_bias=0
			# Mirror travel in-place, continue the existing running rhythm.
			if hd_phase==12:
				# Match the old load-bearing boot in world space on direction reversal.
				var enter=[1,2,10,10,18,18,19,6,6,6,2,3,13,14,10,10,22,20,16,16,17,17,16,16][prior_step]
				hd_cycle_bias=posmod(enter-time,24)
				hd_phase=-1
			elif hd_phase==16:hd_phase=8
			elif hd_phase==4:hd_phase=0
		if hd_phase>=0 and hd_age<8:hd_turn=hd_phase
	elif character_id=="qingya" and p.state==State.FREE and next_clip in [&"idle",&"run"]:
		hd_age=mini(6,hd_age+1)
		if previous!=next_clip or last_side!=facing:
			hd_age=0
			hd_phase=-1
			if previous==&"dash" and next_clip==&"idle":hd_phase=20 if last_side!=facing else 24
			elif previous in [&"idle",&"run"]:
				if last_side!=facing:hd_phase=4 if next_clip==&"idle" else 12 if previous==&"run" else 16
				elif next_clip==&"run":hd_phase=8
				else:hd_phase=0
		if hd_phase>=0 and hd_age<6:
			hd_turn=hd_phase+[0,1,1,2,2,3][hd_age]
	else:hd_phase=-1


func texture() -> Texture2D:
	return _texture


func facing_scale(world_facing: int) -> float:
	return float(world_facing) * native_facing


func set_preview(next_clip: StringName, index: int) -> void:
	_select_frame(next_clip, index, true)


func effect_frame(next_clip: StringName, progress: float) -> Dictionary:
	var entries: Array = effects.get(String(next_clip), []) as Array
	if entries.is_empty():
		return {}
	var idx := clampi(floori(clampf(progress, 0.0, 0.9999) * float(entries.size())), 0, entries.size() - 1)
	var item: Dictionary = entries[idx] as Dictionary
	var rect: Array = item.get("rect", [0, 0, 1, 1]) as Array
	var pivot: Array = item.get("anchor", [0.5, 0.0]) as Array
	var atlas_region := AtlasTexture.new()
	atlas_region.atlas = FX_ATLAS
	atlas_region.region = Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
	atlas_region.filter_clip = true
	return {
		"texture": atlas_region,
		"anchor": Vector2(float(pivot[0]), float(pivot[1])),
		"scale": float(effect_scales.get(String(next_clip), 1.0)),
	}

# This object remains the original contact silhouette for the deterministic simulation.
# The separate drawing sample is never assigned back to Duel.poses.
var _art := preload("res://scripts/characters/shared/duelist_art.gd").new()

func drawing_pose(p: Fighter):
	_art.sample(self, p)
	return _art
