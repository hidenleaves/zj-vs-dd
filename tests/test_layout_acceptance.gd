extends "res://tests/test_mobile_combat.gd"
## Godot --script res://tests/test_layout_acceptance.gd -- --mobile-preview
## Editor, disk and gameplay tests share a temporary path, never the player's layout.
var config_path := "user://acceptance-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
var layout_script
var editor
var draws := 0

func run() -> void:
	root.get_node("NetRoom").block_auto = true
	root.get_node("VersionClient").checked = true
	root.get_node("MatchLog").recording_enabled = false
	if not root.get_node("MobileDisplay").preview:
		printerr("Pass -- --mobile-preview to the editor build")
		quit(1)
		return
	for i in 12:
		await process_frame
	if not "--rates-only" in OS.get_cmdline_user_args():
		layout_script = load("res://scripts/mobile/pad_layout.gd")
		await editor_flow()
		await touch_flow()
	await rate_flow()
	if layout_script:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(config_path))
		check(not FileAccess.file_exists(config_path), "temporary layout cleanup")
	print("LAYOUT_ACCEPTANCE checks=",checks," failures=",failures)
	quit(int(failures != 0))

func open_editor() -> void:
	editor = load("res://scripts/mobile/layout_editor.gd").new()
	editor.layout = layout_script.new(config_path)
	root.add_child(editor)
	await process_frame

func click(point: Vector2) -> void:
	touch(3,point,true)
	touch(3,point,false)

func action(key: String) -> void:
	click(editor.action_rect(key).get_center())

func drag(from:Vector2, to:Vector2) -> void:
	touch(3,from,true)
	var event := InputEventScreenDrag.new()
	event.index = 3
	event.position = to
	event.relative = to - from
	root.push_input(event,true)
	touch(3,to,false)

func editor_flow() -> void:
	label = "editor"
	await open_editor()
	var draft = editor.layout
	var start: Vector2 = draft.center("attack")
	var guard: Vector2
	var target := Vector2(388,204)
	check(draft.slot == 0 and editor.selected == "attack", "defaults")
	action("slot1")
	guard = draft.center("guard")
	drag(draft.center("attack"),target)
	check(draft.slot == 1 and draft.center("attack").is_equal_approx(target), "touch drag")
	action("scale")
	action("opacity")
	check(draft.scale_for("attack") > 1.0 and draft.opacity("attack") < .9, "size and opacity")
	action("swap")
	click(guard)
	check(draft.center("attack").is_equal_approx(guard) and draft.center("guard").is_equal_approx(target), "swap")
	action("slot2")
	var wide: Vector2 = draft.center("attack")
	action("mirror")
	check(is_equal_approx(draft.center("attack").x,640.0-wide.x), "mirror")
	action("reset")
	check(draft.center("attack").is_equal_approx(wide), "reset active only")
	action("slot0")
	check(draft.center("attack").is_equal_approx(start), "first slot unchanged")
	action("slot1")
	click(target)
	action("hidden")
	check(draft.hidden("guard"), "hide guard")
	action("save")
	await process_frame
	check(not is_instance_valid(editor), "save closes editor")
	var saved = layout_script.new(config_path)
	check(saved.slot == 1 and saved.center("attack").is_equal_approx(guard), "saved active preset")
	check(saved.hidden("guard") and saved.center("guard").is_equal_approx(target), "saved hidden key")
	check(is_equal_approx(saved.opacity("attack"),draft.opacity("attack")), "saved opacity")
	await open_editor()
	action("reset")
	action("cancel")
	await process_frame
	check(not is_instance_valid(editor), "cancel closes editor")
	check(layout_script.new(config_path).hidden("guard"), "cancel did not persist reset")
	print("LAYOUT_EDITOR checks=",checks," failures=",failures)

