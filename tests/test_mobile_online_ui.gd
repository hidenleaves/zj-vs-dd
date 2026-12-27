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
	net.address="127.0.0.1"
	net.latency=0
	check(net.connection_text()=="UDP" and nd.connection_text()=="UDP","unmeasured latency is not 0 ms")
	net.latency=42
	check(net.connection_text()=="42 ms","measured ENet latency")
	for url in ["ws://127.0.0.1:24762","wss://rooms.invalid/ws"]:
		net.address=url
		check(net.connection_text()=="WebSocket","WS never prints old ENet ping")
	net.latency=0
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

	check(net.fixed_port(net.CROSS_MAIN)==8443 and net.fixed_port(net.CROSS_ALT)==80,"JD presets")
	for origin in [net.CROSS_MAIN,net.CROSS_ALT]:
		for requested in [net.CROSS_MAIN,net.CROSS_ALT]:
			check(net.web_endpoint(origin,requested)==requested,"same registry")
		check(net.web_endpoint(origin,"ws://rooms.invalid/ws")==origin,"reject web custom target")
	for other in ["wss://zjdd.payours.me/ws","ws://127.0.0.1:18761/ws","ws://117.72.147.114.invalid/ws"]:
		check(net.web_endpoint(other,net.CROSS_MAIN)==other,"preserve local and secure origin")
	for pick in [menu.route_main,menu.route_alt,menu.route_custom]:
		check(inside(pick) and pick.visible and not pick.get_global_rect().intersects(menu.tab_direct.get_global_rect()),"route geometry")
		await click_control(pick)
		check(menu.route=={menu.route_main:net.CROSS_MAIN,menu.route_alt:net.CROSS_ALT,menu.route_custom:""}[pick],"choose route")
		check(menu.sip.visible==(pick==menu.route_custom) and menu.sport.visible==menu.sip.visible,"editable only for custom")
	check(menu.sip.text=="10.0.0.5" and menu.sport.text=="24760","custom survives switching")
	net.legacy_jd=true
	check(net.default_route()==net.CROSS_MAIN,"old JD user prompted for shared lobby")
	net.legacy_jd=false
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
	check(not menu.route_main.visible and not menu.route_custom.visible and not menu.route_alt.visible,"no switching in progress")
	check(not menu.get("sip").visible and not menu.get("create_btn").visible, "fields hidden while connecting")

	net.phase = net.LOBBY
	net.online_players = 3
	net.open_rooms = 1
	menu.call("_refresh")
	check(menu.get("create_btn").visible and menu.get("quick_btn").visible and menu.get("cpu_btn").visible and menu.get("cut_btn").visible, "lobby buttons visible")
	check(menu.get("code_in").visible and menu.get("code_join").visible, "room code join visible")
	check(viewport.gui_get_focus_owner() == menu.get("create_btn"), "lobby focuses create")
	for control in [menu.get("create_btn"), menu.get("quick_btn"), menu.get("cpu_btn"), menu.get("cut_btn"), menu.get("code_in"), menu.get("code_join")]:
		check(inside(control), "lobby control inside: %s" % control.name)
	var lobby_row := [menu.get("create_btn"), menu.get("quick_btn"), menu.get("cpu_btn"), menu.get("cut_btn")]
	for i in lobby_row.size():
		for j in range(i + 1, lobby_row.size()):
			check(not lobby_row[i].get_global_rect().intersects(lobby_row[j].get_global_rect()), "lobby buttons do not overlap: %d/%d" % [i, j])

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
	net.draft.open()
	net.draft.state.set_map(4)
	net.online = [true,true]
	net.occupied = [true,true]
	menu.call("_refresh")
	await process_frame
	var ui = menu.selector
	check(menu.sip.virtual_keyboard_type==LineEdit.KEYBOARD_TYPE_URL,"address URL keyboard")
	for field in [menu.port,menu.sport,menu.code_in]:
		check(field.virtual_keyboard_type==LineEdit.KEYBOARD_TYPE_NUMBER,"number keypad")
	check(not ui._undo_pick.visible,"no undo on empty team")
	check("回车" not in ui.get_node("SelectionKeys").text,"touch instructions")
	check(ui.hero_cards.size()==2 and ui.portraits[0].size()==ui.Roster.COUNT and ui.portraits[1].size()==ui.Roster.COUNT,"shared two-player roster")
	check("UDP" in ui.get_node("SelectSubtitle").text and "0 ms" not in ui.get_node("SelectSubtitle").text,"selector uses the transport in the absence of a measurement")
	check(ui.selected(0)==2 and ui.selected(1)==1,"network spirit and boxer map to local slots")
	check(not ui.map_button.disabled and inside(ui.map_button),"host can edit map")
	check(inside(ui.fight_button) and viewport.gui_get_focus_owner()!=null,"active editor has focus")
	check(not ui.cards[0].disabled and ui.cards[1].disabled,"host owns first row")
	check(not ui.map_button.get_global_rect().intersects(ui.fight_button.get_global_rect()),"map avoids ready button")
	ui.pick(1,5)
	check(ui.selected(1)==1,"remote pick ignored")
	check(ui.squads==[[],[]] and ui.fight_button.disabled,"online draft initially empty")
	net.draft.state.choose(0,2)
	menu._refresh()
	check(ui.squads==[[2],[]] and ui.fight_button.disabled,"online single pick stays single")
	check(ui._undo_pick.visible and inside(ui._undo_pick),"mobile undo after pick")
	check(not ui._undo_pick.get_global_rect().intersects(ui.map_button.get_global_rect()),"undo avoids map")
	net.draft.state.set_mode(1)
	for slot in ui.Roster.COUNT:
		net.draft.state.choose(0,slot)
		menu._refresh()
		check(ui.selected(0)==slot and ui.Roster.network_slot(ui.Roster.network_id(slot))==slot and ui.Roster.network_id(slot)==([1,2,0][slot] if slot<3 else slot),"network slot round trip")
	net.draft.state.set_mode(3)
	net.draft.state.choose(0,4)
	net.draft.state.choose(0,0)
	for id in [1,6,5]:net.draft.state.choose(1,id)
	net.seat = 1
	menu.call("_refresh")
	check(ui.ballot_cards[0].disabled and not ui.ballot_cards[1].disabled and ui.cards[0].disabled and not ui.cards[1].disabled,"guest owns only second row and second vote")
	check(not ui._can_change_rules() and ui.ballot_cards[1].visible,"guest ballot does not grant format changes")
	net.seat = 0
	menu.call("_refresh")
	check(ui._undo_pick.visible and inside(ui._undo_pick),"undo survives showdown")
	check(not ui._undo_pick.get_global_rect().intersects(ui.fight_button.get_global_rect()),"undo avoids ready")
	check(ui.mode_button.visible and ui.ballot_cards[0].visible and not ui.ballot_cards[0].disabled and ui.ballot_cards[1].disabled,"host owns format and own ballot only")
	var controls=[ui.mode_button,ui.ballot_cards[0],ui.ballot_cards[1],ui._undo_pick,ui.fight_button,ui.back_button]
	for x in controls:
		check(inside(x),"touch actions on screen")
		for y in controls:
			if x!=y:check(not x.get_global_rect().intersects(y.get_global_rect()),"touch controls distinct")
	net.online=[true,false]
	menu._refresh()
	check(ui.fight_button.disabled and ui.fight_button.title_label.text=="对手离线 · 保留席位 30 秒","offline blocked")
	ui.fight()
	check(not ui.preparing and not net.draft.waiting(),"offline no vote")
	net.occupied=[true,false]
	menu._refresh()
	check(ui.fight_button.disabled and ui.fight_button.title_label.text=="等待加入","vacant blocked")
	net.occupied=[true,true]
	net.online=[true,true]
	menu._refresh()
	check(not ui.fight_button.disabled and ui.fight_button.title_label.text=="确认准备","reconnect")
	net.draft.state.lock(0,true)
	menu.call("_refresh")
	check(ui.map_button.disabled and ui.cards[0].disabled and ui.fight_button.title_label.text=="取消准备","ready locks host picks")
	net.draft.invalidate()
	net.cpu = [false,true]
	net.draft.open(true)
	net.ai_level = 1
	menu.call("_refresh")
	check(ui.get_node("RosterTagP2/TagText").text == "电脑 就绪","cpu seat labelled as computer")
	check(ui.get_node("RosterTagP1/TagText").text == "我方 选角","host seat still editable against cpu")
	check(not ui.cards[0].disabled and ui.cards[1].disabled,"cpu row is not editable")
	check(ui.get_node("SelectSubtitle") != null and "人机 普通" in ui.get_node("SelectSubtitle").text,"cpu difficulty shown in subtitle")
	net.cpu = [false,false]
	net.draft.invalidate()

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
	nd.draft.open()
	nd.draft.state.set_map(4)
	nd.draft.state.choose(1,0)
	menu.set("tab", "direct")
	menu.call("_refresh")
	check(not menu.selector.map_button.disabled and menu.selector.selected(1)==0,"direct host map and robot")
	nd.seat = 1
	menu.call("_refresh")
	check(menu.selector.map_button.disabled and not menu.selector.cards[1].disabled,"direct guest edits second row only")
	nd.phase = nd.OFF
	nd.seat = 0
	finish()

func finish() -> void:
	net.phase = net.OFF
	nd.phase = nd.OFF
	await create_timer(0.9).timeout
	print("ONLINE_UI checks=", checks, " failures=", failures)
	quit(failures)
