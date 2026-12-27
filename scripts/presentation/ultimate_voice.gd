extends AudioStreamPlayer
## The cast track is the warning. Keep it independent of hit and release effects.
const Roster = preload("res://scripts/characters/roster.gd")
const CAST := ["xuanling", "yanqiu", "zj", "naruto", "xuanyi", "qingya", "boxer", "yanchi", "shenbaiye"]
const VOICES := "res://assets/audio/combat/voices/"
const DRAW := "shenbaiye_draw"
const RETURN := "shenbaiye_return"
var _line_id := ""
var clips := {}
var effects_bus: StringName
var gain: Tween
var ending: Tween

# End of the last spoken syllable in the original 24 kHz takes. The rest
# is room decay ("剑来") or padding ("翻江倒海"). Keep the source WAVs intact.
const SPOKEN_END := {"qingya": 1.640, "yanqiu": 1.730}
const MIXER_GRACE := 0.18
var _cut_time := 0.0
var _cut_age := 0

func _ready() -> void:
	bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	effects_bus = StringName("BattleFX_" + str(get_instance_id()))
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, effects_bus)
	AudioServer.set_bus_send(index, bus)
	if AudioServer.get_bus_index("CastVoice")>=0:bus=&"CastVoice"
	finished.connect(_release)

func prepare(players: Array) -> void:
	clips.clear()
	for fighter in players:
		var id := Roster.character_id(fighter.kind, fighter.spirit)
		if id in CAST and not clips.has(id):
			clips[id] = load(VOICES + id + ".wav")
			if id == "shenbaiye":
				for key in [DRAW, RETURN]:
					clips[key] = load(VOICES + key + ".wav")

func start_line(fighter, versus:=false) -> float:
	if fighter == null:
		reset()
		return 0.0
	return _speak(Roster.character_id(fighter.kind, fighter.spirit), versus)

# A sword draw and a return to Bailu are reactive lines, never attacks.
# Use the same channel so a mirror cannot double up and casts take priority.
func start_shift(drawing: bool) -> float:
	if playing or stream_paused: return 0.0
	return _speak(DRAW if drawing else RETURN, true)

func independent_tail() -> bool:
	# The charge can miss long before the last syllable, and a shift
	# has no attack owner at all. Neither should hold the game clock.
	return _line_id in [DRAW, RETURN, "yanchi", "shenbaiye"]

func continues_into_card(id: String) -> bool:
	return _line_id == id and id in ["yanchi", "shenbaiye"]

func _speak(id: String, versus: bool) -> float:
	reset()
	stream = clips.get(id)
	if stream == null: return 0.0
	_line_id = id
	if id in SPOKEN_END:
		_cut_time = minf(SPOKEN_END[id], stream.get_length()) + AudioServer.get_output_latency()
	volume_db = -2.0
	# The audio mixer can start the line before the first rendered frame
	# after a relay or restart. Leave room for the first consonant now.
	if versus:_set_gain(-3.5)
	play()
	_fade_effects(-4.5, 0.045)
	return stream.get_length()

func advance_line() -> void:
	if _cut_time > 0.0 and _cut_age < ceili((_cut_time + MIXER_GRACE) * 60) and not stream_paused:
		_cut_age += 1

func spoken() -> bool:
	if stream_paused: return false
	if _cut_time <= 0.0: return true
	# Only presentation reads this clock. A paused menu contributes no ticks.
	# Browser sample players can return a zero playhead throughout a take.
	var elapsed := _cut_age / 60.0
	# A mixer buffer can already contain the last syllable one frame
	# before the listener hears it. Never cut on that lookahead.
	if elapsed < _cut_time: return false
	var position := get_playback_position() if playing else 0.0
	if position <= 0.0: return true
	var mixed := position + clampf(AudioServer.get_time_since_last_mix(), 0.0, 1.0 / 60.0)
	return mixed >= _cut_time or elapsed >= _cut_time + MIXER_GRACE

func _fade_effects(target: float, seconds: float) -> void:
	if gain != null: gain.kill()
	var index := AudioServer.get_bus_index(effects_bus)
	if index < 0: return
	gain = create_tween()
	gain.tween_method(_set_gain, AudioServer.get_bus_volume_db(index), target, seconds)

func _set_gain(db: float) -> void:
	var index := AudioServer.get_bus_index(effects_bus)
	if index >= 0: AudioServer.set_bus_volume_db(index, db)

func _release() -> void:
	_fade_effects(0.0, 0.23)

func finish_round() -> void:
	if not playing: return
	ending = create_tween()
	ending.tween_property(self, "volume_db", -45.0, 0.12)
	ending.tween_callback(stop)
	_release()

func reset() -> void:
	_line_id = ""
	_cut_age = 0
	_cut_time = 0.0
	if ending != null: ending.kill()
	ending = null
	if gain != null: gain.kill()
	stop()
	stream = null
	_set_gain(0.0)

func _exit_tree() -> void:
	var index := AudioServer.get_bus_index(effects_bus)
	if index > 0: AudioServer.remove_bus(index)
