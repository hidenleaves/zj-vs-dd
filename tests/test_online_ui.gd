extends SceneTree
## Headless layout checks for the two online tabs. No server or network is used.

var checks := 0
var failures := 0
var net
var nd
var menu
var viewport

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)

func _initialize() -> void:
	call_deferred("run")

func inside(control: Control) -> bool:
	return control != null and Rect2(Vector2.ZERO, Vector2(640,360)).encloses(control.get_global_rect())

func click_control(control: Control) -> void:
	var pos := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	viewport.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		viewport.push_input(event, true)
		await process_frame
		await process_frame

func type_digits(digits: String) -> void:
	for digit in digits:
		for down in [true, false]:
			var key := InputEventKey.new()
			key.keycode = digit.unicode_at(0)
			key.unicode = key.keycode
			key.pressed = down
			viewport.push_input(key, true)
			await process_frame

func run() -> void:
	net = root.get_node("NetRoom")
	nd = root.get_node("NetDuel")
	net.block_auto = true
	net.phase = net.OFF
	nd.phase = nd.OFF
	net.address = "10.0.0.5"
	net.port = 24760

	var packed := load("res://scenes/online.tscn") as PackedScene
	check(packed != null, "online scene loads")
	if packed == null:
		finish()
		return
	viewport = SubViewport.new()
	viewport.size = Vector2i(640,360)
	root.add_child(viewport)
	menu = packed.instantiate()
	viewport.add_child(menu)
	await process_frame
	await process_frame

	check(menu.get("tab") == "lobby", "default tab is the server lobby")
	check(menu.get("tab_lobby").visible and menu.get("tab_direct").visible, "tabs visible when idle")
	check(menu.get("sip").visible and menu.get("connect_btn").visible, "server address field ready")
	check(inside(menu.get("tab_lobby")) and inside(menu.get("connect_btn")), "idle lobby controls inside 640x360")

	await click_control(menu.sip)
	check(menu.sip.has_focus(), "server address stays focused across frames")
	await click_control(menu.sport)
	menu.sport.clear()
	await type_digits("24761")
	await click_control(menu.sip)
	check(menu.sport.text == "24761", "port survives blur")
	net.phase = net.CONNECTING
	menu.call("_refresh")
	check(menu.get("back").text == "取消", "connecting back cancels")
	check(not menu.get("sip").visible and not menu.get("create_btn").visible, "fields hidden while connecting")

	net.phase = net.LOBBY
	net.online_players = 3
	net.open_rooms = 1
	menu.call("_refresh")
	check(menu.get("create_btn").visible and menu.get("quick_btn").visible and menu.get("cut_btn").visible, "lobby buttons visible")
	check(menu.get("code_in").visible and menu.get("code_join").visible, "room code join visible")
	check(viewport.gui_get_focus_owner() == menu.get("create_btn"), "lobby focuses create")
	for control in [menu.get("create_btn"), menu.get("quick_btn"), menu.get("cut_btn"), menu.get("code_in"), menu.get("code_join")]:
		check(inside(control), "lobby control inside: %s" % control.name)

	await click_control(menu.code_in)
	await type_digits("123456")
	check(menu.code_in.text == "123456", "room digits entered across frames")
	menu.code_in.clear()
	net.note = ""
	await click_control(menu.code_join)
	check(net.note.contains("6"), "click survives refresh between press and release")
	net.phase = net.WAITING
	net.code = 826391
	menu.call("_refresh")
	check(menu.get("copy_btn").visible, "waiting shows copy code")
	check(menu.get("back").text == "离开房间", "waiting back leaves the room")

	net.phase = net.ROOM
	net.seat = 0
	net.choices = [0,2]
	net.votes = [false,false]
	net.map_id = 4
	net.online = [true,true]
	net.occupied = [true,true]
	menu.call("_refresh")
	check(menu.get("lock").visible and menu.get("lock").text.find("准备") >= 0, "ready button in room")
	check(menu.get("map_prev").visible and menu.get("map_next").visible, "host sees map picker in room")
	check(inside(menu.get("map_prev")) and inside(menu.get("map_next")), "map picker inside 640x360")
	check(not (menu.get("map_prev").get_global_rect().intersects(menu.get("lock").get_global_rect())), "map picker avoids ready button")
	check(not (menu.get("map_prev").get_global_rect().intersects(menu.get("cards")[1].get_global_rect())), "map picker avoids character row")
	check(not (menu.get("cards")[1].get_global_rect().intersects(menu.get("lock").get_global_rect())), "character row avoids ready button")
	check(menu.get("cards")[0].visible and menu.get("cards")[1].visible and menu.get("cards")[2].visible and menu.get("cards")[4].visible, "character cards in room")
	check(inside(menu.get("lock")) and inside(menu.get("cards")[2]), "room controls inside 640x360")
	check(viewport.gui_get_focus_owner() == menu.get("lock"), "room focuses ready")
	net.seat = 1
	menu.call("_refresh")
	check(not menu.get("map_prev").visible and not menu.get("map_next").visible, "guest sees host-selected map without edit controls")
	net.seat = 0
	net.votes = [true,false]
	menu.call("_refresh")
	check(not menu.get("map_prev").visible and not menu.get("map_next").visible, "map picker locks while host is ready")
	net.votes = [false,false]

	net.phase = net.OFF
	net.port = 24760
	menu.set("tab", "direct")
	menu.call("_refresh")
	check(menu.get("ip").visible and menu.get("port").visible, "direct host fields visible")
	check(menu.get("home").visible and menu.get("join").visible, "direct host/join visible")
	check(menu.get("tab_lobby").visible and menu.get("tab_direct").visible, "tabs visible in direct idle")

	await click_control(menu.ip)
	menu.ip.clear()
	await type_digits("127")
	check(menu.ip.text == "127", "direct address accepts typing")
	await click_control(menu.tab_lobby)
	check(menu.sport.visible and menu.sport.text == "24761", "switch tabs without losing port")
	nd.phase = nd.ROOM
	nd.seat = 0
	nd.rival = 0
	nd.votes = [false,false]
	nd.map_id = 4
	nd.choices = [0,1]
	menu.set("tab", "direct")
	menu.call("_refresh")
	check(menu.get("map_prev").visible and menu.get("map_next").visible, "direct host sees map picker")
	check(inside(menu.get("map_prev")) and inside(menu.get("map_next")), "direct map picker inside 640x360")
	check(not (menu.get("map_prev").get_global_rect().intersects(menu.get("lock").get_global_rect())), "direct map picker avoids ready button")
	check(not (menu.get("map_prev").get_global_rect().intersects(menu.get("cards")[1].get_global_rect())), "direct map picker avoids character row")
	nd.seat = 1
	menu.call("_refresh")
	check(not menu.get("map_prev").visible and not menu.get("map_next").visible, "direct guest cannot edit host map")
	nd.phase = nd.OFF
	nd.seat = 0
	finish()

func finish() -> void:
	net.phase = net.OFF
	nd.phase = nd.OFF
	await create_timer(0.9).timeout
	print("ONLINE_UI checks=", checks, " failures=", failures)
	quit(failures)
