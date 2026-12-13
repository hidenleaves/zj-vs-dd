extends SceneTree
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
	lobby._pick(4 if host else 1)
	await create_timer(0.32).timeout
	await shot("room")
	lobby._toggle()
	if not await until_phase(net.PLAY): return
	check(net.choices==[4,1],"selection")
	var a=current_scene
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
	await create_timer(0.25).timeout
	if host: net.leave()
	if not await until_phase(net.OFF): return
	await create_timer(0.25).timeout
	check(current_scene.scene_file_path==net.LOBBY,"disconnect")
	print("ONLINE_OK ",host," ",net.note)
	quit(1 if failed else 0)
