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

func check_transitions(side: int) -> bool:
	var fighter = D.new().players[side]
	fighter.select(1)
	fighter.face = 1 if side == 0 else -1
	var motion := D.Poses.Boxer.new()
	var flow_path: String = motion.FLOW[side]
	if flow_path not in D.Roster.resources(1):
		return false
	var seen := {}
	fighter.moving = true
	fighter.grounded = true
	for tick in 48:
		motion.advance(fighter)
		var art := motion.battle_texture() as AtlasTexture
		var cell := [art.atlas.resource_path, art.region]
		if tick < 24 and seen.has(cell): return false
		if tick >= 24 and seen.get(cell, -1) != tick % 24: return false
		seen[cell] = tick % 24
		if (tick % 2 == 1) != (art.atlas.resource_path == flow_path): return false
	fighter.moving = false
	fighter.state = D.Fighter.State.GUARD
	for tick in 30: motion.advance(fighter)
	var resting := (motion.battle_texture() as AtlasTexture).region
	fighter.state = D.Fighter.State.BLOCK
	motion.advance(fighter)
	if (motion.battle_texture() as AtlasTexture).region == resting: return false
	fighter.state = D.Fighter.State.ATTACK
	var peaks := {1: 3, 2: 5, 3: 7, 5: 11, 7: 4}
	for move in [1, 2, 3, 7, 4, 9, 5]:
		fighter.move = move
		var spec: Dictionary = fighter.moves[move]
		for age in range(1, spec.end + 1):
			fighter.age = age
			motion.advance(fighter)
			var mask := motion.texture()
			var art := motion.battle_texture() as AtlasTexture
			if mask != motion.texture() or mask != NATIVE.get_frame_texture(motion.animation, motion.frame):
				return false
			if not art or art.region.size != Vector2(160, 128) or not Rect2(Vector2.ZERO, art.atlas.get_size()).encloses(art.region):
				return false
			if move in [4, 9] and age <= 16:
				var cell := (32 if move == 4 else 48) + age - 1
				if art.atlas.resource_path != flow_path or art.region.position != Vector2(cell % 8 * 160, cell / 8 * 128):
					return false
			if move in peaks and age == spec.start and art != HD.get_frame_texture(motion.animation, peaks[move]):
				return false
			if move == 7 and age in [8, 12, 16, 20] and art != HD.get_frame_texture(motion.animation, age):
				return false
			if move == 5 and age >= 25 and age <= 56 and art.atlas.resource_path != flow_path:
				return false
	return true

func _initialize():
	if not check_frames():
		printerr("FAIL boxer battle frames must match native contact frames")
		quit(1)
		return
	for side in 2:
		if not check_transitions(side):
			printerr("FAIL boxer visual transitions, side ", side)
			quit(1)
			return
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
