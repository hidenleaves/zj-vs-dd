extends SceneTree

const Fighter = preload("res://scripts/combat/fighter.gd")

var arena
var label: Label


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var prefs := root.get_node("GameInput")
	prefs.solo = false
	prefs.roster = [3, 3]
	prefs.xuanling = [false, false]
	prefs.shake = false
	prefs.flash = false
	var scene := load("res://scenes/arena.tscn") as PackedScene
	arena = scene.instantiate()
	root.add_child(arena)
	await process_frame
	arena.set_physics_process(false)
	arena.players[0].x = 70
	arena.players[1].x = 570
	_build_overlay()
	for frame in 15:
		arena._advance_match([{}, {}])
		await physics_frame
	for frame in 90:
		var p = arena.players[0]
		var attack := false
		if frame == 0:
			attack = true
		elif p.state == Fighter.State.ATTACK:
			var spec: Dictionary = p.moves[p.move]
			var link_start := int(spec.get("link_start", spec.start + spec.active))
			var link_end := int(spec.get("link_end", spec.start + 7))
			attack = p.move in [1, 2, 3, 10] and p.age >= link_start and p.age <= link_end
		arena._advance_match([{"attack": attack}, {}])
		label.text = "砚秋空挥连段 · 当前招式=%s 年龄=%d · 对手未受击=%s" % [
			str(arena.players[0].move) if arena.players[0].state == Fighter.State.ATTACK else "收招",
			arena.players[0].age,
			str(arena.players[1].health == 100),
		]
		await physics_frame
	for frame in 20:
		await physics_frame
	print("YANQIU_WHIFF_VIDEO_OK")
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
	style.bg_color = Color(0.02, 0.035, 0.07, 0.88)
	style.border_color = Color(0.96, 0.74, 0.38, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	label = Label.new()
	label.position = Vector2(10, 4)
	label.custom_minimum_size = Vector2(584, 24)
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color("fff3dc"))
	panel.add_child(label)
