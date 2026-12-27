extends SceneTree
## Run with --headless --script res://tests/test_mobile_combat.gd -- --mobile-preview
## Exercise the same viewport events and arena physics callback as the APK.
## Do not inject combat dictionaries, move fighters, or refill their meters.
const Match = preload("res://scripts/combat/match_config.gd")
const Roster = Match.Roster
const Loader = preload("res://scripts/select/match_loader.gd")
const Clock = preload("res://scripts/combat/bout_clock.gd")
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
			arena.force_intro_for_test = not practice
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
	if slot == Roster.IDS.find("shenbaiye"):
		platform_input(slot % 3)
		pause_and_resume()
		umbrella_training()
		return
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
	if slot==Roster.IDS.find("moqianji"):
		var w=arena.players[0].works
		tick(75)
		check(w.bird.state==w.bird.BROKEN,"spent after the dive")
		tap("ranged")
		tick(2)
		check(w.repairing() and not pad._available.guard and not pad._available.attack and not pad._available.skill,"refit restrictions on touch")
		var pilot=arena.players[0]
		var start_x:int=pilot.x
		var elapsed:int=w.bird.t
		stick(Vector2.LEFT)
		tick(5)
		check(pilot.x==start_x-15 and w.bird.t==elapsed+5,"joystick moves during refit")
		touch(0, pad.STICK_CENTER, false)
		tick()
		check(pilot.x==start_x-15 and not pilot.moving,"release stops without cancelling refit")
		button("guard",true)
		tap("attack",2)
		tick()
		check(w.repairing() and arena.players[0].state==player.State.FREE and not w.order,"no guard or wind during refit")
		button("guard",false)
		tick(205)
		check(w.bird.state==w.bird.READY and pad._available.attack and pad._available.ranged,"touch refit complete")
		tap("ranged")
		tick()
		check(w.bird.state==w.bird.DIVE,"touch relaunch")
		fresh()
		button("guard",true)
		tick()
		tap("ranged",2)
		tick()
		check(arena.players[0].works.action=="召回" and arena.players[0].move!=8,"guard + ranged recalls only")
		button("guard",false)
		fresh()
		tick(110)
		check(arena.players[0].works.cool>0,"automatic attack winds down")
		button("guard",true)
		tick()
		tap("attack",2)
		tick()
		expect_attack(11,"wind up")
		button("guard",false)
		tick(24)
		check(arena.players[0].works.cool==0,"winding restored")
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


func guard_pulse(perfect: bool) -> bool:
	var dummy = arena.players[1]
	# Time the parry relative to the actual practice jab. Mo Qianji has a longer startup.
	var at: int = dummy.STRIKE + int(dummy.moves[1].start) - (6 if perfect else 16)
	for i in dummy.TEMPO + 30:
		if arena.duel.tick % dummy.TEMPO == at: break
		tick()
	button("guard", true)
	var matched := false
	for i in 24:
		var before: int = arena.duel.tick
		tick()
		if before == arena.duel.tick or arena.duel.impacts.is_empty(): continue
		var hit: Dictionary = arena.duel.impacts[0]
		matched = hit.source == 1 and hit.blocked and hit.perfect == perfect
		break
	button("guard", false)
	tick(16)
	return matched


