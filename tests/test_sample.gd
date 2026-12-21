extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const Teardown=preload("res://tests/support/arena_teardown.gd")

func _initialize():
	call_deferred("run")

func capture(id):
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/"+id+".png")

func run():
	var d := Duel.new()
	var a = d.players[0]
	var b = d.players[1]
	b.x = 205
	a.energy = 100
	d.advance([{skill=true,ultimate=true},{}])
	for n in 120:
		d.advance([{},{}])
		if a.hits >= 1:
			break
	assert(a.hits==1 and b.health==84)
	for n in 40:
		d.advance([{},{}])
		if a.hits >= 2:
			break
	assert(a.hits==2 and a.energy==0 and b.health==68)
	var down := false
	var rise := false
	for n in 90:
		d.advance([{},{}])
		down = down or b.state==b.State.DOWN
		rise = rise or b.state==b.State.RISE
	assert(down and rise and b.state==b.State.FREE)
	a.select(1)
	b.x = 210
	a.energy = 50
	d.advance([{skill=true},{}])
	for n in 24:
		d.advance([{},{}])
	assert(b.y<0)
	for n in 30:
		d.advance([{jump=true,attack=a.y<0},{}])
		if b.juggled:
			break
	assert(b.juggled)
	for mode in [0,1]:
		change_scene_to_file("res://scenes/main_menu.tscn")
		await scene_changed
		await capture("home")
		current_scene._on_mode_activated(mode)
		await scene_changed
		if current_scene.team_mode: current_scene._toggle_format()
		current_scene.cycle(0)
		current_scene.cycle(0)
		await capture("select")
		current_scene.fight()
		await scene_changed
		var arena = current_scene
		arena.set_physics_process(false)
		await capture("battle")
		if mode==0:
			for n in 2400:
				arena._physics_process(0)
				if arena.duel.result:
					break
			assert(arena.duel.result=="P2 WINS")
			await capture("win")
			arena._restart()
			assert(arena.players[0].health==100 and not arena.duel.result and arena.sparks.is_empty())
		else:
			for n in 120:
				arena._physics_process(0)
			assert(arena.players[1].x==480)
		arena._open_menu("controls")
		await capture("help")
		arena._close_menu()
	# The selection lock cue belongs to the persistent input node.
	var cue=root.get_node_or_null("GameInput/SelectionTransition")
	if cue!=null and cue.playing:await cue.finished
	await Teardown.release(current_scene,current_scene)
	print("SAMPLE_OK")
	quit()
