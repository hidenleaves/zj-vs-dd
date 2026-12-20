extends Node
## Local, append-only match history. One versioned JSON object per completed game.

const Writer = preload("res://scripts/recording/history_writer.gd")
const FrameRecorder = preload("res://scripts/autoload/match_frame_recorder.gd")
const SCHEMA_VERSION := 1
const DEFAULT_PATH := "user://match_history.jsonl"
const DEFAULT_FRAME_DIR := "user://match_frames"
const MODE_LABELS := {
	"solo": "单人对战",
	"challenge": "六境连战",
	"local": "本地双人",
	"online_direct": "直连对战",
	"online_room": "房间服对战",
	"adventure": "冒险模式",
	"tutorial": "新手教程",
}
const Roster = preload("res://scripts/characters/roster.gd")
const CHARACTER_NAMES := Roster.CHARACTER_NAMES

var history_path := DEFAULT_PATH
var frame_directory := DEFAULT_FRAME_DIR
var recording_enabled := DisplayServer.get_name() != "headless"
var last_error := ""
var corrupt_lines := 0
var _records: Array[Dictionary] = []
var _next_id := 1
var _loaded := false
var _tail_needs_repair := false
var _loaded_path := ""
var _known_bytes := 0


func _ready() -> void:
	reload()


func reload() -> void:
	_records.clear()
	_next_id = 1
	corrupt_lines = 0
	last_error = ""
	_tail_needs_repair = false
	_loaded = true
	_loaded_path = history_path
	_known_bytes = 0
	if not FileAccess.file_exists(history_path):
		return
	var file := FileAccess.open(history_path, FileAccess.READ)
	if file == null:
		last_error = "无法读取战绩文件"
		_known_bytes = -1
		return
	_known_bytes = file.get_length()
	var text := file.get_as_text()
	file.close()
	for raw_line: String in text.split("\n"):
		var line := raw_line.strip_edges()
		if line.is_empty():
			continue
		var parser := JSON.new()
		if parser.parse(line) != OK or typeof(parser.data) != TYPE_DICTIONARY:
			corrupt_lines += 1
			continue
		var record: Dictionary = parser.data as Dictionary
		if int(record.get("version", 0)) != SCHEMA_VERSION or int(record.get("id", 0)) < 1 or not _valid_record(record):
			corrupt_lines += 1
			continue
		_normalize_record(record)
		_records.append(record)
		_next_id = maxi(_next_id, int(record["id"]) + 1)
	_tail_needs_repair = corrupt_lines > 0


func create_frame_recorder(header: Dictionary = {}) -> RefCounted:
	_ensure_loaded()
	var token := "%d_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec(), randi()]
	var temporary := frame_directory.path_join("pending_%s.jsonl.gz" % token)
	var recorder = FrameRecorder.new(temporary, header)
	if not recorder.is_open():
		_fail(String(recorder.last_error) if not String(recorder.last_error).is_empty() else "无法创建逐帧记录")
	return recorder


func record_match(payload: Dictionary, frame_temp_path: String = "", frame_count: int = 0) -> Dictionary:
	if not _valid_record(payload):
		last_error = "对局数据不完整，未保存"
		push_warning("MATCH_LOG " + last_error)
		return {}
	var directory := ProjectSettings.globalize_path(history_path.get_base_dir())
	if not DirAccess.dir_exists_absolute(directory) and DirAccess.make_dir_recursive_absolute(directory) != OK:
		_fail("无法创建战绩目录")
		return {}
	# Both clients can finish the same loopback round on the same tick.
	var writer := Writer.new()
	if not writer.acquire(history_path):
		_fail("战绩正在由另一个窗口保存")
		return {}
	var saved: Dictionary = {}
	if _refresh_history():
		saved = _append_match(payload, frame_temp_path, frame_count)
	writer.release()
	return saved


func _refresh_history() -> bool:
	var length := 0
	if FileAccess.file_exists(history_path):
		var file := FileAccess.open(history_path, FileAccess.READ)
		if not file:
			_fail("无法读取战绩文件")
			return false
		length = file.get_length()
		file.close()
	if not _loaded or history_path != _loaded_path or length != _known_bytes:
		reload()
	return _known_bytes >= 0


