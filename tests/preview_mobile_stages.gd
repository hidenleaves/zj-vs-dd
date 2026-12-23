extends "res://tests/test_mobile_combat.gd"
## Godot --resolution 1230x540 --script res://tests/preview_mobile_stages.gd -- --mobile-preview
## Requires a real window. Verify the physical window-to-pad transform, not just logical input.
const Stages = Match.Stages
var output := ""
var previous := {}

func run() -> void:
	root.get_node("NetRoom").block_auto = true
	root.get_node("VersionClient").checked = true
	root.get_node("MatchLog").recording_enabled = false
	if DisplayServer.get_name() == "headless" or not root.get_node("MobileDisplay").preview:
		printerr("Requires windowed editor runtime with -- --mobile-preview")
		quit(1)
		return
	output = ProjectSettings.globalize_path("res://").path_join("../logs/stage4-maps").simplify_path()
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		printerr("Cannot create ",output)
		quit(1)
		return
	var game = root.get_node("GameInput")
	game.solo = true
	game.training = true
	for i in 12:
		await process_frame
	for id in Stages.MAP_NAMES.size():
		label = Stages.MAP_NAMES[id]
		var config := Match.create(1, [[0], [1]], id, id + 1)
		var assets := {}
		for path in Loader.paths(config, false):
			assets[path] = load(path)
		if not game.submit_match(config, assets, false):
			check(false, "submit match")
			continue
		arena = load("res://scenes/arena.tscn").instantiate()
		root.add_child(arena)
		for i in 10:
			await physics_frame
		pad = arena.touch_pad
		check(arena.training and arena.duel.map_id == id, "map selected")
		check(arena.duel.platforms == Stages.for_map(id), "stage geometry")
		if is_instance_valid(pad) and pad.is_visible_in_tree():
			await capture(id)
			await exercise()
			completed += 1
		else:
			print("INPUT_STATE focus=",root.has_focus()," paused=",arena.paused," lost=",arena._lost_focus," intro=",arena.intro_active)
			check(false, "touch pad not visible")
		await Teardown.release(arena, arena)
	check(completed == Stages.MAP_NAMES.size(), "all maps")
	print("STAGES cases=",completed," checks=",checks," failures=",failures)
	quit(int(failures != 0))

func capture(id: int) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var size := image.get_size()
	var path := output.path_join("%02d-%s-%dx%d.png" % [id, Stages.SCENERY[id], root.size.x, root.size.y])
	check(image.save_png(path) == OK, "save")
	var signature := hash(image.get_data())
	check(not previous.has(signature), "different image")
	previous[signature] = true
	var edges := [0,0,0,0]
	for side in 2:
		for y in range(0,size.y,4):
			var c := image.get_pixel(3 if side == 0 else size.x - 4,y)
			if c.get_luminance() > 0.015:
				edges[side] += 1
		for x in range(0,size.x,4):
			var c := image.get_pixel(x,3 if side == 0 else size.y - 4)
			if c.get_luminance() > 0.015:
				edges[2 + side] += 1
	print("STAGE ",label," physical=",root.size," captured=",size," logical=",root.get_visible_rect()," edges=",edges," saved=",path)
	check(size == root.size, "full window rendered")
	check(mini(edges[0],edges[1]) > size.y / 24.0, "blank side")
	check(mini(edges[2],edges[3]) > size.x / 24.0, "blank top/bottom")

func physical(index:int, point:Vector2, down:bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = Vector2(root.size) * 0.5 + (point - Vector2(320,180)) * minf(root.size.x / 640.0,root.size.y / 360.0)
	ev.pressed = down
	root.push_input(ev, false)

func exercise() -> void:
	pad.set_mode(1, false)
	var player = arena.players[0]
	var initial: int = player.x
	var right: Vector2 = pad.STICK_CENTER + Vector2(38,0)
	physical(0, right, true)
	for i in 7:
		await physics_frame
	check(player.x > initial, "walk")
	physical(0, right, false)
	await physics_frame
	var attack: Vector2 = pad.button_center("attack")
	physical(1, attack, true)
	for i in 3:
		await physics_frame
	check(player.state == player.State.ATTACK, "attack")
	physical(1, attack, false)
	await physics_frame
	print("STAGE_INPUT ",label," x=",initial,"->",player.x," move=",player.move)
