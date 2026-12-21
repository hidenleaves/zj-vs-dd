extends SceneTree
const Battle=preload("res://scripts/inn/battle.gd")
const Arts=preload("res://scripts/inn/arts.gd")
func _initialize(): call_deferred("run")
func run():
	var prefs=root.get_node("GameInput")
	var old=[prefs.map_id,prefs.roster,prefs.xuanling,prefs.training]
	for i in 7:
		var key=["trial","spar","guard","shade","boss","boss","fox"][i]
		var b=Battle.new()
		root.add_child(b)
		b.start({hero=i,hp=100,arts=Arts.ALL.keys(),flags={help=true},charge=0},key)
		b.set_physics_process(false)
		assert(old==[prefs.map_id,prefs.roster,prefs.xuanling,prefs.training])
		var bot=Battle.AI.new(0,4,123)
		for j in 6000:
			b.step(bot.think(b.arena.duel))
			if b.done: break
		print(i," ",key," ",b.arena.duel.result," ",b.phase," ",b.arena.duel.tick)
		assert(b.done)
		await preload("res://tests/support/arena_teardown.gd").release(b,b.arena)
	# Re-enter the live single player flow after releasing the chapter bridge.
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	current_scene._on_mode_activated(0)
	await scene_changed
	await create_timer(0.75).timeout
	if current_scene.team_mode: current_scene._toggle_format()
	current_scene.fight()
	await scene_changed
	var a=current_scene
	a.set_physics_process(false)
	assert(not a.chapter_duel and not a.adventure_battle and not a.training)
	assert(a.combat_ai!=null and a.chapter_night==0.0)
	var p=a.players[0]
	assert(p.health==100 and p.energy==50)
	var original=p.Moves.profile(p.kind,p.spirit)
	for n in [1,2,3,4,5,6]:
		assert(p.moves[n].damage==original[n].damage)
	for i in 100: a._physics_process(0)
	assert(a.duel.tick>0)
	print("NORMAL_MODE_RESTORED ",a.duel.tick)
	await preload("res://tests/support/arena_teardown.gd").release(a,a)
	quit()
