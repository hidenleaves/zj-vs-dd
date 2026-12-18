extends "res://scripts/presentation/xuanling_motion.gd"

const INK: SpriteFrames = preload("res://assets/characters/yanqiu/Yanqiu.tres")
const ATTACKS = {1:"attack_1",2:"attack_2",3:"attack_3",4:"cast",6:"air_kick",8:"ranged"}

func advance(p: Fighter) -> void:
	var name := "idle"
	var pose := -1
	match p.state:
		State.ATTACK:
			var spec: Dictionary = p.moves[p.move]
			if p.move == 5:
				name = "ultimate_start" if p.age < spec.start else "ultimate_release"
				pose = mini(3,p.age*4/spec.start) if p.age < spec.start else clampi(1+(p.age-spec.start)/6,0,3)
			elif p.move == 8:
				name = "ranged"
				pose = (p.age-1)/3
			else:
				name = ATTACKS[p.move]
				pose = 0 if p.age*2 < spec.start else 1 if p.age < spec.start else 2 if p.age < spec.start+spec.active else 3
		State.GUARD,State.BLOCK:
			name = "guard"
			pose = 2 if p.state == State.BLOCK else 1
		State.STUN: name = "hurt"
		State.KO: name = "ko"
		State.DOWN:
			name = "ko"
			pose = 3
		State.RISE: name = "rise"
		State.DASH: name = "dash"
		_:
			if not p.grounded:
				name = "jump"
				pose = 1 if p.vy < -3 else 2 if p.vy < 3 else 3
			elif p.moving: name = "run"
	time = time+1 if clip == StringName(name) else 0
	clip = StringName(name)
	facing = p.visual_facing
	animation = StringName(name + ("_left" if facing < 0 else ""))
	frame = clampi(pose,0,3) if pose >= 0 else sample_frame(animation,time)

static func sample_frame(key: StringName, ticks: int) -> int:
	var total := 0
	for j in 4: total += int(INK.get_frame_duration(key,j))
	if INK.get_animation_loop(key): ticks %= total
	for j in 4:
		ticks -= int(INK.get_frame_duration(key,j))
		if ticks < 0: return j
	return 3

func texture() -> Texture2D:
	return INK.get_frame_texture(animation,frame)
