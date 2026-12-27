extends SceneTree
## Real selection, MatchLoader, arena and rematch. Only user moves advance
## these fights. No injection of HP, meter, timers, ultimate state or outcomes.
var tests:=0
var failures:=0
var output:=""
var game
const R=preload("res://scripts/characters/roster.gd")

func check(ok:bool,name:String):
	tests+=1
	if not ok:
		failures+=1
		printerr("FAIL ",name)

func _initialize():
	call_deferred("play")

func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		root.push_input(e,true)
		await process_frame

func snap(name:String):
	if not output or DisplayServer.get_name()=="headless":return
	current_scene.queue_redraw()
	if current_scene.has_method("_advance_match"):current_scene.hud.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output+"/"+name+".png")==OK,name)

func scene(label:String)->bool:
	for i in 2400:
		if current_scene!=null and current_scene.scene_file_path=="res://scenes/"+label+".tscn":
			await process_frame
			return true
		await process_frame
	printerr("FAIL transition "+label)
	quit(1)
	return false

func play():
	if OS.get_cmdline_user_args().size()>0:
		output=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(output)
	game=root.get_node("GameInput")
	root.get_node("NetRoom").block_auto=true
	root.get_node("MatchLog").recording_enabled=false
	game.solo=false
	game.training=false
	game.selection_book={mode=1,singles=[0,1]}
	game.map_id=0
	change_scene_to_file("res://scenes/select.tscn")
	if not await scene("select"):return
	var ui=current_scene
	await key(KEY_F4)
	check(ui.state.series==[3,0,0,0,-1],"cycle length")
	await snap("set")
	for j in 2:
		ui=current_scene
		if j==1:
			var locked:int=ui.selected(0)
			ui.pick(0,5)
			ui.pick(1,6)
			check(ui.selected(0)==locked and ui.selected(1)==6,"adjust losing side")
			check(ui.state.series==[3,1,0,1,0],"carry score")
			check(ui.series_button.disabled and ui.mode_button.disabled,"freeze format")
			await snap("adjust")
		ui.fight_button.pressed.emit()
		if not await scene("arena"):return
		var a=current_scene
		a.set_physics_process(false)
		check(a.duel.series==[3,j,0,j,-1 if not j else 0],"game score")
		check(a.players[1].health==100,"fresh health")
		if a.intro_active:
			a.sync_online_intro(a.battle_intro.cast.FIRST+a.battle_intro.cast.ACCENT)
			await snap("intro"+str(j))
			a.battle_intro.tick(a.battle_intro.duration)
		var last:=-1
		for frame in 5100:
			var p=a.players[0]
			var q=a.players[1]
			var press:bool=p.state==p.State.FREE and absi(q.x-p.x)<51
			if p.state==p.State.ATTACK and p.moves[p.move].link>0 and p.action_serial!=last and p.age>=2:
				last=p.action_serial
				press=true
			a._advance_match([{axis=signi(q.x-p.x),attack=press},{}])
			if a.duel.settled():break
			if frame%160==0:await process_frame
		check(a.duel.result=="P1 WINS" and a.duel.settled(),"clean KO")
		check(a.duel.series_complete()==(j==1),"correct decision")
		print("SCORE ",a.duel.series_after()," ticks=",a.duel.tick)
		await snap("score"+str(j))
		await create_timer(.18).timeout
		await key(KEY_R)
		if j==0 and not await scene("select"):return
	check(current_scene.duel.series==[3,0,0,0,-1] and current_scene.players[1].health==100,"new series on final rematch")
	await preload("res://tests/support/arena_teardown.gd").release(current_scene,current_scene)
	print("SERIES_PLAY checks=",tests," failures=",failures)
	quit(int(failures>0))
