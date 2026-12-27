extends SceneTree
const SetRound=preload("res://tests/support/series_round.gd")
## One headless game client for the dedicated-server integration test.
## Run two of these against a real server: -- --client a|b --server IP --port PORT

const Protocol = preload("res://scripts/net/protocol.gd")
const Opening = preload("res://tests/support/net_intro_probe.gd")
const Scenario = preload("res://tests/support/draft_scenario.gd")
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
var opening := 0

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
	code_path = arg("--test-output", "res://artifacts").path_join(arg("--codefile", "test_room_code.txt").get_file())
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

	check(await SetRound.open(self,net),"host set length")
	var spear_card:bool="--yanchi-card" in OS.get_cmdline_user_args()
	var spear_hp:=12 if "--early-ko" in OS.get_cmdline_user_args() else 32
	var card:bool=spear_card or "--card" in OS.get_cmdline_user_args()
	var guard_step:bool="--guard-step" in OS.get_cmdline_user_args()
	var film:bool=card or "--finisher" in OS.get_cmdline_user_args()
	var clip_id:="yanchi" if spear_card else "boxer" if card else "qingya"
	var duration:=180 if card else 162
	var relay:bool="--team-flow" in OS.get_cmdline_user_args()
	var umbrella:bool="--shenbaiye" in OS.get_cmdline_user_args()
	var mechanic:bool="--moqianji" in OS.get_cmdline_user_args()
	var bond:bool="--bond" in OS.get_cmdline_user_args()
	var expected_rows:Array=[[9,2,8],[6,9,1]] if mechanic else Scenario.UMBRELLA if umbrella else Scenario.STANDARD
	if relay:
		var scenario=Scenario.new()
		if not await scenario.drive(self,expected_rows):return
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
			check(net.map_id == 3, "guest cannot set map for both players")
			check(net.vote_map(3),"guest votes for moon")
		var ballot_until:=Time.get_ticks_msec()+4000
		while (net.draft.waiting() or net.draft.state.ballots!=[3,3]) and Time.get_ticks_msec()<ballot_until:await process_frame
		check(net.draft.state.ballots==[3,3],"same stage acknowledged")
		await create_timer(0.25).timeout

		check(net.mode==1 and net.revision>1,"format published")
		var selection:=[6,2] if film else [4,6]
		if bond:
			selection=[Roster.network_id(Roster.IDS.find("xuanyi")),Roster.network_id(Roster.IDS.find("xuanling"))]
		if umbrella:
			selection=[Roster.network_id(Roster.IDS.find("shenbaiye")),Roster.network_id(Roster.IDS.find("yanchi"))]
		if mechanic:selection=[Roster.network_id(9),Roster.network_id(1)]
		if spear_card or "--yanchi" in OS.get_cmdline_user_args():
			selection=[Roster.network_id(Roster.IDS.find("yanchi")),Roster.network_id(Roster.IDS.find("qingya"))]
		if guard_step:
			var zj:=Roster.network_id(Roster.IDS.find("zj"))
			selection=[zj,zj]
		if card and not spear_card:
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
	var probe:=Opening.new()
	opening=probe.watch(self,net,arena,"tea" if bond else "")
	check(arena.intro_active and arena.battle_intro.visible and arena.battle_intro.duration==opening, "room match starts behind both gestures")
	check(arena.battle_intro.frame == opening - net.countdown, "room intro follows countdown clock")
	var cues: Array[int]=[]
	arena.battle_intro.unlocked.connect(func():
		cues.append(arena.duel.tick)
		if cues.size()==1:check(net.frame==opening+1,"first room input follows both gestures"))
	var map_backdrops := 0
	for child: Node in arena.get_children():
		if child.get_script() == AdventureBackdrop:
			map_backdrops += 1
			check(child.stage_index == 2, "room map selects matching background")
	check(map_backdrops == 3, "room map backdrop tiles across scroll positions")

	if relay:
		check(arena.duel.relay!=null and arena.duel.relay.teams==expected_rows,"ordered full team config reached arena")
	if umbrella:
		check(arena.duel.players[0].kind==Roster.KINDS[Roster.IDS.find("shenbaiye")],"umbrella starter loaded")
	if mechanic:
		check(arena.players[0].works!=null,"loaded Mo Qianji")
	var night_seen:=false
	var draw_seen:=false
	var night_bout:=-1
	var cut_blocked:=false
	var cut_crossed:=false
	var clip=arena.films.get(clip_id) if film else null
	if film and clip==null:
		fail("room match missing finisher "+clip_id)
		return
	var visible_frames:=0
	var spear_ages: Array[int] = []
	var fall_tick:=-1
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
	while net.phase == net.PLAY and ticks < opening + (5150 if relay else 2250):
		await physics_frame
		ticks += 1
		probe.observe(net,arena)
		if guard_step:
			drive_guard_step()
		if net.countdown > 0:
			saw_intro_frames = true
			if not arena.intro_active or arena.battle_intro.frame != opening - net.countdown or arena.duel.tick!=0 or not cues.is_empty():
				intro_sync_ok = false
			continue
		if playing == 0:
			unlocked_cleanly=not arena.intro_active and not arena.battle_intro.active
		playing += 1
		if umbrella:
			var bout:int=arena.duel.relay.cursor[1] if relay else 0
			if not draw_seen and arena.duel.awakening_mask()==1 and arena.cinematic.phase==&"stop":
				draw_seen=true
				check(arena.hud.portrait_ticks[0]>0 and arena.duel.freeze>0 and arena.duel.finisher_left==0,"awakening cut-in")
				print("ROOM_YELAN_HOLD seat=",net.seat," tick=",arena.duel.tick," shift=",arena.players[0].umbrella.shift)
			if night_bout!=bout and arena.duel.players[0].umbrella.phase==2:
				night_bout=bout
				night_seen=true
				print("ROOM_YELAN seat=",net.seat," bout=",bout," frame=",net.frame," tick=",arena.duel.tick)
			if not relay and night_seen and not cut_crossed:
				var caster=arena.players[0]
				var foe=arena.players[1]
				if caster.move==5 and caster.contact:
					if not cut_blocked:
						check(absi(caster.x-foe.x)>154 and not caster.confirmed and foe.health==98,"guarded long cut")
						cut_blocked=true
					if (caster.x-foe.x)*caster.face>=40:
						cut_crossed=true
						print("ROOM_YELAN_CROSS x=",caster.x,",",foe.x," hp=",foe.health)
				drive_cut(cut_crossed)
			else:
				drive_umbrella(night_bout==bout)
			continue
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
			if spear_card and d.players[0].move == 5:
				var attacker=d.players[0]
				var victim=d.players[1]
				if victim.health==0 and attacker.state==attacker.State.ATTACK:
					check(victim.state==victim.State.STUN and d.pending_result=="","no fall before recovery")
				if fall_tick<0 and victim.state==victim.State.KO:
					fall_tick=d.tick
					check(attacker.hits==8 and released and attacker.state==attacker.State.FREE,"complete cast and card before fall")
				if attacker.hits > spear_ages.size():
					check(attacker.hits == spear_ages.size()+1,"every spear contact committed")
					check(victim.health == maxi(0,spear_hp - 4*attacker.hits),"damage capped at zero")
					if not spear_ages.is_empty():
						check(attacker.last_hit - spear_ages.back() == 14,"fourteen active ticks between contacts")
					spear_ages.append(attacker.last_hit)
					print("ROOM_SPEAR hit=%d frame=%d age=%d hp=%d digest=%d" % [
						attacker.hits,net.frame,attacker.last_hit,d.players[1].health,Protocol.digest(d)])
			if clip.visible:
				check(arena.finale==clip and arena._overlay_ticks>0,"selected fighter owns overlay")
				if card:
					check(clip.poster.is_visible_in_tree() and clip.poster.texture!=null,"visible "+clip_id+" artwork")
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
				var threshold:int=spear_hp if spear_card else lead.moves[5].damage if card else 35
				var strike:bool=target.health<=threshold and lead.energy==100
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
		if mechanic:
			for action in ["p1_attack","p1_left","p1_right","p1_guard","p1_ranged","p1_skill"]:
				Input.action_release(action)
			if role=="a":
				var caster=arena.players[0]
				var target=arena.players[1]
				var gap:int=target.x-caster.x
				if absi(gap)>44:Input.action_press("p1_right" if gap>0 else "p1_left")
				if caster.energy==100 and absi(gap)<140 and caster.state==caster.State.FREE:
					Input.action_press("p1_guard")
					Input.action_press("p1_skill")
				elif absi(gap)<56 and playing%6==0:Input.action_press("p1_attack")
				elif absi(gap)>140 and absi(gap)<210 and caster.can_ranged() and playing%7==0:Input.action_press("p1_ranged")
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
			if spear_card:
				check(spear_ages.size()==8 and fall_tick>frozen_at,"all eight contacts before fall")
				check(arena.duel.tick-fall_tick==arena.duel.players[1].KO_FALL_FRAMES,"full fall after recovery")
			check(image_at==film_at and visible_frames==duration,"one full 180-frame "+clip_id+" card")
			print("ROOM_CARD frame=%d tick=%d shown=%d" % [film_at,frozen_at,visible_frames])
	if guard_step:
		check(parry_tick>0 and step_tick==parry_tick+1, "perfect guard into first actionable dash")
		check(crossed, "guest crossed through host before the follow-up")
	for action in ["p1_right","p1_left","p1_attack","p1_jump","p1_guard","p1_skill","p1_dash"]:
		Input.action_release(action)

	check(saw_intro_frames and intro_sync_ok, "room intro follows committed countdown")
	probe.verify(self,Protocol.VERSION)
	check(not cues.is_empty() and cues[0]==0 and cues.count(0)==1,"FIGHT once at first playable commit")
	check(unlocked_cleanly and not arena.intro_active, "room intro unlocks before gameplay")
	if film or guard_step or umbrella or mechanic:check(not saw_ridge,"grounded scenario stays on the same floor as the target")
	else:check(saw_ridge, "room online jump lands on the moon ridge")
	if net.phase != net.OVER:
		fail("match did not finish phase=%d note=%s" % [net.phase, net.note])
		return
	var result := String(arena.duel.result)
	check(result == "P1 WINS", "P1 wins")
	if bond:check(arena.players[1].health==0,"the fan bout reached a real knockout")
	if umbrella:check(draw_seen and night_seen,"day to night cut-in and transition in network play")
	if umbrella and not relay:check(cut_blocked and cut_crossed,"blocked cut swaps sides in a live room")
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
	check(await SetRound.resume(self,net,result),"live server intermission")
	if not await until(net.PLAY, 20000):
		fail("rematch never started: " + net.note)
		return
	await process_frame
	arena = current_scene
	if SetRound.enabled():check(arena.duel.series==[3,1,0,1,0],"score reached new arena")
	if film:check(arena.duel.finisher_left==0 and arena.films.has(clip_id) and not arena.films[clip_id].visible,"fresh match has no film")
	check(net.round_id == (3 if relay else 2), "next round increments")
	if relay:
		check(arena.duel.relay.cursor==[0,0] and arena.duel.relay.teams==expected_rows,"fresh ordered relay in rematch")
	if umbrella:
		var u:Dictionary=arena.duel.players[0].umbrella
		check(u.phase==0 and u.units==0 and u.ticks==0 and u.shift==0,"rematch resets umbrella")
	check(arena != null and arena.duel.players[1].health == 100, "fresh health")
	check(net.map_id == 3 and arena.selected_bgm.resource_path.ends_with("/adventure/music/rooftop.wav"), "room rematch keeps selected map")
	check(arena.duel.platforms == StagePlatforms.for_map(3), "room rematch keeps selectable ridge")
	var next_opening:=Protocol.countdown_for(net.sealed)
	check(next_opening==(420 if bond and not SetRound.enabled() else 300),"room rematch uses the new starting pair")
	check(arena.intro_active and arena.battle_intro.visible and arena.battle_intro.duration==next_opening, "room rematch replays synced intro")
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

