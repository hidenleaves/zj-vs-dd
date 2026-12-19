extends RefCounted

static var bank := {}

static func cue(arena, key: String, level := -8.0, voice: AudioStreamPlayer = null):
	if not bank.has(key):
		bank[key] = load("res://assets/characters/yanqiu/audio/"+key+".wav")
	var player := voice
	if player == null:
		player = arena.hit_voices[arena.next_voice]
		arena.next_voice = (arena.next_voice+1)%arena.hit_voices.size()
	player.stream = bank[key]
	player.pitch_scale = 1.0
	player.volume_db = level
	player.play()

static func advance(arena,p,m,water_voice: AudioStreamPlayer):
	if m.clip == &"run" and m.time%2 == 0:
		if m.frame in [1,7,34]: cue(arena,"step",-14)
		if m.frame == 16: cue(arena,"turn",-10)
	if m.time == 0:
		if m.clip in [&"dash",&"turn",&"jump",&"play"]: cue(arena,"silk",-12)
		if m.clip == &"land": cue(arena,"step",-12)
		if m.clip == &"block": cue(arena,"guard")
		if m.clip == &"cast": cue(arena,"water")
	if p.state == p.State.ATTACK:
		if p.move == 10 and p.age == 3: cue(arena,"turn",-10)
		if p.move == 11 and p.age == 10: cue(arena,"seal",-6)
		if p.move in [1,2,3,6] and p.age==2: cue(arena,"stroke")
		if p.move == 5:
			if p.age == 1: cue(arena,"river",-6)
			if p.age == p.moves[5].start: cue(arena,"crane",-10)
			# Wait for the first hit stop to clear before the crest crosses the screen.
			if p.age == p.moves[5].start + 2:
				cue(arena,"falls_right" if p.face > 0 else "falls_left",-5,water_voice)
			if p.confirmed and p.age == p.moves[5].start+p.moves[5].interval: cue(arena,"seal",-3)
	if not p.ink.is_empty():
		if p.ink.age == 1: cue(arena,"ranged_brush",0)
		if p.ink.age == 15 and not p.ink.swapped: cue(arena,"ranged_flight",0)
		if p.ink.swapped and p.ink.age == p.ink.again-7: cue(arena,"silk",-13)
		if p.ink.age == p.ink.strike: cue(arena,"ranged_stamp",0)
