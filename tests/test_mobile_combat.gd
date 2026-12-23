extends SceneTree
## Run with --headless --script res://tests/test_mobile_combat.gd -- --mobile-preview
## Exercise the same viewport events and arena physics callback as the APK.
## Do not inject combat dictionaries, move fighters, or refill their meters.
const Match = preload("res://scripts/combat/match_config.gd")
const Roster = Match.Roster
const Loader = preload("res://scripts/select/match_loader.gd")
const Teardown = preload("res://tests/support/arena_teardown.gd")
var arena
var pad
var label := ""
var checks := 0
var failures := 0
var completed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label, " ", note)


func run() -> void:
	root.get_node("NetRoom").block_auto = true
	root.get_node("VersionClient").checked = true
	root.get_node("MatchLog").recording_enabled = false
	if not root.get_node("MobileDisplay").preview:
		printerr("MOBILE_COMBAT requires editor -- --mobile-preview")
		quit(1)
		return
	var game = root.get_node("GameInput")
	game.solo = true
	for practice in [true, false]:
		game.training = practice
		for slot in Roster.COUNT:
			label = ("training " if practice else "solo ") + Roster.IDS[slot]
			var start := failures
			var config := Match.create(1, [[slot], [(slot + 1) % Roster.COUNT]], 3 if practice else 0, slot + 1)
			var resources := {}
			for path in Loader.paths(config, not practice):
				resources[path] = load(path)
			if not game.submit_match(config, resources, false):
				check(false, "ticket")
				continue
			arena = load("res://scenes/arena.tscn").instantiate()
			root.add_child(arena)
			arena.set_physics_process(false)
			await process_frame
			pad = arena.get("touch_pad")
			if is_instance_valid(pad) and pad.is_visible_in_tree():
				check(arena.training == practice and (arena.combat_ai == null) == practice, "mode")
				check(Roster.slot_for(arena.players[0].kind, arena.players[0].spirit) == slot, "fighter")
				pad.set_mode(0, false)
				if practice:
					training(slot)
				else:
					solo()
				completed += 1
			else:
				check(false, "touch pad missing or hidden")
			print("MOBILE_CASE ", label, " failures=", failures - start)
			await Teardown.release(arena, arena)
	check(completed == 2 * Roster.COUNT, "all arena instances exercised")
	print("MOBILE_COMBAT cases=", completed, " checks=", checks, " failures=", failures)
	quit(int(failures != 0))


func touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func button(name: String, down: bool, index := 1) -> void:
	touch(index, pad.button_center(name), down)


func tap(name: String, index := 1) -> void:
	button(name, true, index)
	button(name, false, index)


func stick(direction: Vector2) -> void:
	touch(0, pad.STICK_CENTER, true)
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.relative = direction.normalized() * pad.STICK_RADIUS * 0.92
	event.position = pad.STICK_CENTER + event.relative
	root.push_input(event, true)


func tick(count := 1) -> void:
	for i in count:
		arena._physics_process(1.0 / 60.0)


func fresh() -> void:
	pad.clear_input()
	arena._restart()
	pad = arena.touch_pad
	pad.set_mode(0, false)


func expect_attack(id: int, note: String) -> void:
	var player = arena.players[0]
	check(player.state == player.State.ATTACK and player.move == id, note + " state=%d move=%d" % [player.state, player.move])


func direction(mode: int, vector: Vector2) -> void:
	if mode == 0:
		stick(vector)
	else:
		touch(0, pad.STICK_CENTER + vector * pad.STICK_RADIUS, true)


func platform_input(mode: int) -> void:
	fresh()
	pad.set_mode(mode, false)
	var actor = arena.players[0]
	direction(mode, Vector2.UP)
	tick(40)
	check(actor.grounded and actor.y == -94, "held up lands on roof mode=%d" % mode)
	touch(0, pad.STICK_CENTER, false)
	direction(mode, Vector2.DOWN)
	tick(4)
	check(actor.grounded and actor.y == -94, "held down keeps roof mode=%d" % mode)
	touch(0, pad.STICK_CENTER, false)
	tick()
	direction(mode, Vector2.DOWN)
	tick(24)
	check(actor.grounded and actor.y == 0, "second tap reaches floor mode=%d" % mode)
	touch(0, pad.STICK_CENTER, false)


