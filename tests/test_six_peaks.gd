extends SceneTree
## Drives actual Duel.advance() from both sides. Only tests supply seeded AI.
const AI=preload("res://scripts/combat/ai_controller.gd")
var test_dir:=""
var g
var run_scene
var failures:=0
var checks:=0
var seed_value:=217
var hero_index:=0
var recording
var saved:Dictionary={}
var completed:=0
var survey:=false
var high:=false

func _initialize():call_deferred("run")
func check(cond:bool,msg:String):
	checks+=1
	if not cond:
		failures+=1
		printerr("FAIL ",msg)
func keycode(key:Key)->InputEventKey:
	var e:=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=key
	e.keycode=key
	return e

func run():
	test_dir="user://six_peaks_test_%d_%d/"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(test_dir)
	var args=OS.get_cmdline_user_args()
	survey="survey" in args
	high="hard" in args
	if args.size()>0:hero_index=clampi(args[0].to_int(),0,5)
	if args.size()>1:seed_value=args[1].to_int()
	g=root.get_node("GameInput")
	recording=root.get_node("MatchLog")
	recording.history_path=test_dir+"matches.jsonl"
	recording.frame_directory=test_dir+"frames"
	recording.recording_enabled=false
	recording.reload()
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	var menu_level:int=g.ai_level
	g.solo=false
	g.training=true
	g.map_id=4
	g.roster=[4,1]
	g.xuanling=[false,false]
	g.ai_level=4
	saved={"solo":g.solo,"training":g.training,"map_id":g.map_id,"roster":g.roster.duplicate(),
		"xuanling":g.xuanling.duplicate(),"ai_level":g.ai_level}
	current_scene._on_mode_activated(3)
	await scene_changed
	run_scene=current_scene
	run_scene.set_physics_process(false)
	check(run_scene.scene_file_path=="res://scenes/challenge.tscn","main menu opens challenge")
	check(run_scene.phase=="choose" and run_scene.board.visible,"challenge landing page")
	check(run_scene.music.bus==&"Music" and run_scene.music.playing and run_scene.music.stream.loop,"looping route theme on music bus")
	check(run_scene.sting.bus==&"SFX" and run_scene.STINGS.has("end"),"result feedback routes to SFX including last loss")
	run_scene.records=run_scene.Records.new(test_dir+"best.cfg")
	_test_files()
	_test_ui()
	await _exercise_cancels()
	await _exercise_combat()
	run_scene.choose("back")
	if run_scene.phase=="stop":run_scene.choose("leave")
	if is_instance_valid(run_scene) and run_scene.is_inside_tree() and run_scene.phase in ["end","clear","choose"]:run_scene.choose("back")
	# Outgoing scene is already removed. Menu._ready separately applies disk preferences.
	for key in saved:check(g.get(key)==saved[key],"restored "+key+" before leaving owner")
	await process_frame
	await process_frame
	check(not g.training and g.ai_level==menu_level,"menu applies its saved AI level and clears transient training")
	check(g.roster==saved.roster and g.xuanling==saved.xuanling and g.map_id==saved.map_id,"menu retains restored roster and map")
	check(is_instance_valid(current_scene) and current_scene.scene_file_path=="res://scenes/main_menu.tscn","round trip to menu")
	print("SIX_PEAKS checks=",checks," failures=",failures," completed=",completed," hero=",hero_index," seed=",seed_value)
	await create_timer(.55).timeout
	quit(int(failures!=0))

func _test_files():
	var path=test_dir+"prior.cfg"
	var book=run_scene.Records.new(path)
	var state={"wins":1,"ticks":100,"retries":1,"hp":37}
	check(book.keep("zj",0,state),"first record")
	check(not book.keep("zj",0,state),"duplicate ignored")
	state.ticks=124
	check(not book.keep("zj",0,state),"slower ignored")
	state.retries=2
	check(book.keep("zj",0,state),"fewer retries takes precedence")
	state.wins=3
	state.ticks=456
	check(book.keep("zj",0,state),"more wins supersede speed")
	var second=run_scene.Records.new(path)
	check(second.read_best("zj",0)==state,"reload success")
	check(second.read_best("zj",1).is_empty() and second.read_best("boxer",0).is_empty(),"different hero or difficulty is independent")
	var new_version:=ConfigFile.new()
	new_version.set_value("info","version",101)
	new_version.save(path)
	var unknown=run_scene.Records.new(path)
	check(not unknown.writable and not unknown.keep("zj",1,state),"future data preserved")
	var verify=ConfigFile.new()
	verify.load(path)
	check(verify.get_value("info","version")==101,"future data not overwritten")
	var broken=FileAccess.open(path,FileAccess.WRITE)
	broken.store_string("corrupt")
	broken.close()
	var bad=run_scene.Records.new(path)
	check(not bad.writable and not bad.keep("zj",0,state),"invalid config protected")
	check(FileAccess.get_file_as_string(path)=="corrupt","corrupt data preserved")
	check(not bad.read_best("zj",0).is_empty(),"last valid backup remains readable")
	var nofolder=run_scene.Records.new(test_dir+"missing/fail.cfg")
	check(not nofolder.keep("zj",0,state) and not nofolder.message.is_empty(),"saving to missing path fails explicitly")