func _append_match(payload: Dictionary, frame_temp_path: String, frame_count: int) -> Dictionary:
	var record := payload.duplicate(true)
	record["version"] = SCHEMA_VERSION
	record["id"] = _next_id
	if not record.has("timestamp_unix"):
		record["timestamp_unix"] = int(Time.get_unix_time_from_system())
	_normalize_record(record)
	if _tail_needs_repair and not _rewrite_clean():
		_discard_file(frame_temp_path)
		return {}
	var committed_frame_path := ""
	if not frame_temp_path.is_empty():
		if not FileAccess.file_exists(frame_temp_path):
			_fail("逐帧文件不存在，未保存完整对局")
			return {}
		var frame_absolute_dir := ProjectSettings.globalize_path(frame_directory)
		if not DirAccess.dir_exists_absolute(frame_absolute_dir):
			var frame_dir_error := DirAccess.make_dir_recursive_absolute(frame_absolute_dir)
			if frame_dir_error != OK:
				_discard_file(frame_temp_path)
				_fail("无法创建逐帧存档目录")
				return {}
		var final_frame_path := frame_directory.path_join("%08d.jsonl.gz" % int(record["id"]))
		# A crash may have left a recording before the summary was appended.
		# Preserve that archive even if its ID is not indexed yet.
		while FileAccess.file_exists(final_frame_path):
			_next_id += 1
			record["id"] = _next_id
			final_frame_path = frame_directory.path_join("%08d.jsonl.gz" % _next_id)
		var final_frame_absolute := ProjectSettings.globalize_path(final_frame_path)
		var rename_error := DirAccess.rename_absolute(
			ProjectSettings.globalize_path(frame_temp_path), final_frame_absolute
		)
		if rename_error != OK:
			_discard_file(frame_temp_path)
			_fail("无法归档逐帧文件")
			return {}
		committed_frame_path = final_frame_path
		record["frame_file"] = final_frame_path
		record["frame_count"] = maxi(0, frame_count)
	var existed := FileAccess.file_exists(history_path)
	var file := FileAccess.open(history_path, FileAccess.READ_WRITE if existed else FileAccess.WRITE)
	if file == null:
		_discard_file(committed_frame_path)
		_fail("无法打开战绩文件")
		return {}
	if existed:
		file.seek_end()
	var encoded := JSON.stringify(record)
	if not file.store_line(encoded):
		file.close()
		_discard_file(committed_frame_path)
		_fail("写入战绩失败")
		return {}
	file.flush()
	_known_bytes = file.get_position()
	file.close()
	_records.append(record)
	_next_id += 1
	last_error = ""
	return record.duplicate(true)


func _discard_file(path: String) -> void:
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func get_records() -> Array[Dictionary]:
	_refresh_history()
	return _records.duplicate(true)


func read_frames(record: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var path := String(record.get("frame_file", ""))
	if path.is_empty() or not FileAccess.file_exists(path):
		return result
	var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_GZIP)
	if file == null:
		_fail("无法读取逐帧文件")
		return result
	var text := file.get_as_text()
	file.close()
	for raw_line: String in text.split("\n"):
		var line := raw_line.strip_edges()
		if line.is_empty():
			continue
		var parser := JSON.new()
		if parser.parse(line) == OK and typeof(parser.data) == TYPE_DICTIONARY:
			result.append(parser.data as Dictionary)
	return result


func list_players(source: Variant = null) -> Array[Dictionary]:
	_ensure_loaded()
	var records: Array = _source(source)
	var seen: Dictionary = {}
	var result: Array[Dictionary] = []
	for record: Dictionary in records:
		for participant: Dictionary in record.get("participants", []):
			var player_id := String(participant.get("player_id", ""))
			if player_id.is_empty() or seen.has(player_id):
				continue
			seen[player_id] = true
			var control := String(participant.get("control", "human"))
			result.append({
				"id": player_id,
				"label": String(participant.get("player_label", player_id)),
				"control": control,
				"local_human": control == "human" and player_id.begins_with("local_"),
			})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if String(a["id"]) == String(b["id"]):
			return false
		if bool(a["local_human"]) != bool(b["local_human"]):
			return bool(a["local_human"])
		if String(a["id"]) == "local_p1":
			return true
		if String(b["id"]) == "local_p1":
			return false
		if String(a["id"]) == "local_p2":
			return true
		if String(b["id"]) == "local_p2":
			return false
		return String(a["label"]) < String(b["label"])
	)
	return result


