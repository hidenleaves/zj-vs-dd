extends SceneTree
## At the standard practice spawn, press the next button after a confirmed hit.
## The dummy will hold guard on every free frame after the first hit.
const Roster = preload("res://scripts/characters/roster.gd")
const Teardown = preload("res://tests/support/arena_teardown.gd")
const CASES := [
	[2, "JJJ", [4, 5, 6]],
	[2, "JJJJ", [4, 5, 6, 8]],
	[0, "JJJ", [5, 7, 10]],
	[0, "JJL", [5, 7, 18]],
	[1, "L", [8, 10]],
	[1, "JJJJ", [4, 5, 7, 2, 2, 2, 2, 2]],
	[4, "JJJJJ", [4, 6, 3, 3, 4]],
	[4, "JJL", [4, 6, 15]],
	[5, "JJJ", [5, 6, 9]],
	[5, "JJL", [5, 6, 6, 6, 6]],
	[6, "JJJ", [5, 6, 9]],
	# A negative control. Defender blocks the next two wave contacts.
	[6, "JJL", [5, 6, 8, -1, -1]],
]
var checks := 0
var errors := 0
var pictures := 0
var out := ""
var arena


func _initialize():
	call_deferred("run")


func check(ok: bool, note: String):
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL ", note)


func run():
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		out = args[0]
		DirAccess.make_dir_recursive_absolute(out)
	var controls = root.get_node("GameInput")
	root.get_node("NetRoom").block_auto = true
	root.get_node("VersionClient").checked = true
	controls.training = true
	controls.solo = true
	controls.roster = [0, 0]
	controls.xuanling = [false, false]
	var routes := []
	for index in CASES.size():
		var entry: Array = CASES[index]
		var slot: int = entry[0]
		controls.roster[0] = Roster.KINDS[slot]
		controls.xuanling[0] = slot == Roster.SPIRIT_SLOT
		# The venue is loaded once when the arena enters the tree. Recreate it
		# for every new stage so art, platform layout and HUD agree.
		if index % 2 == 0:
			if is_instance_valid(arena):
				await Teardown.release(arena, arena)
			controls.map_id = [3, 0, 1, 2, 4, 5][index / 2]
			arena = load("res://scenes/arena.tscn").instantiate()
			arena.drill = 2
			root.add_child(arena)
			arena.set_physics_process(false)
		else:
			arena._restart()
		routes.append(await perform(index, slot, entry[1], entry[2]))
	if not out.is_empty():
		var file := FileAccess.open(out + "/routes.json", FileAccess.WRITE)
		file.store_string(JSON.stringify(routes, "  ") + "\n")
		file.close()
	await Teardown.release(arena, arena)
	print("PRACTICE_ROUTES checks=", checks, " failures=", errors,
		" sequences=", routes.size(), " impacts=", pictures)
	quit(int(errors != 0))


func perform(index: int, slot: int, buttons: String, expected: Array) -> Dictionary:
	var me = arena.players[0]
	var dummy = arena.players[1]
	var last := 0
	var taps := []
	var events := []
	var observed := []
	var name: String = Roster.IDS[slot]
	var label := name + " " + buttons
	var center := 480 if arena.duel.map_id == 5 else 320
	check(me.x == center - 27 and dummy.x == center + 27 and dummy.drill == 2, label + " training spawn")
	check(Roster.slot_for(me.kind, me.spirit) == slot and not arena.match_capture_active,
		label + " correct unrecorded fighter")
	for step in 165:
		var keys := {}
		if taps.size() < buttons.length() and (step == 0 or (
				me.state == me.State.ATTACK and me.confirmed and me.move != last)):
			last = me.move
			var button := buttons[taps.size()]
			keys["attack" if button == "J" else "skill"] = true
			taps.append(step)
		var health: int = dummy.health
		var shield: int = dummy.shield_damage
		arena._advance_match([keys, {}])
		if dummy.health < health:
			var hit: int = health - dummy.health
			var blocked: bool = dummy.shield_damage > shield
			observed.append(-hit if blocked else hit)
			var stem := "%02d_%s_%s_%02d" % [index + 1, name, buttons, events.size() + 1]
			events.append({"step": step, "damage": hit, "guard": blocked, "hp": dummy.health,
				"hits": dummy.chain_hits, "best": dummy.best_damage, "image": stem})
			pictures += 1
			if not out.is_empty():
				await process_frame
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_png(out + "/" + stem + ".png") == OK, stem)
		if step >= 12 and me.state == me.State.FREE and dummy.grounded:
			break
	var combo := 0
	var chip := 0
	var guards := 0
	for n in expected:
		if n > 0:
			combo += n
		else:
			chip -= n
			guards += 1
	check(taps.size() == buttons.length() and observed == expected, label + " contacts " + str(observed))
	check(dummy.best_damage == combo and dummy.shield_damage == chip, label + " separate guard damage")
	check(arena.hud.blocks[1] == guards and arena.duel.result.is_empty(), label + " ended in practice")
	print("PRACTICE ", label, " damage=", observed, " best=", dummy.best_damage, " taps=", taps)
	return {"fighter": name, "map": arena.duel.map_id, "sequence": buttons, "press": taps,
		"events": events, "best": dummy.best_damage, "chip": dummy.shield_damage}
