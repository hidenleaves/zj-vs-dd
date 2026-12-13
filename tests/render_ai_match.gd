extends SceneTree

const AI = preload("res://scripts/combat/ai_controller.gd")

const CHARACTER_KIND := [0, 1, 0, 2, 3]
const CHARACTER_NAME := ["ZJ", "拳术师", "玄铃", "鸣人", "砚秋"]

var character := 0
var expert_level := 3
var master_level := 4
var seed_value := 14001
var max_frames := 3600
var arena
var expert
var master
var trace_label: Label
var result_hold := 0


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var pair := argument.split("=", false, 1)
		if pair.size() != 2:
			continue
		match String(pair[0]).trim_prefix("--"):
			"character":
				character = clampi(int(pair[1]), 0, 4)
			"seed":
				seed_value = maxi(1, int(pair[1]))
			"max-frames":
				max_frames = maxi(120, int(pair[1]))
	call_deferred("run")


func run() -> void:
	var prefs := root.get_node("GameInput")
	var kind := int(CHARACTER_KIND[character])
	var spirit := character == 2
	prefs.solo = false
	prefs.roster = [kind, kind]
	prefs.xuanling = [spirit, spirit]
	prefs.shake = false
	prefs.flash = false
	var arena_scene := load("res://scenes/arena.tscn") as PackedScene
	if arena_scene == null:
		printerr("Arena scene failed to load")
		quit(2)
		return
	arena = arena_scene.instantiate()
	root.add_child(arena)
	await process_frame
	if arena == null or not arena.has_method("_advance_match"):
		printerr("Arena did not initialize")
		quit(3)
		return
	arena.set_physics_process(false)
	expert = AI.new(0, expert_level, seed_value * 2 + 3)
	master = AI.new(1, master_level, seed_value * 2 + 11)
	_build_overlay()
	var frames := 0
	while arena.duel.result == "" and frames < max_frames:
		var expert_input: Dictionary = expert.think(arena.duel)
		var master_input: Dictionary = master.think(arena.duel)
		arena._advance_match([expert_input, master_input])
		_update_overlay()
		frames += 1
		await physics_frame
	while result_hold < 45:
		result_hold += 1
		await physics_frame
	print(
		"AI_VIDEO_RESULT character=%s seed=%d frames=%d result=%s expert=%d master=%d"
		% [CHARACTER_NAME[character], seed_value, frames, arena.duel.result,
			arena.players[0].health, arena.players[1].health]
	)
	arena.stop_audio()
	quit(0)


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	root.add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 82)
	panel.custom_minimum_size = Vector2(604, 34)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.035, 0.07, 0.86)
	style.border_color = Color(0.55, 1.0, 0.84, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	trace_label = Label.new()
	trace_label.position = Vector2(10, 4)
	trace_label.custom_minimum_size = Vector2(584, 24)
	trace_label.add_theme_font_size_override("font_size", 10)
	trace_label.add_theme_color_override("font_color", Color("eafff8"))
	panel.add_child(trace_label)
	_update_overlay()


func _update_overlay() -> void:
	if trace_label == null:
		return
	var trace: Dictionary = master.last_trace
	var action := String(trace.get("action", &"wait"))
	var reason := String(trace.get("reason", "observe"))
	var forecast: Dictionary = trace.get("forecast", {})
	var prediction: Dictionary = trace.get("prediction", {})
	var info := "大师 · %s  VS  专家 · %s   动作=%s  依据=%s" % [
		CHARACTER_NAME[character],
		CHARACTER_NAME[character],
		action,
		reason,
	]
	if not forecast.is_empty():
		info += "   起手剩余=%d帧" % int(forecast.get("active_in", 0))
	if not prediction.is_empty():
		info += "   习惯预测=%s %.0f%%" % [
			String(prediction.get(&"top", &"wait")),
			float(prediction.get(&"confidence", 0.0)) * 100.0,
		]
	trace_label.text = info
