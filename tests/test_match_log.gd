extends SceneTree

const Teardown = preload("res://tests/support/arena_teardown.gd")

const MatchLogScript = preload("res://scripts/autoload/match_log.gd")

var checks := 0
var failures := 0
var _paths: Array[String] = []
var _directories: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL ", label)


func _run() -> void:
	_test_append_reader_and_repair()
	_test_two_windows()
	await _test_arena_hook()
	_cleanup()
	print("MATCH_LOG_TESTS checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_append_reader_and_repair() -> void:
	var path := _temp_path("store")
	var store = MatchLogScript.new()
	store.history_path = path
	store.reload()
	var first: Dictionary = store.record_match(_payload(
		"solo", 1765869720, 420,
		"local_p1", "human", "xuanling", "win", 100, 6, 2, 1,
		"cpu", "cpu", "boxer", "loss", 24, 1, 0, 0
	))
	var second: Dictionary = store.record_match(_payload(
		"local", 1765869780, 535,
		"local_p1", "human", "zj", "loss", 30, 3, 1, 0,
		"local_p2", "human", "xuanling", "win", 100, 5, 2, 1
	))
	var third: Dictionary = store.record_match(_payload(
		"online_direct", 1765869840, 604,
		"local_p1", "human", "xuanling", "win", 100, 7, 3, 2,
		"remote", "remote", "boxer", "loss", 36, 2, 1, 0
	))
	_check(not first.is_empty() and int(first["id"]) == 1, "first match receives id 1")
	_check(not second.is_empty() and int(second["id"]) == 2, "second match receives id 2")
	_check(not third.is_empty() and int(third["id"]) == 3, "third match receives id 3")
	_check(store.get_records().size() == 3, "three completed matches are stored")

	var players: Array[Dictionary] = store.list_players()
	_check(not players.is_empty() and String(players[0]["id"]) == "local_p1", "local player is listed first")
	var local_player := false
	for player: Dictionary in players:
		if String(player["id"]) == "local_p1":
			local_player = bool(player["local_human"])
	_check(local_player, "local P1 is identified as a local human")

	var all: Dictionary = store.summarize_player("local_p1")
	_check(int(all["matches"]) == 3, "reader counts all local P1 matches")
	_check(int(all["wins"]) == 2 and int(all["losses"]) == 1, "reader aggregates wins and losses")
	_check(int(all["damage_total"]) == 230, "reader totals actual damage")
	_check(absf(float(all["damage_average"]) - 76.6666667) < 0.001, "reader averages damage")
	_check(int(all["perfect_blocks"]) == 3, "reader totals perfect guards")
	var characters: Dictionary = all["characters"]
	_check(int(characters["xuanling"]["matches"]) == 2 and int(characters["xuanling"]["wins"]) == 2,
		"reader groups character performance")
	_check(int(characters["zj"]["matches"]) == 1 and int(characters["zj"]["wins"]) == 0,
		"reader keeps losses by character")
	var solo: Dictionary = store.summarize_player("local_p1", "solo")
	_check(int(solo["matches"]) == 1 and int(solo["wins"]) == 1, "mode filter restricts summary")

	var invalid: Dictionary = store.record_match({
		"mode": "solo",
		"participants": [{"side": 0, "player_id": "local_p1", "character_id": "xuanling"}],
	})
	_check(invalid.is_empty() and store.get_records().size() == 3, "invalid record is rejected")

	var reloaded = MatchLogScript.new()
	reloaded.history_path = path
	reloaded.reload()
	var saved: Array[Dictionary] = reloaded.get_records()
	_check(saved.size() == 3 and int(saved[2]["id"]) == 3, "append-only file survives reload")
	_check(saved[0]["participants"][0]["damage_dealt"] is int, "JSON numbers normalize back to integers")
	_check(String(saved[2]["participants"][0]["character_name"]) == "玄铃", "Unicode player data round-trips")

	var writer := FileAccess.open(path, FileAccess.READ_WRITE)
	writer.seek_end()
	writer.store_string("{\"version\":1,\"participants\":[")
	writer.close()
	reloaded.reload()
	_check(reloaded.corrupt_lines == 1 and reloaded.get_records().size() == 3,
		"partial trailing write is isolated from valid history")
	var fourth: Dictionary = reloaded.record_match(_payload(
		"adventure", 1765869900, 300,
		"local_p1", "human", "naruto", "win", 100, 4, 2, 0,
		"cpu", "cpu", "yanqiu", "loss", 20, 1, 0, 0
	))
	_check(not fourth.is_empty() and int(fourth["id"]) == 4, "next append repairs a damaged tail")
	_check(FileAccess.file_exists(path + ".bak"), "repair preserves the previous log as backup")
	reloaded.reload()
	_check(reloaded.corrupt_lines == 0 and reloaded.get_records().size() == 4, "repaired log reloads cleanly")
	store.free()
	reloaded.free()


func _test_two_windows() -> void:
	# The two peers in a local loopback game share user:// and load the history
	# before either has finished the first match.
	var path := _temp_path("windows")
	var directory := "user://match_log_shared_%d" % Time.get_ticks_usec()
	_directories.append(directory)
	var windows := [MatchLogScript.new(), MatchLogScript.new()]
	for store in windows:
		store.history_path = path
		store.frame_directory = directory
		store.reload()
	for i in 4:
		var store = windows[i % 2]
		var writer = store.create_frame_recorder({"window": i})
		_check(writer.is_open() and writer.write_frame({"frame": 1}) and writer.finish(), "two clients finish distinct files")
		var entry: Dictionary = store.record_match(_payload(
			"online_room", 1765869900, 1,
			"local_p1", "human", "xuanling", "win", 100, 6, 2, 1,
			"remote", "remote", "boxer", "loss", 24, 1, 0, 0
		), writer.path, 1)
		_check(int(entry.get("id", 0)) == i + 1, "second window respects IDs already on disk")
	for store in windows:
		var records = store.get_records()
		_check(records.size() == 4, "F9 in either window sees both players' records")
		store.reload()
		records = store.get_records()
		_check(records.size() == 4 and store.corrupt_lines == 0, "all four rows round-trip")
		for i in records.size():
			var frames = store.read_frames(records[i])
			_check(frames.size() == 2 and int(frames[0].get("window", -1)) == i, "a later save never replaces the earlier frame archive")
		store.free()


func _test_arena_hook() -> void:
	var path := _temp_path("arena")
	var global_log = root.get_node("MatchLog")
	global_log.history_path = path
	var frames_dir := "user://match_frames_test_%d" % Time.get_ticks_usec()
	_directories.append(frames_dir)
	global_log.frame_directory = frames_dir
	global_log.recording_enabled = true
	global_log.reload()
	var prefs = root.get_node("GameInput")
	var original_solo := bool(prefs.solo)
	var original_roster: Array = prefs.roster.duplicate(true)
	var original_spirit: Array = prefs.xuanling.duplicate(true)
	var original_level := int(prefs.ai_level)
	var original_map := int(prefs.map_id)
	prefs.solo = true
	prefs.roster = [0, 1]
	prefs.xuanling = [true, false]
	prefs.ai_level = 3
	prefs.map_id = 2
	var arena = (load("res://scenes/arena.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	await process_frame
	_check(bool(arena.match_capture_active), "arena opens a match capture on configure")
	arena.players[1].health = 1
	arena.players[0].x = 250
	arena.players[1].x = 290
	var key_event := InputEventKey.new()
	key_event.physical_keycode = KEY_A
	key_event.keycode = KEY_A
	key_event.pressed = true
	arena._input(key_event)
	for _frame in 600:
		var ai_input: Dictionary = arena.combat_ai.think(arena.duel)
		arena._advance_match([{"attack": true}, ai_input])
		if arena.duel.result != "":
			break
	_check(arena.duel.result == "P1 WINS", "arena reaches a recorded solo result")
	var records: Array[Dictionary] = global_log.get_records()
	_check(records.size() == 1, "completed arena match is appended once")
	if records.size() == 1:
		var record: Dictionary = records[0]
		_check(String(record["mode"]) == "solo", "arena records solo mode")
		_check(String(record["map_name"]) == "残像回廊", "arena records selected map")
		_check(int(record["duration_frames"]) == int(arena.duel.tick), "arena stores logical duration")
		var first: Dictionary = record["participants"][0]
		var second: Dictionary = record["participants"][1]
		_check(String(first["player_id"]) == "local_p1" and String(first["outcome"]) == "win",
			"arena records local winner")
		_check(String(first["character_id"]) == "xuanling" and String(second["character_id"]) == "boxer",
			"arena records both selected characters")
		_check(String(second["player_id"]) == "cpu" and int(second["ai_level"]) == 3,
			"arena records CPU identity and difficulty")
		_check(int(first["damage_dealt"]) == 1 and int(first["health_remaining"]) == 100,
			"arena tracks actual damage and remaining health")
		_check(int(second["health_remaining"]) == 0 and String(second["outcome"]) == "loss",
			"arena records losing side")
		_check(int(record["frame_count"]) == int(record["duration_frames"]) and int(record["frame_count"]) > 0,
			"arena stores one detail frame for every logical duel frame")
		var frames: Array[Dictionary] = global_log.read_frames(record)
		_check(frames.size() == int(record["frame_count"]) + 1, "frame reader returns header plus every frame")
		if frames.size() > 1:
			var header: Dictionary = frames[0]
			var first_frame: Dictionary = frames[1]
			_check(String(header["type"]) == "header" and int(header["physics_fps"]) == 60,
				"frame file begins with a versioned 60 Hz header")
			_check(int(first_frame["frame"]) == 1, "detail frames start at logical tick 1")
			_check(first_frame["inputs"].has("p1") and first_frame["inputs"].has("p2"),
				"every frame stores both sides' normalized inputs")
			_check(first_frame["players"].size() == 2 and first_frame["players"][0]["state"] is String,
				"every frame stores both fighter states")
			_check(bool(first_frame["inputs"]["p1"]["attack"]),
				"normalized human action is stored for the frame")
			var key_recorded: bool = first_frame["raw_input_events"].size() >= 1 \
				and String(first_frame["raw_input_events"][0].get("physical", "")) == "A"
			_check(key_recorded, "human keyboard event is stored with the advance")
			var saw_ai_reaction := false
			var saw_impact := false
			for detail: Dictionary in frames.slice(1):
				var ai: Dictionary = detail.get("ai", {})
				if ai.has("reaction") and not (ai["reaction"] as Dictionary).is_empty():
					saw_ai_reaction = true
				if not (detail.get("impacts", []) as Array).is_empty():
					saw_impact = true
			_check(saw_ai_reaction, "AI decision phase and reaction trace are stored per frame")
			_check(saw_impact, "contact events are stored on the frame where they occur")
	arena._advance_match([{}, {}])
	_check(global_log.get_records().size() == 1, "same result is not stored twice")
	await Teardown.release(arena, arena)
	prefs.solo = original_solo
	prefs.roster = original_roster
	prefs.xuanling = original_spirit
	prefs.ai_level = original_level
	prefs.map_id = original_map


func _payload(mode: String, timestamp: int, frames: int,
		p1_id: String, p1_control: String, p1_character: String, p1_outcome: String,
		p1_damage: int, p1_hits: int, p1_blocks: int, p1_perfect: int,
		p2_id: String, p2_control: String, p2_character: String, p2_outcome: String,
		p2_damage: int, p2_hits: int, p2_blocks: int, p2_perfect: int) -> Dictionary:
	return {
		"timestamp_unix": timestamp,
		"started_unix": timestamp - 8,
		"mode": mode,
		"map_id": 0,
		"map_name": "霓虹天台",
		"duration_frames": frames,
		"duration_seconds": float(frames) / 60.0,
		"result": "DRAW" if p1_outcome == "draw" else ("P1 WINS" if p1_outcome == "win" else "P2 WINS"),
		"winner_side": -1 if p1_outcome == "draw" else (0 if p1_outcome == "win" else 1),
		"participants": [
			_participant(0, p1_id, p1_control, p1_character, p1_outcome, p1_damage, p1_hits, p1_blocks, p1_perfect),
			_participant(1, p2_id, p2_control, p2_character, p2_outcome, p2_damage, p2_hits, p2_blocks, p2_perfect),
		],
	}


func _participant(side: int, player_id: String, control: String, character_id: String,
		outcome: String, damage: int, hits: int, blocks: int, perfect: int) -> Dictionary:
	return {
		"side": side,
		"player_id": player_id,
		"player_label": "本地玩家" if player_id.begins_with("local_") else player_id,
		"control": control,
		"character_id": character_id,
		"character_name": String(MatchLogScript.CHARACTER_NAMES.get(character_id, character_id)),
		"outcome": outcome,
		"damage_dealt": damage,
		"hits": hits,
		"blocks": blocks,
		"perfect_blocks": perfect,
		"health_remaining": 100 - damage,
	}


func _temp_path(label: String) -> String:
	var path := "user://match_log_test_%s_%d.jsonl" % [label, Time.get_ticks_usec()]
	_paths.append(path)
	return path


func _cleanup() -> void:
	for path: String in _paths:
		for suffix: String in ["", ".bak", ".tmp"]:
			var absolute := ProjectSettings.globalize_path(path + suffix)
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(absolute)
	for directory: String in _directories:
		var absolute_dir := ProjectSettings.globalize_path(directory)
		if DirAccess.dir_exists_absolute(absolute_dir):
			for file_name: String in DirAccess.get_files_at(absolute_dir):
				DirAccess.remove_absolute(absolute_dir.path_join(file_name))
			DirAccess.remove_absolute(absolute_dir)