func _test_ui():
	var b=run_scene.board
	var route=run_scene.route
	var slots:=[]
	for i in 6:
		slots.append(route.hero())
		b._input(keycode(KEY_D))
	slots.sort()
	check(slots==[0,1,2,4,5,6],"all six original fighters selectable")
	b._input(keycode(KEY_UP))
	check(route.difficulty==1,"hard challenge")
	var pad:=InputEventJoypadButton.new()
	pad.button_index=JOY_BUTTON_Y
	pad.pressed=true
	b._input(pad)
	check(route.difficulty==0,"pad switches difficulty")
	for btn in b.buttons.values():check(Rect2(0,0,640,360).encloses(btn.get_global_rect()),"inside "+btn.name)

func _exercise_cancels():
	var s=run_scene
	var b=s.board
	s.board.buttons.play.pressed.emit()
	s.arena.set_physics_process(false)
	var a=s.arena
	if a.intro_active:a.battle_intro.tick(a.battle_intro.duration)
	a._advance_match([{},{}])
	a._input(keycode(KEY_R))
	check(s.phase=="retry" and a.paused and s.route.retries==2,"R cannot silently reset")
	b._input(keycode(KEY_ESCAPE))
	check(s.phase=="fight" and s.arena==a and not a.paused and a.duel.tick==1,"cancel preserves live match")
	a._input(keycode(KEY_ESCAPE))
	a.menu.quit.emit()
	check(s.phase=="leave","quit confirmation")
	b._input(keycode(KEY_ENTER))
	check(a.paused and a.menu.visible,"cancel restores focus to pause")
	a.menu.restart.emit()
	b._input(keycode(KEY_RIGHT))
	b._input(keycode(KEY_ENTER))
	s.arena.set_physics_process(false)
	check(s.phase=="fight" and s.route.retries==1 and s.arena!=a,"confirmed restart spends once")
	await process_frame
	s.arena._restart()
	s.choose("retry")
	s.arena.set_physics_process(false)
	check(s.route.retries==0,"final retry spent")
	s.arena._restart()
	check(s.phase=="empty","no free retries")
	s.choose("back")
	s.arena._open_menu("main")
	s.arena.menu.quit.emit()
	s.choose("leave")
	check(s.phase=="end" and s.arena==null,"abandon releases owned arena")
	s.choose("again")
	check(s.phase=="choose" and s.route.wins==0 and s.route.retries==2,"new run is clean")
	await process_frame

func _exercise_combat():
	var s=run_scene
	s.route.hero_index=hero_index
	s.route.difficulty=int(high)
	s.board.change_hero()
	recording.recording_enabled=not survey
	s.choose("play")
	var bout:=0
	while s.phase=="fight" and bout<9:
		check(not s.on_board,"challenge score gives way to arena")
		bout+=1
		var a=s.arena
		a.set_physics_process(false)
		if a.intro_active:a.battle_intro.tick(a.battle_intro.duration)
		var route=s.route
		var step:int=route.wins
		var level:int=route.level()
		var retries:int=route.retries
		check(a.players[0].health==route.hp and a.players[0].energy==route.energy,"correct resupply")
		if not survey:check(a.capture.match_capture_start_health[0]==route.hp and a.capture._mode=="challenge","capture sees real starting hp")
		check(g.map_id==step and a.combat_ai.difficulty==level,"arena and difficulty follow route")
		check(a.players[1].kind==route.Roster.KINDS[route.opponent()] and a.players[1].spirit==(route.opponent()==2),"correct rival")
		var bot=AI.new(0,5,seed_value+bout*11)
		a.combat_ai=AI.new(1,level,seed_value+bout*71)
		a.capture.combat_ai=a.combat_ai
		var step_ticks:=0
		for j in 7200:
			step_ticks+=1
			var p=bot.think(a.duel)
			var other=a.combat_ai.fight_input(a.duel)
			a._advance_match([p,other])
			if a.duel.result!="":break
		print("PEAKS_LIVE round=",step+1," result=",a.duel.result," hp=",a.players[0].health,"/",a.players[1].health," chain=",a.hud.best[0]," ticks=",a.duel.tick," frames=",step_ticks)
		check(a.duel.result!="","real match finished")
		if a.duel.result=="":return
		var result:String=a.duel.result
		var hp:int=a.players[0].health
		s._physics_process(1./60.)
		check(s.phase=="finish" and not a.is_processing_input(),"KO protects retry input")
		for j in 48:s._physics_process(1./60.)
		await process_frame
		check(s.arena==null and s.board.visible,"returns to board")
		var records=recording.get_records()
		if not survey:check(records.size()==bout and records.back().mode=="challenge","saved complete match")
		if result=="P1 WINS":
			completed+=1
			check(route.wins==step+1 and route.hp==hp,"progress derived from actual health")
			check(s.best().wins==step+1,"new personal best persisted")
			check(s.on_board and s.sting.stream==s.STINGS[s.phase],"win cue matches page")
			if s.phase=="clear":break
			s.choose("back")
			s.choose("back")
			check(s.phase=="rest" and route.wins==step+1,"cancel exit at rest")
			var heal:=hp<78
			s.choose("heal" if heal else "charge")
			check(route.hp==(mini(hp+35,100) if heal else hp) and route.energy==(50 if heal else 100),"rest effects")
		elif s.phase=="lost":
			s.choose("retry")
			check(route.retries==retries-1 and route.hp==100 and route.energy==50 and route.wins==step,"loss retry fully resets same fight")
		else:break
	if survey:check((s.phase=="clear" and completed==6) or (s.phase=="end" and s.route.retries==0),"survey finished through KO or clear")
	else:check(s.phase=="clear" and completed==6,"all six real duels won")
	recording.recording_enabled=false
