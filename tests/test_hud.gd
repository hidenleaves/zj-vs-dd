extends SceneTree

const Teardown = preload("res://tests/support/arena_teardown.gd")

var checks := 0
var failures := 0


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)


func tap(arena: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	arena._input(event)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var action := &"p1_dash"
	var saved := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	var button := InputEventJoypadButton.new()
	button.button_index = JOY_BUTTON_B
	InputMap.action_add_event(action,button)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F
	InputMap.action_add_event(action,key)
	check(root.get_node("GameInput").binding_text(action) == "F","keyboard label survives gamepad-first binding order")
	InputMap.action_erase_events(action)
	for event in saved:
		InputMap.action_add_event(action,event)
	var arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	check(not arena.paused and not arena.menu.visible, "starts unpaused")
	arena._physics_process(0)
	check(arena.duel.tick == 1, "unpaused duel advances")
	tap(arena, KEY_TAB)
	check(arena.paused and arena.menu.visible and arena.menu.page == "controls", "tab opens controls and pauses")
	check(arena.menu.get_viewport().gui_get_focus_owner() == arena.menu._back, "controls page focuses back")
	arena._physics_process(0)
	check(arena.duel.tick == 1, "paused duel holds")
	tap(arena, KEY_TAB)
	check(not arena.paused and not arena.menu.visible, "tab closes controls")
	tap(arena, KEY_ESCAPE)
	check(arena.paused and arena.menu.page == "main", "esc opens main page")
	check(arena.menu.get_viewport().gui_get_focus_owner() == arena.menu._resume, "main page focuses resume")
	arena.menu._resume.pressed.emit()
	check(not arena.paused and not arena.menu.visible, "resume closes")
	tap(arena, KEY_ESCAPE)
	check(not arena.menu.drill_button.visible and arena.menu._controls_button.is_visible_in_tree(),"duel exposes controls and hides training drill")
	arena.menu._controls_button.pressed.emit()
	check(arena.paused and arena.menu.page == "controls" and arena.menu._back.visible and not arena.menu._main.visible, "controls entry switches page")
	arena.menu._back.pressed.emit()
	check(arena.menu.page == "main" and arena.menu._main.visible and not arena.menu._back.visible, "back returns to main")
	arena.players[1].health = 40
	arena.hud._process(.05)
	check(arena.hud.trail[1]==100., "lost health remains briefly visible")
	arena.hud._process(.08)
	check(arena.hud.trail[1]>40. and arena.hud.trail[1]<100., "damage trail decays")
	arena.players[1].health = 85
	arena.hud._process(.01)
	check(arena.hud.trail[1]==85., "refill clears damage trail immediately")
	arena.players[1].health = 40
	arena.menu._restart_button.pressed.emit()
	check(not arena.paused and arena.players[1].health == 100, "restart entry resets and resumes")
	check(arena.hud.trail[1]==100., 'restart resets damage trail')
	tap(arena, KEY_F2)
	check(arena.hud.reduced, "f2 toggles reduced fx")
	arena.players[0].x = 280
	arena.players[1].x = 340
	arena.duel.advance([{attack=true},{}])
	for i in 5:
		arena._physics_process(0)
	check(arena.sparks.size() == 1 and arena.players[1].health == 95, "single spark per contact")
	tap(arena, KEY_R)
	check(arena.hud.duel == arena.duel and arena.players[1].health == 100, "r rebuilds duel")
	check(arena.sparks.is_empty() and arena.hud.reduced, "reset keeps fx setting")
	print("HUD checks=%d failures=%d" % [checks, failures])
	await Teardown.release(arena, arena)
	quit(failures)