func summarize_player(player_id: String, mode_filter: String = "", source: Variant = null) -> Dictionary:
	_ensure_loaded()
	var records: Array = _source(source)
	var summary := {
		"player_id": player_id,
		"matches": 0,
		"wins": 0,
		"losses": 0,
		"draws": 0,
		"win_rate": 0.0,
		"damage_total": 0,
		"damage_average": 0.0,
		"hits": 0,
		"blocks": 0,
		"perfect_blocks": 0,
		"frames_total": 0,
		"characters": {},
	}
	for record: Dictionary in records:
		if not mode_filter.is_empty() and String(record.get("mode", "")) != mode_filter:
			continue
		var participant: Dictionary = _participant(record, player_id)
		if participant.is_empty():
			continue
		summary["matches"] = int(summary["matches"]) + 1
		var outcome := String(participant.get("outcome", "draw"))
		if outcome == "win":
			summary["wins"] = int(summary["wins"]) + 1
		elif outcome == "loss":
			summary["losses"] = int(summary["losses"]) + 1
		else:
			summary["draws"] = int(summary["draws"]) + 1
		var damage := int(participant.get("damage_dealt", 0))
		summary["damage_total"] = int(summary["damage_total"]) + damage
		summary["hits"] = int(summary["hits"]) + int(participant.get("hits", 0))
		summary["blocks"] = int(summary["blocks"]) + int(participant.get("blocks", 0))
		summary["perfect_blocks"] = int(summary["perfect_blocks"]) + int(participant.get("perfect_blocks", 0))
		summary["frames_total"] = int(summary["frames_total"]) + int(record.get("duration_frames", 0))
		var character_id := String(participant.get("character_id", ""))
		var characters: Dictionary = summary["characters"]
		if not characters.has(character_id):
			characters[character_id] = {
				"id": character_id,
				"name": String(participant.get("character_name", character_id)),
				"matches": 0,
				"wins": 0,
				"damage_total": 0,
			}
		var character: Dictionary = characters[character_id]
		character["matches"] = int(character["matches"]) + 1
		character["damage_total"] = int(character["damage_total"]) + damage
		if outcome == "win":
			character["wins"] = int(character["wins"]) + 1
	var matches := int(summary["matches"])
	if matches > 0:
		summary["win_rate"] = float(summary["wins"]) / float(matches)
		summary["damage_average"] = float(summary["damage_total"]) / float(matches)
	return summary


func _source(source: Variant) -> Array:
	if typeof(source) == TYPE_ARRAY:
		return source as Array
	return _records


func _participant(record: Dictionary, player_id: String) -> Dictionary:
	for participant: Dictionary in record.get("participants", []):
		if String(participant.get("player_id", "")) == player_id:
			return participant
	return {}


func _ensure_loaded() -> void:
	if not _loaded:
		reload()


func _valid_record(record: Dictionary) -> bool:
	var participants: Variant = record.get("participants")
	if typeof(participants) != TYPE_ARRAY or (participants as Array).size() != 2:
		return false
	var sides: Dictionary = {}
	for participant: Variant in participants as Array:
		if typeof(participant) != TYPE_DICTIONARY:
			return false
		var entry: Dictionary = participant as Dictionary
		var side := int(entry.get("side", -1))
		if side not in [0, 1] or sides.has(side):
			return false
		if String(entry.get("player_id", "")).is_empty() or String(entry.get("character_id", "")).is_empty():
			return false
		sides[side] = true
	return sides.size() == 2


func _normalize_record(record: Dictionary) -> void:
	for key: String in ["version", "id", "map_id", "duration_frames", "winner_side", "timestamp_unix"]:
		if record.has(key):
			record[key] = int(record[key])
	if record.has("frame_count"):
		record["frame_count"] = int(record["frame_count"])
	if record.has("duration_seconds"):
		record["duration_seconds"] = float(record["duration_seconds"])
	for participant: Dictionary in record.get("participants", []):
		for key: String in [
			"side", "kind", "ai_level", "health_start", "health_remaining",
			"energy_remaining", "damage_dealt", "damage_taken", "hits",
			"blocks", "perfect_blocks",
		]:
			if participant.has(key):
				participant[key] = int(participant[key])


func _rewrite_clean() -> bool:
	var temporary := history_path + ".tmp"
	var backup := history_path + ".bak"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		_fail("无法修复战绩日志")
		return false
	for record: Dictionary in _records:
		if not file.store_line(JSON.stringify(record)):
			file.close()
			_fail("无法修复战绩日志")
			return false
	file.flush()
	file.close()
	var absolute_history := ProjectSettings.globalize_path(history_path)
	var absolute_backup := ProjectSettings.globalize_path(backup)
	var absolute_temporary := ProjectSettings.globalize_path(temporary)
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(absolute_backup)
	if FileAccess.file_exists(history_path):
		var backup_error := DirAccess.rename_absolute(absolute_history, absolute_backup)
		if backup_error != OK:
			_fail("无法备份损坏的战绩日志")
			return false
	var restore_error := DirAccess.rename_absolute(absolute_temporary, absolute_history)
	if restore_error != OK:
		_fail("无法恢复修复后的战绩日志")
		return false
	corrupt_lines = 0
	_tail_needs_repair = false
	return true


func _fail(message: String) -> void:
	last_error = message
	push_warning("MATCH_LOG " + message)
