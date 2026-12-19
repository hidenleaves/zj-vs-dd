extends AudioStreamPlayer
## The cast track is the warning. Keep it independent of hit and release effects.
const Roster = preload("res://scripts/characters/roster.gd")
const CAST := ["xuanling", "yanqiu", "zj", "naruto", "xuanyi", "qingya", "boxer"]
var clips := {}
var effects_bus: StringName
var gain: Tween
var ending: Tween

func _ready() -> void:
	bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	effects_bus = StringName("BattleFX_" + str(get_instance_id()))
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, effects_bus)
	AudioServer.set_bus_send(index, bus)
	finished.connect(_release)

func prepare(players: Array) -> void:
	clips.clear()
	for fighter in players:
		var id := Roster.character_id(fighter.kind, fighter.spirit)
		if id in CAST and not clips.has(id):
			clips[id] = load("res://assets/audio/combat/voices/" + id + ".wav")

func start_line(fighter) -> float:
	reset()
	if fighter == null: return 0.0
	var id := Roster.character_id(fighter.kind, fighter.spirit)
	stream = clips.get(id)
	if stream == null: return 0.0
	volume_db = -2.0
	play()
	_fade_effects(-4.5, 0.045)
	return stream.get_length()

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
	if ending != null: ending.kill()
	ending = null
	if gain != null: gain.kill()
	stop()
	stream = null
	_set_gain(0.0)

func _exit_tree() -> void:
	var index := AudioServer.get_bus_index(effects_bus)
	if index > 0: AudioServer.remove_bus(index)
