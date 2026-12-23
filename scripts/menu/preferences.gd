extends RefCounted
## One shared menu configuration. Keep existing user settings compatible.
const SETTINGS_PATH := "user://menu_settings.cfg"

var settings_path:=SETTINGS_PATH

var values := {
	"master_volume": 0.82,
	"music_volume": 0.68,
	"sfx_volume": 0.84,
	"fullscreen": false,
	"shake_enabled": true,
	"flash_enabled": true,
	"ai_level": 1,
}


func _ensure_audio_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")


func apply_audio() -> void:
	_set_bus_volume("Master", float(values["master_volume"]))
	_set_bus_volume("Music", float(values["music_volume"]))
	_set_bus_volume("SFX", float(values["sfx_volume"]))


func _set_bus_volume(bus_name: String, linear_value: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, linear_value <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear_value, 0.001)))


func apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("android"):
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN \
		if bool(values["fullscreen"]) \
		else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(settings_path) != OK:
		return
	for key: String in values.keys():
		var fallback: Variant = values[key]
		var saved:Variant=config.get_value("menu",key,fallback)
		if fallback is bool:
			if saved is bool:values[key]=saved
		elif (saved is float or saved is int) and is_finite(float(saved)):
			if key=="ai_level":values[key]=clampi(int(saved),0,GameInput.AI_LEVEL_NAMES.size()-1)
			else:values[key]=clampf(float(saved),0.,1.)


func save() -> Error:
	var config := ConfigFile.new()
	for key: String in values.keys():
		config.set_value("menu", key, values[key])
	return config.save(settings_path)


func can_restore(args:PackedStringArray,driver:String,web:bool)->bool:
	if driver=="headless" or web:return false
	for option in ["--windowed","-w","--fullscreen","-f","--maximized","--resolution","--position","--editor","--script","-s","--write-movie","--embed-subwindows"]:
		if option in args:return false
	return true


func initialize(primary_window:=false) -> void:
	_load_settings()
	_ensure_audio_buses()
	apply_audio()
	GameInput.shake=bool(values.shake_enabled)
	GameInput.flash=bool(values.flash_enabled)
	if primary_window and not GameInput.window_initialized:
		GameInput.window_initialized=true
		if can_restore(OS.get_cmdline_args(),DisplayServer.get_name(),OS.has_feature("web")) and bool(values.fullscreen):
			apply_window_mode()
		elif DisplayServer.get_name()!="headless":
			values.fullscreen=DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	GameInput.ai_level = clampi(int(values["ai_level"]), 0, GameInput.AI_LEVEL_NAMES.size() - 1)
