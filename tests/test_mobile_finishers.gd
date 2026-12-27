extends SceneTree
## GPU regression: --fixed-fps 60 --script res://tests/test_mobile_finishers.gd -- --mobile-preview
## Hold a real frame and change sizes and opposing notch insets under it.
## If the stage or side panels leak through, two contrasting backdrops differ.
const Loader = preload("res://scripts/select/match_loader.gd")
const Teardown = preload("res://tests/support/arena_teardown.gd")
const SIZES := [
	Vector2i(960,540), Vector2i(1080,540), Vector2i(1200,540), Vector2i(1230,540),
	Vector2i(1260,540), Vector2i(1386,636), Vector2i(1024,640), Vector2i(960,720),
	Vector2i(896,832), Vector2i(1456,560), Vector2i(961,541), Vector2i(2460,1080),
	Vector2i(2772,1272), Vector2i(2520,1080), Vector2i(1330,570), Vector2i(1000,820)
]
var failures := 0
var cases := 0
var mobile

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",what)

func run() -> void:
	mobile = root.get_node("MobileDisplay")
	if not mobile.preview or mobile.wings.is_empty():
		printerr("Requires a rendered window and -- --mobile-preview")
		quit(1)
		return
	root.get_node("VersionClient").checked = true
	root.get_node("NetRoom").block_auto = true
	root.get_node("MatchLog").recording_enabled = false
	var game = root.get_node("GameInput")
	game.training = false
	game.solo = false
	var ids: Array = Loader.Match.Roster.IDS
	for roster in [[["qingya","yanqiu","xuanling"],["xuanyi","boxer","yanchi"]],[["shenbaiye"],["naruto"]],[["zj"],["moqianji"]]]:
		var to_slot := func(id):return ids.find(id)
		var teams := [roster[0].map(to_slot),roster[1].map(to_slot)]
		var config := Loader.Match.create(teams[0].size(),teams,0,1)
		var loader := Loader.new()
		if not await loader.prepare(self,config) or not game.submit_match(config,loader.resources,false):
			printerr("FAIL load ",loader.failure)
			quit(1)
			return
		var arena = loader.resources[loader.arena_path].instantiate()
		root.add_child(arena)
		arena.set_physics_process(false)
		if arena.intro_active:arena.battle_intro.tick(arena.battle_intro.duration)
		arena.hud.finisher_pending = true
		arena._sync_touch()
		check(not arena.touch_pad.visible,"touch controls during finisher")
		check(arena.films.size()==teams[0].size()*2,"missing film")
		for id in arena.films:
			await exercise(arena,id)
		await Teardown.release(arena,arena)
	print("MOBILE_FINISHERS cases=",cases," failures=",failures)
	quit(int(failures>0))

func exercise(arena, id: String) -> void:
	var film = arena.films[id]
	var layer: CanvasLayer = film.get_parent()
	check(layer.layer > mobile.wings[0].get_parent().layer,id+" wings over film")
	check(arena.menu.get_parent()==layer and arena.menu.get_index()>film.get_index(),id+" pause menu order")
	check(arena.touch_actions.get_parent().layer>layer.layer,id+" exit dialog order")
	var under := ColorRect.new()
	under.position = Vector2(-1280,-720)
	under.size = Vector2(3200,1800)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(under)
	layer.move_child(under,0)
	film.begin()
	for tick in 82:
		film.sync(film.duration_ticks-tick)
		if film.movie.stream:await process_frame
	film.hold(true)
	var frame: Control = film.get_node("FinisherFrame")
	check(film.movie.visible if film.movie.stream else film.poster.visible,id+" active artwork")
	check(film.caption.get_parent()==film,id+" caption separated from art")
	for pixels in SIZES:
		for attempt in 4:
			root.size = pixels
			await process_frame
			await process_frame
			if root.size==pixels:break
			OS.delay_msec(16)
		check(root.size==pixels,id+" requested window "+str(pixels)+" got "+str(root.size))
		await compare(film,frame,under,id)
		if pixels==Vector2i(960,540):
			for side in [0,64]:
				mobile._apply_layout(root.size,Rect2i(side,12,896,510))
				await compare(film,frame,under,id+" cutout "+str(side))
			mobile._fit()
	check(film.clock==81,id+" clock advanced while held")
	film.hold(false)
	film.finish()
	check(not frame.is_visible_in_tree(),id+" stale film")
	under.queue_free()
	await process_frame
	print("FRAME ",id," checked=",cases," failures=",failures)

func compare(film, frame: Control, under: ColorRect, id: String) -> void:
	var tag := id+" "+str(root.size)
	var viewport_transform := root.get_final_transform()
	var to_pixels := viewport_transform*frame.get_global_transform()
	check(absf(to_pixels.x.length()-to_pixels.y.length())<.001,tag+" nonuniform scale")
	var safe := Rect2(mobile.last_safe).grow(1.)
	if film.caption.visible:
		check(safe.encloses(viewport_transform*film.caption.get_global_rect()),tag+" unsafe caption")
	under.color = Color.MAGENTA
	await RenderingServer.frame_post_draw
	var first := root.get_texture().get_image()
	under.color = Color.GREEN
	await process_frame
	await RenderingServer.frame_post_draw
	var second := root.get_texture().get_image()
	check(first.get_size()==root.size and first.get_data()==second.get_data(),tag+" visible background")
	check(viewport_transform==root.get_final_transform(),tag+" arena transform changed")
	cases+=1
