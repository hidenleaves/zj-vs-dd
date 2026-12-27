extends SceneTree
## External acceptance test. Supply --main-pack <versus.pck> --script <absolute-path>
## while working outside the checkout. The preview settings prevent auto-updates.
var problems:=0
var checks:=0
var logbook
var controls
var dest:=""
var path:=""

func _initialize():call_deferred("run")

func verify(ok:bool,msg:String):
	checks+=1
	if not ok:
		problems+=1
		printerr("PREVIEW_FAIL ",msg)

func wait_for_screen(id:String):
	for k in 160:
		await process_frame
		if current_scene!=null and current_scene.scene_file_path.ends_with("/"+id+".tscn"):
			await process_frame
			return current_scene
	verify(false,"scene "+id)
	return null

func scene(id):
	var err:=change_scene_to_file("res://scenes/"+id+".tscn")
	verify(err==OK,"packed scene "+id)
	return await wait_for_screen(id)

func photo(name:String,ticks:=5):
	for k in ticks:await process_frame
	if dest=="" or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	verify(frame!=null and frame.get_size()==Vector2i(1280,720) and frame.save_png(dest.path_join(name+".png"))==OK,"frame "+name)

func run():
	if not ProjectSettings.get_setting("application/config/duel_preview",false) or OS.get_user_data_dir().get_file()!="ZJDD-SixPeaks-Preview":
		printerr("PREVIEW_FAIL expected private preview user directory")
		quit(2)
		return
	# A normal headless arena starts combat immediately. Use the same warm-up
	# as a rendered build so the first sampled tick is the beginning of play.
	node_added.connect(func(node):
		if node.scene_file_path=="res://scenes/arena.tscn":
			node.force_intro_for_test=true)
	controls=root.get_node("GameInput")
	var net=root.get_node("NetRoom")
	net.block_auto=true
	logbook=root.get_node("MatchLog")
	path="user://preview_test_%d_%d/"%[OS.get_process_id(),Time.get_ticks_usec()]
	verify(DirAccess.make_dir_recursive_absolute(path)==OK,"new temporary directory")
	logbook.history_path=path+"history.jsonl"
	logbook.frame_directory=path+"frames"
	logbook.recording_enabled=true
	logbook.reload()
	if OS.get_cmdline_user_args().size():
		dest=OS.get_cmdline_user_args()[0]
		verify(DirAccess.make_dir_recursive_absolute(dest)==OK,"output directory")
	var v=root.get_node("VersionClient")
	verify(v._http==null,"no remote update service")
	var title=await scene("main_menu")
	if title==null:quit(1);return
	verify(title.MODES.size()==6,"menu routes")
	title._carousel.select_index(3)
	await photo("01_challenge_entry",44)
	title._on_mode_activated(3)
	var board=await wait_for_screen("challenge")
	if board==null:quit(1);return
	verify(board.phase=="choose","opening board")
	await photo("02_challenge")
	# Keep every match synthetic record in this process' own directory.
	board.records_path=path+"peaks.cfg"
	board.records=board.Records.new(board.records_path)
	board.choose("play")
	board.set_physics_process(false)
	var first=board.arena
	first.set_physics_process(false)
	verify(board.phase=="fight" and first.match_capture_active,"embedded challenge duel")
	if first.intro_active:first.sync_online_intro(first.battle_intro.cast.FIRST+first.battle_intro.cast.ACCENT)
	await photo("03_intro")
	var intro=await scene("tutorial")
	verify(intro.phase=="welcome" and intro.LESSONS.size()==8,"all eight lessons")
	await photo("04_tutorial")
	intro.start_tutorial()
	verify(intro.phase=="lesson","movement exercise")
	await photo("05_lesson")
	title=await scene("main_menu")
	title._on_mode_activated(5)
	var pick=await wait_for_screen("select")
	if pick==null:quit(1);return
	pick.pick(0,2)
	pick.pick(1,0)
	for i in 2:pick.cycle_map()
	await photo("06_training_pick",22)
	pick.fight()
	var gym=await wait_for_screen("arena")
	if gym==null:quit(1);return
	gym.set_physics_process(false)
	verify(gym.training and not gym.intro_active and not gym.match_capture_active,"practice has no countdown or file")
	for i in 4:
		if i:gym._cycle_drill()
		verify(gym.drill==i,"drill "+str(i))
		for j in 61:gym._advance_match([{},{}])
		await photo("07_drill_"+str(i))
	title=await scene("main_menu")
	title._on_mode_activated(1)
	pick=await wait_for_screen("select")
	if pick.team_mode:pick._toggle_format()
	pick.pick(0,5)
	pick.pick(1,6)
	for j in 6:
		verify(pick.selection_map() in range(6),"stage "+str(j))
		pick.cycle_map()
	for i in 6:
		if pick.selection_map()==4:break
		pick.cycle_map()
	verify(pick.selection_map()==4,"stage selected")
	await photo("08_local_pick",23)
	pick.fight()
	var duel=await wait_for_screen("arena")
	duel.set_physics_process(false)
	verify(duel.duel.tick==0,"capture starts before the first combat tick")
	if duel.intro_active:duel.battle_intro.tick(duel.battle_intro.duration)
	verify(duel.players[0].kind==4 and duel.players[1].kind==5 and duel.combat_ai==null,"two seats in packed arena")
	verify(duel.duel.platforms.size()==4,"altar platforms")
	var ai=load("res://scripts/combat/ai_controller.gd")
	var left=ai.new(0,4,217)
	var right=ai.new(1,4,249)
	var cut:=false
	var live:=[]
	for n in 4800:
		var stamp:int=duel.duel.tick
		duel._advance_match([left.fight_input(duel.duel),right.fight_input(duel.duel)])
		if stamp!=duel.duel.tick:
			var row:=[duel.duel.tick]
			for fighter in duel.players:
				row.append_array([int(fighter.health),int(fighter.energy),int(fighter.x),int(fighter.y),int(fighter.state),int(fighter.move),int(fighter.age)])
			live.append(row)
		if n==100:await photo("09_local_fight")
		if not cut and not duel.duel.cinematic.is_empty():
			cut=true
			await photo("10_ultimate")
		if n%10==0:await process_frame
		if duel.duel.result!="":break
	var count:int=duel.duel.tick
	verify(duel.duel.result!="" and count>120,"full local match")
	print("PREVIEW_MATCH ",duel.duel.result," ticks=",count," hp=",duel.players[0].health,"/",duel.players[1].health)
	await photo("11_result")
	logbook.reload()
	var records=logbook.get_records()
	verify(records.size()==1 and records[0].mode=="local" and records[0].frame_count==count,"one persistent summary and tape")
	var listing=await scene("history")
	await photo("12_history")
	if listing!=null and not listing._focus_buttons.is_empty():
		listing._focus_buttons[0].pressed.emit()
		var read=listing._reader
		for n in 200:
			await process_frame
			if not read.tape.stream:break
		verify(read.tape.rows.size()==count and read.tape.hits.size()>0,"complete timeline")
		var tape=read.tape
		var same:bool=tape.rows.size()==live.size()
		for j in mini(tape.rows.size(),live.size()):
			var actual=tape.rows[j]
			var expected:Array=live[j]
			if expected[0]!=actual[0]:same=false
			for seat in 2:
				for k in 7:
					if actual[tape.Field.LIFE+seat*tape.STRIDE+k]!=expected[1+seat*7+k]:same=false
		verify(same,"tick and 7 live fields per player at every recorded frame")
		print("PREVIEW_COMPARE rows=",live.size()," fields=",live.size()*15," identical=",same)
		read.action("next_hit")
		await photo("13_reader")
	else:verify(false,"reopen archived duel")
	var tools=await scene("tuning")
	verify(tools!=null and tools.hero.item_count==7,"local tuning")
	await photo("14_local_values")
	title=await scene("main_menu")
	title._on_mode_activated(0)
	pick=await wait_for_screen("select")
	if pick.team_mode:pick._toggle_format()
	pick.pick(0,4)
	pick.pick(1,2)
	for i in 6:
		if pick.selection_map()==3:break
		pick.cycle_map()
	verify(pick.selection_map()==3,"stage selected")
	pick.fight()
	var solo=await wait_for_screen("arena")
	solo.set_physics_process(false)
	if solo.intro_active:solo.battle_intro.tick(solo.battle_intro.duration)
	verify(solo.combat_ai!=null and solo.players[1].spirit,"solo CPU")
	for n in 132:solo._advance_match([{"axis":1 if n<40 else 0},solo.combat_ai.fight_input(solo.duel)])
	await photo("15_solo")
	title=await scene("main_menu")
	title._on_mode_activated(2)
	var lobby=await wait_for_screen("online")
	verify(lobby!=null and lobby.sip.visible and lobby.sport.visible and not v.busy,"offline room controls")
	verify(lobby!=null and (lobby.sip.text=="127.0.0.1" or lobby.sip.text==net.address and not net.address.is_empty()),"desktop address")
	await photo("16_online")
	verify(logbook.get_records().size()==1,"no extra history")
	# In fixed-FPS mode the last navigation cue runs on the audio clock.
	# Wait while it is playing to exercise its normal release path at exit.
	var limit:=Time.get_ticks_msec()+1900
	while Time.get_ticks_msec()<limit:
		var sounding:=false
		for node in controls.get_children():
			if node is AudioStreamPlayer and node.playing:sounding=true
		if not sounding:break
		OS.delay_msec(8)
		await process_frame
	for k in 8:await process_frame
	print("PREVIEW_DONE checks=",checks," failures=",problems," frames=",count)
	quit(int(problems>0))
