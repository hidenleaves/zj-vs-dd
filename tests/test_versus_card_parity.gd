extends SceneTree
## Exercise the actual versus loader, arena and room commit queue without a socket.
## The room consumes the same packed inputs as an independent server-side Duel.
const Loader = preload("res://scripts/select/match_loader.gd")
const Match = Loader.Match
const Duel = preload("res://scripts/combat/duel.gd")
const Protocol = preload("res://scripts/net/protocol.gd")
const Teardown = preload("res://tests/support/arena_teardown.gd")
const Umbrella = preload("res://scripts/characters/shenbaiye/rules.gd")
const DURATIONS := {"zj":180, "moqianji":180, "boxer": 180, "xuanling": 300, "naruto": 180, "xuanyi": 180, "qingya":162, "yanqiu":120, "yanchi":180, "shenbaiye":180}
const MOVIES := {"qingya":99, "yanqiu":104}

var failures := 0
var room
var game


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures <= 15:
			printerr("CARD_PARITY FAIL ", label)


func run() -> void:
	root.get_node("VersionClient").checked = true
	root.get_node("MatchLog").recording_enabled = false
	room = root.get_node("NetRoom")
	room.block_auto = true
	game = root.get_node("GameInput")
	game.training = false
	game.solo = false
	for scenario in ["survive", "basic_ko", "ultimate_ko", "relay", "qingya", "yanqiu", "yanchi", "yanchi_relay", "shenbaiye", "shenbaiye_relay", "zj", "zj_relay", "moqianji", "moqianji_relay"]:
		var local := await play(scenario, false)
		var online := await play(scenario, true)
		check(not local.is_empty() and local == online, "%s timing local=%s room=%s" % [scenario, local, online])
		print("CARD_PARITY ", scenario, " [zero HP, first image, duration, fall, result/swap, ready, optional cast] ", online)
	print("CARD_PARITY failures=", failures)
	quit(int(failures > 0))


func play(scenario: String, online: bool) -> Array:
	var team := scenario == "relay" or scenario.ends_with("_relay")
	var teams := [[1, 2, 6], [1, 3, 5]] if team else [[0], [1]]
	var hero := scenario.trim_suffix("_relay")
	if DURATIONS.has(hero):
		if team:teams[0][1]=Match.Roster.IDS.find(hero)
		else:teams[1][0]=Match.Roster.IDS.find(hero)
	var config := Match.create(teams[0].size(), teams, 0, 1, 42 if online else 0)
	var loader := Loader.new()
	if not await loader.prepare(self, config) or not game.submit_match(config, loader.resources, online):
		check(false, scenario + " load failed " + loader.failure)
		return []
	var server := Duel.new() if online else null
	if online:
		check(Match.apply(server, config), "server config")
		room._reset_match()
		var state = room.draft.state
		state.mode = config.mode
		state.session = config.session
		state.revision = config.revision
		state.map_id = config.map_id
		state.locks = [true, true]
		if team:
			state.teams = teams.duplicate(true)
		else:
			state.singles = [teams[0][0], teams[1][0]]
		room.sealed = config
		room.phase = room.LOADING
	var arena = loader.resources[loader.arena_path].instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	if online:
		room.phase = room.PLAY
	if arena.intro_active:
		arena.battle_intro.tick(arena.battle_intro.duration)
	check(arena._online_clock() == online, "incorrect clock")
	var timings := []
	# Mirror openers, then bench fighters and a final KO by the previous winner.
	var sides := [0, 1, 0, 1, 1] if team else [1]
	var expected := ["boxer", "naruto", "xuanling", "xuanyi", "xuanyi"] if team else ["boxer"]
	if DURATIONS.has(hero):expected[2 if team else 0]=hero
	for index in sides.size():
		var label := "%s online=%s bout=%d" % [scenario, online, index]
		var caster = arena.duel.players[sides[index]]
		check(Match.Roster.character_id(caster.kind, caster.spirit) == expected[index], label + " wrong fighter")
		if not arena.films.has(expected[index]):
			check(false, label + " missing " + expected[index])
			break
		if team and index == 0:
			# A non-lethal cast must not consume the next card or retire a fighter.
			timings.append(bout(arena, server, label + " survive", 0, "boxer", "survive"))
			check(arena.duel.relay.cursor == [0, 0], label + " advanced after non-lethal hit")
		timings.append(bout(arena, server, label, sides[index], expected[index], scenario))
		if team and arena.duel.relay.serial != mini(index + 1, sides.size() - 1):
			check(false, label + " wrong relay order")
			break
	if team:
		check(arena.duel.result == "P2 WINS" and arena.duel.relay.cursor == [3, 2], "relay final result")
	if online:
		room.phase = room.OFF
		room.sealed = {}
		room._reset_match()
	await Teardown.release(arena, arena)
	return timings


