extends SceneTree
const AdventureBackdrop=preload("res://scripts/presentation/adventure_backdrop.gd")
const StagePlatforms=preload("res://scripts/combat/stage_platforms.gd")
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
	lobby._pick(4 if host else 5)
	await create_timer(0.32).timeout
	await shot("room")
	lobby._toggle()
	if not await until_phase(net.PLAY): return
	check(net.choices==[4,5],"selection includes new character")
	var a=current_scene
	check(net.map_id==5 and root.get_node("GameInput").map_id==5,"selected map applied to both peers")
	check(a.duel.platforms==StagePlatforms.for_map(5),"online terminal installs its deck surfaces")
	check(a.duel.platforms.size()==3,"online terminal has two upper decks and one middle deck")
	check(a.selected_bgm.resource_path.ends_with("/adventure/music/terminal.wav"),"online map selects matching music")
	check(a.intro_active and a.battle_intro.visible,"online match starts behind the inheritable intro")
	check(a.battle_intro.frame==net.COUNT_IN-net.countdown,"online intro begins on network countdown frame")
	var countdown_seen:Array[String]=[]
	a.battle_intro.countdown_changed.connect(func(value:String): countdown_seen.append(value))
	var map_backdrops:=0
	for child:Node in a.get_children():
		if child.get_script()==AdventureBackdrop:
			map_backdrops+=1
			check(child.stage_index==4,"online map selects matching background")
	check(map_backdrops==3,"online map backdrop tiles across scroll positions")
	await shot("start")
	var ticks:=0
	var saw_swap:=false
	var saw_voice_hold:=false
	var saw_middle_deck:=false
	var saw_intro_frames:=false
	var intro_sync_ok:=true
	var unlocked_cleanly:=false
	var playing:=0
	while net.phase==net.PLAY and ticks<1200:
		await physics_frame
		ticks+=1
		if net.countdown>0:
			saw_intro_frames=true
			if not a.intro_active or a.battle_intro.frame!=net.COUNT_IN-net.countdown:
				intro_sync_ok=false
			continue
		if playing==0:
			unlocked_cleanly=not a.intro_active and not a.battle_intro.visible
		playing+=1
		if not is_instance_valid(a): break
		if a.cinematic.get("phase")==&"stop" and a.cinematic.total==38:
			saw_voice_hold=true
		if a.players[0].grounded and a.players[0].y==-31:
			saw_middle_deck=true
		if not a.players[0].ink.is_empty() and a.players[0].ink.swapped:
			saw_swap=true
		if playing==20: check(a.players[1].x<480,"guest movement reached simulation")
		if playing==85: await shot("battle")
		if host:
			if playing in [28,51]: Input.action_press("p1_ranged")
			else: Input.action_release("p1_ranged")
			if playing in [2,3]: Input.action_press("p1_jump")
			else: Input.action_release("p1_jump")
			# The ink swap can put the guest on either side of the host.
			var gap: int = a.players[1].x - a.players[0].x
			if gap>44: Input.action_press("p1_right")
			else: Input.action_release("p1_right")
			if gap< -44: Input.action_press("p1_left")
			else: Input.action_release("p1_left")
			# Use the actual ultimate input so both peers exercise the extended cast.
			var cast: bool = saw_swap and a.players[0].energy==100
			if cast:
				Input.action_press("p1_guard")
			else:
				Input.action_release("p1_guard")
			if cast and ticks%6==0:
				Input.action_press("p1_skill")
			else:
				Input.action_release("p1_skill")
			if not cast and ticks%6==0 and absi(gap)<=52: Input.action_press("p1_attack")
			else: Input.action_release("p1_attack")
		else:
			if playing in [2,3]: Input.action_press("p1_jump")
			else: Input.action_release("p1_jump")
			if playing<182: Input.action_press("p1_left")
			else: Input.action_release("p1_left")
	Input.action_release("p1_guard")
	Input.action_release("p1_skill")
	Input.action_release("p1_attack")
	Input.action_release("p1_right")
	Input.action_release("p1_ranged")
	Input.action_release("p1_jump")
	check(saw_intro_frames and intro_sync_ok,"online intro follows committed countdown on both peers")
	check(countdown_seen==["3","2","1"],"online intro emits three, two, one once each")
	check(unlocked_cleanly and not a.intro_active,"online intro unlocks before gameplay")
	check(saw_middle_deck,"online jump lands on terminal middle deck")
	check(saw_voice_hold,"both peers observe the ink ultimate hold")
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
	check(current_scene.duel.platforms==StagePlatforms.for_map(5),"rematch keeps selectable decks")
	check(current_scene.intro_active and current_scene.battle_intro.visible,"rematch replays the synced intro")
	await create_timer(0.25).timeout
	if host: net.leave()
	if not await until_phase(net.OFF): return
	await create_timer(0.25).timeout
	check(current_scene.scene_file_path==net.LOBBY,"disconnect")
	print("ONLINE_OK ",host," ",net.note)
	quit(1 if failed else 0)
