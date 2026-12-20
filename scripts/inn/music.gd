extends Node
## Chapter-local score and mixer. Preserve the user's global duel mix.
const PATH = "res://assets/inn/audio/"
const FILE = "user://inn_mix.cfg"
# The last three sends are scoped to this scene and removed on exit.
const VOICE=&"Voice"
const INTERFACE=&"UI"
const AIR=&"Ambience"
const BUSES = ["Master","Music",AIR,"SFX",VOICE,INTERFACE]
const MAP = {
	"dream":["dream","wind"], "room":["inn","inn"], "hall":["inn","inn"],
	"town":["river","brook"], "path":["river","woods"], "grove":["hidden","brook"],
	"temple":["ruin","night"], "shrine":["ruin","wind"], "vault":["hidden","vault"],
	"roof":["dream","night"], "fight":["fight","wind"], "boss":["boss","night"],
	"phase":["phase","wind"], "end":["end","wind"],
	"kitchen":["inn","hearth"],"gallery":["lantern","inn"],"eaves":["lantern","night"],
	"ferry":["river","brook"],"night":["lantern","night"],"rain":["lantern","rain"],
	"red":["dream","wind"],"mistnight":["river","night"],"mistred":["dream","brook"],
	"fog":["river","brook"],"library":["ruin","wind"],"engine":["hidden","vault"]
}
var saved := {}
var added := []
var config := ConfigFile.new()
var tracks := {}
var voices := []
var duck_name:StringName
var duck_db=0.
var voice_line:AudioStreamPlayer
var story_fx:AudioStreamPlayer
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
	# This send belongs only to our chapter players. Never animate user sliders.
	duck_name=StringName("ScrollScore"+str(get_instance_id()))
	AudioServer.add_bus()
	var local_index=AudioServer.bus_count-1
	AudioServer.set_bus_name(local_index,duck_name)
	AudioServer.set_bus_send(local_index,&"Music")
	added.push_front(duck_name)
	tracks["Music"]=[_player(duck_name),_player(duck_name)]
	tracks[AIR]=[_player(AIR),_player(AIR)]
	for i in 8:
		voices.append(_player("SFX"))

func _process(dt:float):
	var voice_bus=AudioServer.get_bus_index(VOICE)
	var voiced=is_instance_valid(voice_line) and voice_line.playing and voice_line.bus==VOICE and voice_bus>=0 and not AudioServer.is_bus_mute(voice_bus)
	var depth=-5. if voiced else -3.8 if is_instance_valid(story_fx) and story_fx.playing else 0.
	if is_equal_approx(duck_db,depth):return
	duck_db=move_toward(duck_db,depth,dt*(38. if voiced else 9.))
	var bus=AudioServer.get_bus_index(duck_name)
	if bus>=0:AudioServer.set_bus_volume_db(bus,duck_db)

func place(site:String,f:Dictionary,loops:int):
	if site=="inn":
		var season=f.get("ferry_time",["dusk","night","rain","red"][loops%4])
		play(season if season in ["night","rain","red"] else "ferry")
	elif site=="path":
		var hour=f.get("brook_time","clear")
		play(hour if hour in ["mistred","mistnight","fog"] else "path")
	elif site=="altar_roof":play("roof")
	elif site=="cave":play("grove")
	else:play(site)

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

func _player(bus:StringName) -> AudioStreamPlayer:
	assert(AudioServer.get_bus_index(bus)>=0,"Chapter mix missing %s"%bus)
	var p := AudioStreamPlayer.new()
	add_child(p)
	p.bus=bus
	return p

func play(area:String) -> void:
	if not MAP.has(area):return
	room=area
	var fighting=area in ["boss","fight","phase"]
	var score=.31 if fighting else .245 if MAP[room][0]=="lantern" else .28
	var natural=.115 if fighting else .094 if area=="kitchen" else .106 if area=="rain" else .2
	_mix("Music","song_"+MAP[room][0],score)
	_mix(AIR,"air_"+MAP[room][1],natural)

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

func end_cue():
	# A skipped scene must not leave its weather over the next one.
	if not is_instance_valid(story_fx):return
	var old=story_fx
	story_fx=null
	if not old.playing:return
	var tail=create_tween()
	old.set_meta("tail",tail)
	tail.tween_property(old,"volume_linear",0.,.21)
	tail.tween_callback(old.stop)

func cue(id:String) -> void:
	var step := id=="step"
	if id.is_empty():return
	if step:
		id="wood" if room in ["room","hall","gallery","library","kitchen"] else "grass" if room in ["path","grove","fog","mistred","mistnight"] else "stone"
	var f := PATH+id+".wav"
	if not ResourceLoader.exists(f):return
	var ui := id in ["speech","open","close","ok","move","save"]
	for p in voices:
		if p.playing: continue
		if p.has_meta("tail"):
			p.get_meta("tail").kill()
			p.remove_meta("tail")
		if id in ["heartbeat","unspoken","muffled","rainfall","paired","waken","pressure","pour","daybreak","split","tinkle","copperglint","wetbrush"]:
			end_cue()
			story_fx=p
		p.bus=INTERFACE if ui else &"SFX"
		p.stream=load(f)
		p.volume_db=-23 if id=="speech" else -20 if step or id=="move" else -15 if ui else -12
		if id in ["paper","pot","hinge","charcoal","twine","daybreak"]:p.volume_db=-17.
		if id in ["heartbeat","unspoken","pour","tinkle","rainfall","abacus","blockwood","jade"]:p.volume_db=-15.
		if id in ["paired","split"]:p.volume_db=-10.
		if id in ["copperglint","wetbrush"]:p.volume_db=-15.
		if id=="spilt":p.volume_db=-19.
		p.pitch_scale=rng.randf_range(.94,1.06) if step or id in ["speech","paper","hinge"] else 1.
		p.play()
		break

func laugh():
	for player in voices:
		if not player.playing:
			player.stream=load("res://assets/audio/combat/voices/xuanyi.wav")
			player.bus=VOICE
			player.volume_db=-8
			player.pitch_scale=1.
			voice_line=player
			player.play()
			return
