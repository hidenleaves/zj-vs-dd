extends "res://scripts/characters/xuanling/motion.gd"
const BOX=preload("res://assets/characters/boxer/Boxer_native.tres")
const INDEX=[&"idle",&"attack_1",&"attack_2",&"attack_3",&"cast",&"ultimate",&"air_kick",&"ultimate",&"idle",&"attack_3"]
var _battle_frames: SpriteFrames

func advance(p:Fighter)->void:
	facing=p.visual_facing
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

# Only the arena needs the HD sheets. Keep texture() and all timing on the native frames.
func battle_texture() -> Texture2D:
	if _battle_frames == null:
		_battle_frames = load("res://assets/characters/boxer/Boxer_hd.tres")
	return _battle_frames.get_frame_texture(animation, frame)
