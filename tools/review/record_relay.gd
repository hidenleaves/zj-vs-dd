extends SceneTree
## Capture with --write-movie file.avi --fixed-fps 60 --script res://tools/review/record_relay.gd
## Optional argument after -- is a directory for unmodified game snapshots.
const Brain=preload("res://scripts/combat/ai_controller.gd")
const TEAMS=[[4,5,2],[6,1,0]]
const SEED=1015
const LEVEL=1
var folder:=""
var frame:=0

func _initialize():
	call_deferred("run")

func hold(frames:int):
	for n in frames:
		await process_frame
		frame+=1

func save_frame(label:String):
	if folder.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label+".png"))

func run():
	if not OS.get_cmdline_user_args().is_empty():
		folder=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(folder)
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	root.get_node("MatchLog").recording_enabled=false
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await hold(36)
	current_scene._carousel.select_relative(1)
	await hold(31)
	current_scene._on_mode_activated(1)
	await scene_changed
	var ui=current_scene
	await hold(42)
	for j in 3:
		for i in 2:
			ui.draft_buttons[i][j].pressed.emit()
			await hold(7)
			ui.portraits[i][TEAMS[i][j]].pressed.emit()
			await hold(17)
		if j==1:await save_frame("relay-edit")
	ui.draft_buttons[0][4].pressed.emit()
	await hold(25)
	ui.draft_buttons[1][4].pressed.emit()
	await hold(46)
	await save_frame("relay-ready")
	if ui.state.pair()!=TEAMS or ui.fight_button.disabled:
		printerr("FAIL draft ",ui.state.pair())
		quit(1)
		return
	ui.fight_button.pressed.emit()
	await scene_changed
	var arena=current_scene
	arena.set_physics_process(false)
	if arena.duel.relay==null or arena.duel.relay.teams!=TEAMS:
		printerr("FAIL start")
		quit(1)
		return
	var bots=[Brain.new(0,LEVEL,SEED),Brain.new(1,LEVEL,SEED+1)]
	var n:=0
	var serial:=0
	var prev:=0
	var scene_start:=Engine.get_process_frames()
	print("PLAY teams=",arena.match_config.teams," level=",LEVEL," seeds=",SEED,",",SEED+1," map=",arena.duel.map_id)
	while arena.duel.result=="" and n<12900:
		if arena.intro_active:
			arena.battle_intro.tick()
		else:
			var d=arena.duel
			arena._advance_match([bots[0].fight_input(d),bots[1].fight_input(d)])
			n+=1
			if d.ultimate_event>prev:print("CAST frame=",n," seat=",d.ultimate_event_player)
			prev=d.ultimate_event
			if serial!=d.relay.serial:
				serial=d.relay.serial
				print("RELAY swap=",serial," frame=",n," cursor=",d.relay.cursor," last=",d.relay.bouts.back())
		arena.queue_redraw()
		arena.hud.queue_redraw()
		await process_frame
		if n==240:await save_frame("relay-fight")
		if arena.duel.relay.ready==42:await save_frame("relay-swap-"+str(serial))
	var relay=arena.duel.relay
	print("FINISH result=",arena.duel.result," play_frames=",n," bouts=",relay.bouts," arena_frames=",Engine.get_process_frames()-scene_start)
	var ok:bool=not arena.duel.result.is_empty() and relay.bouts.size()==5 and relay.cursor.min()==2 and relay.cursor.max()==3
	await hold(110)
	await save_frame("relay-result")
	await hold(91)
	arena.stop_audio()
	arena.queue_free()
	await hold(12)
	print("MOVIE_5_BOUTS_OK" if ok else "FAIL full relay")
	quit(int(not ok))