func bout(arena, server, label: String, side: int, id: String, scenario: String) -> Array:
	var duel = arena.duel
	var card = arena.films[id]
	var movie := MOVIES.has(id)
	var umbrella := id == "shenbaiye"
	var caster = duel.players[side]
	var victim = duel.players[1 - side]
	var serial: int = duel.relay.serial if duel.relay else 0
	var duration: int = 0 if scenario in ["survive", "basic_ko"] else DURATIONS[id]
	var target_hp := 1
	if movie:target_hp=40 if id=="qingya" else 32
	if id == "yanchi":target_hp=12 if scenario=="yanchi_relay" else 32
	if id=="zj":target_hp=9
	if id=="moqianji":target_hp=11
	if umbrella:target_hp=20
	if id == "boxer" and scenario != "basic_ko":
		target_hp = duel.players[side].moves[5].damage + int(scenario == "survive")
	for sim in [duel, server]:
		if sim == null:
			continue
		sim.players[0].x = 275
		sim.players[1].x = 315 if umbrella else 328
		if umbrella:
			var u:Dictionary=sim.players[side].umbrella
			check(u.phase==Umbrella.Phase.BAILU and u.units==0, label+" did not start in Bailu")
		else:
			sim.players[side].energy = 100
		sim.players[1 - side].health = target_hp
	var ko := -1
	var fall := -1
	var image := -1
	var shown := 0
	var settled := -1
	var ready := -1
	var frozen := []
	var strike_ages: Array[int] = []
	var cast_frame := -1
	for frame in (1080 if umbrella or id=="moqianji" else 720):
		var inputs := [{}, {}]
		if umbrella and cast_frame < 0:
			# Build the meter through committed inputs, including the shift itself.
			# The opponent and caster swap seats between single and relay matches.
			if caster.umbrella.phase == Umbrella.Phase.YELAN:
				check(caster.umbrella.units==Umbrella.CAP and victim.health==target_hp,label+" invalid pre-cast state")
				cast_frame=frame
				inputs[side]={skill=true,ultimate=true}
			else:
				inputs[side]={guard=frame%42<12}
				inputs[1-side]={attack=frame%42==0}
		elif frame == 0:
			inputs[side] = {attack=true} if scenario == "basic_ko" else {skill=true, ultimate=true}
		var pair := Protocol.pack_pair(Protocol.pack_input(inputs[0]), Protocol.pack_input(inputs[1]))
		if server:
			# The send window is full. Only the queued authoritative frame can run.
			room.sent = room.frame + Protocol.AHEAD
			if not movie and duel.card_stop() and shown in [1, 90, duration-1]:
				var previous := Protocol.digest(duel)
				room.actions.attack_edge = true
				arena._physics_process(1.0 / 60)
				check(previous == Protocol.digest(duel) and card.clock == shown-1, label + " advanced on a network gap")
				check(not room.actions.attack_edge, label + " attack leaked through the stop")
			room.stream.append(pair)
			arena._physics_process(1.0 / 60)
			server.advance(Protocol.unpack_pair(pair))
			if not room.stream.is_empty() or Protocol.digest(duel) != Protocol.digest(server):
				check(false, "%s divergent commit %d" % [label, frame])
				break
		else:
			arena._advance_match(Protocol.unpack_pair(pair))
		if frame == 0:
			if movie:arena.ultimate_voice.stop() # Silent mixer, real committed speech clock.
			if id=="boxer":
				var art:AtlasTexture=duel.poses[side].battle_texture()
				check(art.region.size==Vector2(160,128) and "/hd/" in art.atlas.resource_path, label+" wrong boxer model")
				check(duel.poses[side].texture().get_size()==Vector2(80,64), label+" changed contact mask")
		if umbrella and frame==cast_frame:
			check(caster.move==5 and caster.umbrella.units==Umbrella.CAP and caster.umbrella.finish_damage==target_hp,label+" missing Yelan cast")
		if id == "yanchi" and fall < 0 and duel.players[side].hits > strike_ages.size():
			var attacker = duel.players[side]
			check(attacker.move == 5 and attacker.hits == strike_ages.size()+1, label+" skipped spear hit")
			check(victim.health == maxi(0,target_hp - 4*attacker.hits), label+" unexpected spear damage")
			if not strike_ages.is_empty():
				check(attacker.last_hit - strike_ages.back() == 14, label+" wrong spear interval")
			strike_ages.append(attacker.last_hit)
		if victim.health == 0 and ko < 0:
			ko = frame
			if id == "yanchi":check(strike_ages.size()*4==target_hp, label+" wrong lethal spear hit")
		if fall < 0 and victim.state == Duel.Fighter.State.KO:
			fall = frame
			if id == "yanchi":check(strike_ages.size()==8, label+" premature spear fall")
			if duration>0:check(duel.players[side].state != Duel.Fighter.State.ATTACK and fall>ko, label+" interrupted cast")
		if card.is_visible_in_tree():
			if image < 0:
				image = frame
				if id in ["yanchi","shenbaiye"]:
					var cast:AudioStream=arena.ultimate_voice.stream
					check(cast!=null and cast.resource_path.get_file()==id+".wav",label+" card must not reset cast dialogue")
			var state := [duel.tick, duel.ko_slow_clock, victim.state, victim.age, victim.x, victim.y]
			if duel.relay:
				state.append_array([duel.relay.elapsed, duel.relay.remaining, duel.relay.serial, duel.relay.ready])
			if frozen.is_empty():
				frozen = state
			check(state == frozen and duel.ko_slow_clock == 0 and (movie or ko >= 0), label + " KO advanced under card")
			check(arena.finale == card and (not card.poster.visible if movie else card.poster.is_visible_in_tree() and card.poster.texture != null), label + " wrong image")
			check(arena._overlay_ticks == duration - shown and frame == image + shown, label + " interrupted card")
			check(arena.hud.finisher_pending and not arena.result_sound_played and duel.result == "", label + " early result")
			shown += 1
		elif not movie:
			check(not arena.hud.finisher_pending and arena._overlay_ticks == 0, label + " hidden or wrong card")
		if settled < 0 and (duel.result != "" or (duel.relay and duel.relay.serial > serial)):
			settled = frame
		if settled >= 0 and (not duel.relay or duel.relay.ready == 0):
			ready = frame
			break
		if scenario == "survive" and frame == 350:
			break
	check(shown == duration, "%s shown=%d expected=%d" % [label, shown, duration])
	if umbrella:
		check(cast_frame>0 and ko>cast_frame,label+" missing charged lethal contact")
		print("UMBRELLA_CARD ",label," cast=",cast_frame," image=",image," shown=",shown," fall=",fall)
	if scenario == "survive":
		check(ko < 0 and settled < 0 and victim.health == 1, label + " expected 1 HP")
	else:
		check(ko >= 0 and fall >= ko and ready >= settled and settled > fall and fall >= image + duration, label + " missing KO or handoff")
		if duel.relay and duel.relay.serial>serial:
			check(ready-settled==Duel.BoutClock.SOLO_ENTRANCE, label+" one reserve after a lethal card")
		if movie:
			check(image == MOVIES[id], label+" missed spoken cue")
		elif duration > 0:
			check(image == ko, label + " expected first image on lethal contact")
	var timeline := [ko, image, shown, fall, settled, ready]
	if umbrella:timeline.append(cast_frame)
	return timeline
