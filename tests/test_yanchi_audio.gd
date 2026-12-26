extends SceneTree

const Teardown = preload("res://tests/support/arena_teardown.gd")
const Spear = preload("res://scripts/characters/yanchi/sound.gd")
var failures := 0
var checks := 0

func check(ok:bool, label:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var prefs = root.get_node("GameInput")
	prefs.roster = [6, 6]
	prefs.xuanling = [false, false]
	var arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	arena.set_physics_process(false)
	for side in 2:
		for mode in ["ultimate", "block", "miss", "skill", "normal", "counter"]:
			trial(arena, side, mode)
	print("YANCHI_AUDIO checks=%d failures=%d" % [checks, failures])
	await Teardown.release(arena, arena)
	quit(int(failures > 0))

func trial(arena, side:int, mode:String) -> void:
	arena._restart()
	arena.players[0].x = 200
	arena.players[1].x = 200 + (185 if mode in ["miss", "skill"] else 48)
	arena.players[side].energy = 100
	var voice:AudioStreamPlayer = arena.action_voices[side]
	voice.stream = null
	var winds := []
	var strikes := []
	var ghost_hit := false
	var label := mode + " P" + str(side + 1)
	for tick in 270:
		var cmd := {}
		if tick == 0:
			match mode:
				"skill": cmd = {skill=true}
				"normal": cmd = {attack=true}
				"counter": cmd = {guard=true, ranged=true}
				_: cmd = {attack=true, ultimate=true}
		var inputs := [cmd, {guard=mode=="block"}]
		if side: inputs.reverse()
		var before:int = arena.duel.tick
		var index:int = arena.next_voice
		arena._advance_match(inputs)
		if voice.stream and voice.stream.resource_path.begins_with(Spear.ROOT):
			winds.append(voice.stream.resource_path.get_file().get_basename())
			voice.stream = null # Observe even repeated samples and duplicated cues.
		if before == arena.duel.tick or arena.duel.impacts.is_empty():
			ghost_hit = ghost_hit or index != arena.next_voice
			continue
		var name:String = arena.hit_sound.stream.resource_path.get_file().get_basename()
		strikes.append(name)
		check(arena.hit_sound.bus == arena.ultimate_voice.effects_bus, label + " hit routed")
		check(arena.hit_sound != voice and arena.hit_sound.playing, label + " independent impact")
		if mode == "ultimate":
			check(arena.hit_sound.volume_db <= -4., label + " impact headroom")
	check(not ghost_hit, label + " no phantom or hitstop retrigger")
	check(voice.bus == arena.ultimate_voice.effects_bus, label + " wind routed")
	match mode:
		"ultimate":
			check(winds == ["thrust","thrust","wheel","whorl","wheel","whorl","wheel","dive"], label + str(winds))
			check(strikes == ["pierce","pierce","nick","pierce","nick","pierce","nick","avalanche"], label + str(strikes))
		"miss": check(winds == ["thrust"] and strikes.is_empty(), label + str([winds, strikes]))
		"block": check(winds == ["thrust"] and strikes.size() == 1 and strikes[0].begins_with("guard_"), label + str([winds, strikes]))
		"skill": check(winds == ["whorl","dive"] and strikes == ["strike"], label + str([winds, strikes]))
		"normal": check(winds == ["thrust"] and strikes == ["nick"], label + str([winds, strikes]))
		"counter": check(winds == ["whorl","thrust"] and strikes == ["strike"], label + str([winds, strikes]))
