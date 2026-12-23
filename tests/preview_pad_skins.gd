extends SceneTree
## Render the same frozen Godot battle view for all four pad skins.
## Run at 1920x1080 with -- --mobile-preview [--skin-dir=...].
const Match=preload("res://scripts/combat/match_config.gd")
const Loader=preload("res://scripts/select/match_loader.gd")
const Pad=preload("res://scripts/mobile/touch_pad.gd")
const Teardown=preload("res://tests/support/arena_teardown.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var dir:=ProjectSettings.globalize_path("res://artifacts/skins")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--skin-dir="):dir=arg.trim_prefix("--skin-dir=")
	if DisplayServer.get_name()=="headless" or not root.get_node("MobileDisplay").preview:
		printerr("Use a rendered window with -- --mobile-preview")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	root.get_node("MatchLog").recording_enabled=false
	var game=root.get_node("GameInput")
	game.solo=true
	game.training=false
	var config:=Match.create(3,[[6,4,2],[5,3,0]],0,1)
	var assets:={}
	for path in Loader.paths(config):
		assets[path]=load(path)
	if not game.submit_match(config,assets,false):
		quit(1)
		return
	var arena=load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	for tick in 500:
		await physics_frame
		if not arena.intro_active and arena.touch_pad.visible:break
	if not arena.touch_pad.visible:
		printerr("Touch controls never became visible")
		quit(1)
		return
	# Approach through the actual movement simulation, leaving all six buttons
	# unobstructed in the design comparison. Do not reposition actors manually.
	arena.set_physics_process(false)
	for k in 90:
		if arena.players[1].x-arena.players[0].x<152:break
		arena._advance_match([{axis=1},{axis=-1}])
	arena._advance_match([{},{}])
	await RenderingServer.frame_post_draw
	arena.process_mode=Node.PROCESS_MODE_DISABLED
	var pad:Pad=arena.touch_pad
	pad.set_mode(0,false)
	pad.set_availability(true,true,true)
	pad.set_fighters(arena.hud.projected,arena.hud.projected_height)
	pad.double_tap_dash=false
	pad.vibration=false
	for i in Pad.SKIN_NAMES.size():
		pad.set_skin(i,false)
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		var out:=dir.path_join("pad-%d.png" % (i+1))
		if image.save_png(out)!=OK:
			quit(1)
			return
		print("PAD_SKIN ",i+1," ",Pad.SKIN_NAMES[i]," ",image.get_size()," ",out)
	await Teardown.release(arena,arena)
	quit()
