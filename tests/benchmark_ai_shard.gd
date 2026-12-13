extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const AI = preload("res://scripts/combat/ai_controller.gd")

var left_level := 0
var right_level := 1
var shard_index := 0
var shard_count := 1
var matches := 1000
var output_path := ""
var max_frames := 7200


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var pair := argument.split("=", false, 1)
		if pair.size() != 2:
			continue
		var key := String(pair[0]).trim_prefix("--")
		match key:
			"left":
				left_level = int(pair[1])
			"right":
				right_level = int(pair[1])
			"shard":
				shard_index = int(pair[1])
			"shards":
				shard_count = maxi(1, int(pair[1]))
			"matches":
				matches = maxi(1, int(pair[1]))
			"out":
				output_path = pair[1]
			"max-frames":
				max_frames = maxi(600, int(pair[1]))
	var started := Time.get_ticks_msec()
	var left_wins := 0
	var right_wins := 0
	var draws := 0
	var timeouts := 0
	var played := 0
	var total_frames := 0
	for match_index in range(shard_index, matches, shard_count):
		var left_seat := 0 if match_index % 2 == 0 else 1
		var right_seat := 1 - left_seat
		var levels := [0, 0]
		levels[left_seat] = left_level
		levels[right_seat] = right_level
		var character := match_index % 5
		var kind: int = [0, 1, 0, 2, 3][character]
		var spirit := character == 2
		var duel := Duel.new()
		duel.players[0].select(kind, spirit)
		duel.players[1].select(kind, spirit)
		var ais := [
			AI.new(0, int(levels[0]), 1000000 + (left_level * 10 + right_level) * 100000 + match_index * 43 + 7),
			AI.new(1, int(levels[1]), 1000000 + (left_level * 10 + right_level) * 100000 + match_index * 43 + 19),
		]
		var frames := 0
		while duel.result == "" and frames < max_frames:
			duel.advance([ais[0].think(duel), ais[1].think(duel)])
			frames += 1
		played += 1
		total_frames += frames
		if duel.result == "":
			timeouts += 1
		elif duel.result == "DRAW":
			draws += 1
		elif (duel.result == "P1 WINS" and left_seat == 0) \
				or (duel.result == "P2 WINS" and left_seat == 1):
			left_wins += 1
		else:
			right_wins += 1
		if played % 50 == 0:
			print("AI_PROGRESS pair=%d-%d shard=%d/%d played=%d" % [
				left_level,
				right_level,
				shard_index,
				shard_count,
				played,
			])
	var result := {
		"left": left_level,
		"right": right_level,
		"shard": shard_index,
		"shards": shard_count,
		"matches": played,
		"left_wins": left_wins,
		"right_wins": right_wins,
		"draws": draws,
		"timeouts": timeouts,
		"total_frames": total_frames,
		"elapsed_ms": Time.get_ticks_msec() - started,
		"max_frames": max_frames,
	}
	var encoded := JSON.stringify(result)
	if output_path.is_empty():
		print("AI_SHARD_RESULT ", encoded)
	else:
		DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
		var file := FileAccess.open(output_path, FileAccess.WRITE)
		if file == null:
			printerr("Cannot write ", output_path)
			quit(2)
			return
		file.store_string(encoded)
		file.close()
		print("AI_SHARD_OK ", encoded)
	quit(0 if played == shard_count_of_matches() else 3)


func shard_count_of_matches() -> int:
	var count := 0
	for match_index in range(shard_index, matches, shard_count):
		count += 1
	return count
