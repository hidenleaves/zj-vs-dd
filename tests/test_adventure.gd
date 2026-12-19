extends SceneTree

const Fighter = preload("res://scripts/combat/fighter.gd")
const AdventureBackdrop = preload("res://scripts/presentation/adventure_backdrop.gd")

var checks := 0
var failures := 0
var adv


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	adv = root.get_node("AdventureRun")
	var arena_script = load("res://scripts/arena.gd")
	var original_save := String(adv.save_path)
	adv.save_path = "user://adventure_selftest_%d.cfg" % OS.get_process_id()
	adv.best_cleared = 0
	adv.runs = 0
	adv.prepare_for_selection()
	check(adv.HEROES.size() == 5, "five heroes")
	check(adv.STAGES.size() == 5, "five stages")
	check(adv.phase == "idle" and not adv.active, "starts at selection")
	for stage: Dictionary in adv.STAGES:
		check(int(stage.difficulty) in [0, 1, 2, 3, 4], "supported AI level")
		check(int(stage.enemy_health) > 0 and int(stage.enemy_health) <= 100, "enemy health in HUD range")
		check(int(stage.enemy_energy) >= 0 and int(stage.enemy_energy) <= 100, "enemy energy in HUD range")

	adv.new_run(0)
	check(adv.active and adv.phase == "map" and adv.stage_index == 0, "new run starts at stage one")
	check(adv.health == 100 and adv.starting_energy() == 50 and adv.shards == 0, "new run baseline")
	check(adv.boon_options() == ["heal", "damage", "energy"], "three reward cards")
	check(AdventureBackdrop.TEXTURES.size() == 5, "five stage backgrounds are bundled")
	for texture: Texture2D in AdventureBackdrop.TEXTURES:
		check(texture.get_size() == Vector2(640, 360), "stage background uses native canvas")
	check(arena_script.ADVENTURE_BGM.size() == 5, "five stage music loops are bundled")
	var music_paths: Array[String] = []
	for stream: AudioStreamWAV in arena_script.ADVENTURE_BGM:
		music_paths.append(stream.resource_path)
		check(stream.get_length() >= 9.9, "stage music is a ten second loop")
	check(music_paths.size() == 5, "one track per stage")
	var unique_music := {}
	for path: String in music_paths:
		unique_music[path] = true
	check(unique_music.size() == 5, "stage music paths are distinct")
	check(adv.begin_battle() and adv.battle_active, "battle request accepted once")
	check(not adv.begin_battle(), "duplicate battle request rejected")
	var fighter := Fighter.new(160)
	fighter.select(0)
	adv.prepare_fighter(fighter)
	check(fighter.health == 100 and fighter.energy == 50, "baseline fighter resources")
	check(int(fighter.moves[1].damage) == 5, "baseline damage unchanged")

	check(adv.resolve_battle(true, 73), "first stage victory")
	check(not adv.battle_active and adv.phase == "reward", "victory opens reward")
	check(adv.stage_index == 1 and adv.cleared_count() == 1 and adv.best_cleared == 1, "progress advances once")
	check(adv.health == 73 and adv.shards == 12, "health carries and shards granted")
	check(not adv.resolve_battle(true, 10), "reward cannot resolve twice")
	check(adv.choose_boon("heal"), "heal choice accepted")
	check(adv.health == 98 and adv.heals_used == 1 and adv.phase == "map", "heal restores 25 and caps at 100")

	check(adv.begin_battle() and adv.resolve_battle(true, 90), "second stage victory")
	check(adv.choose_boon("damage") and adv.damage_bonus == 1 and adv.phase == "map", "damage boon stacks")
	adv.prepare_fighter(fighter)
	check(int(fighter.moves[1].damage) == 6, "damage boon applies to attacks")
	check(not adv.choose_boon("damage"), "boon rejected outside reward screen")

	check(adv.begin_battle() and adv.resolve_battle(true, 60), "third stage victory")
	check(adv.choose_boon("energy") and adv.energy_stacks == 1 and adv.starting_energy() == 75, "energy boon adds 25")
	fighter.select(0)
	adv.prepare_fighter(fighter)
	check(fighter.energy == 75, "energy boon applies to battle")

	check(adv.begin_battle() and adv.resolve_battle(true, 80), "fourth stage victory")
	check(adv.choose_boon("energy") and adv.starting_energy() == 100, "energy boon caps at 100")
	check(not adv.boon_available("energy") and not adv.choose_boon("energy"), "full energy boon disabled")
	check(adv.phase == "map", "disabled reward does not advance")

	check(adv.begin_battle() and adv.resolve_battle(true, 41), "final boss victory")
	check(adv.phase == "complete" and not adv.active and adv.best_cleared == 5, "chapter completes after five wins")
	check(adv.shards == 136 and adv.cleared_count() == 5, "all stage rewards recorded")

	adv.new_run(1)
	fighter.select(1)
	adv.prepare_fighter(fighter)
	check(int(fighter.moves[1].damage) == 4 and adv.damage_bonus == 0, "new run resets upgrades")
	check(adv.begin_battle() and not adv.resolve_battle(false, 0), "defeat resolves as failure")
	check(adv.phase == "defeat" and not adv.active and not adv.battle_active, "defeat ends run")
	check(adv.best_cleared == 5, "best clearance survives defeat")

	adv.new_run(4)
	adv.begin_battle()
	adv.resolve_battle(true, 55)
	adv.choose_boon("damage")
	adv.active = false
	adv.phase = "idle"
	adv.damage_bonus = 0
	adv.load_state()
	check(adv.active and adv.phase == "map" and adv.hero_index == 4, "active run reloads")
	check(adv.stage_index == 1 and adv.health == 55 and adv.damage_bonus == 1, "persistent progress reloads")
	check(adv.best_cleared == 5, "best record reloads")

	adv.new_run(3)
	check(adv.begin_battle(), "arena test begins battle")
	adv.cancel_battle()
	check(not adv.battle_active and adv.active and adv.phase == "map", "leaving keeps journey and cancels active battle")
	check(adv.begin_battle(), "cancelled battle can be started again")
	var before_ai: bool = bool(root.get_node("GameInput").solo)
	root.get_node("GameInput").solo = false
	var arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	arena.set_physics_process(false)
	check(arena.adventure_battle and arena.combat_ai != null, "arena installs adventure opponent")
	check(arena.duel.platforms.size() == 4, "arena installs street roof platforms")
	check(arena.selected_bgm.resource_path.ends_with("/adventure/music/street.wav"), "street battle selects street music")
	var backdrop_count := 0
	for child: Node in arena.get_children():
		if child.get_script() == AdventureBackdrop:
			backdrop_count += 1
			check(child.stage_index == 0, "arena uses current stage backdrop")
	check(backdrop_count == 3, "arena tiles stage backdrop across scroll positions")
	check(arena.players[0].kind == 2 and arena.players[1].kind == 1, "arena loads selected hero and stage enemy")
	check(arena.players[0].health == 100 and arena.players[1].health == 82, "arena loads carried health and enemy health")
	check(arena.players[0].energy == 50 and arena.players[1].energy == 40, "arena loads configured energy")
	check(arena.hud.adventure_mode, "HUD marks adventure opponent")
	arena.players[1].health = 0
	for frame in 160:
		arena._advance_match([{}, {}])
		if arena.duel.result != "":
			break
	check(arena.duel.result == "P1 WINS", "adventure battle records victory")
	check(arena.adventure_resolved and arena.adventure_won, "arena reports resolved adventure battle")
	check(arena.hud.adventure_result and arena.hud.adventure_won, "HUD switches to adventure result")
	check(adv.phase == "reward" and adv.stage_index == 1 and adv.health == 100, "arena victory advances saved run")
	arena.stop_audio()
	arena.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.25).timeout
	root.get_node("GameInput").solo = before_ai

	adv.prepare_for_selection()
	change_scene_to_file("res://tests/legacy_adventure.tscn")
	await scene_changed
	await process_frame
	var ui = current_scene
	check(ui._screen_mode() == "select", "adventure scene opens on hero selection")
	check((ui._targets as Dictionary).size() == 7, "selection exposes five heroes and two actions")
	ui._select_hero(2)
	check(ui._selected_hero == 2, "hero card selection updates")
	ui._start_run()
	check(adv.active and adv.hero_index == 2 and adv.phase == "map", "journey starts with selected hero")
	check((ui._targets as Dictionary).size() == 3, "map exposes battle, reset and menu actions")
	check(ui._voice.playing and ui._voice.stream.resource_path.ends_with("/voice/street.wav"), "street map plays cloud narration")
	adv.begin_battle()
	adv.resolve_battle(true, 70)
	ui._rebuild()
	check(ui._screen_mode() == "reward" and (ui._targets as Dictionary).size() == 3, "reward screen presents three boons")
	check(ui._backdrop.stage_index == 1, "reward screen previews the next stage background")
	ui._choose_boon("heal")
	check(adv.phase == "map" and adv.health == 95, "reward card returns to map with upgraded health")
	check(ui._voice.playing and ui._voice.stream.resource_path.ends_with("/voice/corridor.wav"), "next map plays its own cloud narration")
	ui._start_battle()
	await scene_changed
	await process_frame
	check(current_scene.adventure_battle and current_scene.combat_ai != null, "map battle action opens configured arena")
	check(adv.battle_active and current_scene.players[0].health == 95, "arena receives upgraded run state")
	check(current_scene.selected_bgm.resource_path.ends_with("/adventure/music/corridor.wav"), "second stage battle selects its own music")
	current_scene.stop_audio()
	adv.abandon_run()
	current_scene.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.25).timeout

	if FileAccess.file_exists(adv.save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(adv.save_path))
	adv.save_path = original_save
	# Navigation audio survives scene transitions. Drain it before quitting the mixer.
	await create_timer(0.9).timeout
	print("ADVENTURE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
