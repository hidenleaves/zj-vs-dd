extends SceneTree

const Teardown = preload("res://tests/support/arena_teardown.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",message)

func _initialize():
	call_deferred("run")

func snapshot(key: String):
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://artifacts/training/"+key+".png")

func run():
	var prefs = root.get_node("GameInput")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	var home = current_scene
	home._carousel.select_relative(-1)
	check(home.MODES[home._carousel.selected_index].id=="training","previous from single")
	await create_timer(.4).timeout
	await snapshot("menu")
	home._on_mode_activated(5)
	await scene_changed
	check(prefs.training and current_scene.has_method("fight"),"training select")
	current_scene.pick(0,4)
	current_scene.pick(1,6)
	prefs.map_id = 0
	await create_timer(.3).timeout
	await snapshot("select")
	current_scene.fight()
	await scene_changed
	var arena = current_scene
	arena.set_physics_process(false)
	check(arena.training and not arena.intro_active and not arena.match_capture_active and arena.combat_ai==null,"local unrecorded instant practice")
	var p = arena.players[0]
	var dummy = arena.players[1]
	check(p.kind==3 and dummy.kind==5 and p.energy==100,"roster and full meter")
	for n in 100:
		arena._advance_match([{}, {axis=1,attack=true,jump=true,guard=true}])
	check(dummy.x==347 and dummy.state==dummy.State.FREE and p.health==100,"no AI or second controller")
	arena._advance_match([{attack=true},{}])
	for n in 12: arena._advance_match([{},{}])
	check(dummy.health==96 and dummy.chain_hits==1,"normal hit")
	await snapshot("hit")
	for n in 90: arena._advance_match([{},{}])
	check(dummy.health==100 and dummy.chain_damage==4,"refill with stats retained")
	arena._restart()
	p=arena.players[0]
	dummy=arena.players[1]
	arena._advance_match([{skill=true,ultimate=true},{}])
	for n in 112: arena._advance_match([{},{}])
	check(dummy.chain_hits==2 and dummy.chain_damage==32 and dummy.health==68,"ultimate and knockdown")
	check(p.energy==100,"meter recovery")
	await snapshot("combo")
	for n in 120: arena._advance_match([{},{}])
	check(dummy.health==100 and dummy.grounded and dummy.state==dummy.State.FREE,"gets back up")
	for n in 6:
		dummy.receive({damage=25,stun=12,push=0},1,false)
		arena._advance_match([{},{}])
	check(dummy.health==1 and dummy.chain_damage==150 and dummy.best_damage==150,"overkill retained")
	check(arena.duel.pending_result=="" and arena.duel.result=="" and not arena.result_sound_played,"no KO")
	arena._restart()
	check(arena.players[1].health==100 and arena.players[1].chain_hits==0 and not arena.intro_active,"instant reset")
	for slot in 7:
		var roster = preload("res://scripts/characters/roster.gd")
		prefs.roster[1]=roster.KINDS[slot]
		prefs.xuanling[1]=slot==roster.SPIRIT_SLOT
		arena._restart()
		dummy=arena.players[1]
		dummy.receive({damage=116,stun=3,push=0},1,false)
		for frame in 10: arena._advance_match([{},{}])
		check(dummy.health==1 and dummy.state==dummy.State.FREE,"survival "+str(slot))
		dummy.receive({damage=4,stun=10,push=0},1,false)
		check(dummy.health==1 and dummy.chain_damage==4 and dummy.best_damage==116,"new chain before refill "+str(slot))
		for frame in 60: arena._advance_match([{},{}])
		check(dummy.health==100 and arena.duel.result=="","recovery "+str(slot))
	arena.menu.quit.emit()
	await scene_changed
	check(not prefs.training,"leave practice")
	prefs.solo=true
	change_scene_to_file("res://scenes/arena.tscn")
	await scene_changed
	arena=current_scene
	check(not arena.training and arena.combat_ai!=null,"normal solo AI")
	arena.players[1].receive({damage=110,stun=10,push=0},1,false)
	check(arena.players[1].health==0,"normal KO")
	await Teardown.release(arena,arena)
	print("TRAINING checks=",checks," failures=",failures)
	quit(1 if failures else 0)
