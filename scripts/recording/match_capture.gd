extends RefCounted
## One recording session per arena. No scene reference or ownership of gameplay.
const Duel = preload("res://scripts/combat/duel.gd")
const Roster = preload("res://scripts/characters/roster.gd")
const FIGHTER_STATE_NAMES := ["FREE", "DASH", "GUARD", "ATTACK", "STUN", "BLOCK", "KO", "DOWN", "RISE"]

var duel: Duel
var players: Array
var combat_ai
var _mode: String
var match_capture_active := false
var match_recorded := false
var match_capture_started_unix := 0
var match_capture_start_health := [100, 100]
var match_capture_stats: Array = []
var match_frame_recorder = null
var match_raw_input_events: Array = []


func begin(simulation: Duel, controller, mode_name: String) -> void:
	abort()
	duel = simulation
	players = duel.players
	combat_ai = controller
	_mode = mode_name
	if not MatchLog.recording_enabled:
		match_capture_active = false
		match_recorded = true
		return
	match_recorded = false
	match_capture_active = true
	match_capture_started_unix = int(Time.get_unix_time_from_system())
	match_capture_start_health = [int(players[0].health), int(players[1].health)]
	match_capture_stats = [
		{"damage_dealt": 0, "hits": 0, "blocks": 0, "perfect_blocks": 0},
		{"damage_dealt": 0, "hits": 0, "blocks": 0, "perfect_blocks": 0},
	]
	if combat_ai != null and "collect_telemetry" in combat_ai:
		combat_ai.collect_telemetry = true

	var mode := _mode
	var header := {
		"created_unix": match_capture_started_unix,
		"physics_fps": Engine.physics_ticks_per_second,
		"mode": mode,
		"map_id": clampi(GameInput.map_id, 0, GameInput.MAP_NAMES.size() - 1),
		"players": [
			{
				"side": 0,
				"player_id": _recording_player_id(0, mode),
				"character_id": character_id(players[0]),
				"kind": int(players[0].kind),
				"spirit": bool(players[0].spirit),
			},
			{
				"side": 1,
				"player_id": _recording_player_id(1, mode),
				"character_id": character_id(players[1]),
				"kind": int(players[1].kind),
				"spirit": bool(players[1].spirit),
			},
		],
	}
	match_frame_recorder = MatchLog.create_frame_recorder(header)


func raw_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		match_raw_input_events.append({
			"device": "keyboard",
			"physical": OS.get_keycode_string(key.physical_keycode),
			"key": OS.get_keycode_string(key.keycode),
			"pressed": key.pressed,
			"echo": key.echo,
		})
	elif event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		match_raw_input_events.append({
			"device": "gamepad_button",
			"button": int(button.button_index),
			"pressed": button.pressed,
			"pressure": snappedf(button.pressure, 0.01),
		})
	elif event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		match_raw_input_events.append({
			"device": "gamepad_axis",
			"axis": int(motion.axis),
			"value": snappedf(motion.axis_value, 0.01),
		})


func _canonical_input(value: Variant) -> Dictionary:
	var input: Dictionary = value as Dictionary if typeof(value) == TYPE_DICTIONARY else {}
	return {
		"axis": int(input.get("axis", 0)),
		"jump": bool(input.get("jump", false)),
		"drop": bool(input.get("drop", false)),
		"burst": bool(input.get("burst", false)),
		"attack": bool(input.get("attack", false)),
		"guard": bool(input.get("guard", false)),
		"skill": bool(input.get("skill", false)),
		"ranged": bool(input.get("ranged", false)),
		"ultimate": bool(input.get("ultimate", false)),
	}


func _fighter_frame_record(fighter: Duel.Fighter) -> Dictionary:
	var state_index := clampi(int(fighter.state), 0, FIGHTER_STATE_NAMES.size() - 1)
	return {
		"x": int(fighter.x),
		"y": int(fighter.y),
		"vy": int(fighter.vy),
		"grounded": bool(fighter.grounded),
		"state": FIGHTER_STATE_NAMES[state_index],
		"state_id": int(fighter.state),
		"move": int(fighter.move),
		"age": int(fighter.age),
		"lock": int(fighter.lock),
		"health": int(fighter.health),
		"energy": int(fighter.energy),
		"command": int(fighter.command),
		"ttl": int(fighter.ttl),
		"cooldown": int(fighter.cooldown),
		"rush_cooldown": int(fighter.rush_cooldown),
		"dash": int(fighter.dash),
		"face": int(fighter.face),
		"guard_window": int(fighter.guard_window),
		"sword_intent": int(fighter.sword_intent),
		"intent_ttl": int(fighter.intent_ttl),
		"cast_intent": int(fighter.cast_intent),
		"confirmed": bool(fighter.confirmed),
		"contact": bool(fighter.contact),
		"fallen": bool(fighter.fallen),
		"hits": int(fighter.hits),
	}