# After the seventh parry both players back away. Hold guard before the
# draw so this tests a normal block, not a perfect defense or a clean hit.
func drive_cut(done:bool)->void:
	var hero=arena.players[0]
	var gap:int=arena.players[1].x-hero.x
	var retreat:bool=not done and hero.umbrella.finish_damage==0 and absi(gap)<235
	var axis:=signi(gap)*(-1 if net.seat==0 else 1) if retreat else 0
	var ready:bool=not done and not retreat
	var commands:={"p1_left":axis<0,"p1_right":axis>0,"p1_attack":false,"p1_guard":ready,
		"p1_skill":ready and net.seat==0 and hero.umbrella.finish_damage==0 and net.sent%15==0}
	for action in commands:
		if not commands[action]:Input.action_release(action)
		elif not Input.is_action_pressed(action):Input.action_press(action)

func drive_umbrella(awakened:bool) -> void:
	# Only real input earns the form. Synchronize the guard and attack buttons
	# against the outgoing command clock, independent of local packet batching.
	var elapsed:int=net.sent-opening
	var host:bool=net.seat==0
	var gap:int=arena.players[1].x-arena.players[0].x
	var pulse:int=posmod(elapsed-80,42)
	# Night combo four can swap sides, so track the opponent on both axes
	# of the left/right control and release the previous direction immediately.
	var approach:int=gap if host else -gap
	var charge:bool=not awakened and elapsed>=80 and absi(gap)<=54
	var commands:={"p1_right":approach>42,"p1_left":approach< -42,
		"p1_guard":host and charge and pulse<12,
		"p1_attack":(not host and charge and pulse==0) or (host and awakened and absi(gap)<=56 and elapsed%6==0)}
	if elapsed%360==0:
		print("ROOM_UMBRELLA frame=",net.frame," hp=",arena.players[1].health," gap=",gap," phase=",arena.players[0].umbrella.phase," units=",arena.players[0].umbrella.units)
	for action in commands:
		if not commands[action]:Input.action_release(action)
		elif not Input.is_action_pressed(action):Input.action_press(action)


func drive_guard_step() -> void:
	# Schedule by outgoing sequence even while the countdown drains. A stalled
	# packet must not turn a single guard or dash press into repeated inputs.
	var n:int=net.sent-opening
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
	var cut_frame:=Protocol.countdown_for(net.sealed)+130
	var room_code=net.code
	var old_seat=net.seat
	var old_match=net.round_id
	var old_picks=net.choices.duplicate()
	while net.frame<cut_frame and net.phase==net.PLAY: await process_frame
	check(net.phase==net.PLAY and net.countdown==0 and net.frame>=cut_frame,"cut during actual combat")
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
	cut_frame=Protocol.countdown_for(net.sealed)+130
	while net.frame<cut_frame and net.phase==net.PLAY: await process_frame
	check(net.phase==net.PLAY and net.countdown==0 and net.frame>=cut_frame,"second play")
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
