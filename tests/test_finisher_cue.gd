extends SceneTree
## Drive the real arena without waiting for a mixer callback. The same test
## covers browsers that report a zero playhead and accelerated CI runners.

const Match = preload("res://scripts/combat/match_config.gd")
const Duel = preload("res://scripts/combat/duel.gd")
const Roster = Match.Roster
const Prediction = Duel.KillForecast.Status
const Protocol = preload("res://scripts/net/protocol.gd")
const Teardown = preload("res://tests/support/arena_teardown.gd")
var checks := 0
var failures := 0
var case_name := ""

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		if failures < 15: printerr("FAIL ", case_name, " ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.get_node("VersionClient").checked = true
	root.get_node("NetRoom").block_auto = true
	root.get_node("MatchLog").recording_enabled = false
	var game = root.get_node("GameInput")
	game.solo = false
	game.training = false
	check_forecasts()
	check_first_hit()
	for slot in [6, 4]:
		var damage := 40 if slot == 6 else 32
		await trial(slot, 0, 1, false)
		await trial(slot, 1, damage, false)
		await trial(slot, 1, 1, true)
		await trial(slot, 0, damage, true)
		await trial(slot, 0, damage, false, false, true)
		await exclusions(slot, damage)
	await trial(4, 1, 1, false, true)
	await trial(4, 0, 32, true, true)
	await trial(6, 1, 1, false, true)
	await trial(6, 0, 40, true, true)
	await guard_release(false)
	await guard_release(true)
	print("FINISHER_CUE checks=%d failures=%d" % [checks, failures])
	quit(int(failures > 0))

func check_first_hit() -> void:
	for slot in [0,2,4,5,6]:
		for mode in ["guard","dash","jump","survive","blocked"]:
			case_name = "first hit %s %s" % [Roster.IDS[slot],mode]
			var d := Duel.new()
			var f := Duel.KillForecast.new()
			var a = d.players[0]
			a.select(Roster.KINDS[slot],slot==Roster.SPIRIT_SLOT)
			var cap:int = a.moves[5].damage*a.moves[5].hits
			prepare(d,0,cap+int(mode=="survive"))
			var first := false
			var lethal: bool = mode not in ["survive","blocked"]
			for t in 230:
				var before := d.tick
				var defense := {guard=mode=="blocked" or (first and mode=="guard"),burst=first and mode=="dash",jump=first and mode=="jump",axis=int(first)}
				d.advance([{attack=true,ultimate=true} if t==0 else {},defense])
				if d.tick==before:continue
				f.update(d)
				if not first and not d.impacts.is_empty():
					first=true
					check((f.status==Prediction.GUARANTEED)==lethal,"first contact decision")
					check(f.remaining_hits==a.moves[5].hits-1,"spent first hit")
				if not lethal:check(f.status!=Prediction.GUARANTEED,"no false positive")
				if d.pending_result!="" or a.state!=Duel.Fighter.State.ATTACK:break
			check(first and (d.players[1].health==0)==lethal,"actual outcome")

func check_forecasts() -> void:
	for slot in Roster.COUNT:
		for side in 2:
			case_name = "forecast %s %d" % [Roster.IDS[slot],side]
			var d := Duel.new()
			var f := Duel.KillForecast.new()
			var hero = d.players[side]
			hero.select(Roster.KINDS[slot],slot==Roster.SPIRIT_SLOT)
			if hero.kind==7:
				# Energy alone does not permit Bailu to use Yelan's sword.
				const Rules=Duel.Fighter.Moves.RULES.shenbaiye
				Rules._set_units(hero,Rules.CAP)
				for frame in 100:
					d.advance([{},{}])
					if hero.umbrella.phase==Rules.Phase.YELAN:break
				check(Rules.can_start(hero,5),"night draw available")
			var spec: Dictionary = hero.moves[5]
			var cap: int = spec.damage*spec.get("hits",1)
			prepare(d,side,cap+1)
			var inputs := [{},{}]
			inputs[side]={attack=true,ultimate=true}
			d.advance(inputs)
			f.update(d)
			check(f.max_damage==cap and f.status==Prediction.INSUFFICIENT,"damage limit")
			d.players[1-side].health=cap
			f.update(d)
			check(f.status==Prediction.POSSIBLE and f.side==side,"not a forced hit")
			hero.state=Duel.Fighter.State.STUN
			f.update(d)
			check(f.status==Prediction.IDLE and f.max_damage==0,"interrupted")
	var d := Duel.new()
	d.players[0].select(5)
	prepare(d,0,40)
	d.players[1].state=Duel.Fighter.State.STUN
	d.players[1].lock=70
	d.players[1].energy=49
	d.advance([{attack=true,ultimate=true},{}])
	var f := Duel.KillForecast.new()
	var digest := Protocol.digest(d)
	f.update(d)
	check(f.status==Prediction.GUARANTEED and Protocol.digest(d)==digest,"independent forced simulation")
	d.players[1].energy=50
	var fresh:=Duel.KillForecast.new()
	fresh.update(d)
	check(fresh.status==Prediction.POSSIBLE,"energy makes the same setup escapable")
	d.players[1].energy=49
	d.players[1].lock=1
	f.update(d)
	check(f.status==Prediction.POSSIBLE,"can act before next hit")
	d.players[1].lock=70
	d.players[1].x=600
	f.update(d)
	check(f.status==Prediction.POSSIBLE,"out of reach")

func arena_for(config: Dictionary, slot: int):
	var resources := {}
	for member in config.slots:
		for path in Roster.resources(member): resources[path] = load(path)
	check(root.get_node("GameInput").submit_match(config, resources, false), "ticket")
	var arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	check(arena.films.has(Roster.IDS[slot]), "film loaded")
	return arena

func prepare(d, side: int, hp: int) -> void:
	d.players[0].x = 275
	d.players[1].x = 328
	d.players[side].energy = 100
	d.players[1-side].health = hp

func trial(slot: int, side: int, hp: int, team: bool, online := false, stunned := false) -> void:
	case_name = "%s P%d hp=%d team=%s online=%s stun=%s" % [Roster.IDS[slot], side + 1, hp, team, online, stunned]
	var pair := [[slot,0,2],[1,0,5]] if team else [[slot],[1]]
	if side: pair.reverse()
	var config := Match.create(3 if team else 1, pair, 0, 1)
	var a = arena_for(config, slot)
	var d = a.duel
	var reference := Duel.new()
	check(Match.apply(reference,config), "reference")
	reference.river_enabled = d.river_enabled
	prepare(d, side, hp)
	prepare(reference, side, hp)
	if stunned:
		for match_state in [d, reference]:
			match_state.players[1-side].state = Duel.Fighter.State.STUN
			match_state.players[1-side].lock = 60
			match_state.players[1-side].energy = 49
	var start := -1
	var cue := -1
	var ko := -1
	var shown := 0
	var announced := false
	var seat_ready := false
	var image := -1
	var reference_ok := true
	var expected := 0
	var duration := Duel.FINISHER_TICKS if slot == 6 else Duel.RIVER_TICKS
	var snapshot:=[]
	for frame in 800:
		var inputs := [{}, {}]
		if frame == 0: inputs[side] = {attack=true, ultimate=true}
		if online and d.result != "":
			var room = root.get_node("NetRoom")
			var previous = room.phase
			room.phase = room.OVER
			a._physics_process(1.0 / 60)
			room.phase = previous
		else:
			a._advance_match(inputs)
			reference.advance(inputs)
		if reference_ok and Protocol.digest(d) != Protocol.digest(reference):
			reference_ok = false
			check(false, "arena changed committed frame %d" % frame)
		if frame == 0:
			check(a.kill_forecast.status==(Prediction.GUARANTEED if stunned else Prediction.POSSIBLE),"cast forecast")
			check(d.ultimate_event == 1 and a.ultimate_voice.playing, "spoken cast")
			expected = ceili(a.ultimate_voice._cut_time * 60.0)
			check(expected >= (99 if slot == 6 else 104), "last syllable")
			a._open_menu("main")
			a._physics_process(1.0/60)
			check(a.ultimate_voice.stream_paused and a.ultimate_voice._cut_age == 0, "pause before film")
			a._close_menu()
			a.ultimate_voice.stop()
		if a._pending_film != null and cue < 0: cue = frame
		if d.players[1-side].health == 0 and ko < 0:
			ko = frame
			check(a.kill_forecast.status==Prediction.LETHAL_HIT,"actual hit")
		if cue>=0 and ko<0:
			check(a.kill_forecast.status==Prediction.GUARANTEED,"locked sequence")
		if a.finale.visible and image<0: image=frame
		if cue>=0 and start<0 and a._overlay_ticks==0:
			check(not a.finale.visible and not a.finale.sound.playing,"arena remains visible during cast")
		if a.finale.visible: check(not a.finale.poster.visible,"no static poster")
		if cue >= 0 and start < 0:
			check(a.hud.finisher_pending and not a.result_sound_played, "hide KO until the cut")
		if a._overlay_ticks > 0:
			var state:=[d.tick,d.ko_slow_clock,d.players[1-side].state,d.players[1-side].age,d.players[1-side].y,d.players[1-side].health]
			if team:state.append_array([d.relay.remaining,d.relay.elapsed,d.relay.serial,d.relay.ready])
			if snapshot.is_empty():snapshot=state
			check(snapshot==state and d.ko_slow_clock==0 and d.result=="","film freezes pose, clock and relay")
			shown += 1
			if start < 0:
				start = frame
				check(start == maxi(cue, expected), "first frame after spoken line")
				check(a.finale.river == (slot == 4), "original speaker")
				a._open_menu("main")
				a._physics_process(1.0/60)
				check(a.finale.held and a.finale.sound.stream_paused and a._overlay_ticks == duration, "pause inside film")
				a._close_menu()
			check(a.finale.visible and a._overlay_ticks == duration + start - frame, "one uninterrupted clip")
			check(a.hud.finisher_pending and not a.result_sound_played, "hidden finish")
			if team: check(d.relay.serial==0 and d.relay.ready==0,"no relay before film ends")
			if a.finale.modulate.a > 0:
				for voice in a.hit_voices + a.action_voices + a.step_voices:
					check(not voice.playing, "late hit competing with dialogue")
		if team and d.relay.serial > 0 and d.relay.ready <= 6:
			check(not a.hud.finisher_pending and (not a.finale.visible or a.finale.modulate.a == 0), "clear before next input")
			if d.relay.ready == 0: seat_ready = true
		if not team and a.result_sound_played:
			check(start >= 0 and frame >= start + duration and not a.hud.finisher_pending, "announcement after film")
			announced = true
			break
		if seat_ready and shown == duration and not a.finale.visible: break
	check(cue >= 0 and ko >= 0 and start >= 0 and shown == duration, "one complete film")
	if stunned: check(cue == 0 and start == expected, "confirmed at cast still waits for the new voice")
	check(image==start and image>=0,"first visible frame starts playback")
	check(ko < start if hp == 1 else cue < ko, "first-hit KO or guaranteed combo")
	check(seat_ready if team else announced, "handoff or result")
	print("CUE ", case_name, " reserved=", cue, " KO=", ko, " image=", image, " shown=", start, " duration=", shown)
	await Teardown.release(a,a)

func guard_release(online: bool) -> void:
	# Three, four and five guarded swords share identical cast timing.
	# Four is the boundary case where the final hit decides the outcome.
	var a = arena_for(Match.create(1, [[6], [1]], 0, 1), 6)
	for blocks in [3, 4, 5]:
		case_name = "guard %d strikes online=%s" % [blocks, online]
		if blocks > 3: a._restart()
		var d = a.duel
		prepare(d, 0, 8)
		var last_word := 0
		var lethal := -1
		var image := -1
		for frame in 140:
			var guard: bool = d.players[0].hits < blocks
			a._advance_match([{attack=true, ultimate=true} if frame == 0 else {}, {guard=guard}])
			if frame == 0:
				last_word = ceili(a.ultimate_voice._cut_time * 60.0)
				a.ultimate_voice.stop()
			if d.players[1].health == 0 and lethal < 0: lethal = frame
			if a.finale.visible and image < 0: image = frame
			if lethal < 0 and d.players[0].hits>0:
				check(a.kill_forecast.status not in [Prediction.GUARANTEED,Prediction.LETHAL_HIT],"no false guard prediction")
			check(a.hud.finisher_pending == (lethal >= 0), "guarded hits do not predict a finish")
			check(not a.result_sound_played, "no early announcement")
		if blocks < 5:
			check(lethal >= 0 and image == maxi(lethal,last_word), "clip follows hit and voice")
			check((lethal > last_word) == (blocks == 4), "test covers both orders")
		else:
			check(image < 0 and lethal < 0 and d.players[1].health > 0, "survives five blocks")
	await Teardown.release(a,a)

func exclusions(slot: int, damage: int) -> void:
	case_name = "restart and non-lethal " + Roster.IDS[slot]
	var a = arena_for(Match.create(1,[[slot],[1]],0,1),slot)
	for attempt in ["queued","playing","survival","guard","guard_chip","normal"]:
		if attempt != "queued": a._restart()
		check(a.kill_forecast.status==Prediction.IDLE,"reset forecast")
		check(not a.hud.finisher_pending and not a.finale.visible and not a.result_sound_played, "clean restart")
		prepare(a.duel,0,damage + 1 if attempt in ["survival","guard"] else 1)
		var showed:=false
		for frame in 540:
			var opening := {attack=true,ultimate=attempt != "normal"} if frame == 0 else {}
			a._advance_match([opening, {guard=attempt.begins_with("guard")}])
			if a.finale.visible:showed=true
			if frame == 0: a.ultimate_voice.stop()
			if attempt == "queued" and a._pending_film != null: break
			if attempt == "playing" and a._overlay_ticks>0: break
			if attempt in ["survival","guard","normal"]:
				check(not a.hud.finisher_pending and not a.finale.visible, "ordinary fight")
		if attempt == "queued": check(a._pending_film != null, "queued before restart")
		if attempt == "playing": check(a.finale.visible, "visible before restart")
		if attempt == "guard_chip":check(showed and a.duel.result=="P1 WINS","blocked lethal goes to film and settlement")
		if attempt == "guard":check(a.duel.players[1].health>0,"ordinary block survives")
		if attempt == "normal": check(a.result_sound_played, "normal KO still announced")
	await Teardown.release(a,a)
