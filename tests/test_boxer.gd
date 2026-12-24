extends SceneTree
const D=preload("res://scripts/combat/duel.gd")
const NATIVE = preload("res://assets/characters/boxer/Boxer_native.tres")
const HD = preload("res://assets/characters/boxer/Boxer_hd.tres")

func check_frames() -> bool:
	var motion := D.Poses.Boxer.new()
	var assets := D.Roster.resources(1)
	if NATIVE.resource_path not in assets or HD.resource_path not in assets:
		return false
	if NATIVE.get_animation_names() != HD.get_animation_names():
		return false
	for clip in NATIVE.get_animation_names():
		if NATIVE.get_frame_count(clip) != HD.get_frame_count(clip):
			return false
		if NATIVE.get_animation_loop(clip) != HD.get_animation_loop(clip) or NATIVE.get_animation_speed(clip) != HD.get_animation_speed(clip):
			return false
		motion.animation = clip
		for i in NATIVE.get_frame_count(clip):
			if NATIVE.get_frame_duration(clip, i) != HD.get_frame_duration(clip, i):
				return false
			motion.frame = i
			var art := motion.battle_texture() as AtlasTexture
			var mask := motion.texture() as AtlasTexture
			if not art or not mask or art != HD.get_frame_texture(clip, i) or mask != NATIVE.get_frame_texture(clip, i):
				return false
			if mask.get_size() != Vector2(80, 64) or art.region != Rect2(mask.region.position * 2, mask.region.size * 2):
				return false
			if art.atlas.resource_path != mask.atlas.resource_path.replace("/native/", "/hd/"):
				return false
			if not Rect2(Vector2.ZERO, art.atlas.get_size()).encloses(art.region):
				return false
	return true

func _initialize():
	if not check_frames():
		printerr("FAIL boxer battle frames must match native contact frames")
		quit(1)
		return
	for side in 2:
		for target in 4:
			var d=D.new()
			var a=d.players[side]
			var b=d.players[1-side]
			a.select(1)
			b.select(2 if target==3 else int(target==1),target==2)
			a.x=300
			b.x=300+55*a.face
			var hits=[]
			for i in 140:
				var keys=[{},{}]
				keys[side]={attack=i==0 or (a.confirmed and a.move in [1,2,3])}
				var hp=b.health
				d.advance(keys)
				if b.health!=hp: hits.append(a.move)
			if hits!=[1,2,3,7,7,7,7,7] or b.health!=74:
				printerr("FAIL ",side,target,hits)
				quit(1)
				return
	print("BOXER_OK")
	quit()
