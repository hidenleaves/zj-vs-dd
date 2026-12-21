extends RefCounted

# Keep short transitions audible across scene changes without adding an autoload.
static func play(scene: Node, key: String) -> void:
	var host := scene.get_node_or_null("/root/GameInput")
	if host == null:
		return
	var name := "NavigationTick" if key == "tick" else "NavigationCue"
	var voice := host.get_node_or_null(name) as AudioStreamPlayer
	if voice == null:
		voice = AudioStreamPlayer.new()
		voice.name = name
		host.add_child(voice)
	elif key == "tick" and voice.playing and voice.get_playback_position() < 0.045:
		return
	voice.bus = &"SFX"
	voice.volume_db = -13.0 if key == "tick" else -10.0
	voice.stream = load("res://assets/audio/menu/" + key + ".wav")
	voice.play()


const Roster = preload("res://scripts/characters/roster.gd")

const Relay = preload("res://scripts/combat/relay.gd")


static func pick_online(scene: Node, choice: int, side:=0) -> void:
	var slot:=Roster.network_slot(Relay.lead(choice))
	if slot>=0:
		selection(scene,Roster.IDS[slot],side)


static func selection(scene: Node, key: String, side := 0) -> void:
	var host := scene.get_node_or_null("/root/GameInput")
	if host == null: return
	var lane := "Selection%d" % side
	if key == "lock" or key == "open":
		lane = "SelectionTransition"
	_retire(host.get_node_or_null(lane) as AudioStreamPlayer)
	if key == "lock":
		for i in 2:
			_retire(host.get_node_or_null("Selection%d" % i) as AudioStreamPlayer)
	var voice := AudioStreamPlayer.new()
	voice.name = lane
	voice.bus = &"SFX"
	voice.volume_db = -9.0 if key == "lock" else -11.0
	voice.stream = load("res://assets/audio/select/"+key+".wav")
	host.add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

static func _retire(voice: AudioStreamPlayer) -> void:
	if not is_instance_valid(voice): return
	voice.name = "Fade%d" % voice.get_instance_id()
	var fade := voice.create_tween()
	fade.tween_property(voice,"volume_db",-54.0,0.035)
	fade.tween_callback(voice.queue_free)
