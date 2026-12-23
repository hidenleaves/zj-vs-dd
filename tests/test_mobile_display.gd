extends SceneTree

const Display = preload("res://scripts/platform/mobile_display.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var adapter := root.get_node_or_null("MobileDisplay")
	check(adapter != null, "MobileDisplay registered")
	check(ProjectSettings.get_setting("display/window/handheld/orientation.android") == DisplayServer.SCREEN_SENSOR_LANDSCAPE, "landscape in both orientations")
	check(ProjectSettings.get_setting("display/window/energy_saving/keep_screen_on.android") == true, "keep awake")
	check(ProjectSettings.get_setting("display/window/size/mode.android") == Window.MODE_FULLSCREEN, "fullscreen on Android")
	check(ProjectSettings.get_setting("display/window/stretch/scale_mode.android") == "fractional", "mobile scaling")
	check(root.content_scale_aspect == (Window.CONTENT_SCALE_ASPECT_IGNORE if adapter.preview and DisplayServer.get_name()!="headless" else Window.CONTENT_SCALE_ASPECT_KEEP), "full render target only on mobile")
	check(root.content_scale_size == Display.ARENA, "640 x 360 remains the logical playfield")
	check(Engine.physics_ticks_per_second == 60, "60 Hz simulation")
	var sizes := [
		Vector2i(1920,1080), Vector2i(2160,1080), Vector2i(2400,1080), Vector2i(2460,1080),
		Vector2i(2520,1080), Vector2i(2560,1600), Vector2i(2772,1272), Vector2i(1386,636)
	]
	for screen in sizes:
		var arena := Display.arena_rect(screen)
		check(Rect2i(Vector2i.ZERO,screen).encloses(arena), "no cropping "+str(screen))
		check(arena.size.x==screen.x or arena.size.y==screen.y, "fills one axis "+str(screen))
		check(absi(arena.size.x*9-arena.size.y*16)<16, "stable aspect "+str(screen))
		check((arena.position*2+arena.size-screen).length()<=1., "centered "+str(screen))
	check(Display.arena_rect(Vector2i.ZERO)==Rect2i(), "zero-sized window")
	check(Display.arena_rect(Vector2i(2460,1080))==Rect2i(270,0,1920,1080), "Redmi viewport")
	check(Display.arena_rect(Vector2i(2560,1600))==Rect2i(0,80,2560,1440), "16:10 viewport")
	for safe in [Rect2i(110,0,1810,1080),Rect2i(0,0,1810,1080),Rect2i(0,40,1920,1000)]:
		var fitted:=Display.safe_arena(Vector2i(1920,1080),safe)
		check(safe.encloses(fitted),"avoid cutout on either edge")
		check(absi(fitted.size.x*9-fitted.size.y*16)<16,"uniform safe fit")
	check(Display.safe_arena(Vector2i(2460,1080),Rect2i(100,0,2360,1080))==Rect2i(270,0,1920,1080),"no needless zoom-out")
	if adapter != null:
		if Display.PREVIEW_FLAG in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
			check(adapter.preview and not adapter.native, "preview stays desktop")
			check(root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_FRACTIONAL, "preview scaling")
			await process_frame
			var bounds := Display.arena_rect(root.size)
			var transform := root.get_final_transform()
			check((transform*Vector2.ZERO).distance_to(Vector2(bounds.position))<2., "real preview origin")
			check((transform*Vector2(Display.ARENA)).distance_to(Vector2(bounds.end))<2., "real preview bounds")
		else:
			check(not adapter.native and not adapter.preview, "desktop unaffected")
			check(root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER, "PC integer scale")
	if DisplayServer.get_name() != "headless":
		root.get_node("VersionClient").checked = true
		root.get_node("NetRoom").block_auto = true
		var menu:Control = load("res://scenes/main_menu.tscn").instantiate()
		root.add_child(menu)
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		check(menu.size.distance_to(Vector2(Display.ARENA)) < 1.5, "main menu retains logical dimensions")
		var image := root.get_texture().get_image()
		check(image != null and not image.is_empty(), "menu rendered")
		if image != null:
			if adapter != null and adapter.preview:
				check(image.get_size()==root.size, "rendered arena matches preview report")
			var path := ProjectSettings.globalize_path("res://artifacts/mobile-menu-%dx%d.png" % [root.size.x, root.size.y])
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
			check(image.save_png(path)==OK, "save menu capture")
			print("MOBILE_MENU rendered=",image.get_size()," logical=",menu.size," capture=",path)
		menu.queue_free()
		await process_frame
	print("MOBILE_DISPLAY_TEST size=",root.size," checks=",checks," failures=",failures)
	quit(int(failures>0))