func umbrella_training() -> void:
	fresh()
	var player = arena.players[0]
	for action in ["skill", "ranged", "ultimate"]:
		tap(action)
		tick(8)
		check(not pad._available[action] and player.state == player.State.FREE and player.energy == 0, "empty Bailu rejects " + action)
	# Cycle through the practice menu's actual action. All meter comes from
	# viewport touches against the same scripted jabs as an ordinary session.
	for i in arena.TrainingDummy.NAMES.size():
		if arena.drill == arena.TrainingDummy.Drill.PULSE: break
		arena._cycle_drill()
	var dummy = arena.players[1]
	check(dummy.drill == dummy.Drill.PULSE, "pulse opponent")
	player = arena.players[0]
	for perfect in [true, true, true, false, false]:
		check(guard_pulse(perfect), "flower guard timing")
	check(player.umbrella.units == 100 and player.energy == 50 and pad._available.skill, "flower at ten points")
	check(not pad._available.ranged and not pad._available.ultimate, "Bailu has no shot or manual awakening")
	tap("skill")
	tick()
	expect_attack(4, "flower")
	for i in 120:
		if player.hits == 7: break
		tick()
	check(player.hits == 7 and dummy.health == 90 and player.umbrella.units == 42, "flower costs ten then earns 4.2 on seven hits")
	print("SHEN_MOBILE flower parries=3 blocks=2 hits=", player.hits, " hp=", dummy.health)

	fresh()
	player = arena.players[0]
	dummy = arena.players[1]
	check(player.energy == 0 and player.umbrella.phase == 0, "fresh Bailu")
	for i in 7:
		check(guard_pulse(true), "awakening parry %d" % (i + 1))
		check(player.umbrella.units == mini(200, (i + 1) * 30), "three points per parry")
	check(player.umbrella.phase == 1 and not pad._available.ultimate, "automatic draw locked")
	var paused_frames:=0
	var portrait:=false
	var night_start := -1
	for step in 32+35:
		tick()
		if arena.duel.awakening_mask()==1:
			if arena.cinematic.phase==&"stop":paused_frames+=1
			portrait=portrait or arena.hud.portrait_ticks[0]>0
			check(not pad._available.ultimate and not pad._available.ranged,"no early night actions")
		if player.umbrella.phase == 2 and night_start < 0:
			night_start = arena.duel.tick
			check(player.umbrella.ticks == 720, "all twelve seconds after draw")
	check(paused_frames==18 and portrait, "touch awakening cut-in and time stop")
	check(night_start >= 0 and player.umbrella.phase == 2 and player.umbrella.units == 200 and pad._available.ranged and pad._available.skill and pad._available.ultimate, "Yelan buttons unlocked")
	tap("ranged")
	tick()
	expect_attack(8, "moon projectile")
	check(player.rush_cooldown > 0 and not player.can_ranged() and player.umbrella.units == 200, "projectile keeps cooldown but spends no meter")
	for i in 65:
		if player.state == player.State.FREE: break
		tick()
	check(player.umbrella.units == 200 and dummy.health == 92, "free projectile hit")
	tap("skill")
	tick()
	expect_attack(4, "shadow")
	for i in 110:
		if player.state == player.State.FREE: break
		tick()
	check(player.hits == 8 and player.dealt == 30 and player.umbrella.units == 200, "eight shadow hits keep meter")
	print("SHEN_MOBILE night parries=", dummy.attempts, " shadow_hits=", player.hits, " units=", player.umbrella.units)
	# Wait through the dummy's actual knockdown and wake-up protection.
	for i in 70:
		if dummy.state == dummy.State.FREE: break
		tick()
	check(dummy.state == dummy.State.FREE and pad._available.ultimate, "finisher after recovery")
	tap("ultimate")
	tick()
	expect_attack(5, "one button Yelan finisher")
	var damage: int = player.umbrella.finish_damage
	check(arena.duel.ultimate_event == 1 and damage > 0 and player.umbrella.units == 200, "finisher flagged without consuming meter")
	for i in 110:
		if player.hits: break
		tick()
	check(player.hits == 1 and player.dealt == damage, "single finisher contact")
	print("SHEN_MOBILE finisher_hits=", player.hits, " actual_damage=", player.dealt)
	for i in 100:
		if player.state == player.State.FREE: break
		tick()
	check(player.state == player.State.FREE and player.umbrella.phase == 2 and player.umbrella.units == 200, "finisher does not return early")
	check(not pad._available.ultimate and pad._available.ranged and pad._available.skill, "only finisher locked for this night")
	tap("ultimate")
	tick()
	check(arena.duel.ultimate_event == 1 and player.state != player.State.ATTACK, "second finisher rejected")
	tap("attack")
	tick()
	expect_attack(1, "basic available after finisher")
	check(player.umbrella.units == 200 and player.umbrella.ticks == 720 - (arena.duel.tick - night_start), "only playable ticks spent across all attacks")
	# Count duel ticks, not physics callbacks. Cinematics and hitstop suspend
	# the clock. A pending recovery or hitstun may delay the return animation.
	var timed_out := false
	var returned := false
	for i in 900:
		tick()
		var elapsed: int = arena.duel.tick - night_start
		if elapsed < 720:
			if player.umbrella.phase != 2 or player.umbrella.ticks != 720 - elapsed or player.umbrella.units != 200:
				check(false, "premature Yelan change at tick %d" % elapsed)
				break
		elif not timed_out:
			timed_out = true
			check(elapsed == 720 and player.umbrella.ticks == 0 and not player.can_ranged(), "night expires at tick 720")
		if player.umbrella.phase == 0:
			returned = true
			check(player.umbrella.units == 0 and player.energy == 0, "empty gauge on return")
			break
	check(timed_out and returned and arena.duel.ultimate_event == 1 and not pad._available.ultimate, "returns to Bailu once")
	var jab_after_return := false
	for i in dummy.TEMPO + 45:
		var hp_before:int = player.health
		tick()
		if player.health < hp_before:
			jab_after_return = true
			break
	check(jab_after_return and player.umbrella.units == 5, "new half-point from next jab after return")
	print("SHEN_MOBILE ultimate_events=", arena.duel.ultimate_event, " phase=", player.umbrella.phase, " energy=", player.energy)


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
	var intro=arena.battle_intro
	var duration:int=Clock.paired(Roster.slot_for(arena.players[0].kind,arena.players[0].spirit),
			Roster.slot_for(arena.players[1].kind,arena.players[1].spirit))
	check(arena.intro_active and intro.duration==duration, "two fighters and any bonded exchange finish before touch unlock")
	tick(Clock.SOLO_ENTRANCE)
	check(intro.active and not intro.armed and arena.duel.tick==0 and pad.modulate.a<.25, "touch controls stay dim for the reply")
	tick(duration-Clock.SOLO_ENTRANCE)
	check(not arena.intro_active and intro.armed and arena.duel.tick==0 and is_equal_approx(pad.modulate.a,1.), "touch controls restored at the barrier")
	tick()
	check(intro.fight_age==0 and arena.duel.tick==1, "FIGHT is the first playable touch sample")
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
