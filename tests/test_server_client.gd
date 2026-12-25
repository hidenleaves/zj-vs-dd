extends SceneTree
## One headless game client for the dedicated-server integration test.
## Run two of these against a real server: -- --client a|b --server IP --port PORT

const Protocol = preload("res://scripts/net/protocol.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const AdventureBackdrop = preload("res://scripts/presentation/adventure_backdrop.gd")
const StagePlatforms = preload("res://scripts/combat/stage_platforms.gd")
var code_path := "user://test_room_code.txt"

var net
var role := "a"
var server := "127.0.0.1"
var port := 32477
var checks := 0
var failures := 0
var arena = null
var parry_tick := -1
var step_tick := -1
var crossed := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL %s %s" % [role, title])

func arg(name: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	var i := args.find(name)
	if i >= 0 and i + 1 < args.size():
		return args[i + 1]
	return fallback

func until(phase: int, timeout: int) -> bool:
	var end := Time.get_ticks_msec() + timeout
	while net.phase != phase and Time.get_ticks_msec() < end:
		await process_frame
	return net.phase == phase

func until_any(phases: Array, timeout: int) -> bool:
	var end := Time.get_ticks_msec() + timeout
	while not (net.phase in phases) and Time.get_ticks_msec() < end:
		await process_frame
	return net.phase in phases

func until_map(wanted: int, timeout: int) -> bool:
	var end := Time.get_ticks_msec() + timeout
	while net.map_id != wanted and Time.get_ticks_msec() < end:
		await process_frame
	return net.map_id == wanted

func fail(reason: String) -> void:
	printerr("FAIL %s %s" % [role, reason])
	failures += 1
	print("SERVER_CLIENT_FAIL role=%s reason=%s" % [role, reason])
	quit(1)

func run() -> void:
	role = arg("--client", "a")
	server = arg("--host", "127.0.0.1")
	port = int(arg("--port", "32477"))
	code_path = "res://artifacts/" + arg("--codefile", "test_room_code.txt").get_file()
	net = root.get_node("NetRoom")
	check(net != null, "NetRoom autoload")
	if net == null:
		fail("missing NetRoom")
		return
	if role == "a":
		var stale := ProjectSettings.globalize_path(code_path)
		if FileAccess.file_exists(code_path):
			DirAccess.remove_absolute(stale)
	if not net.connect_server(server, port):
		fail("connect rejected: " + net.note)
		return
	if not await until(net.LOBBY, 10000):
		fail("did not reach lobby: " + net.note)
		return
	check(true, "connected")

	if role == "a":
		net.create_room()
		if not await until(net.WAITING, 8000):
			fail("room not created: " + net.note)
			return
		var f := FileAccess.open(code_path, FileAccess.WRITE)
		if f:
			f.store_string(str(net.code))
		check(net.code >= 100000 and net.code <= 999999, "six digit code")
	else:
		var code := await wait_code(15000)
		if code <= 0:
			fail("no room code from host")
			return
		net.join_room(code)
		if not await until_any([net.WAITING, net.ROOM], 8000):
			fail("join failed: " + net.note)
			return

	if not await until(net.ROOM, 10000):
		fail("second player never arrived: " + net.note)
		return
	check(net.occupied[0] and net.occupied[1], "both seats occupied")

	var card:bool="--card" in OS.get_cmdline_user_args()
	var guard_step:bool="--guard-step" in OS.get_cmdline_user_args()
	var film:bool=card or "--finisher" in OS.get_cmdline_user_args()
	var clip_id:="boxer" if card else "qingya"
	var duration:=180 if card else 162
	var relay:bool="--team-flow" in OS.get_cmdline_user_args()
	if relay:
		var scenario=preload("res://tests/support/draft_scenario.gd").new()
		if not await scenario.drive(self):return
	else:
		if role == "a":
			check(net.choose_mode(1),"explicit host 1v1 selection")
			var timeout:=Time.get_ticks_msec()+3000
			while net.mode!=1 and Time.get_ticks_msec()<timeout: await process_frame
			net.choose_map(3)
			check(await until_map(3, 3000), "host map published by room server")
		else:
			check(await until_map(3, 4000), "guest received host map from room server")
			net.choose_map(4)
			await create_timer(0.2).timeout
			check(net.map_id == 3, "guest map change rejected")
		await create_timer(0.25).timeout

		check(net.mode==1 and net.revision>1,"format published")
		var selection:=[6,2] if film else [4,6]
		if "--yanchi" in OS.get_cmdline_user_args():selection=[7,6]
		if guard_step:
			var zj:=Roster.network_id(Roster.IDS.find("zj"))
			selection=[zj,zj]
		if card:
			var boxer:=Roster.network_id(Roster.IDS.find("boxer"))
			selection=[boxer,boxer]
		var pick:int=selection[net.seat]
		net.choose(pick, false)
		var deadline:=Time.get_ticks_msec()+8000
		while (net.draft.waiting() or net.choices!=selection) and Time.get_ticks_msec()<deadline:
			await process_frame
		check(net.choices==selection and net.choose(pick,true),"both rows synchronized before vote")

	if not await until(net.PLAY, 20000):
		fail("match never started: " + net.note)
		return
	arena = current_scene
	if "--probe-rejoin" in OS.get_cmdline_user_args():
		await verify_rejoin()
		return
	check(arena != null, "arena loaded")
	if arena == null:
		fail("arena missing")
		return
	check(net.map_id == 3 and root.get_node("GameInput").map_id == 3, "room map applied on match start")
	check(arena.duel.platforms == StagePlatforms.for_map(3), "room-server moon map installs ridge platform")
	check(arena.duel.platforms.size() == 1, "room-server moon map has one ridge")
	check(arena.selected_bgm.resource_path.ends_with("/adventure/music/rooftop.wav"), "room map selects matching music")
	check(arena.intro_active and arena.battle_intro.visible, "room match starts behind synced intro")
	check(arena.battle_intro.frame == Protocol.COUNT_IN - net.countdown, "room intro follows countdown clock")
	var countdown_seen: Array[String] = []
	arena.battle_intro.countdown_changed.connect(func(value: String): countdown_seen.append(value))
	var map_backdrops := 0
	for child: Node in arena.get_children():
		if child.get_script() == AdventureBackdrop:
			map_backdrops += 1
			check(child.stage_index == 2, "room map selects matching background")
	check(map_backdrops == 3, "room map backdrop tiles across scroll positions")

	if relay:
		check(arena.duel.relay!=null and arena.duel.relay.teams==[[4,2,0],[6,5,1]],"ordered full team config reached arena")
	var clip=arena.films.get(clip_id) if film else null
	if film and clip==null:
		fail("room match missing finisher "+clip_id)
		return
	var visible_frames:=0
	var film_at:=-1
	var playback_at:=-1
	var image_at:=-1
	var image_done:=false
	var cast_at:=-1
	var old_hp:=100
	var settled:=0
	var frozen_at:=-1
	var released:=false
	var ticks := 0
	var playing := 0
	var saw_ridge := false
	var saw_intro_frames := false
	var intro_sync_ok := true
	var unlocked_cleanly := false
	while net.phase == net.PLAY and ticks < (5300 if relay else 2400):
		await physics_frame
		ticks += 1
		if guard_step:
			drive_guard_step()
		if net.countdown > 0:
			saw_intro_frames = true
			if not arena.intro_active or arena.battle_intro.frame != Protocol.COUNT_IN - net.countdown:
				intro_sync_ok = false
			continue
		if playing == 0:
			unlocked_cleanly = not arena.intro_active and not arena.battle_intro.visible
		playing += 1
		if arena.players[0].grounded and arena.players[0].y == -94:
			saw_ridge = true
		if guard_step: continue
		# A knockback can push either fighter off the ridge. Follow via a real drop input.
		var own = arena.players[net.seat]
		var other = arena.players[1 - net.seat]
		if not film and own.grounded and other.grounded and own.y < other.y:
			# Drop is edge-triggered and ignored during recovery. Leave a release gap.
			for action in ["p1_left", "p1_right", "p1_attack", "p1_jump"]:
				Input.action_release(action)
			if own.state == own.State.FREE and playing % 8 == 0:
				net.actions.sample({drop=true})
			continue
		if film:
			var d=arena.duel
			if d.ultimate_event>0 and cast_at<0:cast_at=net.frame
			if clip.visible:
				check(arena.finale==clip and arena._overlay_ticks>0,"selected fighter owns overlay")
				if card:
					check(clip.poster.is_visible_in_tree() and clip.poster.texture!=null,"visible boxer artwork")
					# A physics tick without a room commit must hold the same image.
					check(clip.clock==duration-d.finisher_left and d.players[1].health==0,"card follows committed KO clock")
					check(clip.clock in [visible_frames-1,visible_frames],"no skipped or reversed card frames")
					if clip.clock==visible_frames:visible_frames+=1
				else:
					check(not clip.poster.visible,"no still before video")
			if clip.visible and arena._overlay_ticks>0:
				if image_at<0:
					image_at=net.frame-clip.clock
					playback_at=Engine.get_physics_frames()-clip.clock
					print("ROOM_IMAGE_BEGIN seat=",net.seat," frame=",image_at," since_cast=",image_at-cast_at)
					if card:
						check(cast_at>0 and d.finisher_left==duration and d.finisher_lead==0,"card starts on committed KO")
					else:
						check(cast_at>0 and image_at-cast_at in range(90,119),"image follows the last spoken syllable")
				check(d.finisher_left>0 and d.ko_slow_clock==0,"no knockdown behind film")
				check(not image_done and arena.hud.finisher_pending and not arena.result_sound_played,"one film before KO announcement")
				if not card:
					check(Engine.get_physics_frames()-playback_at==clip.clock,"local playback independent of commits")
			elif image_at>=0 and not image_done:
				image_done=true
				if not card:
					check(Engine.get_physics_frames()-playback_at in range(duration,duration+4),"complete visible clip")
				check(not arena.hud.finisher_pending and not clip.sound.playing,"handoff after the last frame")
			if d.pending_result!="" and not image_done:
				check(arena.hud.finisher_pending and not arena.result_sound_played,"no early knockout panel")
			if d.finisher_left>0:
				if film_at<0:
					film_at=net.frame-(duration+d.finisher_lead-d.finisher_left)
					frozen_at=d.tick
					print("ROOM_FILM_BEGIN seat=",net.seat," frame=",film_at," tick=",frozen_at)
				check(not released and d.result=="" and d.finisher_side==0 and d.tick==frozen_at,"protocol window before KO")
				check(net.frame-film_at==duration+d.finisher_lead-d.finisher_left,"each committed frame advances the server window once")
			elif film_at>=0 and not released:
				released=true
				check(net.frame-film_at-d.finisher_lead in range(duration,duration+4),"full film after cast tail")
				print("ROOM_FILM_END seat=",net.seat," frame=",net.frame," shown=",visible_frames if card else clip.shown_frames)
			if role=="a":
				var lead=d.players[0]
				var target=d.players[1]
				var close:bool=absi(target.x-lead.x)<=44
				if target.health!=old_hp:
					print("ROOM_FILM_HIT frame=",net.frame," hp=",target.health," move=",lead.move," energy=",lead.energy," gap=",target.x-lead.x)
					old_hp=target.health
				var strike:bool=target.health<=(lead.moves[5].damage if card else 35) and lead.energy==100
				settled=settled+1 if close and strike and (settled>=12 or lead.state==lead.State.FREE) and target.grounded else 0
				if playing%240==0 and film_at<0:
					print("ROOM_FILM_APPROACH frame=",net.frame," hp=",target.health," energy=",lead.energy," gap=",target.x-lead.x)
				var commands:={"p1_jump":false,"p1_left":not close and lead.x>target.x,
					"p1_right":not close and lead.x<target.x,"p1_guard":settled>=12 and settled<28,
					"p1_attack":close and not strike and ticks%37==0,"p1_skill":settled==21}
				for action in commands:
					if commands[action] and film_at<0:Input.action_press(action)
					else:Input.action_release(action)
				if settled in [21,22]:
					print("ROOM_FILM_KEYS guard=",Input.is_action_pressed("p1_guard")," activation=",Input.is_action_just_pressed("p1_skill"))
			continue
		if role == "a":
			var p1 = arena.players[0]
			var p2 = arena.players[1]
			if playing in [2,3]:
				Input.action_press("p1_jump")
			else:
				Input.action_release("p1_jump")
			if p2.x - p1.x > 44:
				Input.action_press("p1_right")
			else:
				Input.action_release("p1_right")
			if ticks % 6 == 0 and p2.x - p1.x <= 52:
				Input.action_press("p1_attack")
			else:
				Input.action_release("p1_attack")
		else:
			if playing in [2,3]:
				Input.action_press("p1_jump")
			else:
				Input.action_release("p1_jump")
			if playing < 182:
				Input.action_press("p1_left")
			else:
				Input.action_release("p1_left")
	if film:
		check(film_at>0 and released,"lethal cast triggered and completed")
		check(image_at>0 and image_done and not clip.visible and arena.result_sound_played,"film yielded to result")
		if card:
			check(image_at==film_at and visible_frames==duration,"one full 180-frame boxer card")
			print("ROOM_CARD frame=%d tick=%d shown=%d" % [film_at,frozen_at,visible_frames])
	if guard_step:
		check(parry_tick>0 and step_tick==parry_tick+1, "perfect guard into first actionable dash")
		check(crossed, "guest crossed through host before the follow-up")
	for action in ["p1_right","p1_left","p1_attack","p1_jump","p1_guard","p1_skill","p1_dash"]:
		Input.action_release(action)

	check(saw_intro_frames and intro_sync_ok, "room intro follows committed countdown")
	check(countdown_seen == ["3", "2", "1"], "room intro emits three, two, one once each")
	check(unlocked_cleanly and not arena.intro_active, "room intro unlocks before gameplay")
	if film or guard_step:check(not saw_ridge,"grounded scenario stays on the same floor as the target")
	else:check(saw_ridge, "room online jump lands on the moon ridge")
	if net.phase != net.OVER:
		fail("match did not finish phase=%d note=%s" % [net.phase, net.note])
		return
	var result := String(arena.duel.result)
	check(result == "P1 WINS", "P1 wins")
	print("CLIENT_RESULT role=%s result=%s round=%d frame=%d digest=%d tick=%d" % [
		role, result, net.round_id, net.frame, Protocol.digest(arena.duel), arena.duel.tick])

	if relay:
		check(arena.duel.relay.cursor==[0,3],"all three guest fighters defeated")
		print("TEAM_BOUTS ",arena.duel.relay.bouts)
	if role=="a":net.rematch()
	var invitation_deadline:=Time.get_ticks_msec()+3500
	while net.phase==net.OVER and not net.votes[0] and Time.get_ticks_msec()<invitation_deadline:
		await process_frame
	check(net.phase==net.OVER and net.votes==[true,false], "one rematch vote is visible on both peers before accepting")
	if role=="b":
		await create_timer(.35).timeout
		net.rematch()
	if not await until(net.PLAY, 20000):
		fail("rematch never started: " + net.note)
		return
	await process_frame
	arena = current_scene
	if film:check(arena.duel.finisher_left==0 and arena.films.has(clip_id) and not arena.films[clip_id].visible,"fresh match has no film")
	check(net.round_id == (3 if relay else 2), "next round increments")
	if relay:
		check(arena.duel.relay.cursor==[0,0] and arena.duel.relay.teams==[[4,2,0],[6,5,1]],"fresh ordered relay in rematch")
	check(arena != null and arena.duel.players[1].health == 100, "fresh health")
	check(net.map_id == 3 and arena.selected_bgm.resource_path.ends_with("/adventure/music/rooftop.wav"), "room rematch keeps selected map")
	check(arena.duel.platforms == StagePlatforms.for_map(3), "room rematch keeps selectable ridge")
	check(arena.intro_active and arena.battle_intro.visible, "room rematch replays synced intro")
	check(await preload("res://tests/support/drop_rematch.gd").check_drop(self,net,-94),"both seats dropped through the rematch deck")

	if role == "a":
		net.leave_room("测试结束")
	else:
		# The return-to-draft message can arrive before the new seat snapshot.
		if not await until(net.WAITING, 8000):
			fail("opponent leave not received: " + net.note)
			return
		check(net.phase == net.WAITING, "room waits for a new opponent")
		net.disconnect_server("测试结束")

	await create_timer(0.4).timeout
	if role=="a" and FileAccess.file_exists(code_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(code_path))
	print("SERVER_CLIENT_OK role=%s checks=%d failures=%d" % [role, checks, failures])
	quit(failures)

func drive_guard_step() -> void:
	# Schedule by outgoing sequence even while the countdown drains. A stalled
	# packet must not turn a single guard or dash press into repeated inputs.
	var n:int=net.sent-Protocol.COUNT_IN
	var host:bool=net.seat==0
	var approach:=n>=0 and n<46
	# After the guest crosses, walk back into reach between combos.
	var commands:={"p1_right":(host and approach) or (not host and n>=72),
		"p1_left":(not host and (approach or n==50)) or (host and n>=72),
		"p1_attack":host and (n==46 or (n>=72 and n%6==0)),
		"p1_guard":not host and n>=46 and n<=51,
		"p1_dash":not host and n==50}
	for action in commands:
		if not commands[action]: Input.action_release(action)
		elif not Input.is_action_pressed(action): Input.action_press(action)

	var d=arena.duel
	var guest=d.players[1]
	if parry_tick<0 and not d.impacts.is_empty() and d.impacts[0].get("close_parry",false):
		parry_tick=d.tick
		check(d.impacts[0].source==0 and guest.health==100 and d.freeze>0, "guest perfect block")
	if d.guard_step_side>=0 and d.tick!=step_tick:
		check(step_tick<0 and guest.state==guest.State.DASH and guest.parry_until<0, "one guard cancel")
		step_tick=d.tick
		print("ROOM_GUARD_STEP parry=%d frame=%d tick=%d side=%d direction=%d digest=%d" % [
			parry_tick,net.frame,step_tick,d.guard_step_side,guest.direction,Protocol.digest(d)])
	if step_tick>0 and guest.state==guest.State.DASH and guest.x<d.players[0].x:
		crossed=true

func wait_code(timeout: int) -> int:
	var end := Time.get_ticks_msec() + timeout
	while Time.get_ticks_msec() < end:
		if FileAccess.file_exists(code_path):
			var f := FileAccess.open(code_path, FileAccess.READ)
			if f:
				var text := f.get_as_text().strip_edges()
				if text.is_valid_int() and int(text) > 0:
					return int(text)
		await create_timer(0.1).timeout
	return 0

func verify_rejoin() -> void:
	var room_code=net.code
	var old_seat=net.seat
	var old_match=net.round_id
	var old_picks=net.choices.duplicate()
	while net.frame<280 and net.phase==net.PLAY: await process_frame
	print("CUT_READY role=",role," frame=",net.frame," room=",room_code," seat=",old_seat)
	var limit:=Time.get_ticks_msec()+24000
	var last=-1
	while Time.get_ticks_msec()<limit:
		if net.phase!=last:
			print("PHASE ",net.phase," ",net.note," online=",net.online," frame=",net.frame)
			last=net.phase
		if net.phase==net.ROOM and net.online==[true,true] and net.round_id==old_match:break
		await process_frame
	await create_timer(0.6).timeout
	print("REJOIN role=",role," phase=",net.phase," room=",net.code," seat=",net.seat," picks=",net.choices," scene=",current_scene.scene_file_path," frame=",net.frame," round=",net.round_id," map=",net.map_id)
	check(net.phase==net.ROOM and net.code==room_code and net.seat==old_seat and net.online==[true,true],"room restored")
	check(current_scene!=arena and net.frame==0,"stale arena discarded")
	check(net.choices==old_picks and net.map_id==3,"map and choices retained")
	if net.phase!=net.ROOM:
		fail("no rejoin")
		return
	check(net.choose(old_picks[net.seat],true),"new ready vote")
	if not await until(net.PLAY,18000):
		fail("second match: "+net.note)
		return
	check(net.round_id==old_match+1,"new match")
	while net.frame<280 and net.phase==net.PLAY: await process_frame
	check(net.phase==net.PLAY and net.frame>=280,"second play")
	print("CLIENT_RESULT role=",role," round=",net.round_id," seatok=",net.seat==old_seat)
	await create_timer(0.8).timeout
	# Let both peers finish collecting proof before tearing down the arena.
	if role=="b":
		net.leave_room("测试结束")
		await create_timer(0.6).timeout
	else:
		check(await until(net.WAITING,8000),"guest left restored match")
	net.disconnect_server("测试结束")
	await create_timer(0.6).timeout
	print("SERVER_CLIENT_OK role=",role," errors=",failures)
	if role=="a" and FileAccess.file_exists(code_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(code_path))
	quit(int(failures>0))
