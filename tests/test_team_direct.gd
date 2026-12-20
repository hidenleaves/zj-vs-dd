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
	root.get_texture().get_image().save_png("res://artifacts/net-"+("host-" if host else "guest-")+file+".png")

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
	root.get_node("VersionClient").checked=true
	root.get_node("NetRoom").block_auto=true
	var book=root.get_node("MatchLog")
	book.recording_enabled=false
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--replays="):continue
		var tag:=arg.trim_prefix("--replays=")
		if tag.length()!=32 or not tag.is_valid_hex_number(false):continue
		var temp:=ProjectSettings.globalize_path("res://artifacts/net_replay_"+tag+"/")
		book.history_path=temp+"history.jsonl"
		book.frame_directory=temp+"frames"
		book.recording_enabled=true
		book.reload()
	net=root.get_node("NetDuel")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	current_scene._on_mode_activated(2)
	await scene_changed
	var lobby=current_scene
	await process_frame
	lobby._set_tab("direct")
	lobby.addresses=["127.0.0.1"]
	await shot("lobby")
	lobby.ip.text="127.0.0.1"
	lobby.port.text="32476"
	lobby._enter(host)
	if host: await shot("waiting")
	if not await until_phase(net.ROOM): return
	await process_frame
	lobby._refresh()
	var ui=lobby.selector
	check(ui!=null,"direct room presents shared selector")
	if host:
		ui.map_button.grab_focus()
		var left:=InputEventKey.new()
		left.keycode=KEY_LEFT
		left.pressed=true
		ui._input(left)
		check(await until_map(5),"host map selection published")
	else:
		check(await until_map(5),"guest received host map selection")
		check(ui.map_button.disabled,"guest sees locked map selector")
		ui.cycle_map()
		await create_timer(0.2).timeout
		check(net.map_id==5,"guest cannot overwrite host map")
	ui.pick(net.seat,4 if host else 5)
	await create_timer(.32).timeout
	ui.fight_button.pressed.emit()
	if not await until_phase(net.PLAY):return
	var a=current_scene
	check(a.duel.relay!=null,"team enabled")
	if a.duel.relay==null:quit(1);return
	print("TEAMS ",a.duel.relay.teams)
	var n:=0
	while net.phase==net.PLAY and n<8500:
		await physics_frame
		n+=1
		if net.countdown>0:continue
		var dx:int=a.players[1].x-a.players[0].x
		if host:
			for action in ["p1_right","p1_left","p1_attack","p1_jump","p1_ranged","p1_skill"]:
				Input.action_release(action)
			if absi(dx)>43:Input.action_press("p1_right" if dx>0 else "p1_left")
			if a.players[0].y>a.players[1].y:Input.action_press("p1_jump")
			if absi(dx)<=55 and n%4==0:Input.action_press("p1_attack")
			if absi(dx)>65 and n%25==0:Input.action_press("p1_ranged")
	print("SYNC ",net.frame," ",net._digest(a.duel)," ",a.duel.result," ",a.duel.relay.cursor)
	check(a.duel.result=="P1 WINS" and a.duel.relay.cursor[1]==3,"relay victory")
	await create_timer(.5).timeout
	if host:net.leave()
	await until_phase(net.OFF)
	await create_timer(.35).timeout
	quit(int(failed))
