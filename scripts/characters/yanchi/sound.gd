extends RefCounted
## Swing cues precede contact. Only the resolved impact may play a hit.
const ROOT := "res://assets/characters/yanchi/audio/"
const RULES = preload("res://scripts/characters/yanchi/rules.gd")

# Lead in simulation ticks to align each wind peak with the next hit.
# Launch, thrust, wrist, waist, behind the back, overhead, lift, plunge.
const WINDS := [
	["thrust", 0, -10], ["thrust", 3, -9], ["wheel", 7, -11], ["whorl", 8, -13],
	["wheel", 6, -10], ["whorl", 7, -12], ["wheel", 7, -9], ["dive", 10, -9],
]
const CONTACTS := [
	["pierce", -7, .9], ["pierce", -6, 1.06], ["nick", -9, 1.08], ["pierce", -8, 1.04],
	["nick", -8, .89], ["pierce", -7, .95], ["nick", -6, .83], ["avalanche", -4, 1.0],
]

static func play(voice:AudioStreamPlayer, key:String, db:float, pitch:=1.0) -> void:
	voice.stream = load(ROOT + key + ".wav")
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.play()

static func advance(voice:AudioStreamPlayer, p) -> void:
	var start:int = p.moves[p.move].start
	match p.move:
		5:
			if p.age == start:
				play(voice, WINDS[0][0], WINDS[0][2])
			elif p.confirmed and p.hits > 0 and p.hits < WINDS.size():
				# Anchor to the actual previous contact, including late starters.
				var next:Array = WINDS[p.hits]
				if p.age - p.last_hit == RULES.GAP - next[1]:
					play(voice, next[0], next[2])
		4:
			if p.age == 3:
				play(voice, "whorl", -15)
			elif p.age == start - 9:
				play(voice, "dive", -11)
		8:
			if p.spear_counter and p.age == 1:
				play(voice, "whorl", -14)
			elif p.age == start - 3:
				play(voice, "thrust", -9)
		2, 3:
			if p.age == 1:
				play(voice, "whorl" if p.move == 2 else "wheel", -14)
		1, 6, 7:
			if p.age == start - 3:
				play(voice, "thrust", -11 if p.move == 7 else -13)

static func impact(arena, move:int, hits:int) -> void:
	var voice:AudioStreamPlayer = arena.hit_voices[arena.next_voice]
	arena.hit_sound = voice
	arena.next_voice = (arena.next_voice + 1) % arena.hit_voices.size()
	var trim := -3.0 if arena.duel.impacts.size() > 1 else 0.0
	match move:
		5:
			var note:Array = CONTACTS[clampi(hits - 1, 0, CONTACTS.size() - 1)]
			play(voice, note[0], note[1] + trim, note[2])
		4: play(voice, "strike", -5.0 + trim)
		8: play(voice, "strike", -7.0 + trim, 1.16)
		7: play(voice, "pierce", -6.0 + trim, .87)
		2, 6: play(voice, "pierce", -8.0 + trim, 1.11)
		_: play(voice, "nick", -8.0 + trim, .93 if move == 3 else 1.05)
