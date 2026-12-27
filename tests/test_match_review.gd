extends SceneTree
## Reader integration: isolated fixtures plus one unedited full seeded duel.
const Tape=preload("res://scripts/recording/frame_tape.gd")
const Roster=preload("res://scripts/characters/roster.gd")
var tests:=0
var errors:=0
var shots:=0
var target:=""
var temp:=""
var logbook
var page
var game

func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	tests+=1
	if not ok:
		printerr("FAIL ",label)
		errors+=1

func snap(name:String):
	for i in 4:await process_frame
	if target=="":return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(target.path_join(name+".png"))==OK,name)
	shots+=1

func drain(ms:int):
	var until:=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await process_frame

func sample(n:int)->Dictionary:
	var id:String=Roster.IDS[n%7]
	var rival:String=Roster.IDS[(n+2)%7]
	return {"timestamp_unix":1765869720+n*180,"mode":["local","challenge","solo","online_direct","online_room","tutorial"][n%6],
		"map_id":n%6,"map_name":game.map_name(n%6),"duration_frames":900+n,"duration_seconds":(900+n)/60.,
		"winner_side":0 if n%3 else 1,"participants":[
		{"side":0,"player_id":"local_p1","player_label":"本地玩家","control":"human","character_id":id,
		"character_name":Roster.CHARACTER_NAMES[id],"outcome":"win" if n%3 else "loss","damage_dealt":100 if n%3 else n+4,"hits":9,"blocks":5,"perfect_blocks":2,"health_remaining":n if n%3 else 0},
		{"side":1,"player_id":"local_p2","player_label":"本地玩家 P2","control":"human","character_id":rival,
		"character_name":Roster.CHARACTER_NAMES[rival],"outcome":"win" if n%3==0 else "loss","damage_dealt":100-n if n%3 else 100,"hits":4,"blocks":1,"perfect_blocks":1,"health_remaining":0 if n%3 else 8}]}

func record_full():
	game.roster=[0,1]
	game.xuanling=[true,false]
	game.solo=true
	game.training=false
	game.map_id=3
	var AI=load("res://scripts/combat/ai_controller.gd")
	var arena=load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	if arena.intro_active:arena.battle_intro.tick(arena.battle_intro.duration)
	var a=AI.new(0,5,721)
	arena.combat_ai=AI.new(1,3,339)
	arena.capture.combat_ai=arena.combat_ai
	for j in 5200:
		arena._advance_match([a.fight_input(arena.duel),arena.combat_ai.fight_input(arena.duel)])
		if arena.duel.result!="":break
	check(arena.duel.result!="","real duel finished with no forced damage")
	var data:Dictionary=logbook.get_records().back()
	check(data.get("frame_count",0)==arena.duel.tick and data.mode=="solo","saved exact logical ticks")
	await drain(130)
	arena.stop_audio()
	arena.queue_free()
	await drain(200)
	return data

func invalid_files(data:Dictionary):
	var bad:=Tape.new()
	var m:=data.duplicate()
	m.frame_file=temp+"/missing.jsonl.gz"
	bad.begin(m,temp)
	check(not bad.stream and not bad.notice.is_empty(),"missing archive")
	m.frame_file=temp+"/../another-folder/test.jsonl.gz"
	bad.begin(m,temp)
	check(not bad.stream and not bad.notice.is_empty(),"unrelated paths ignored")
	var path:=temp+"/sample.jsonl.gz"
	var f:=FileAccess.open_compressed(path,FileAccess.WRITE,FileAccess.COMPRESSION_GZIP)
	f.store_line(JSON.stringify({"type":"header","format_version":1}))
	f.store_line("bad")
	f.store_line(JSON.stringify({"type":"frame","frame":1,"players":[{"health":50},{"health":17}]}))
	f.store_line(JSON.stringify({"type":"frame","frame":1,"players":[{"health":5},{"health":1}]}))
	f.store_line(JSON.stringify({"type":"frame","frame":2,"players":"invalid"}))
	f.close()
	m.frame_file=path
	bad.begin(m,temp)
	while bad.stream:bad.advance()
	check(bad.corrupt and bad.rows.size()==1 and not bad.notice.is_empty(),"damaged frames skipped and clearly flagged")
	check(Tape.keys(0)=="←" and Tape.keys(2)=="→" and Tape.keys(1)=="无" and Tape.keys(1|16)=="普攻","normalized inputs")

