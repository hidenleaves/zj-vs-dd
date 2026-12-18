extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const NarutoMotion = preload("res://scripts/characters/naruto/motion.gd")
const Pixels = preload("res://scripts/combat/contact_pixels.gd")
const Controls = preload("res://scripts/combat/controls.gd")

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func damage_to_right(guard: bool) -> int:
	var duel = Duel.new()
	var caster = duel.players[0]
	var target = duel.players[1]
	caster.select(2)
	target.select(2)
	caster.x = 170
	target.x = 470
	for tick in 45:
		duel.advance([{ranged=tick == 0},{guard=guard}])
	return 100 - target.health

func run_direction(side: int) -> void:
	var duel = Duel.new()
	var caster = duel.players[side]
	var target = duel.players[1-side]
	caster.select(2)
	target.select(2)
	caster.x = 180 if side == 0 else 460
	target.x = caster.x + 300*caster.face
	var hit_tick := -1
	var projectile_start := 0
	var projectile_end := 0
	for tick in 45:
		var before: int = target.health
		var inputs := [{},{}]
		inputs[side] = {ranged=tick == 0}
		duel.advance(inputs)
		if caster.state == caster.State.ATTACK and caster.move == 8:
			if tick == 8:
				projectile_start = caster.strike().position.x
			if projectile_start != 0 and caster.strike().has_area():
				projectile_end = caster.strike().position.x
		if before != target.health and hit_tick < 0:
			hit_tick = tick
	check(hit_tick >= 14 and hit_tick <= 30, "shuriken reaches target from side %d" % side)
	check(100-target.health == 8, "shuriken deals 8 from side %d" % side)
	check(absi(projectile_end-projectile_start) > 70, "projectile advances in facing direction %d" % side)

func run() -> void:
	check(InputMap.has_action("p1_ranged") and InputMap.has_action("p2_ranged"), "ranged actions exist")
	var p1_has_u := InputMap.action_get_events("p1_ranged").any(
		func(event): return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_U
	)
	var p2_has_apostrophe := InputMap.action_get_events("p2_ranged").any(
		func(event): return event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_APOSTROPHE
	)
	var has_gamepad_y := InputMap.action_get_events("p1_ranged").any(
		func(event): return event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_Y
	)
	check(p1_has_u and p2_has_apostrophe and has_gamepad_y, "ranged keyboard and gamepad bindings")
	Input.action_press("p1_ranged")
	await process_frame
	var pressed: Dictionary = Controls.read(0)
	Input.action_release("p1_ranged")
	check(pressed.get("ranged",false), "controls exposes ranged as an edge action")

	check(damage_to_right(false) == 8, "ranged input launches shuriken")
	check(damage_to_right(true) == 1, "guard takes ten percent of shuriken damage")
	run_direction(0)
	run_direction(1)

	var motion = NarutoMotion.new()
	var probe = Duel.new().players[0]
	probe.select(2)
	probe.begin(8)
	for age in 36:
		probe.age = age+1
		motion.advance(probe)
		check(motion.frame >= 0 and motion.frame <= 11, "ranged frame in atlas range")

	check(Pixels.SHURIKEN.size() == 6, "six original shuriken frames")
	for i in Pixels.SHURIKEN.size():
		var tex: Texture2D = Pixels.SHURIKEN[i]
		check(tex.get_size() == Vector2(35,20), "shuriken frame size %d" % (i+1))
		check(tex.get_image().detect_alpha() != Image.ALPHA_NONE, "shuriken frame alpha %d" % (i+1))

	print("NARUTO_RANGED checks=%d failures=%d" % [checks,failures])
	quit(1 if failures else 0)

func _initialize() -> void:
	call_deferred("run")
