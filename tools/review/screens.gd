extends SceneTree
## Offline UI / stage capture. Supply a separate user data directory via
## application/config/name in the review build. No connections or update checks.
var g
var nr
var nd
var stage
var dest:=""
var args:PackedStringArray
var count=0
var errors=0

func _initialize():call_deferred("run")

func prepare():
	args=OS.get_cmdline_user_args()
	if args.size()<1:return false
	dest=args[0]
	if DirAccess.make_dir_recursive_absolute(dest)!=OK:return false
	g=root.get_node("GameInput")
	nr=root.get_node("NetRoom")
	nd=root.get_node("NetDuel")
	nr.block_auto=true
	root.get_node("VersionClient").checked=true
	print("REVIEW user=",OS.get_user_data_dir())
	return true

func settle(n=3):
	for _i in n:await process_frame

func shot(tag:String,n:=2):
	await settle(n)
	await RenderingServer.frame_post_draw
	var path=dest+"/"+tag+".png"
	var im=root.get_texture().get_image()
	if im==null or im.is_empty() or im.save_png(path)!=OK:
		printerr("FAIL ",tag)
		errors+=1
	else:
		count+=1
		if count%25==0:print("frame ",count," ",tag)

func clear():
	if is_instance_valid(stage):
		if stage.has_method("stop_audio"):stage.stop_audio()
		stage.queue_free()
		await process_frame
		await process_frame
	stage=null

func room(id:String,autoplay:=true):
	await clear()
	stage=load("res://scenes/"+id+".tscn").instantiate()
	if id=="online":stage.auto_tried=true
	root.add_child(stage)
	if not autoplay:stage.set_physics_process(false)
	await settle(3)

func actors(solo:bool,training:bool=false,map_id:int=0):
	g.solo=solo
	g.training=training
	g.roster=[4,5]
	g.xuanling=[false,false]
	g.map_id=map_id
	g.ai_level=3
	g.shake=true
	g.flash=true

func lobby():
	actors(true)
	await room("main_menu")
	var dial=stage._carousel
	for i in [0,1,2,3,5]:
		dial.select_index(i)
		await shot("01_menu_mode_%d"%i,38)
	dial.select_index(0)
	for n in [0,1,2,3,4,5]:
		stage._backdrop.swap(n)
		await shot("02_menu_pose_%d"%n,22)
	for k in ["audio","video","ai","controls"]:
		stage._open_settings(k)
		await shot("03_settings_"+k,10)
		if k=="controls":
			var pane=stage._settings_overlay
			var b:Button=pane._binding_buttons[&"p2_attack"]
			b.grab_focus()
			b.pressed.emit()
			await shot("03_settings_capture",4)
			var taken:=InputEventKey.new()
			taken.pressed=true
			taken.physical_keycode=KEY_A
			pane._apply_captured_binding(taken)
			await shot("03_settings_conflict",4)
			pane._cancel_binding_capture()
		if k=="ai":
			var selector=stage._settings_overlay._settings_content.get_node("AILevelSelector")
			selector.show_popup()
			await shot("03_settings_levels",3)
			selector.get_popup().hide()
			await settle(2)
		stage._settings_overlay.close()
		await settle(3)
	await clear()

func selection():
	for mode in ["solo","local","training"]:
		actors(mode!="local",mode=="training",0)
		await room("select")
		await shot("04_select_"+mode,30)
		if mode=="solo":
			for k in [0,1,2,4,5,6]:
				stage.pick(0,k)
				stage.pick(1,2 if k==0 else 0 if k==6 else 5)
				await shot("05_select_fighter_%d"%k,25)
			stage.pick(0,5)
			stage.pick(1,6)
			for k in range(1,6):
				stage.cycle_map()
				await shot("06_select_map_%d"%k,20)
	await clear()
	actors(false)