func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()>0:
		target=args[0]
		DirAccess.make_dir_recursive_absolute(target)
	root.get_node("NetRoom").block_auto=true
	root.get_node("VersionClient").checked=true
	game=root.get_node("GameInput")
	logbook=root.get_node("MatchLog")
	temp="user://review_test_%d"%Time.get_ticks_usec()
	logbook.frame_directory=temp
	logbook.history_path=temp+"/history.jsonl"
	logbook.recording_enabled=true
	logbook.reload()
	var packed=load("res://scenes/history.tscn")
	page=packed.instantiate()
	root.add_child(page)
	await snap("00_empty")
	check(page._player_picker.disabled and page._back_button.has_focus(),"empty navigation")
	page.queue_free()
	await process_frame
	for n in 55:logbook.record_match(sample(n))
	var latest:Dictionary=await record_full()
	if not latest.has("frame_file"):quit(1);return
	invalid_files(latest)
	var src=logbook.read_frames(latest)
	page=packed.instantiate()
	root.add_child(page)
	await snap("01_filled")
	check(page._character_box.get_child_count()==7,"all seven existing roster rows")
	check(page._history_list.get_child_count()==48 and page._more.visible,"page limit")
	var bounds:=Rect2(Vector2.ZERO,Vector2(640,360))
	for c in page._character_box.get_children():check(bounds.encloses(c.get_global_rect()),"character on-screen "+str(c.get_index()))
	page._page_by(1)
	await snap("02_second")
	check(page._history_list.get_child_count()==8 and page._more.disabled and page._prev.visible,"last page")
	page._page_by(-1)
	var mode_index:int=page._mode_ids.find("challenge")
	page._mode_picker.select(mode_index)
	page._on_filter_changed(mode_index)
	await snap("03_challenge")
	check(page._history_list.get_child_count()==9,"challenge filter includes just six-peaks games")
	page._history_list.get_child(0).pressed.emit()
	await snap("04_summary")
	check(page._reader.tape.rows.is_empty() and page._reader.leave.has_focus(),"old record summary and default return")
	page._reader.action("close")
	await process_frame
	await process_frame
	check(page._history_list.get_child(0).has_focus(),"summary restores list focus")
	page._mode_picker.select(0)
	page._on_filter_changed(0)
	await process_frame
	page._history_list.get_child(0).pressed.emit()
	var r=page._reader
	check(r.tape.stream!=null,"opening is incremental")
	await snap("05_stream")
	for i in 1200:
		if r.tape.stream==null:break
		await process_frame
	var n:int=r.tape.rows.size()
	check(n>0 and n==src.size()-1 and n==latest.frame_count,"frame count matches compressed data")
	if n>0:
		var same:=true
		for i in n:
			var d=r.tape.rows[i]
			var record=src[i+1]
			if d[Tape.Field.TICK]!=int(record.frame):same=false
			for j in 2:
				var p=record.players[j]
				var off:int=Tape.STRIDE*j
				if d[off+Tape.Field.LIFE]!=int(p.health) or d[off+Tape.Field.QI]!=int(p.energy) or d[off+Tape.Field.X]!=int(p.x) or d[off+Tape.Field.Y]!=int(p.y):same=false
		check(same,"every recorded frame, both fighter coordinates, HP and energy")
		check(r.tape.hits.size()>2,"timeline finds real impacts")
		await snap("06_timeline")
		r.action("next_hit")
		var saved:int=r.cursor
		check(saved>0 and r.tape.rows[saved][Tape.Field.HIT]>0,"jump to impact")
		await snap("07_contact")
		r.action("next")
		check(r.cursor==saved+1 and not r.playing,"step")
		r.action("prev")
		check(r.cursor==saved,"reverse step")
		r.action("next_hit")
		check(r.cursor>saved,"next impact")
		r.action("prev_hit")
		check(r.cursor==saved,"previous impact")
		r.action("play")
		r._process(1./30.)
		check(r.cursor==saved+2 and r.playing,"60 Hz playback")
		r.action("play")
		r._process(.1)
		check(r.cursor==saved+2 and not r.playing,"pause")
		var click:=InputEventMouseButton.new()
		click.pressed=true
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=Vector2(613,97)
		r._gui_input(click)
		click.position.x=618
		r._gui_input(click)
		click.pressed=false
		r._gui_input(click)
		check(r.cursor==n-1,"chart accepts pointer to final tick")
		await snap("08_final")
		r.action("play")
		check(r.cursor==0 and r.playing,"play again from end")
		r.action("close")
		await process_frame
		await process_frame
		check(page._history_list.get_child(0).has_focus(),"reader restores focus")
		page._history_list.get_child(0).pressed.emit()
		page._reader.action("close")
		await process_frame
		check(page._reader==null,"close while loading")
	page.queue_free()
	await drain(640)
	for file in DirAccess.get_files_at(temp):DirAccess.remove_absolute(ProjectSettings.globalize_path(temp.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	print("REPLAY checks=",tests," failures=",errors," total_frames=",n," shots=",shots)
	quit(int(errors>0))