func touch_flow() -> void:
	label = "runtime"
	pad = load("res://scripts/mobile/touch_pad.gd").new()
	pad.settings_path = config_path + ".pad"
	pad.layout = layout_script.new(config_path)
	root.add_child(pad)
	await process_frame
	var layout = pad.layout
	pad.set_mode(1,false)
	check(pad.button_center("attack").is_equal_approx(layout.center("attack")), "live button center")
	click(layout.center("attack"))
	check(pad.read_intent().attack and not pad.read_intent().attack, "one edge per tap")
	click(Vector2(570,302))
	check(not pad.read_intent().attack, "no stale hitbox")
	click(layout.center("guard"))
	check(not pad.read_intent().guard, "hidden key disabled")
	layout.set_hidden("guard",false)
	touch(1,layout.center("guard"),true)
	check(pad.read_intent().guard, "restored guard")
	layout.select_slot(2)
	check(not pad.read_intent().guard, "no hold across presets")
	touch(1,layout.center("guard"),false)
	layout.mirror()
	for mode in [0,1,2]:
		pad.set_mode(mode,false)
		var origin: Vector2 = layout.center("stick")
		touch(0,origin,true)
		var event := InputEventScreenDrag.new()
		event.index = 0
		event.relative = Vector2(36,0)
		event.position = origin + event.relative
		root.push_input(event,true)
		touch(1,layout.center("attack"),true)
		var intent: Dictionary = pad.read_intent()
		check(intent.axis == 1 and intent.attack, "mirrored two-finger mode %d" % mode)
		pad.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		intent = pad.read_intent()
		check(intent.axis == 0 and not intent.attack, "focus cleanup")
	layout.reset_slot()
	layout.move("attack",Vector2(-500,900))
	var pos: Vector2 = layout.center("attack")
	check(pos.x >= 31 and pos.y <= 329, "safe clamping")
	layout.select_slot(-1)
	layout.select_slot(3)
	check(layout.slot == 2, "invalid slots ignored")
	pad.queue_free()
	await process_frame
	print("LAYOUT_PAD checks=",checks," failures=",failures)

func rendered() -> void:
	draws += 1

func rate_flow() -> void:
	label = "physics"
	var game = root.get_node("GameInput")
	game.solo = true
	game.training = true
	var config := Match.create(1, [[0],[1]], 0,1)
	var resources := {}
	for path in Loader.paths(config,false):
		resources[path] = load(path)
	check(game.submit_match(config,resources,false), "training ticket")
	arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	pad = arena.touch_pad
	var baseline := []
	var original := Engine.max_fps
	var options = root.get_node("MobileDisplay").options
	var original_cap: int = options.cap
	var original_quality: int = options.quality
	process_frame.connect(rendered)
	for cap in [30,60,90,120]:
		options.set_cap(cap,false)
		options.set_quality([0,1,2,2][[30,60,90,120].find(cap)],false)
		check(options.cap == cap and Engine.max_fps == cap, "applied cap")
		for i in 18:
			await physics_frame
		arena._restart()
		pad = arena.touch_pad
		if layout_script:
			pad.layout = layout_script.new(config_path)
			check(pad.button_center("attack").is_equal_approx(Vector2(135,314)), "training uses saved hitbox")
		pad.set_mode(1,false)
		var trace := []
		var first := Time.get_ticks_usec()
		draws = 0
		var actor = arena.players[0]
		var moved := false
		var hit := false
		var start_x: int = actor.x
		var right: Vector2 = pad.button_center("stick") + Vector2(36,0)
		for i in 120:
			match i:
				0: touch(0,right,true)
				12: touch(0,right,false)
				20: button("attack",true)
				23: button("attack",false)
			await physics_frame
			moved = moved or actor.x > start_x
			hit = hit or actor.state == actor.State.ATTACK
			trace.append([actor.x,actor.y,actor.state,actor.move,arena.duel.tick])
		var seconds := (Time.get_ticks_usec() - first) / 1000000.0
		var fps := draws / seconds
		var hz := 120.0 / seconds
		print("RATE cap=%d render=%.2f physics=%.2f trace=%d" % [cap,fps,hz,hash(trace)])
		check(moved and hit, "movement and attack at %d" % cap)
		check(Engine.physics_ticks_per_second == 60 and absf(hz-60) < 3.0, "physics 60 at %d" % cap)
		check(absf(fps-cap) <= cap * .08, "render cap %d" % cap)
		if baseline.is_empty(): baseline = trace
		for step in trace.size():
			if trace[step]!=baseline[step]:
				print("DIFF ",step,baseline[step],trace[step])
				break
		check(trace == baseline,"same state each physics tick at %d" % cap)
	process_frame.disconnect(rendered)
	options.set_quality(original_quality,false)
	options.set_cap(original_cap,false)
	Engine.max_fps = original
	await Teardown.release(arena,arena)
