extends Node
## Chapter-local score and mixer. Preserve the user's global duel mix.
const PATH = "res://assets/inn/audio/"
const FILE = "user://inn_mix.cfg"
const BUSES = ["Master","Music","Ambience","SFX","Voice","UI"]
const MAP = {
	"dream":["dream","wind"], "room":["inn","inn"], "hall":["inn","inn"],
	"town":["river","brook"], "path":["river","woods"], "grove":["hidden","brook"],
	"temple":["ruin","night"], "shrine":["ruin","wind"], "vault":["hidden","vault"],
	"roof":["dream","night"], "fight":["fight","wind"], "boss":["boss","night"],
	"phase":["phase","wind"], "end":["end","wind"]
}
var saved := {}
var added := []
var config := ConfigFile.new()
var tracks := {}
var voices := []
var room := ""
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	config.load(FILE)
	for bus in BUSES:
		var i := AudioServer.get_bus_index(bus)
		if i<0:
			AudioServer.add_bus()
			i=AudioServer.bus_count-1
			AudioServer.set_bus_name(i,bus)
			AudioServer.set_bus_send(i,"Master")
			added.append(bus)
		else:
			saved[bus]=[AudioServer.get_bus_volume_db(i),AudioServer.is_bus_mute(i)]
		if config.has_section_key("gain",bus):
			_gain(i,clampi(int(config.get_value("gain",bus)),0,100))
	for bus in ["Music","Ambience"]:
		tracks[bus]=[_player(bus),_player(bus)]
	for i in 8:
		voices.append(_player("SFX"))

func _exit_tree() -> void:
	for bus in saved:
		var i := AudioServer.get_bus_index(bus)
		if i>=0:
			AudioServer.set_bus_volume_db(i,saved[bus][0])
			AudioServer.set_bus_mute(i,saved[bus][1])
	for bus in added:
		var i := AudioServer.get_bus_index(bus)
		if i>0: AudioServer.remove_bus(i)

func _gain(i:int,value:int) -> void:
	AudioServer.set_bus_volume_db(i,linear_to_db(maxf(.001,value*.01)))
	AudioServer.set_bus_mute(i,value==0)

func adjust(index:int,delta:int) -> int:
	var bus:String=BUSES[index]
	var i := AudioServer.get_bus_index(bus)
	var old := 0 if AudioServer.is_bus_mute(i) else roundi(db_to_linear(AudioServer.get_bus_volume_db(i))*100)
	var value := clampi(old+delta,0,100)
	if delta:
		_gain(i,value)
		config.set_value("gain",bus,value)
		config.save(FILE)
	return value

func _player(bus:String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	add_child(p)
	p.bus=bus
	return p

func play(area:String) -> void:
	if not MAP.has(area):return
	room=area
	_mix("Music","song_"+MAP[room][0],.31 if area in ["boss","fight","phase"] else .28)
	_mix("Ambience","air_"+MAP[room][1],.115 if area in ["boss","fight","phase"] else .20)

func _mix(bus:String,id:String,gain:float) -> void:
	var f := PATH+id+".ogg"
	var pair:Array=tracks[bus]
	var old:AudioStreamPlayer=pair[0]
	if old.stream and old.stream.resource_path==f:
		if old.get_meta("target",0.)!=gain:
			old.get_meta("fade").kill()
			var ramp := create_tween()
			old.set_meta("fade",ramp)
			old.set_meta("target",gain)
			ramp.tween_property(old,"volume_linear",gain,.75)
		return
	var next:AudioStreamPlayer=pair[1]
	var stream := load(f) as AudioStreamOggVorbis
	if not stream:return
	stream.loop=true
	for p in pair:
		if p.has_meta("fade"): p.get_meta("fade").kill()
	pair.reverse()
	if not next.playing or next.stream!=stream:
		next.stream=stream
		next.volume_linear=0.
		next.play()
	var fade := create_tween()
	next.set_meta("fade",fade)
	next.set_meta("target",gain)
	fade.tween_property(next,"volume_linear",gain,1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if old.playing:
		var out := create_tween()
		old.set_meta("fade",out)
		out.tween_property(old,"volume_linear",0.,1.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		out.tween_callback(old.stop)

func cue(id:String) -> void:
	var step := id=="step"
	if step:
		id="wood" if room in ["room","hall"] else "grass" if room in ["path","grove"] else "stone"
	var f := PATH+id+".wav"
	if not ResourceLoader.exists(f):return
	var ui := id in ["speech","open","close","ok","move","save"]
	for p in voices:
		if p.playing: continue
		p.bus="UI" if ui else "SFX"
		p.stream=load(f)
		p.volume_db=-23 if id=="speech" else -20 if step or id=="move" else -15 if ui else -12
		p.pitch_scale=rng.randf_range(.89,1.13) if step or id=="speech" else 1.
		p.play()
		break

func laugh():
	for player in voices:
		if not player.playing:
			player.stream=load("res://assets/audio/combat/voices/xuanyi.wav")
			player.bus="Voice"
			player.volume_db=-8
			player.pitch_scale=1.
			player.play()
			return
