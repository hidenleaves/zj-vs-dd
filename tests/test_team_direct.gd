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
		left.keycode=KEY_N
		left.pressed=true
		ui._input(left)
		check(await until_map(5),"host map selection published")
	else:
		check(await until_map(5),"guest received host map selection")
		check(ui.map_button.disabled,"guest sees locked map selector")
		ui.cycle_map()
		await create_timer(0.2).timeout
		check(net.map_id==5,"guest cannot overwrite host map")
	var umbrella:bool="--shenbaiye" in OS.get_cmdline_user_args()
	var mechanic:bool="--moqianji" in OS.get_cmdline_user_args()
	var wanted:=[[9,2,8],[9,1,6]] if mechanic else [[4,2,0],[8,7,6]] if umbrella else [[4,2,0],[5,1,6]]
	for j in 3:
		ui.pick(net.seat,wanted[net.seat][j])
		check(ui.squads[net.seat]==wanted[net.seat].slice(0,j+1),"direct incremental selection")

	# Wait for both complete, acknowledged teams, not a timer. A peer may
	# still be editing after the first participant has already loaded.
	var shown:Array=wanted.duplicate(true)
	shown[1-net.seat]=net.draft.roster_order(wanted[1-net.seat])
	var replica:Array=wanted if host else shown
	var end:=Time.get_ticks_msec()+8000
	while (net.draft.waiting() or net.draft.state.pair()!=replica or not ui._can_lock(net.seat)) and Time.get_ticks_msec()<end:
		await process_frame
	ui.sync_room()
	if net.draft.state.pair()!=replica or ui.state.pair()!=shown or ui.fight_button.disabled:
		printerr("FAIL draft convergence ",net.draft.packet())
		quit(1)
		return
	var session:int=net.draft.state.session
	var epoch:int=net.draft.epoch
	if not host:check(net.vote_map(2),"guest votes before disconnect")
	while (net.draft.waiting() or net.draft.state.ballots!=[5,2]) and Time.get_ticks_msec()<end:await process_frame
	check(net.draft.state.ballots==[5,2],"unsealed votes present before reconnect")
	if host:
		check(net.choose(net.choices[0],true),"first host vote")
	else:
		while not net.votes[0] and Time.get_ticks_msec()<end:await process_frame
		check(net.votes[0],"guest sees host vote")
		net.peer.disconnect_peer(1)
	if not await until_phase(net.WAITING if host else net.CONNECTING,5000):return
	if not await until_phase(net.ROOM,9000):return
	await process_frame
	lobby._refresh()
	ui=lobby.selector
	check(ui!=null and net.draft.state.session==session and net.draft.epoch>epoch and net.votes==[false,false],"direct reconnect clears both locks")
	check(net.draft.state.teams==replica and ui.state.pair()==shown,"direct reconnect preserves full lineups")
	print("DIRECT_REJOIN_OK epoch=",net.draft.epoch)
	# The other seat may already have voted in the new epoch. Our own
	# vote must be at the default and the previous guest vote cannot survive.
	check(net.draft.state.ballot(net.seat)==5 and net.draft.state.ballot(1)!=2,"no stale ballots")
	ui.sync_room()
	check(ui.ballot_cards[1-net.seat].disabled and not ui.ballot_cards[net.seat].disabled,"vote after reconnect")
	ui._change_stage(-2 if host else -1)
	end=Time.get_ticks_msec()+4000
	while (net.draft.waiting() or net.draft.state.ballots!=[3,4]) and Time.get_ticks_msec()<end:await process_frame
	check(net.draft.state.ballots==[3,4],"opposing map votes")
	ui.sync_room()
	await shot("room")
	print("DRAFT_READY seat=",net.seat," ticket=",ui.state.config().ticket," teams=",wanted)
	ui.fight_button.pressed.emit()
	if not await until_phase(net.PLAY):return
	var a=current_scene
	check(a.battle_intro.duration==net.COUNT_IN and a.intro_active,"direct team match waits for both starters")
	check(net.map_id in [3,4] and net.map_id==a.duel.map_id and a.match_config.map_id==net.map_id,"drawn map reaches duel")
	print("BALLOT_RESULT seat=",net.seat," map=",net.map_id," config=",a.match_config.ticket)
	check(net.draft.revealed and a.duel.relay!=null,"full order revealed before team fight")
	if a.duel.relay==null:quit(1);return
	check(a.duel.relay.teams==wanted and a.match_config.teams==wanted,"both full rows reach arena")
	if umbrella:
		check(a.players[1].kind==7 and a.players[1].umbrella.phase==0,"guest starts in Bailu form")
	print("TEAMS ",a.duel.relay.teams)
	var n:=0
	while net.phase==net.PLAY and n<net.COUNT_IN+8350:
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
	if not failed:print("TEAM_DIRECT_OK")
	quit(int(failed))
