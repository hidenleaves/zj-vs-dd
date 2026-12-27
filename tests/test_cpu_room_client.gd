extends SceneTree
## One headless client for the online-vs-CPU room flow:
## connect, create a CPU room, choose, ready, play a full round against the
## server-driven opponent, rematch, then leave and confirm the room closes.
## Run: godot --headless --path . --script res://tests/test_cpu_room_client.gd -- --host 127.0.0.1 --port 32477

const Protocol = preload("res://scripts/net/protocol.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const StagePlatforms = preload("res://scripts/combat/stage_platforms.gd")

var checks := 0
var failures := 0
var net
var arena = null
var server := "127.0.0.1"
var port := 32477
var level := 0
var perch := false
var map_id := 2

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL cpu ", title)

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

func fail(reason: String) -> void:
	printerr("FAIL cpu ", reason)
	failures += 1
	print("CPU_CLIENT_FAIL reason=%s" % reason)
	quit(1)

func press(key:Key, down:bool):
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func run() -> void:
	server = arg("--host", "127.0.0.1")
	port = int(arg("--port", "32477"))
	level = int(arg("--level", "0"))
	perch = "--perch" in OS.get_cmdline_user_args()
	map_id = 3 if perch else 2
	var recording = root.get_node("MatchLog")
	var temp := "user://cpu_room_check_%d_%d/"%[OS.get_process_id(),Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(temp)
	recording.history_path = temp+"matches.jsonl"
	recording.frame_directory = temp+"frames"
	recording.recording_enabled = true
	recording.reload()
	net = root.get_node("NetRoom")
	if net == null:
		fail("missing NetRoom")
		return
	if not net.connect_server(server, port):
		fail("connect rejected: " + net.note)
		return
	if not await until(net.LOBBY, 10000):
		fail("did not reach lobby: " + net.note)
		return
	check(true, "connected")

	# A CPU room cannot be joined by a second human.
	var stale_code := 0
	net.create_cpu_room(level)
	if not await until(net.ROOM, 8000):
		fail("cpu room not created: " + net.note)
		return
	stale_code = net.code
	check(net.code >= 100000 and net.code <= 999999, "six digit room code")
	check(net.cpu == [false, true], "seat 1 marked as computer")
	check(net.occupied == [true, true] and net.online == [true, true], "cpu seat occupied and online")
	check(net.votes[1], "cpu ready immediately")
	check(net.ai_level == level, "requested ai level kept")
	var team:bool="--team" in OS.get_cmdline_user_args()
	check(net.mode==3 and net.Relay.valid(net.Relay.decode(net.choices[1])),"server displayed CPU team")
	if not team:
		check(net.choose_mode(1),"host switches to single")
		var timeout:=Time.get_ticks_msec()+3000
		while net.mode!=1 and Time.get_ticks_msec()<timeout: await process_frame
		check(Roster.network_slot(net.choices[1]) >= 0,"CPU single id")

	# Joining the CPU room by code must be rejected as full.
	var rooms = load("res://scripts/net/rooms.gd").new()
	rooms.rng.seed = 99
	var probe = rooms.create_cpu(77, "aaaaaaaa1111", level, 1000)
	var full = rooms.join(78, "bbbbbbbb2222", probe.room.code, 1001)
	check(probe.ok and probe.room.cpu == [false, true], "registry cpu room created")
	check(not full.ok and full.message.find("已满") >= 0, "cpu room rejects second human")

	net.choose_map(map_id)
	await create_timer(0.25).timeout
	check(net.map_id == map_id, "host map change published")
	var code:int=preload("res://scripts/combat/relay.gd").encode([4,5,6]) if team else 4
	if "--moqianji" in OS.get_cmdline_user_args():
		code=net.Relay.encode([9,5,6]) if team else Roster.network_id(9)
	net.choose(code, false)
	await create_timer(0.35).timeout
	net.choose(code, true)

	if not await until(net.PLAY, 20000):
		fail("match never started: " + net.note)
		return
	arena = current_scene
	check(arena != null, "arena loaded")
	if arena == null:
		fail("arena missing")
		return
	if "--moqianji" in OS.get_cmdline_user_args():check(arena.players[0].works!=null,"mechanic loaded")
	check(arena.duel.platforms == StagePlatforms.for_map(map_id), "room map installed on cpu match")

	var ticks := 0
	var playing := 0
	var start_x:float = arena.players[0].x
	check(net.local_cpu != null, "server seeded immediate CPU room")
	check(net.cpu_battle(), "CPU opponent is identified during fight")
	var opening:=Protocol.countdown_for(net.sealed)
	check(arena.battle_intro.duration==opening and arena.intro_active, "CPU room waits for both starters")
	var saw_damage := false
	var on_roof := false
	var plans := 0
	while net.phase == net.PLAY and ticks < opening + (7350 if team else 3450):
		await physics_frame
		if net.phase != net.PLAY or not is_instance_valid(arena):
			break
		ticks += 1
		if net.countdown > 0:
			continue
		playing += 1
		var p1 = arena.players[0]
		var p2 = arena.players[1]
		if playing == 1:
			press(KEY_A,true)
			continue
		if playing == 2:
			check(p1.x < start_x, "A moves on first physics step")
			press(KEY_A,false)
			press(KEY_D,true)
			continue
		if playing == 3:
			check(p1.x >= start_x, "D reverses on first physics step")
			press(KEY_D,false)
			press(KEY_J,true)
			continue
		if playing == 4:
			press(KEY_J,false)
			check(p1.state == p1.State.ATTACK, "short J starts attack on first physics step")
			print("CPU_KEYS x=",p1.x," state=",p1.state," sent=",net.sent," confirmed=",net.received)
		if p1.health < 100 or p2.health < 100:
			saw_damage = true
		if perch:
			if p1.grounded and p1.support_y == -94:
				on_roof = true
			if net.local_cpu != null:plans = maxi(plans, net.local_cpu.ledge_pursuit.plans)
			if playing < 235:
				if playing >= 36 and p1.grounded and p1.support_y == 0 and playing % 15 == 6:
					Input.action_press("p1_jump")
				else:Input.action_release("p1_jump")
				continue
		if p2.x - p1.x > 44:
			Input.action_press("p1_right")
		else:
			Input.action_release("p1_right")
		if ticks % 6 == 0 and absf(p2.x - p1.x) <= 52:
			Input.action_press("p1_attack")
		else:
			Input.action_release("p1_attack")
	for action in ["p1_right", "p1_left", "p1_attack", "p1_jump"]:
		Input.action_release(action)

	if perch:
		print("CPU_LEDGE roof=",on_roof," plans=",plans," playing=",playing," phase=",net.phase," note=",net.note)
		check(on_roof,"an ordinary jump landed on the roof")
	check(net.predicted.is_empty() and net.received == net.sent, "server confirmed every input")
	check(playing > 60, "match ran past the intro")
	check(saw_damage, "cpu match produced damage")
	if net.phase != net.OVER:
		fail("match did not finish phase=%d note=%s" % [net.phase, net.note])
		return
	if team:check(arena.duel.relay!=null and arena.duel.relay.cursor.max()==3,"team knockout")
	var result := String(arena.duel.result)
	check(result == "P1 WINS" or result == "P2 WINS", "match produced a winner")
	check(net.code == stale_code, "still in the cpu room (no desync disconnect)")
	var entries = recording.get_records()
	check(entries.size() == 1 and entries[0].mode == "online_room", "one complete online room match recorded")
	if entries.size() == 1:
		var opponent = entries[0].participants[1]
		check(opponent.player_id == "cpu" and opponent.control == "cpu" and opponent.ai_level == level, "room computer and actual difficulty in history")
	print("CPU_CLIENT_RESULT result=%s round=%d frame=%d digest=%d tick=%d playing=%d" % [
		result, net.round_id, net.frame, Protocol.digest(arena.duel), arena.duel.tick, playing])

	net.rematch()
	if not await until(net.PLAY, 20000):
		fail("cpu rematch never started: " + net.note)
		return
	await process_frame
	arena = current_scene
	check(net.round_id == 2, "cpu rematch round two")
	check(arena.intro_active and arena.battle_intro.duration==Protocol.countdown_for(net.sealed),"fresh CPU opening uses the rematch lineup")
	check(arena != null and arena.duel.players[1].health == 100, "cpu rematch fresh health")
	check(net.map_id == map_id, "cpu rematch keeps map")

	net.leave_room("测试结束")
	await create_timer(0.4).timeout
	check(net.phase == net.LOBBY and net.code == 0, "leaving cpu room returns to lobby")
	check(not net.cpu_battle(), "room computer cleared after leaving")
	recording.recording_enabled = false
	net.disconnect_server("测试结束")
	await create_timer(0.3).timeout
	print("CPU_CLIENT_OK checks=%d failures=%d" % [checks, failures])
	quit(failures)
