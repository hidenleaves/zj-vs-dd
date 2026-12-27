extends RefCounted
## Render preferences only. Never set physics_ticks_per_second or time_scale.
const CAPS:=[30,60,90,120,165]
const FEATURES:=["particles","trails","motion","light","glow"]
const PRESETS:=[[false,false,false,false,false],[true,true,true,false,false],[true,true,true,true,true]]
var cap:=60
var quality:=2
var particles:=true
var trails:=true
var motion:=true
var light:=true
var glow:=true
var show_fps:=false
var show_link:=true
var voice:=1.
var path:="user://mobile_video.cfg"
var rate:=-1.
var active:=false

func start(file:="user://mobile_video.cfg") -> void:
	active=true
	path=file
	var cfg:=ConfigFile.new()
	if cfg.load(path)==OK:
		var q=cfg.get_value("video","quality",2)
		if q is int and q in [0,1,2,3]:quality=q
		var limit=cfg.get_value("video","cap",60)
		if limit is int and limit in CAPS:cap=limit
		for key in FEATURES+["show_fps","show_link"]:
			var flag=cfg.get_value("video",key,get(key))
			if flag is bool:set(key,flag)
		var gain=cfg.get_value("audio","voice",1.)
		if (gain is float or gain is int) and is_finite(gain):voice=clampf(gain,0.,1.)
	if quality<3:set_quality(quality,false)
	if DisplayServer.get_name()!="headless":
		rate=DisplayServer.screen_get_refresh_rate()
		if not "--max-fps" in OS.get_cmdline_args():set_cap(cap,false)
	set_voice(voice,false)

func save() -> Error:
	var cfg:=ConfigFile.new()
	for key in FEATURES+["show_fps","show_link","quality","cap"]:
		cfg.set_value("video",key,get(key))
	cfg.set_value("audio","voice",voice)
	return cfg.save(path)

func set_cap(value:int,persist:=true) -> void:
	if value not in CAPS:return
	cap=value
	Engine.max_fps=value
	if persist:save()

func set_quality(value:int,persist:=true) -> void:
	if value<0 or value>3:return
	quality=value
	if quality<3:
		for i in FEATURES.size():set(FEATURES[i],PRESETS[value][i])
	if persist:save()

func set_voice(value:float,persist:=true) -> void:
	voice=clampf(value,0.,1.)
	var index:=AudioServer.get_bus_index("CastVoice")
	if index<0:
		index=AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(index,"CastVoice")
	# On desktop the declared voice lane follows the SFX slider. On mobile
	# it has its own saved slider, independent of effects and ducking.
	AudioServer.set_bus_send(index,"Master")
	AudioServer.set_bus_mute(index,voice<.001)
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(.001,voice)))
	if persist:save()
