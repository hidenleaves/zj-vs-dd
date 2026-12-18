extends SceneTree
const Hero = preload("res://scripts/menu/lobby_fighter.gd")
const CELL := Vector2i(320, 256)
const FRAMES := 24

func _initialize():
	call_deferred("capture")

func capture():
	var view := SubViewport.new()
	view.size = Vector2i(CELL.x * Hero.ORDER.size(), CELL.y)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var heroes := []
	for i in Hero.ORDER.size():
		var hero := Hero.new()
		view.add_child(hero)
		hero.position = Vector2(CELL.x*i+160,198)
		hero.scale = Vector2(2,2)
		hero.set_physics_process(false)
		hero.show_slot(i,1)
		heroes.append(hero)
	var image := Image.create_empty(view.size.x, CELL.y * FRAMES, false, Image.FORMAT_RGBA8)
	for frame in FRAMES:
		for hero in heroes:
			for step in 4:
				hero._physics_process(0.0)
		await RenderingServer.frame_post_draw
		var strip := view.get_texture().get_image()
		strip.convert(Image.FORMAT_RGBA8)
		for i in Hero.ORDER.size():
			var rect := Rect2i(i*CELL.x,0,CELL.x,CELL.y)
			if not strip.get_region(rect).get_used_rect().has_area():
				push_error("Missing lobby pose %d" % i)
				quit(1)
				return
		image.blit_rect(strip,Rect2i(Vector2i.ZERO,view.size),Vector2i(0,frame*CELL.y))
	quit(image.save_png(OS.get_cmdline_user_args()[0]))
