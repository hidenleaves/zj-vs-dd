extends SceneTree
const AdventureBackdrop=preload("res://scripts/presentation/adventure_backdrop.gd")
# Run twice with -- host and -- guest. Same real room and arena as interactive play.
var net
var host:=false
var failed:=false

func _initialize():
	call_deferred("run")

func check(ok:bool,msg:String):
	if not ok:
		printerr("FAIL ",msg)
		failed=true

func shot(file:String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://artifacts/net-"+file+".png")

func until_phase(wanted:int,timeout:int=10000)->bool:
	var end:=Time.get_ticks_msec()+timeout
	while net.phase!=wanted and Time.get_ticks_msec()<end:
		await process_frame
	if net.phase!=wanted:
		printerr("FAIL phase ",net.phase," expected ",wanted," ",net.note)
		quit(1)
		return false
	return true

func until_map(wanted:int,timeout:int=4000)->bool:
	var end:=Time.get_ticks_msec()+timeout
	while net.map_id!=wanted and Time.get_ticks_msec()<end:
		await process_frame
	return net.map_id==wanted

func run():
	host="host" in OS.get_cmdline_user_args()
	net=root.get_node("NetDuel")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	current_scene._on_mode_activated(2)
	await scene_changed
	var lobby=current_scene
	await process_frame
	await shot("lobby")
	lobby.ip.text="127.0.0.1"
	lobby.port.text="32476"
	lobby._enter(host)
	if host: await shot("waiting")
	if not await until_phase(net.ROOM): return
	if host:
		lobby.map_prev.emit_signal("pressed")
		check(await until_map(5),"host map selection published")
	else:
		check(await until_map(5),"guest received host map selection")
		lobby._change_map(1)
		await create_timer(0.2).timeout
		check(net.map_id==5,"guest cannot overwrite host map")
	lobby._pick(4 if host else 1)
	await create_timer(0.32).timeout
	await shot("room")
	lobby._toggle()
	if not await until_phase(net.PLAY): return
	check(net.choices==[4,1],"selection")
	var a=current_scene
	check(net.map_id==5 and root.get_node("GameInput").map_id==5,"selected map applied to both peers")
	check(a.duel.platforms.is_empty(),"normal online map stays flat")
	check(a.selected_bgm.resource_path.ends_with("/adventure/music/terminal.wav"),"online map selects matching music")
	var map_backdrops:=0
	for child:Node in a.get_children():
		if child.get_script()==AdventureBackdrop:
			map_backdrops+=1
			check(child.stage_index==4,"online map selects matching background")
	check(map_backdrops==3,"online map backdrop tiles across scroll positions")
	await shot("start")
	var ticks:=0
	var saw_swap:=false
	var playing:=0
	while net.phase==net.PLAY and ticks<1200:
		await physics_frame
		ticks+=1
		if net.countdown>0: continue
		playing+=1
		if not a.players[0].ink.is_empty() and a.players[0].ink.swapped:
			saw_swap=true
		if ticks==202: check(a.players[1].x<480,"guest movement reached simulation")
		if ticks==265: await shot("battle")
		if host:
			if playing in [2,25]: Input.action_press("p1_ranged")
			else: Input.action_release("p1_ranged")
			if a.players[1].x-a.players[0].x>44: Input.action_press("p1_right")
			else: Input.action_release("p1_right")
			if ticks%6==0 and a.players[1].x-a.players[0].x<=52: Input.action_press("p1_attack")
			else: Input.action_release("p1_attack")
		elif ticks<182: Input.action_press("p1_left")
		else: Input.action_release("p1_left")
	Input.action_release("p1_attack")
	Input.action_release("p1_right")
	check(saw_swap,"exchange reached both peers")
	check(net.phase==net.OVER,"finish")
	if net.phase!=net.OVER:
		printerr(net.note)
		quit(1)
		return
	print("SYNC ",net.frame," ",net._digest(a.duel)," ",a.duel.result)
	check(a.duel.result=="P1 WINS","result")
	await shot("result")
	net.rematch()
	if not await until_phase(net.PLAY): return
	check(net.round_id==2 and current_scene.players[1].health==100,"rematch")
	check(net.map_id==5 and current_scene.selected_bgm.resource_path.ends_with("/adventure/music/terminal.wav"),"rematch keeps selected map")
	await create_timer(0.25).timeout
	if host: net.leave()
	if not await until_phase(net.OFF): return
	await create_timer(0.25).timeout
	check(current_scene.scene_file_path==net.LOBBY,"disconnect")
	print("ONLINE_OK ",host," ",net.note)
	quit(1 if failed else 0)