func _impact_frame_record(event: Dictionary) -> Dictionary:
	var spec: Dictionary = event.get("spec", {})
	var point: Variant = event.get("pos", Vector2i.ZERO)
	return {
		"source": int(event.get("source", -1)),
		"target": 1 - int(event.get("source", -1)),
		"move": int(event.get("move", 0)),
		"blocked": bool(event.get("blocked", false)),
		"perfect": bool(event.get("perfect", false)),
		"continued": bool(event.get("continued", false)),
		"spirit": bool(event.get("spirit", false)),
		"echo": bool(event.get("echo", false)),
		"nominal_damage": int(spec.get("damage", 0)),
		"nominal_stun": int(spec.get("stun", 0)),
		"nominal_push": int(spec.get("push", 0)),
		"pos_x": int(point.x) if point is Vector2i else 0,
		"pos_y": int(point.y) if point is Vector2i else 0,
	}


func _json_safe(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var output: Dictionary = {}
			for key: Variant in value as Dictionary:
				output[str(key)] = _json_safe((value as Dictionary)[key])
			return output
		TYPE_ARRAY:
			var output: Array = []
			for item: Variant in value as Array:
				output.append(_json_safe(item))
			return output
		TYPE_STRING_NAME:
			return String(value)
		TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_COLOR:
			return str(value)
		TYPE_FLOAT:
			var number := float(value)
			return number if is_finite(number) else str(number)
		_:
			return value


func _ai_frame_record() -> Dictionary:
	if combat_ai == null or not ("last_reaction" in combat_ai):
		return {}
	return {
		"side": 1,
		"reaction": _json_safe(combat_ai.last_reaction),
		"last_action": String(combat_ai._last_action),
		"queue_size": combat_ai._queue.size(),
		"next_decision_tick": int(combat_ai._next_decision_tick),
		"intent_until": int(combat_ai._intent_until),
		"perfect_guard_attempt": bool(combat_ai._pg_attempt),
		"decision_counts": _json_safe(combat_ai.decision_counts),
		"trace_counts": _json_safe(combat_ai.trace_counts),
	}


func record_tick(inputs: Array, health_before: Array) -> void:
	_capture_match_tick(health_before)
	if match_frame_recorder == null or not match_frame_recorder.is_open():
		return
	var impacts: Array = []
	for event: Variant in duel.impacts:
		if typeof(event) == TYPE_DICTIONARY:
			impacts.append(_impact_frame_record(event as Dictionary))
	var cinematic_phase := ""
	var cinematic_player := -1
	if not duel.cinematic.is_empty():
		cinematic_phase = String(duel.cinematic.get("phase", ""))
		cinematic_player = int(duel.cinematic.get("player", -1))
	var frame := {
		"type": "frame",
		"frame": int(duel.tick),
		"inputs": {
			"p1": _canonical_input(inputs[0] if inputs.size() > 0 else {}),
			"p2": _canonical_input(inputs[1] if inputs.size() > 1 else {}),
		},
		"raw_input_events": match_raw_input_events.duplicate(true),
		"players": [
			_fighter_frame_record(players[0]),
			_fighter_frame_record(players[1]),
		],
		"damage_taken": [
			maxi(0, int(health_before[0]) - int(players[0].health)),
			maxi(0, int(health_before[1]) - int(players[1].health)),
		],
		"impacts": impacts,
		"duel": {
			"tick": int(duel.tick),
			"freeze": int(duel.freeze),
			"pending_result": String(duel.pending_result),
			"result": String(duel.result),
			"cinematic_phase": cinematic_phase,
			"cinematic_player": cinematic_player,
		},
		"ai": _ai_frame_record(),
	}
	if not match_frame_recorder.write_frame(frame):
		push_warning("MATCH_LOG 逐帧写入失败：" + String(match_frame_recorder.last_error))
	match_raw_input_events.clear()


func _capture_match_tick(health_before: Array) -> void:
	for side in 2:
		var damage := maxi(0, int(health_before[1 - side]) - int(players[1 - side].health))
		var own: Dictionary = match_capture_stats[side]
		own["damage_dealt"] = int(own["damage_dealt"]) + damage
	for event_value: Variant in duel.impacts:
		if typeof(event_value) != TYPE_DICTIONARY:
			continue
		var event: Dictionary = event_value as Dictionary
		if bool(event.get("echo", false)):
			continue
		var source := int(event.get("source", -1))
		if source not in [0, 1]:
			continue
		if bool(event.get("blocked", false)):
			var defender: Dictionary = match_capture_stats[1 - source]
			defender["blocks"] = int(defender["blocks"]) + 1
			if bool(event.get("perfect", false)):
				defender["perfect_blocks"] = int(defender["perfect_blocks"]) + 1
		else:
			var attacker: Dictionary = match_capture_stats[source]
			attacker["hits"] = int(attacker["hits"]) + 1


func _recording_player_id(side: int, mode: String) -> String:
	if mode == "online_room" and side == 1 and NetRoom.cpu_battle():
		return "cpu"
	if mode in ["online_direct", "online_room"]:
		var local_seat := NetDuel.seat if mode == "online_direct" else NetRoom.seat
		return "local_p1" if side == local_seat else "remote"
	if mode == "local":
		return "local_p2" if side == 1 else "local_p1"
	if mode == "tutorial":
		return "tutorial" if side == 1 else "local_p1"
	return "cpu" if side == 1 else "local_p1"


static func character_id(fighter: Duel.Fighter) -> String:
	return Roster.character_id(fighter.kind, fighter.spirit)


func _participant_record(side: int, mode: String, winner_side: int) -> Dictionary:
	var fighter: Duel.Fighter = players[side]
	var player_id := "local_p1"
	var player_label := "本地玩家"
	var control := "human"
	player_id = _recording_player_id(side, mode)
	if player_id == "remote":
		player_label = "联网对手"
		control = "remote"
	elif player_id == "local_p2":
		player_label = "本地玩家 P2"
	elif player_id == "tutorial":
		player_label = "教程对手"
		control = "tutorial"
	elif player_id == "cpu":
		player_label = "电脑"
		control = "cpu"
	var character_id := Roster.character_id(fighter.kind, fighter.spirit)
	var combat: Dictionary = match_capture_stats[side]
	var outcome := "draw"
	if winner_side >= 0:
		outcome = "win" if winner_side == side else "loss"
	return {
		"side": side,
		"player_id": player_id,
		"player_label": player_label,
		"control": control,
		"character_id": character_id,
		"character_name": String(MatchLog.CHARACTER_NAMES.get(character_id, character_id)),
		"kind": int(fighter.kind),
		"spirit": bool(fighter.spirit),
		"ai_level": int(NetRoom.ai_level if mode == "online_room" else GameInput.ai_level) if control == "cpu" else -1,
		"outcome": outcome,
		"health_start": int(match_capture_start_health[side]),
		"health_remaining": int(fighter.health),
		"energy_remaining": int(fighter.energy),
		"damage_dealt": int(combat["damage_dealt"]),
		"damage_taken": int(match_capture_stats[1 - side]["damage_dealt"]),
		"hits": int(combat["hits"]),
		"blocks": int(combat["blocks"]),
		"perfect_blocks": int(combat["perfect_blocks"]),
	}


func finish() -> void:
	if not match_capture_active or match_recorded:
		return
	match_recorded = true
	var frame_temp_path := ""
	var frame_count := 0
	if match_frame_recorder != null:
		frame_temp_path = String(match_frame_recorder.path)
		frame_count = int(match_frame_recorder.frame_count)
		if not match_frame_recorder.finish():
			push_warning("MATCH_LOG 逐帧文件收尾失败：" + String(match_frame_recorder.last_error))
			frame_temp_path = ""
		match_frame_recorder = null

	var mode := _mode
	var winner_side := -1
	if duel.result == "P1 WINS":
		winner_side = 0
	elif duel.result == "P2 WINS":
		winner_side = 1
	var map_id := clampi(GameInput.map_id, 0, GameInput.MAP_NAMES.size() - 1)
	var finished_at := maxi(match_capture_started_unix, int(Time.get_unix_time_from_system()))
	var payload := {
		"timestamp_unix": finished_at,
		"started_unix": match_capture_started_unix,
		"mode": mode,
		"map_id": map_id,
		"map_name": GameInput.map_name(map_id),
		"duration_frames": int(duel.tick),
		"duration_seconds": float(duel.tick) / 60.0,
		"result": String(duel.result),
		"winner_side": winner_side,
		"participants": [
			_participant_record(0, mode, winner_side),
			_participant_record(1, mode, winner_side),
		],
	}
	if duel.relay:
		payload["relay"]={"teams":duel.relay.teams,"stats":duel.relay.rows,"elapsed":duel.relay.elapsed}
	if MatchLog.record_match(payload, frame_temp_path, frame_count).is_empty():
		push_warning("MATCH_LOG 对局已结束，但未能保存：" + MatchLog.last_error)


func abort() -> void:
	match_capture_active = false
	match_raw_input_events.clear()
	players = []
	duel = null
	combat_ai = null
	if match_frame_recorder != null:
		match_frame_recorder.abort()
		match_frame_recorder = null
