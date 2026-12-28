extends "res://scripts/characters/xuanling/motion.gd"

const INK: SpriteFrames = preload("res://assets/characters/yanqiu/Yanqiu.tres")
const ATTACKS = {1:"attack_1",2:"attack_2",3:"attack_3",4:"cast",6:"air_kick",8:"ranged",10:"attack_4",11:"attack_5"}
const HEIGHTS = [0,1,3,7,10,14,18,21,24,26,27,28,28,27,26,24,21,18,14,10,7,3,1,0]
const InkHD=preload("res://scripts/presentation/ink_hd.gd")
var rest := 0

func play_pose(key: StringName, side: int, index := -1) -> void:
	if Engine.has_meta(&"hd_action_sheets"):InkHD.track(self,key,side)
	time = time + 1 if key == clip and facing == side else 0
	clip = key
	facing = side
	animation = StringName(String(key) + ("_left" if facing < 0 else ""))
	frame = sample_frame(animation, time) if index < 0 else clampi(index,0,INK.get_frame_count(animation)-1)

func advance(p: Fighter) -> void:
	var key: StringName = &"idle"
	var pose := -1
	var free := p.state == State.FREE and p.grounded
	rest = (rest+1)%270 if free and not p.moving else 0
	match p.state:
		State.ATTACK:
			var spec: Dictionary = p.moves[p.move]
			var age := maxi(p.age-1,0)
			if p.move == 5:
				if p.age < spec.start:
					key = &"ultimate_start"
					pose = age*24/(spec.start-1)
				else:
					key = &"ultimate_release"
					var t: int = p.age-spec.start
					pose = t if t <= 21 else 22+int(t >= 29)
			elif p.move == 8:
				key = &"ranged"
				pose = age
			else:
				key = ATTACKS[p.move]
				var peak := 8 if p.move == 11 else 7 if p.move == 6 else 6
				if p.age < spec.start:
					pose = age*peak/(spec.start-1)
				elif p.age < spec.start+spec.active:
					pose = peak+(p.age-spec.start)*2/spec.active
				else:
					pose = peak+2+(p.age-spec.start-spec.active)*(10-peak+int(p.move==11))/maxi(1,spec.end-spec.start-spec.active+1)
		State.GUARD: key = &"guard"
		State.BLOCK: key = &"block"
		State.STUN: key = &"fly" if p.fallen or not p.grounded else &"hurt"
		State.KO: key = &"ko"
		State.DOWN:
			key = &"ko" if p.health == 0 else &"down"
			if p.health == 0: pose = 11
		State.RISE: key = &"rise"
		State.DASH:
			key = &"dash"
			pose = (time+1)*11/6 if clip == key else 0
		_:
			if not p.grounded:
				key = &"jump"
				pose = clampi((p.vy+14)*12/28,0,11)
			elif clip == &"jump" or (clip == &"land" and time < 3):
				key = &"land"
			elif (facing != p.visual_facing and clip != &"") or (clip == &"turn" and time < 5):
				key = &"turn"
			elif p.moving:
				key = &"run" if clip == &"run" or (clip == &"start" and time >= 5) else &"start"
			elif clip in [&"run",&"start"] or (clip == &"stop" and time < 5):
				key = &"stop"
			elif rest >= 216:
				key = &"play"
	play_pose(key,p.visual_facing,pose)
	if Engine.has_meta(&"hd_action_sheets"):InkHD.observe(self,p)

static func sample_frame(key: StringName, ticks: int) -> int:
	var count := INK.get_frame_count(key)
	var i := ticks / int(INK.get_frame_duration(key,0))
	return i%count if INK.get_animation_loop(key) else mini(i,count-1)

func skip_height() -> int:
	if clip == &"run" and frame >= 12: return HEIGHTS[frame-12]
	if clip == &"ultimate_start" and frame >= 12: return roundi(23*sin(PI*(frame-12)/32.0))
	if clip == &"ultimate_release" and frame < 20: return roundi(23*sin(PI*(frame+12)/32.0))
	return 0

func pivot() -> Vector2:
	return Vector2(48,98)

func texture() -> Texture2D:
	return INK.get_frame_texture(animation,frame)
