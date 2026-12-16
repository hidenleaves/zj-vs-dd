extends SceneTree

const Duel = preload("res://scripts/combat/duel.gd")
const AI = preload("res://scripts/combat/ai_controller.gd")
const AIParams = preload("res://scripts/combat/ai_params.gd")
const StagePlatforms = preload("res://scripts/combat/stage_platforms.gd")
const CROSS_PAIRS := [
	[0, 1], [0, 2], [0, 3], [0, 4],
	[1, 0], [1, 2], [1, 3], [1, 4],
	[2, 0], [2, 1], [2, 3], [2, 4],
	[3, 0], [3, 1], [3, 2], [3, 4],
	[4, 0], [4, 1], [4, 2], [4, 3],
]

var left_level := 0
var right_level := 1
var shard_index := 0
var shard_count := 1
var matches := 1000
var output_path := ""
var max_frames := 7200
var fixed_character := -1
var advanced_master := true
var matchup_mode := "mirror"
var left_params_path := ""
var right_params_path := ""
var right_params_pool_path := ""
var schedule_path := ""
var map_arg := "0"
var seed_offset := 0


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
			"character":
				fixed_character = clampi(int(pair[1]), 0, 4)
			"advanced-master":
				advanced_master = int(pair[1]) != 0
			"mode":
				matchup_mode = String(pair[1])
			"left-params":
				left_params_path = String(pair[1])
			"right-params":
				right_params_path = String(pair[1])
			"right-params-pool":
				right_params_pool_path = String(pair[1])
			"schedule":
				schedule_path = String(pair[1])
			"map":
				map_arg = String(pair[1])
			"seed-offset":
				seed_offset = int(pair[1])
	var left_params: Dictionary = {}
	if not left_params_path.is_empty():
		left_params = AIParams.load_file(left_params_path)
		if left_params.is_empty():
			printerr("Cannot load left params: ", left_params_path)
			quit(4)
			return
	var right_params: Dictionary = {}
	if not right_params_path.is_empty():
		right_params = AIParams.load_file(right_params_path)
		if right_params.is_empty():
			printerr("Cannot load right params: ", right_params_path)
			quit(4)
			return
	var right_params_pool: Array = []
	if not right_params_pool_path.is_empty():
		var pool_file := FileAccess.open(right_params_pool_path, FileAccess.READ)
		if pool_file == null:
			printerr("Cannot open right params pool: ", right_params_pool_path)
			quit(4)
			return
		var parsed_pool: Variant = JSON.parse_string(pool_file.get_as_text())
		if typeof(parsed_pool) == TYPE_DICTIONARY:
			parsed_pool = (parsed_pool as Dictionary).get("pool", null)
		if typeof(parsed_pool) != TYPE_ARRAY:
			printerr("Right params pool JSON must be an array: ", right_params_pool_path)
			quit(4)
			return
		right_params_pool = parsed_pool as Array
		if right_params_pool.is_empty():
			printerr("Right params pool is empty: ", right_params_pool_path)
			quit(4)
			return
	var schedule: Array = []
	if not schedule_path.is_empty():
		var schedule_file := FileAccess.open(schedule_path, FileAccess.READ)
		if schedule_file == null:
			printerr("Cannot open schedule: ", schedule_path)
			quit(4)
			return
		var parsed_schedule: Variant = JSON.parse_string(schedule_file.get_as_text())
		if typeof(parsed_schedule) == TYPE_DICTIONARY:
			var schedule_dict := parsed_schedule as Dictionary
			var schedule_value: Variant = schedule_dict.get("schedule", schedule_dict.get("matches", null))
			parsed_schedule = schedule_value
		if typeof(parsed_schedule) != TYPE_ARRAY:
			printerr("Schedule JSON must be an array or contain a schedule array: ", schedule_path)
			quit(4)
			return
		schedule = parsed_schedule as Array
		if schedule.is_empty():
			printerr("Schedule is empty: ", schedule_path)
			quit(4)
			return
		matches = schedule.size()
	var started := Time.get_ticks_msec()
	var left_wins := 0
	var right_wins := 0
	var draws := 0
	var timeouts := 0
	var played := 0
	var total_frames := 0
	var left_actions: Dictionary = {}
	var right_actions: Dictionary = {}
	var left_reasons: Dictionary = {}
	var right_reasons: Dictionary = {}
	var left_char_wins := [0, 0, 0, 0, 0]
	var right_char_wins := [0, 0, 0, 0, 0]
	var char_draws := [0, 0, 0, 0, 0]
	var left_char_matches := [0, 0, 0, 0, 0]
	var right_char_matches := [0, 0, 0, 0, 0]
	var role_pairs: Dictionary = {}
	var map_stats: Dictionary = {}
	var opponent_groups: Dictionary = {}
	var left_results: Array[int] = []
	var left_damage := 0
	var right_damage := 0
	var left_perfect_blocks := 0
	var right_perfect_blocks := 0
	for match_index in range(shard_index, matches, shard_count):
		var schedule_entry: Dictionary = {}
		if not schedule.is_empty():
			var entry_value: Variant = schedule[match_index]
			if typeof(entry_value) == TYPE_DICTIONARY:
				schedule_entry = entry_value as Dictionary
		var left_seat := 0 if match_index % 2 == 0 else 1
		if schedule_entry.has("left_seat"):
			left_seat = clampi(int(schedule_entry["left_seat"]), 0, 1)
		var right_seat := 1 - left_seat
		var levels := [0, 0]
		levels[left_seat] = left_level
		levels[right_seat] = right_level
		var left_character := fixed_character if fixed_character >= 0 else match_index % 5
		var right_character := left_character
		if matchup_mode == "cross":
			var cross: Array = CROSS_PAIRS[match_index % CROSS_PAIRS.size()]
			left_character = int(cross[0])
			right_character = int(cross[1])
		elif matchup_mode == "all":
			left_character = match_index % 5
			right_character = int(match_index / 5) % 5
		elif matchup_mode == "xuanling":
			left_character = 2
			right_character = match_index % 5
		if not schedule_entry.is_empty():
			left_character = clampi(int(schedule_entry.get("left_character", left_character)), 0, 4)
			right_character = clampi(int(schedule_entry.get("right_character", right_character)), 0, 4)
		var map_id := 0
		if map_arg == "all":
			map_id = match_index % 6
		else:
			map_id = clampi(int(map_arg), 0, 5)
		if schedule_entry.has("map_id"):
			map_id = clampi(int(schedule_entry["map_id"]), 0, 5)
		var map_key := str(map_id)
		if not map_stats.has(map_key):
			map_stats[map_key] = {
				"matches": 0,
				"left_wins": 0,
				"right_wins": 0,
				"draws": 0,
				"timeouts": 0,
				"total_frames": 0,
			}
		var map_result: Dictionary = map_stats[map_key]
		map_result["matches"] = int(map_result["matches"]) + 1
		var group_key := String(schedule_entry.get("group", "default"))
		if not opponent_groups.has(group_key):
			opponent_groups[group_key] = {
				"matches": 0,
				"left_wins": 0,
				"right_wins": 0,
				"draws": 0,
				"timeouts": 0,
				"total_frames": 0,
			}
		var group_result: Dictionary = opponent_groups[group_key]
		group_result["matches"] = int(group_result["matches"]) + 1
		var left_kind: int = [0, 1, 0, 2, 3][left_character]
		var right_kind: int = [0, 1, 0, 2, 3][right_character]
		var left_spirit := left_character == 2
		var right_spirit := right_character == 2
		var duel := Duel.new()
		duel.map_id = map_id
		duel.platforms = StagePlatforms.for_map(map_id)
		duel.players[left_seat].select(left_kind, left_spirit)
		duel.players[right_seat].select(right_kind, right_spirit)
		var role_key := "%d-%d" % [left_character, right_character]
		if not role_pairs.has(role_key):
			role_pairs[role_key] = {
				"matches": 0,
				"left_wins": 0,
				"right_wins": 0,
				"draws": 0,
				"timeouts": 0,
			}
		var role_result: Dictionary = role_pairs[role_key]
		role_result["matches"] = int(role_result["matches"]) + 1
		left_char_matches[left_character] += 1
		right_char_matches[right_character] += 1
		var seed_index := int(schedule_entry.get("seed_index", match_index))
		var ais := [
			AI.new(0, int(levels[0]), 1000000 + seed_offset + (left_level * 10 + right_level) * 100000 + seed_index * 43 + 7),
			AI.new(1, int(levels[1]), 1000000 + seed_offset + (left_level * 10 + right_level) * 100000 + seed_index * 43 + 19),
		]
		for ai in ais:
			ai.advanced_master = advanced_master
		if not left_params.is_empty():
			(ais[left_seat] as Object).call("configure_params", left_params)
		var chosen_right_params: Dictionary = right_params
		if not right_params_pool.is_empty():
			# Explicit schedules select the opponent; legacy mode keeps 5-match blocks.
			var pool_index := int(schedule_entry.get("right_params_index", int(match_index / 5)))
			pool_index = posmod(pool_index, right_params_pool.size())
			var pool_entry: Variant = right_params_pool[pool_index]
			if typeof(pool_entry) == TYPE_DICTIONARY:
				chosen_right_params = pool_entry as Dictionary
		if not chosen_right_params.is_empty():
			(ais[right_seat] as Object).call("configure_params", chosen_right_params, not bool(schedule_entry.get("specialist", false)))
		var frames := 0
		while duel.result == "" and frames < max_frames:
			var before_health := [duel.players[0].health, duel.players[1].health]
			duel.advance([ais[0].think(duel), ais[1].think(duel)])
			for impact_value: Variant in duel.impacts:
				if typeof(impact_value) != TYPE_DICTIONARY:
					continue
				var impact: Dictionary = impact_value
				if not bool(impact.get("perfect", false)):
					continue
				var defender := 1 - int(impact.get("source", 0))
				if defender == left_seat:
					left_perfect_blocks += 1
				else:
					right_perfect_blocks += 1
			var seat_damage := [
				maxi(0, int(before_health[1]) - duel.players[1].health),
				maxi(0, int(before_health[0]) - duel.players[0].health),
			]
			if left_seat == 0:
				left_damage += int(seat_damage[0])
				right_damage += int(seat_damage[1])
			else:
				left_damage += int(seat_damage[1])
				right_damage += int(seat_damage[0])
			frames += 1
		for side in 2:
			var side_is_left := side == left_seat
			var action_target := left_actions if side_is_left else right_actions
			var reason_target := left_reasons if side_is_left else right_reasons
			for action: Variant in ais[side].decision_counts:
				action_target[action] = int(action_target.get(action, 0)) + int(ais[side].decision_counts[action])
			for reason: Variant in ais[side].trace_counts:
				reason_target[reason] = int(reason_target.get(reason, 0)) + int(ais[side].trace_counts[reason])
		played += 1
		total_frames += frames
		map_result["total_frames"] = int(map_result["total_frames"]) + frames
		group_result["total_frames"] = int(group_result["total_frames"]) + frames
		if duel.result == "":
			timeouts += 1
			left_results.append(0)
			role_result["timeouts"] = int(role_result["timeouts"]) + 1
			map_result["timeouts"] = int(map_result["timeouts"]) + 1
			group_result["timeouts"] = int(group_result["timeouts"]) + 1
		elif duel.result == "DRAW":
			draws += 1
			left_results.append(0)
			role_result["draws"] = int(role_result["draws"]) + 1
			map_result["draws"] = int(map_result["draws"]) + 1
			group_result["draws"] = int(group_result["draws"]) + 1
			if left_character == right_character:
				char_draws[left_character] += 1
		elif (duel.result == "P1 WINS" and left_seat == 0) \
				or (duel.result == "P2 WINS" and left_seat == 1):
			left_wins += 1
			left_results.append(1)
			left_char_wins[left_character] += 1
			role_result["left_wins"] = int(role_result["left_wins"]) + 1
			map_result["left_wins"] = int(map_result["left_wins"]) + 1
			group_result["left_wins"] = int(group_result["left_wins"]) + 1
		else:
			right_wins += 1
			left_results.append(0)
			right_char_wins[right_character] += 1
			role_result["right_wins"] = int(role_result["right_wins"]) + 1
			map_result["right_wins"] = int(map_result["right_wins"]) + 1
			group_result["right_wins"] = int(group_result["right_wins"]) + 1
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
		"mode": matchup_mode,
		"map_arg": map_arg,
		"map_stats": map_stats,
		"opponent_groups": opponent_groups,
		"left_results": left_results,
		"schedule_size": schedule.size(),
		"right_params_pool_size": right_params_pool.size(),
		"left_actions": left_actions,
		"right_actions": right_actions,
		"left_reasons": left_reasons,
		"right_reasons": right_reasons,
		"left_char_wins": left_char_wins,
		"right_char_wins": right_char_wins,
		"char_draws": char_draws,
		"left_char_matches": left_char_matches,
		"right_char_matches": right_char_matches,
		"role_pairs": role_pairs,
		"left_damage": left_damage,
		"right_damage": right_damage,
		"left_perfect_blocks": left_perfect_blocks,
		"right_perfect_blocks": right_perfect_blocks,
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