func online():
	await room("online")
	stage.set_process(false)
	stage.sip.text="127.0.0.1"
	stage.ip.text="127.0.0.1"
	stage.addresses=["127.0.0.1"]
	await shot("07_lobby_idle")
	stage._set_tab("direct")
	await shot("07_lobby_direct")
	stage._set_tab("lobby")
	nr.note="正在连接…"
	nr.address="127.0.0.1"
	nr.phase=nr.CONNECTING
	stage._refresh()
	await shot("07_lobby_connecting")
	nr.note="已连接到房间服务器"
	nr.phase=nr.LOBBY
	nr.online_players=12
	nr.open_rooms=3
	stage._refresh()
	stage.code_in.text="251860"
	await shot("07_lobby_list")
	nr.phase=nr.WAITING
	nr.code=251860
	nr.note="等待另一名玩家"
	stage._refresh()
	await shot("07_lobby_wait")
	nr.note=""
	nr.phase=nr.ROOM
	nr.seat=0
	nr.choices=[5,6]
	nr.votes=[false,false]
	nr.map_id=3
	nr.online=[true,true]
	nr.occupied=[true,true]
	stage._refresh()
	await shot("08_room_host",25)
	nr.seat=1
	stage._refresh()
	await shot("08_room_guest",20)
	nr.seat=0
	nr.votes=[true,false]
	stage._refresh()
	await shot("08_room_ready",12)
	nr.cpu=[false,true]
	nr.votes=[false,true]
	nr.ai_level=1
	stage._refresh()
	await shot("08_room_cpu",10)
	nr.phase=nr.OFF
	nr.votes=[false,false]
	nr.cpu=[false,false]
	nr.occupied=[false,false]
	nr.online=[false,false]
	nr.code=0
	await clear()

func lessons():
	actors(true)
	await room("tutorial",false)
	await shot("09_tutorial_welcome",5)
	for i in stage.LESSONS.size():
		stage.prepare_lesson(i)
		stage.advance_frame({})
		await shot("10_tutorial_%02d"%i,4)
		if i==4:
			stage.advance_frame({"attack":true})
			for k in 14:
				stage.advance_frame({})
				if stage.overlay.view.get("ready",false):break
			await shot("10_tutorial_combo")
	stage.progress.fill(true)
	stage._complete_lesson()
	stage._refresh_overlay()
	await shot("10_tutorial_cleared")
	stage.phase="success"
	stage.start_practice()
	await shot("10_tutorial_practice")
	stage.arena.duel.result="P1 WINS"
	stage.phase="practice_over"
	stage._refresh_overlay()
	await shot("10_tutorial_won")
	await clear()

func match_scene(map_id:int,train:=false):
	actors(train,train,map_id)
	await room("arena",false)
	stage.capture.abort()
	if stage.intro_active:
		stage.sync_online_intro(stage.battle_intro.duration)
	for j in 16:stage._advance_match([{},{}])
	await settle(3)

func arenas():
	for k in 6:
		await match_scene(k)
		await shot("11_arena_%d"%k)
		stage.players[0].x=34
		stage.players[1].x=119
		for j in 80:stage._advance_match([{},{}])
		await shot("12_arena_%d_left"%k)
		stage.players[0].x=520
		stage.players[1].x=604
		for j in 80:stage._advance_match([{},{}])
		await shot("12_arena_%d_right"%k)
		for i in stage.duel.platforms.size():
			var platform=stage.duel.platforms[i]
			var x=(platform.x_from+platform.x_to)*.5
			stage.players[0].x=x
			stage.players[0].y=platform.y
			stage.players[0].support_y=platform.y
			stage.players[0].vy=0
			stage.players[1].x=116 if x>315 else 520
			stage.players[1].y=0
			stage.players[1].support_y=0
			for j in 65:stage._advance_match([{},{}])
			await shot("13_platform_%d_%d"%[k,i])
	await match_scene(3,true)
	await shot("14_training")
	stage.debug_boxes=true
	stage.queue_redraw()
	await shot("14_training_debug")
	stage.debug_boxes=false
	stage._open_menu("main")
	await shot("14_training_pause")
	stage._open_menu("controls")
	await shot("14_training_controls")
	stage._close_menu()
	await match_scene(2)
	stage._open_menu("main")
	await shot("15_match_pause")
	stage._open_menu("controls")
	await shot("15_match_controls")
	stage._close_menu()
	stage.players[1].health=0
	stage.duel.result="P1 WINS"
	stage.hud.queue_redraw()
	await shot("15_match_end")
	await clear()

func extra():
	actors(true)
	await room("tuning")
	await shot("16_tuning")
	await room("history")
	await shot("16_history")
	await room("main")
	await shot("17_asset_lab",10)
	await clear()

func finish():
	await clear()
	var until=Time.get_ticks_msec()+460
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await process_frame
	print("REVIEW frames=",count," failures=",errors)
	quit(int(errors>0))

func run():
	if not prepare():
		quit(2)
		return
	var all=args.size()==1
	if all or "lobby" in args:await lobby()
	if all or "selection" in args:await selection()
	if all or "online" in args:await online()
	if all or "lessons" in args:await lessons()
	if all or "arenas" in args:await arenas()
	if all or "extra" in args:await extra()
	await finish()
