extends "res://tools/local_duel.gd"
## Exercise both desktop entry paths, including the mirror relay that exposed
## a missing local finisher. No direct calls to the card or the KO handler.
const Teardown = preload("res://tests/support/arena_teardown.gd")
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("BOXER_FINISHER ", message)


func run() -> void:
	root.get_node("VersionClient").checked = true
	root.get_node("NetRoom").block_auto = true
	root.get_node("MatchLog").recording_enabled = false
	await _start_duel()
	await scene_changed
	var arena = current_scene
	arena.set_physics_process(false)
	play(arena, 1, false)
	arena._restart()
	play(arena, 1, true)
	await Teardown.release(arena, arena)

	var config := Match.create(Match.Relay.TEAM, [[1, 4, 5], [1, 2, 6]], 0, 4)
	var loader := Loader.new()
	if not await loader.prepare(self, config) or loader.start(self, config, false) != OK:
		printerr("BOXER_FINISHER relay load failed ", loader.failure)
		quit(1)
		return
	await scene_changed
	arena = current_scene
	arena.set_physics_process(false)
	play(arena, 0, true)
	await Teardown.release(arena, arena)
	print("BOXER_FINISHER failures=", failures)
	quit(int(failures != 0))


func play(arena, side: int, lethal: bool) -> void:
	if arena.intro_active:
		arena.battle_intro.tick(arena.battle_intro.TOTAL_FRAMES)
	var duel = arena.duel
	var caster = duel.players[side]
	var victim = duel.players[1 - side]
	var name := "P%d lethal=%s" % [side + 1, lethal]
	duel.players[0].x = 275
	duel.players[1].x = 328
	caster.energy = 100
	victim.health = caster.moves[5].damage + int(not lethal)
	var card = arena.films.get("boxer")
	check(card != null, name + " missing card")
	var visible_frames := 0
	var held_tick := -1
	var knocked_out := false
	for frame in 450:
		var inputs := [{}, {}]
		if frame == 0:
			inputs[side] = {skill = true, ultimate = true}
		arena._advance_match(inputs)
		if victim.health == 0:
			knocked_out = true
		if card and card.is_visible_in_tree() and card.poster.is_visible_in_tree():
			if held_tick < 0:
				held_tick = duel.tick
			check(duel.tick == held_tick and victim.health == 0, name + " gameplay advanced under card")
			visible_frames += 1
		if duel.result != "" or (duel.relay and duel.relay.serial > 0):
			break
	check(knocked_out == lethal, name + " unexpected KO")
	check(visible_frames == (180 if lethal else 0), name + " incorrect duration")
	if lethal:
		check(duel.relay.serial == 1 if duel.relay else duel.result != "", name + " stalled after KO")
	else:
		check(victim.health == 1, name + " expected 1 HP")
	print("BOXER_FINISHER ", name, " frames=", visible_frames)
