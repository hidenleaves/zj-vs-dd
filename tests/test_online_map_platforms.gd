extends SceneTree

const AdventureBackdrop = preload("res://scripts/presentation/adventure_backdrop.gd")
const StagePlatforms = preload("res://scripts/combat/stage_platforms.gd")
const EXPECTED_COUNTS := [2, 4, 3, 1, 4, 3]

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", title)


func jump_until_landed(duel, x: int) -> int:
	var p = duel.players[0]
	var other = duel.players[1]
	other.x = 608
	other.y = 0
	other.support_y = 0
	other.grounded = true
	other.vy = 0
	p.x = x
	p.vy = 0
	duel.advance([{"jump": true}, {}])
	for frame in 160:
		if p.grounded and frame > 2:
			return p.y
		duel.advance([{}, {}])
	return 999


func make_online_arena(room_server: bool, map_id: int):
	var adv = root.get_node("AdventureRun")
	var prefs = root.get_node("GameInput")
	var room = root.get_node("NetRoom")
	var direct = root.get_node("NetDuel")
	adv.active = true
	adv.phase = "map"
	adv.stage_index = 0
	adv.health = 37
	adv.damage_bonus = 2
	adv.battle_active = true
	prefs.solo = false
	var peer = room if room_server else direct
	peer.draft.open()
	var state=peer.draft.state
	state.set_mode(1)
	state.set_map(map_id)
	state.lock(0,true)
	state.lock(1,true)
	peer.sealed=state.config()
	check(await peer.assets.prepare(self,peer.sealed),"preload map %d" % map_id)
	check(prefs.submit_match(peer.sealed,peer.assets.resources,true),"commit map %d" % map_id)
	peer.phase = peer.LOADING
	peer.loaded = false
	peer.deadline = 0
	var arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	return arena


func release_online_arena(arena) -> void:
	var room = root.get_node("NetRoom")
	var direct = root.get_node("NetDuel")
	await preload("res://tests/support/arena_teardown.gd").release(arena,arena)
	room.phase = room.OFF
	room.loaded = false
	direct.phase = direct.OFF
	direct.loaded = false
	room.clear_room()
	direct.clear_room()


func run() -> void:
	var adv = root.get_node("AdventureRun")
	var prefs = root.get_node("GameInput")
	var old_active: bool = adv.active
	var old_phase: String = adv.phase
	var old_stage: int = adv.stage_index
	var old_health: int = adv.health
	var old_damage: int = adv.damage_bonus
	var old_battle: bool = adv.battle_active
	var old_solo: bool = prefs.solo
	var old_map: int = prefs.map_id

	# Dropping into LOADING without a sealed ticket must not synthesize a fight.
	var room=root.get_node("NetRoom")
	room.draft.open()
	room.phase=room.LOADING
	room.deadline=0
	var rejected=load("res://scenes/arena.tscn").instantiate()
	root.add_child(rejected)
	await process_frame
	await process_frame
	check(not rejected.visible and not rejected.is_processing() and not rejected.is_physics_processing(),"malformed start suspended")
	check(room.draft.needs_sync and not room.loaded,"no loaded ACK on missing ticket")
	rejected.queue_free()
	await process_frame
	room.phase=room.OFF
	room.clear_room()
	for map_id in range(6):
		var arena = await make_online_arena(true, map_id)
		var expected: Array = StagePlatforms.for_map(map_id)
		check(arena.duel.platforms == expected, "room map %d installs matching surfaces" % map_id)
		check(arena.duel.platforms.size() == EXPECTED_COUNTS[map_id], "room map %d surface count" % map_id)
		if map_id > 0:
			check(arena.duel.platforms != adv.STAGE_PLATFORMS[map_id - 1], "room map %d isolates adventure platform table" % map_id)
		check(not arena.adventure_battle and not adv.battle_active, "room map %d stays in online mode" % map_id)
		check(arena.combat_ai == null and arena.players[0].health == 100 and arena.players[1].health == 100,
			"room map %d keeps normal online fighters" % map_id)
		var backdrops := 0
		for child: Node in arena.get_children():
			if child.get_script() == AdventureBackdrop:
				backdrops += 1
				check(child.stage_index == map_id - 1, "room map %d backdrop matches surface stage" % map_id)
		check(backdrops == 3, "room map %d backdrop layer count" % map_id)

		if map_id == 0:
			check(jump_until_landed(arena.duel, 300) == 0, "rooftop centre stays open")
			check(jump_until_landed(arena.duel, 100) == -86, "side catwalk")
		elif map_id == 2:
			check(jump_until_landed(arena.duel, 120) == -80, "mirror side ledge")
		elif map_id == 1:
			check(jump_until_landed(arena.duel, 500) == -73, "street roof catches first online jump")
			check(jump_until_landed(arena.duel, 475) == -147, "street tower roof catches second online jump")
		elif map_id == 3:
			check(jump_until_landed(arena.duel, 300) == -94, "moon ridge catches online jump")
		elif map_id == 4:
			check(jump_until_landed(arena.duel, 230) == -101, "altar pillar catches online jump")
		elif map_id == 5:
			check(jump_until_landed(arena.duel, 160) == -68, "terminal middle deck catches first online jump")
			check(jump_until_landed(arena.duel, 160) == -148, "terminal upper deck catches second online jump")
		await release_online_arena(arena)

	var direct_arena = await make_online_arena(false, 3)
	check(direct_arena.duel.platforms == StagePlatforms.for_map(3), "direct connect installs selected map surfaces")
	check(jump_until_landed(direct_arena.duel, 300) == -94, "direct connect can stand on selected moon ridge")
	await release_online_arena(direct_arena)

	adv.active = old_active
	adv.phase = old_phase
	adv.stage_index = old_stage
	adv.health = old_health
	adv.damage_bonus = old_damage
	adv.battle_active = old_battle
	prefs.solo = old_solo
	prefs.map_id = old_map
	print("ONLINE_MAP_PLATFORMS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
