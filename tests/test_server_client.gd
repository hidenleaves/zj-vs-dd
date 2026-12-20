extends SceneTree
## One headless game client for the dedicated-server integration test.
## Run two of these against a real server: -- --client a|b --server IP --port PORT

const Protocol = preload("res://scripts/net/protocol.gd")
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
	code_path = "user://" + arg("--codefile", "test_room_code.txt")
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

	if role == "a":
		net.choose_map(3)
		check(await until_map(3, 3000), "host map published by room server")
	else:
		check(await until_map(3, 4000), "guest received host map from room server")
		net.choose_map(4)
		await create_timer(0.2).timeout
		check(net.map_id == 3, "guest map change rejected")
	await create_timer(0.25).timeout

	var pick := 4 if role == "a" else 6
	net.choose(pick, false)
	await create_timer(0.35).timeout
	net.choose(pick, true)

	if not await until(net.PLAY, 20000):
		fail("match never started: " + net.note)
		return
	arena = current_scene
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

	var ticks := 0
	var playing := 0
	var saw_ridge := false
	var saw_intro_frames := false
	var intro_sync_ok := true
	var unlocked_cleanly := false
	while net.phase == net.PLAY and ticks < 2400:
		await physics_frame
		ticks += 1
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
	for action in ["p1_right","p1_left","p1_attack","p1_jump"]:
		Input.action_release(action)

	check(saw_intro_frames and intro_sync_ok, "room intro follows committed countdown")
	check(countdown_seen == ["3", "2", "1"], "room intro emits three, two, one once each")
	check(unlocked_cleanly and not arena.intro_active, "room intro unlocks before gameplay")
	check(saw_ridge, "room online jump lands on the moon ridge")
	if net.phase != net.OVER:
		fail("match did not finish phase=%d note=%s" % [net.phase, net.note])
		return
	var result := String(arena.duel.result)
	check(result == "P1 WINS", "P1 wins")
	print("CLIENT_RESULT role=%s result=%s round=%d frame=%d digest=%d tick=%d" % [
		role, result, net.round_id, net.frame, Protocol.digest(arena.duel), arena.duel.tick])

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
	check(net.round_id == 2, "round two")
	check(arena != null and arena.duel.players[1].health == 100, "fresh health")
	check(net.map_id == 3 and arena.selected_bgm.resource_path.ends_with("/adventure/music/rooftop.wav"), "room rematch keeps selected map")
	check(arena.duel.platforms == StagePlatforms.for_map(3), "room rematch keeps selectable ridge")
	check(arena.intro_active and arena.battle_intro.visible, "room rematch replays synced intro")

	if role == "a":
		net.leave_room("测试结束")
	else:
		if not await until_any([net.WAITING, net.ROOM], 8000):
			fail("opponent leave not received: " + net.note)
			return
		check(net.phase == net.WAITING, "room waits for a new opponent")
		net.disconnect_server("测试结束")

	await create_timer(0.4).timeout
	print("SERVER_CLIENT_OK role=%s checks=%d failures=%d" % [role, checks, failures])
	quit(failures)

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
