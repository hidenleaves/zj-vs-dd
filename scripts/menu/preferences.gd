extends RefCounted
## One shared menu configuration. Keep existing user settings compatible.
const SETTINGS_PATH := "user://menu_settings.cfg"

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
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN \
		if bool(values["fullscreen"]) \
		else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	for key: String in values.keys():
		var fallback: Variant = values[key]
		values[key] = config.get_value("menu", key, fallback)


func save() -> void:
	var config := ConfigFile.new()
	for key: String in values.keys():
		config.set_value("menu", key, values[key])
	config.save(SETTINGS_PATH)




func initialize() -> void:
	_load_settings()
	_ensure_audio_buses()
	apply_audio()
	GameInput.ai_level = clampi(int(values["ai_level"]), 0, GameInput.AI_LEVEL_NAMES.size() - 1)
