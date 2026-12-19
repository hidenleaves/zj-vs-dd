extends AudioStreamPlayer

const STAGES := ["neon", "street", "corridor", "rooftop", "altar", "terminal"]
const LEVELS := [-16.0,-16.5,-17.0,-18.0,-17.5,-16.5]
var level := -16.0
var fade: Tween

func begin(map_id: int) -> void:
	silence()
	var slot := clampi(map_id,0,STAGES.size()-1)
	var sound := load("res://assets/audio/ambience/"+STAGES[slot]+".ogg") as AudioStreamOggVorbis
	if sound == null: return
	sound.loop = true
	stream = sound
	bus = &"SFX"
	level = LEVELS[slot]
	volume_db = -50.0
	play()
	fade = create_tween()
	fade.tween_property(self,"volume_db",level,0.75).set_trans(Tween.TRANS_SINE)

func duck(duration := 0.0) -> void:
	if not playing: return
	if fade != null: fade.kill()
	fade = create_tween()
	fade.tween_property(self,"volume_db",minf(level-9.0,volume_db),0.055)
	fade.tween_interval(maxf(0.55, duration - 0.055))
	fade.tween_property(self,"volume_db",level,0.82).set_trans(Tween.TRANS_SINE)

func recover() -> void:
	if not playing: return
	if fade != null: fade.kill()
	fade = create_tween()
	fade.tween_property(self, "volume_db", level, 0.55).set_trans(Tween.TRANS_SINE)

func silence() -> void:
	if fade != null: fade.kill()
	stop()