func training(slot: int) -> void:
	var player = arena.players[0]
	var initial_x: int = player.x
	stick(Vector2.RIGHT)
	tick(2)
	check(player.x > initial_x, "joystick walk")
	touch(0, pad.STICK_CENTER, false)
	var stopped_x: int = player.x
	tick()
	check(player.x == stopped_x, "release")
	button("guard", true)
	tick(3)
	check(player.state == player.State.GUARD, "held guard")
	button("guard", false)
	tick()
	check(player.state == player.State.FREE, "guard release")

	fresh()
	player = arena.players[0]
	var dummy = arena.players[1]
	var before: int = dummy.health
	tap("attack")
	tick()
	expect_attack(1, "tap between ticks")
	for i in 60:
		if player.confirmed: break
		tick()
	check(player.confirmed and dummy.health < before, "first hit")
	var first_hp: int = dummy.health
	tap("attack")
	var second := false
	for i in 75:
		tick()
		if player.state == player.State.ATTACK and player.move == 2:
			second = true
		if second and dummy.health < first_hp: break
	check(second and dummy.health < first_hp, "follow-up hit")

	fresh()
	stick(Vector2(1,-1))
	tick()
	check(not arena.players[0].grounded, "diagonal jump")
	tap("attack")
	tick()
	expect_attack(6, "air attack")
	touch(0, pad.STICK_CENTER, false)

	fresh()
	tap("burst")
	tick()
	check(arena.players[0].state == player.State.DASH, "dash")
	fresh()
	tap("skill")
	tick()
	expect_attack(4, "skill")
	fresh()
	tap("ranged")
	tick()
	if slot in [0, 1]:
		check(arena.players[0].state == player.State.FREE, "no ranged move")
	else:
		expect_attack(8, "ranged")
	if slot == Roster.IDS.find("qingya"):
		fresh()
		stick(Vector2.LEFT)
		button("guard", true)
		tick()
		tap("ranged", 2)
		tick()
		expect_attack(8, "guard + ranged")
		check(arena.players[0].flying_sword, "guard selects flying sword")
		button("guard", false)
		touch(0, pad.STICK_CENTER, false)
	platform_input(slot % 3)
	pause_and_resume()
	fresh()
	tap("ultimate")
	tick()
	expect_attack(5, "one button ultimate")
	check(arena.duel.ultimate_event == 1 and arena.players[0].energy == 0, "ultimate consumes full meter once")


func pause_and_resume() -> void:
	fresh()
	stick(Vector2.LEFT)
	button("guard", true)
	tick()
	tap("pause", 2)
	var frozen: int = arena.duel.tick
	tick(4)
	check(arena.paused and arena.menu.visible and not pad.visible and frozen == arena.duel.tick, "tap pause")
	arena.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	tick()
	var player = arena.players[0]
	var held_x: int = player.x
	tick(2)
	check(not arena.paused and pad.visible and not arena.menu.visible and player.state == player.State.FREE and player.x == held_x, "back resumes without stale held buttons")
	button("guard", false)
	touch(0, pad.STICK_CENTER, false)
	stick(Vector2.RIGHT)
	arena.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	tick()
	arena.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(arena.paused and not pad.visible, "background pauses until explicit resume")
	arena.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	tick(2)
	check(pad.visible and player.x == held_x and not arena.paused, "background clears direction")
	touch(0, pad.STICK_CENTER, false)


func solo() -> void:
	for i in 360:
		if not arena.intro_active: break
		tick()
	check(not arena.intro_active, "intro completed")
	var player = arena.players[0]
	var meter: int = player.energy
	tap("ultimate")
	tick()
	check(meter < 100 and arena.duel.ultimate_event == 0 and player.energy == meter and player.state == player.State.FREE, "insufficient energy rejects ultimate")
	var initial_x: int = player.x
	stick(Vector2.RIGHT)
	tick(2)
	check(player.x > initial_x, "walk during AI match")
	tap("attack")
	tick()
	expect_attack(1, "movement + attack")
	touch(0, pad.STICK_CENTER, false)
